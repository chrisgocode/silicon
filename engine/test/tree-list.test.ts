import { readFileSync } from 'node:fs'
import { URL, fileURLToPath } from 'node:url'
import { expect, test } from 'vitest'
import { shipped } from './fixed-support'
import { canonical } from './support'

const file = (path: string) => readFileSync(fileURLToPath(new URL(`../../${path}`, import.meta.url)), 'utf8'), big = shipped('tree.1'), old = shipped('infinite.3')
const section = file('docs/intent/economy/economy-design.md').split('## Big tree rules\n')[1]!.split('\n## ')[0]!
const tables = section.split('\n\n').map(t => t.split('\n').filter(l => l.startsWith('| ')).map(l => l.split('|').slice(1, -1).map(c => c.trim())))
const table = (first: string) => tables.find(t => t[0]?.join('|').startsWith(first))!.slice(1)
const number = (t: string) => Number(t.replaceAll(',', '')), id = (title: string) => title === 'Two steps further' ? 'twoSteps' : title[0]!.toLowerCase() + title.slice(1).replace(/[ -](\w)/g, (_, c: string) => c.toUpperCase())
const step = (t: string) => { const i = t.lastIndexOf(' '); return `${id(t.slice(0, i))}.${['I', 'II', 'III', 'IV', 'V'].indexOf(t.slice(i + 1)) + 1}` }
const effects = (t: string) => t.split(/, (?!at most)/).map(e => {
  const [, raises, bonus, every, grows, most] = e.match(/^(\w+) ([\d,]+)(?: for (?:each|every (\d+)) of (\w+)(?:, at most ([\d,]+))?)?$/)!
  return { raises, bonus: number(bonus!), ...(grows && { grows: { with: grows, every: Number(every ?? 1), ...(most && { most: number(most) }) } }) }
})
const today = 6, before = new Set(old.tree.flatMap(b => b.places.flat()).map(s => s.item))
type Goal = { insights: number }
const goals = (c: typeof big): Goal[] => c.stages.flatMap(s => [s, ...s.steps])

