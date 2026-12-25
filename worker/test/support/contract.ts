import { dereference, validate } from '@cfworker/json-schema'
// vitest.shared.ts reads the YAML once and hands it over as a value.
import source from '../../../docs/intent/access/openapi.yaml'

/** Every request the tests send and every response they receive is checked against the approved contract. */
export const contract = source as any
const schemas = contract.components.schemas

// One index of the whole contract serves every model.
const models = JSON.parse(JSON.stringify({ $defs: schemas }).replaceAll('#/components/schemas/', '#/$defs/')), index = dereference(models)
export function problems(name: string, value: unknown): string[] {
  if (!models.$defs[name]) throw new Error(`The contract has no model called ${name}`)
  const r = validate(value, models.$defs[name], '2020-12', index, false)
  return r.valid ? [] : r.errors.map(e => `${e.instanceLocation} ${e.error}`).slice(-4)
}
const refName = (s: any) => s?.$ref?.split('/').pop() as string | undefined
export interface Operation { match: RegExp; id: string; status: Record<string, string | undefined>; body?: string; keyed: boolean; staff: boolean; path: string; method: string }
export const operations: Operation[] = Object.entries(contract.paths).flatMap(([path, methods]: [string, any]) =>
  Object.entries(methods).map(([method, o]: [string, any]) => ({
    id: o.operationId, match: new RegExp(`^${path.replace(/\{.*?\}/g, '[^/]+')}$`), path, method: method.toUpperCase(), staff: path.startsWith('/ops/'),
    body: refName(o.requestBody?.content['application/json'].schema),
    keyed: (o.parameters ?? []).some((p: any) => p.name === 'Idempotency-Key'),
    status: Object.fromEntries(Object.entries(o.responses).map(([s, r]: [string, any]) => [s, refName(r.content?.['application/json']?.schema) ?? (r.$ref ? 'Problem' : undefined)]))
  })))
export function operation(method: string, path: string) {
  const clean = path.split('?')[0]!
  return operations.find(o => o.method === method && o.match.test(clean))
}

/** A value that fits a schema. Only used by DRY=1, which runs the tests without a server to find mistakes in the tests. */
export function sample(name: string): any {
  const make = (s: any, field = ''): any => {
    if (s.$ref) return sample(refName(s)!)
    if (s.const !== undefined) return s.const
    if (s.oneOf) return make(s.oneOf[0], field)
    if (s.enum) return s.enum[0]
    if (s.type === 'array') return [make(s.items, field)]
    if (s.type === 'object') return Object.fromEntries(Object.entries(s.properties ?? {}).map(([k, v]) => [k, make(v, k)]))
    if (s.type === 'integer') return Math.max(s.minimum ?? 1, 1)
    if (s.type === 'boolean') return true
    if (s.format === 'date-time') return new Date(Date.now()).toISOString()
    if (s.format === 'uuid') return crypto.randomUUID()
    if (s.pattern?.includes('0-9a-f]{64}')) return 'a'.repeat(64)
    if (s.pattern?.startsWith('^(0|')) return '100'
    return `sample-${field}-${'x'.repeat(Math.max(0, (s.minLength ?? 0) - 8))}`
  }
  const known: Record<string, string> = { Replay: 'Confirmed', RecoveryStatus: 'RecoveryStatus' }
  return make(schemas[known[name] ?? name], name)
}
