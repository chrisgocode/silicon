// Checks that tests and requirements agree. Every `@spec` ID must exist and be active or built, and every active
// requirement needs a test or an entry in docs/evidence.md that says how it will be shown instead.
import { existsSync, readFileSync, readdirSync } from 'node:fs'

const walk = d => readdirSync(d, { withFileTypes: true }).flatMap(e => /^(node_modules|\.build|Fixtures|fixtures)$/.test(e.name) ? [] : e.isDirectory() ? walk(`${d}/${e.name}`) : [`${d}/${e.name}`])
const specs = new Map()
for (const f of walk('docs/intent').filter(f => f.endsWith('-specs.md')))
  for (const [, mark, id] of readFileSync(f, 'utf8').matchAll(/^- \[(.)\] \*\*([A-Z]+-[A-Z]+-\d{3})\*\*/gm)) specs.set(id, mark)
const tests = new Map(), bad = []
for (const f of ['engine/test', 'worker/test', 'ios/Tests', 'ios/UITests'].flatMap(walk).filter(f => /\.(ts|swift)$/.test(f))) {
  const lines = readFileSync(f, 'utf8').split('\n')
  lines.forEach((line, i) => {
    const m = line.match(/^\s*\/\/ @spec (.+)$/)
    if (!m) return
    const next = lines.slice(i + 1).find(l => l.trim() && !l.trim().startsWith('//'))
    if (!/\btest\b|\btest\.each|@Test|func test/.test(next ?? '')) bad.push(`${f}:${i + 1} is not directly above a test`)
    for (const id of m[1].split(',').map(s => s.trim().match(/^[A-Z]+-[A-Z]+-\d{3}/)?.[0] ?? s)) {
      if (!specs.has(id)) bad.push(`${f}:${i + 1} names ${id}, which does not exist`)
      else if (specs.get(id) === 'D') bad.push(`${f}:${i + 1} names ${id}, which is deferred`)
      else tests.set(id, [...(tests.get(id) ?? []), f])
    }
  })
}
const evidence = existsSync('docs/evidence.md') ? [...readFileSync('docs/evidence.md', 'utf8').matchAll(/^\| ([A-Z]+-[A-Z]+-\d{3}) \|/gm)].map(m => m[1]) : []
for (const id of evidence) if (!specs.has(id) || specs.get(id) === 'D') bad.push(`docs/evidence.md names ${id}, which is not active`)
const active = [...specs].filter(([, m]) => m !== 'D').map(([id]) => id), missing = active.filter(id => !tests.has(id) && !evidence.includes(id))
for (const [, name] of walk('docs/intent').filter(f => f.endsWith('-design.md')).flatMap(f => [...readFileSync(f, 'utf8').matchAll(/Pinned by `([^`]+)`/g)])) {
  const [file, title] = name.split(' › ')
  if (!existsSync(file) || !readFileSync(file, 'utf8').includes(title)) bad.push(`a design names the test “${name}”, which does not exist`)
}
// Code names the requirements it carries out, at the entry point of each behavior. Work in progress may still miss some.
const built = new Map()
for (const f of ['worker/wrangler.jsonc', ...['engine/rust/src', 'engine/src', 'worker/src', 'worker/migrations', 'ios/Sources', 'ios/App'].flatMap(walk)].filter(f => /\.(ts|rs|swift|sql|jsonc)$/.test(f)))
  readFileSync(f, 'utf8').split('\n').forEach((line, i) => {
    for (const id of line.match(/^\s*\/\/ @spec (.+)$/)?.[1].split(',').map(s => s.trim()) ?? []) {
      if (!specs.has(id)) bad.push(`${f}:${i + 1} names ${id}, which does not exist`)
      else if (specs.get(id) === 'D') bad.push(`${f}:${i + 1} names ${id}, which is deferred`)
      else built.set(id, [...(built.get(id) ?? []), f])
    }
  })
const unbuilt = active.filter(id => !built.has(id))
if (process.argv.includes('--unbuilt')) for (const id of unbuilt) console.log('not in code', id)
if (process.argv.includes('--list')) for (const id of active) console.log(id, (tests.get(id) ?? ['docs/evidence.md']).join(' '))
console.log(`${active.length} active requirements: ${active.filter(id => tests.has(id)).length} tested, ${active.filter(id => !tests.has(id) && evidence.includes(id)).length} by other evidence, ${missing.length} missing`)
console.log(`${active.length - unbuilt.length} are named in code, ${unbuilt.length} are not`)
for (const id of missing) console.log('missing', id)
for (const b of bad) console.log('wrong', b)
process.exit(missing.length || bad.length ? 1 : 0)
