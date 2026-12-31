import { readFileSync } from 'node:fs'
import { URL, fileURLToPath } from 'node:url'
import { expect, test } from 'vitest'
import { shipped } from './fixed-support'
import { after, at } from './infinite-support'
import { canonical } from './support'

const file = (path: string) => fileURLToPath(new URL(`../../${path}`, import.meta.url)), vast = shipped('infinite.1'), old = shipped('expansion.1'), rules = vast.universes!
const section = readFileSync(file('docs/intent/economy/economy-design.md'), 'utf8').split('## Infinite rules\n')[1]!.split('\n## ')[0]!
const tables = section.split('\n\n').map(t => t.split('\n').filter(l => l.startsWith('| ')).map(l => l.split('|').slice(1, -1).map(c => c.trim())))
const table = (first: string, nth = 0) => tables.filter(t => t[0]?.join('|').startsWith(first))[nth]!.slice(1)
const amount = (t: string) => { const m = t.match(/^(?:([\d.]+) × )?10\^(\d+)$/); if (!m) return t.replaceAll(',', ''); const [whole = '1', part = ''] = (m[1] ?? '1').split('.'); return String(BigInt(whole + part) * 10n ** BigInt(Number(m[2]) - part.length)) }
const id = (title: string) => title[0]!.toLowerCase() + title.slice(1).replace(/ (\w)/g, (_, c) => c.toUpperCase()), PART: Record<string, string> = { cores: 'core', memory: 'memory', supplies: 'supply', links: 'link' }, number = (t: string) => Number(amount(t))
const effects = (t: string) => t.split(', ').map(e => { const [, raises, bonus] = e.match(/^(\w+) ([\d,]+)$/)!; return { raises, bonus: number(bonus!) } }), step = (t: string) => { const i = t.lastIndexOf(' '); return `${id(t.slice(0, i))}.${['I', 'II', 'III', 'IV', 'V'].indexOf(t.slice(i + 1)) + 1}` }
const name = (x: object) => (x as { item?: string }).item ?? (x as { feature: string }).feature, fresh = <T extends object>(now: readonly T[], then: readonly T[]) => now.filter(x => !then.some(o => name(o) === name(x)))
const stages = fresh(vast.stages, old.stages), shops = fresh(vast.upgrades, old.upgrades), plans = fresh(vast.designs, old.designs), studies = fresh(vast.research, old.research)

