import { Validator } from '@cfworker/json-schema'
import contract from './contract.json'
import { Problem } from './http'

export interface Route { id: string; method: string; path: string; access: string; keyed: boolean; body?: string; query: string[] }
/** The routes and request shapes of docs/intent/access/openapi.yaml. `npm run fixtures` copies them. */
// @spec OPS-ENV-005
export const routes = contract.routes as Route[]

const validators = new Map<string, Validator>()
/** Checks a request body against the approved contract. */
// @spec ACC-HTTP-001
export function checkBody<T>(schema: string, value: unknown): T {
  let v = validators.get(schema)
  if (!v) validators.set(schema, v = new Validator({ $ref: `#/$defs/${schema}`, $defs: contract.schemas } as object, '2020-12', true))
  if (!v.validate(value).valid) throw new Problem('badInput')
  return value as T
}
export const isId = (v: string) => /^[A-Za-z0-9][A-Za-z0-9._-]{0,95}$/.test(v)
