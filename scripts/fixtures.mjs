// Turns the API contract into JSON for the Swift tests and the Worker. `--check` fails when a copy is out of date.
import { readFileSync, writeFileSync } from 'node:fs'
import { parse } from 'yaml'

const api = parse(readFileSync('docs/intent/access/openapi.yaml', 'utf8'))
const name = node => node?.content && Object.values(node.content)[0]?.schema?.$ref?.split('/').pop()
const operations = Object.entries(api.paths).flatMap(([path, methods]) => Object.entries(methods).filter(([, o]) => o.responses).map(([method, o]) => ({
  method: method.toUpperCase(), path, body: name(o.requestBody),
  responses: Object.fromEntries(Object.entries(o.responses).map(([status, r]) => [status, name(r.$ref ? api.components.responses[r.$ref.split('/').pop()] : r) ?? '']))
})))
const files = { 'ios/Tests/SiliconGameTests/Fixtures/openapi.json': JSON.stringify({ operations, schemas: api.components.schemas }, null, 1) + '\n' }

// The Worker needs its routes and the shapes of request bodies, not the responses or descriptions.
const routes = Object.entries(api.paths).flatMap(([path, methods]) => Object.entries(methods).filter(([, o]) => o.responses).map(([method, o]) => {
  const schemes = (o.security ?? []).map(s => Object.keys(s)[0] ?? 'none'), parameters = o.parameters ?? []
  return {
    id: o.operationId, method: method.toUpperCase(), path, access: schemes.length === 0 ? 'none' : schemes.includes('none') ? 'optional' : { Player: 'player', Staff: 'staff', DeletionSecret: 'deletion' }[schemes[0]],
    keyed: parameters.some(p => p.name === 'Idempotency-Key'), ...(name(o.requestBody) ? { body: name(o.requestBody) } : {}), query: parameters.filter(p => p.in === 'query').map(p => p.name)
  }
}))
const strip = node => Array.isArray(node) ? node.map(strip) : node && typeof node === 'object' ? Object.fromEntries(Object.entries(node).filter(([k, v]) => !((k === 'description' && typeof v === 'string') || k === 'example' || k === 'examples')).map(([k, v]) => [k, strip(v)])) : node
const wanted = new Set(), visit = n => { if (wanted.has(n)) return; wanted.add(n); for (const [, m] of JSON.stringify(api.components.schemas[n]).matchAll(/schemas\/(\w+)/g)) visit(m) }
routes.forEach(r => r.body && visit(r.body))
files['worker/src/contract.json'] = JSON.stringify({ routes, schemas: Object.fromEntries([...wanted].sort().map(n => [n, strip(api.components.schemas[n])])) }).replaceAll('#/components/schemas/', '#/$defs/') + '\n'

// The app ships both rule sets exactly as they are published.
files['ios/Sources/SiliconGame/Resources/foundation.1.json'] = JSON.stringify(JSON.parse(JSON.parse(readFileSync('engine/corpus/foundation-1.json', 'utf8'))[0].input).catalog)
files['ios/Sources/SiliconGame/Resources/machines.1.json'] = readFileSync('engine/catalogs/machines.1.json', 'utf8')

for (const [target, text] of Object.entries(files)) {
  if (!process.argv.includes('--check')) writeFileSync(target, text)
  else if (readFileSync(target, 'utf8') !== text) { console.error(`${target} is out of date. Run npm run fixtures.`); process.exit(1) }
}
