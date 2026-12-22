// Turns the API contract into JSON for the Swift tests. `--check` fails when the copy is out of date.
import { readFileSync, writeFileSync } from 'node:fs'
import { parse } from 'yaml'

const target = 'ios/Tests/SiliconGameTests/Fixtures/openapi.json'
const api = parse(readFileSync('docs/intent/access/openapi.yaml', 'utf8'))
const name = node => node?.content && Object.values(node.content)[0]?.schema?.$ref?.split('/').pop()
const operations = Object.entries(api.paths).flatMap(([path, methods]) => Object.entries(methods).filter(([, o]) => o.responses).map(([method, o]) => ({
  method: method.toUpperCase(), path, body: name(o.requestBody),
  responses: Object.fromEntries(Object.entries(o.responses).map(([status, r]) => [status, name(r.$ref ? api.components.responses[r.$ref.split('/').pop()] : r) ?? '']))
})))
const text = JSON.stringify({ operations, schemas: api.components.schemas }, null, 1) + '\n'
if (process.argv.includes('--check')) {
  if (readFileSync(target, 'utf8') !== text) { console.error(`${target} is out of date. Run npm run fixtures.`); process.exit(1) }
} else writeFileSync(target, text)