// @spec ECO-VER-059
test('the new skills and crowns are those of the design', () => {
  expect(file('engine/catalogs/tree.1.json')).toBe(canonical(big)); expect(big.tree).toHaveLength(8); expect(big.tree.flatMap(b => b.places.flat())).toHaveLength(90)
  let branch = ''
  const told = table('Branch|Place|Skill').map(([b, place, name, raises, cost, opens]) => ({ branch: branch = b || branch, place, skill: { item: id(name!), name, cost: number(cost!), effects: effects(raises!), from: step(opens!) } }))
  const isNew = big.tree.flatMap(b => b.places.flat().filter(s => !before.has(s.item) && !s.levelBps).map(skill => ({ branch: b.name, skill })))
  expect(told).toHaveLength(46); for (const { branch, skill } of told) expect(isNew, skill.name).toContainEqual({ branch, skill }); expect(isNew).toHaveLength(46)
  expect(big.tree.map(b => ({ branch: b.name, crown: b.places.at(-1) }))).toEqual(expect.arrayContaining(table('Crown|Raises').map(([title, raises]) => {
    const [name, branch] = title!.split(', '); return { branch, crown: [{ item: id(name!), name, cost: 1000, levelBps: 12_500, from: 'digitalSingularity.5', effects: effects(raises!) }] }
  })))
})
// @spec ECO-VER-059
test('every branch has the two ways of the design to its crown', () => {
  for (const [i, b] of big.tree.entries()) {
    const at = (item: string) => b.places.findIndex(p => p.some(s => s.item === item)) + 1, rows = table('Branch|Place|Skill'), from = rows.findIndex(r => r[0] === b.name), until = rows.findIndex((r, n) => n > from && r[0])
    const place = Object.fromEntries(rows.slice(from, until < 0 ? undefined : until).map(r => [r[1], at(id(r[2]!))])), needs = (p: number) => b.needs![p - 1], choice = b.places.findIndex(p => p.length > 1) + 1
    expect(needs(b.places.length), b.name).toEqual(i < today ? [place.a2, place.b2] : [place.a1, place.b1])
    if (i >= today) { expect([1, 2, 3, 4].map(n => needs(place[n]!))).toEqual([[], [1], [2], [1]]); expect(['a1', 'a2', 'b1', 'b2'].map(n => needs(place[n]!))).toEqual([[3], [3], [4], [4]]); continue }
    const first = old.tree[i]!; expect(b.needs!.slice(0, first.places.length)).toEqual(first.after!.map(n => n ? [n] : []))
    const end = needs(place.a1!)![0]!; expect(end).not.toBe(choice); expect(first.after).not.toContain(end)
    expect(['a2', 'a3', 'b1', 'b2'].map(n => needs(place[n]!))).toEqual([[place.a1], [place.a1], [choice], [place.b1]])
  }
})
// @spec ECO-VER-059
test('steps, universes and stars pay the Insights of the design', () => {
  const rows = table('Comes from|Insights'), named = rows.filter(r => r[0]!.startsWith('Each step of')).flatMap(([who, pays]) => who!.slice(13).split(', ').map((n, i) => [id(n), number(pays!.split(', ')[i]!)] as const))
  const late = number(rows.find(r => r[0]!.startsWith('Each step from'))![1]!), since = big.stages.findIndex(s => s.feature === 'interstellarNetwork'), start = old.stages.findIndex(s => s.feature === 'neuralNetwork'), pay = new Map<string, number>(named)
  for (const [i, s] of big.stages.entries()) for (const [n, g] of ([s, ...s.steps] as Goal[]).entries()) expect(g.insights, `${s.feature}.${n + 1}`).toBe(i < start ? ([old.stages[i], ...old.stages[i]!.steps] as Goal[])[n]!.insights : i < since ? pay.get(s.feature) : late)
  expect(goals(big).every((g, i) => g.insights >= goals(old)[i]!.insights)).toBe(true); expect(big.earlierInsights).toEqual(goals(old).map(g => g.insights))
  expect(goals(big).slice(goals(old).findIndex(g => g === old.stages[start])).reduce((n, g) => n + g.insights, 0)).toBe(number(section.match(/The steps after it pay ([\d,]+) together/)![1]!))
  expect(table('Branch|Place|Skill').reduce((n, r) => n + number(r[4]!), 0)).toBe(number(section.match(/so the 46 new skills, ([\d,]+) together/)![1]!))
  expect(big.universes!.insights).toEqual({ each: number(rows.find(r => r[0] === 'Each finished universe')![1]!), full: number(rows.find(r => r[0] === 'Each full star')![1]!.replace(' more', '')) })
})
// @spec ECO-VER-059
test('the stars after the first have the amounts of the design', () => {
  /** An Amount of the catalog, such as [19, 362], from the writing of the design, such as 1.9 × 10^363. */
  const amount = (text: string): [number, number] => { const [, whole, part = '', zeros] = text.match(/^(?:(\d)(?:\.(\d+))? × )?10\^(\d+)$/)!; return [Number(`${whole ?? 1}${part}`), Number(zeros) - part.length] }
  const rows = section.slice(section.indexOf('### Stars keep their time')).split('\n').filter(r => /^\| \d+ \|.*10\^/.test(r)).map(r => r.split('|').slice(1, -1).map(x => x.trim()))
  expect(rows.map(r => Number(r[0]))).toEqual(rows.map((_, i) => 10 * i + 1))
  expect(big.universes!.stars).toEqual(rows.flatMap(r => r.slice(1).filter(Boolean).map(amount))); expect(big.universes!.stars).toHaveLength(100)
  expect(big.universes!.after).toEqual(amount(section.match(/each is (.+?) times the one before/)![1]!))
})
// @spec ECO-VER-059
test('everything else is infinite.3', () => {
  const rest = structuredClone(big) as any, was = structuredClone(old) as any
  expect([rest.catalogId, rest.ruleVersion, rest.stateVersion]).toEqual(['tree.1', 10, 10]); expect(rest.minimumBuild).toBeGreaterThan(was.minimumBuild)
  for (const c of [rest, was]) { for (const key of ['catalogId', 'ruleVersion', 'stateVersion', 'minimumBuild', 'earlierInsights']) delete c[key]; for (const s of c.stages) for (const g of [s, ...s.steps]) delete g.insights; delete c.universes.insights; delete c.universes.stars; delete c.universes.after }
  expect(rest.tasks.kinds.filter((k: any) => !was.tasks.kinds.some((o: any) => o.item === k.item))).toEqual([{ item: 'counterpoint', name: 'Counterpoint', length: 'medium', by: 'chorus', pays: 'cycles', insights: 1 }])
  rest.tasks.kinds = rest.tasks.kinds.filter((k: any) => k.item !== 'counterpoint')
  const together = rest.tree.flatMap((b: any) => b.places.flat()).find((s: any) => s.item === 'teamwork').effects[0].grows
  expect(together.most).toBe(500 * number(section.match(/Working together stops at (\d+) skills/)![1]!)); delete together.most
  rest.tree = rest.tree.slice(0, today).map(({ needs: _, ...b }: any) => ({ ...b, places: b.places.filter((p: any) => p.every((s: any) => before.has(s.item))) })); was.tree = was.tree.map(({ after: _, ...b }: any) => b)
  expect(rest).toEqual(was)
})
// @spec ECO-VER-063
test('tree.2 is tree.1 with the goals of a shorter Workstation', () => {
  const next = shipped('tree.2'), changed = structuredClone(big), told = table('Step|tree.1'), amount = (t: string) => { const [, m, e] = /^(?:([\d.]+) × )?10\^(\d+)$/.exec(t)!; return String(BigInt(Number(m ?? 1) * 10) * 10n ** BigInt(Number(e) - 1)) }
  expect(file('engine/catalogs/tree.2.json')).toBe(canonical(next)); expect(told).toHaveLength(8)
  for (const [title, was, now] of told) {
    const [stage, n] = step(title!).split('.'), s = changed.stages.find(s => s.feature === stage)!, goal = n === '1' ? s : s.steps[Number(n) - 2]!
    expect(goal.operations, title).toBe(amount(was!)); goal.operations = amount(now!)
  }
  expect(next).toEqual({ ...changed, catalogId: 'tree.2' })
  const all = next.stages.flatMap(s => [s, ...s.steps]).map(g => BigInt(g.operations)); expect(all.every((g, i) => !i || g > all[i - 1]!)).toBe(true)
})