// @spec ECO-VER-047
test('the last era has the goals, prices and strengths of the design', () => {
  expect(readFileSync(file('engine/catalogs/infinite.1.json'), 'utf8')).toBe(canonical(vast))
  const pay = section.match(/first steps of the five stages pay ([\d, ]+) Insights and every other step (\d+)/)!, first = pay[1]!.split(', ').map(Number)
  expect(stages).toEqual(table('Stage|Speed').map(([title, speed, one, ...more], i) => ({ feature: id(title!), speed: number(speed!), prices: 1, operations: amount(one!), insights: first[i], steps: more.map(o => ({ operations: amount(o), insights: Number(pay[2]) })) }))); expect(stages).toHaveLength(5)
  expect(shops.map(({ item: _, ...u }) => u)).toEqual(table('Upgrade|From').map(([title, from, raises, cost, bonus, limit]) => ({ name: title, from: id(from!), raises, baseCost: amount(cost!), bonus: number(bonus!), limit: number(limit!), growth: 13, compounds: true })))
  expect(plans.map(({ item: _, ...d }) => d)).toEqual(table('Design|From').map(([title, from, needs, cost, raises]) => ({ name: title, from: id(from!), baseCost: amount(cost!), needs: needs!.split(', ').map(n => { const at = n.lastIndexOf(' '); return { item: PART[n.slice(at + 1)], count: amount(n.slice(0, at)) } }), effects: effects(raises!) })))
  expect(studies.map(({ feature: _, ...p }) => p)).toEqual(table('Project|From').map(([title, from, raises, bonus, cost, seconds, limit]) => ({ name: title, from: id(from!), raises, bonusBps: number(bonus!), baseCost: amount(cost!), seconds: number(seconds!), limit: number(limit!), costPower: 2 })))
  const told = section.match(/The branch (.+?) opens with (.+?)\. Each of its skills costs (\d+) Insights/)!, branch = vast.tree.at(-1)!, skills = branch.places.flatMap((p, i) => p.map(s => ({ ...s, after: branch.after![i] ? branch.places[branch.after![i]! - 1]![0]!.name : '' })))
  expect([branch.name, branch.from]).toEqual([told[1], step(told[2]!)]); expect(skills.map(({ item: _, ...s }) => s)).toEqual(table('Skill|After').map(([title, after, raises]) => ({ name: title, after, cost: Number(told[3]), effects: effects(raises!) })))
  const edge = section.match(/The Edge starts with (.+?), needs (.+?) Operations.+?Breakthrough (.+?), which raises levels by ([\d,]+)/)!
  expect(vast.challenges.at(-1)).toEqual({ item: 'theEdge', name: 'The Edge', from: id(edge[1]!), operations: amount(edge[2]!), taskBps: 50 }); expect(vast.breakthroughs.at(-1)).toEqual({ item: 'perfectCopies', name: edge[3], from: 'theEdge', effects: [{ raises: 'levels', bonus: number(edge[4]!) }] })
})
// @spec ECO-VER-047
test('laws, universes and stars are those of the design, and no amount falls', () => {
  const pair = ([m, z]: readonly [number, number]) => String(BigInt(m) * 10n ** BigInt(z)), told = section.match(/Places for universes open with (.+?) and (.+?)\. A universe of the first star multiplies speed by (\d+), one of a later star by (\d+), and a full star by (\d+)/)!
  expect(rules.places).toEqual([step(told[1]!), step(told[2]!)]); expect(rules.gains).toEqual({ first: Number(told[3]), later: Number(told[4]), full: Number(told[5]) })
  expect(rules.laws.map(l => ({ ...l, from: l.from ?? rules.places[0] }))).toEqual(table('Law|Opens').map(([title, from, raises, bonus, heart]) => ({ item: id(title!), name: title, from: step(from!), raises, bonus: number(bonus!), heart: Math.round(Number(heart) * 10_000) })))
  const list = (nth: number) => table('|+1', nth).flatMap(r => r.slice(1)).filter(Boolean).map(amount), first = list(0), later = list(1)
  expect(rules.first.map(pair)).toEqual(first); expect(rules.stars.map(pair)).toEqual(later); expect(pair(rules.after)).toBe(amount(section.match(/From then on each is (.+?) times the one before/)![1]!))
  expect(rules.shares.map(x => x / 10_000)).toEqual(section.match(/The 15 universes of such a star need (.+?) times its first amount/)![1]!.split(', ').map(number))
  for (const all of [first, later, rules.shares]) expect(all.every((x, i) => !i || BigInt(x) > BigInt(all[i - 1]!))).toBe(true)
})
// @spec ECO-VER-047
test('everything else is expansion.1', () => {
  const rest = structuredClone(vast); delete rest.universes; delete rest.milestonesEvery
  rest.stages.splice(-5); rest.breakthroughs.pop(); rest.challenges.pop(); rest.tree.pop(); for (const p of rest.parts) p.limit = old.parts[0]!.limit
  rest.upgrades = rest.upgrades.filter(u => !shops.includes(u) && !shops.some(x => x.item === u.item)); rest.designs = rest.designs.filter(u => !plans.some(x => x.item === u.item)); rest.research = rest.research.filter(u => !studies.some(x => x.feature === u.feature))
  const more = fresh(rest.tasks.kinds, old.tasks.kinds); rest.tasks.kinds = rest.tasks.kinds.filter(k => !more.includes(k))
  expect(more).toEqual([['starNames', 'Star names', 'short', 'galacticIntelligence'], ['oldLight', 'Old light', 'medium', 'blackHoleComputer'], ['smallWorlds', 'Small worlds', 'long', 'realitySimulator']].map(([item, title, length, from]) => ({ item, name: title, length, pays: 'cycles', insights: 1, from })))
  expect(rest.milestones.splice(-2)).toEqual([81, 86].map(n => `1${'0'.repeat(n)}`)); expect(vast.milestonesEvery).toBe(5); expect(vast.parts.every(p => p.limit === `1${'0'.repeat(1300)}`)).toBe(true)
  expect(rest).toEqual({ ...old, catalogId: 'infinite.1', ruleVersion: 9, stateVersion: 9, minimumBuild: vast.minimumBuild }); expect(vast.research.at(-1)!.feature).toBe('distributed')
})
// @spec ECO-VER-053
test('infinite.2 is infinite.1 with plans of several projects from the first stage on', () => {
  const next = shipped('infinite.2')
  expect(readFileSync(file('engine/catalogs/infinite.2.json'), 'utf8')).toBe(canonical(next)); expect(next.minimumBuild).toBeGreaterThan(vast.minimumBuild)
  expect(next).toEqual({ ...vast, catalogId: 'infinite.2', minimumBuild: next.minimumBuild, planFrom: vast.stages[0]!.feature }); expect(vast.planFrom).toBe('computer')
})
// @spec ECO-VER-054
test('no project ever costs as much as the ceiling that the app sets', () => {
  const last = shipped('infinite.2').research.map(p => BigInt(p.baseCost) * BigInt(p.limit) ** BigInt(p.costPower)), dearest = last.reduce((a, b) => a > b ? a : b)
  expect(dearest < 10n ** 323n).toBe(true); expect(dearest > 10n ** 300n).toBe(true)
})
// @spec ECO-VER-055
test('infinite.3 is infinite.2 with the goals of a shorter Server', () => {
  const before = shipped('infinite.2'), next = shipped('infinite.3'), goals = table('Step|infinite.2'), changed = structuredClone(before)
  expect(readFileSync(file('engine/catalogs/infinite.3.json'), 'utf8')).toBe(canonical(next)); expect(goals).toHaveLength(10)
  for (const [title, was, now] of goals) {
    const [stage, n] = step(title!).split('.'), s = changed.stages.find(s => s.feature === stage)!, goal = n === '1' ? s : s.steps[Number(n) - 2]!
    expect(goal.operations, title).toBe(amount(was!)); goal.operations = amount(now!)
  }
  expect(next).toEqual({ ...changed, catalogId: 'infinite.3' })
  const all = next.stages.flatMap(s => [s, ...s.steps]).map(g => BigInt(g.operations)); expect(all.every((g, i) => !i || g > all[i - 1]!)).toBe(true)
})
// @spec ECO-VER-055, ECO-MOVE-050
test('a machine that waits in Server receives the steps it has earned and keeps everything', () => {
  const catalog = shipped('infinite.3'), old = at('server.3', { operations: `4${'0'.repeat(44)}`, insights: 50, challengesDone: [], universes: { begun: 0, done: 0, full: 0, laws: [], running: [], stars: [] } }), is = after([], { state: old, catalog })
  expect(is.steps).toBe(old.steps + 3); expect(is.insights).toBe(old.insights + 15); expect(is.unlocks.at(-1)!.feature).toBe('supercomputer'); expect(BigInt(is.speed)).toBe(BigInt(old.speed) * 10n)
  for (const key of ['cycles', 'operations', 'cores', 'memory', 'supplies', 'upgrades', 'designs', 'research', 'skills'] as const) expect(is[key], key).toEqual(old[key])
})
