import { createHash } from 'node:crypto'
import { readFileSync } from 'node:fs'
import { URL, fileURLToPath } from 'node:url'
import { describe, expect, test } from 'vitest'
import type { NetworksCatalog, NetworksState } from '../src/index'
import * as E from './expansion-support'
import { shipped } from './fixed-support'
import * as I from './infinite-support'
import { lines, sky } from './infinite-support'
import * as N from './networks-support'
import { act, done, wait } from './networks-support'
import { ask, attempt, edited, learn, owns, perk, perked, perks, play, price } from './perks-support'
import { beyondOracle, bytes, canonical, engine, text } from './support'
import { knows, still } from './tree-support'

const file = (path: string) => readFileSync(fileURLToPath(new URL(`../../${path}`, import.meta.url)), 'utf8'), LAST = 'digitalSingularity.5', fault = { result: 'fault', cause: 'malformed' }
const refused = (reason: string, index = 0) => ({ result: 'reject', index, reason }), teach = (item: string) => ({ kind: 'learn' as const, item })
/** Enough of what perks act on. */
const some = { cores: '100', insights: 90_000_000, research: [done('parallelism', 1)], outposts: [E.post('orbit', 'echo')], universes: sky([lines[0]!]) }, steps = perked.stages.flatMap(s => [`${s.feature}.1`, ...s.steps.map((_, i) => `${s.feature}.${i + 2}`)]), stages = perked.stages.map(s => s.feature)
/** How many levels can be bought from a level on. */
const room = (s: NetworksState, item: string) => { let n = 0; while ((ask({ ...s, skills: n ? [...s.skills, owns(item, n)] : s.skills }, teach(item)) as { allowed?: boolean }).allowed) n++; return n }

describe('perks', () => {
  // @spec ECO-PERK-001
  test('a perk opens with its step', () => {
    for (const k of perks) {
      const at = steps.indexOf(k.from!), before = still(steps[at - 1]!, some), now = still(k.from!, some)
      expect(ask(before, teach(k.item)), k.item).toMatchObject({ allowed: false, reason: 'locked' }); expect(attempt([learn(k.item)], before), k.item).toEqual(refused('locked'))
      expect(ask(now, teach(k.item)), k.item).toMatchObject({ allowed: true, insights: k.cost })
    }
  })
  // @spec ECO-PERK-002, ECO-PERK-003
  test('each level costs about a third more, in whole Insights, and multiplies once more', () => {
    expect([1, 2, 3, 4, 5, 6, 7].map(n => price('perkOperations', n))).toEqual([4, 5, 7, 9, 13, 17, 24])
    const makes = (s: NetworksState) => Number(BigInt(N.present(s, perked).rates.operationsMilli) * 1_000_000n / BigInt(N.present(still(LAST), perked).rates.operationsMilli)) / 1e6
    let s = still(LAST), cost = 0
    for (let level = 1; level <= 20; level++) {
      const asks = price('perkOperations', level); expect(ask(s, teach('perkOperations'))).toMatchObject({ allowed: true, insights: asks })
      expect(attempt([learn('perkOperations', asks + 1)], s)).toEqual(refused('priceChanged'))
      const r = play([learn('perkOperations', asks)], s); expect(r.effects.filter(e => e.kind === 'learned')).toMatchObject([{ targetId: 'perkOperations', level }]); cost += asks; s = r.state
      expect(s.skills).toEqual([{ item: 'perkOperations', cost, level, bonuses: [2000] }]); expect(makes(s) / 1.2 ** level).toBeCloseTo(1, 4)
    }
    expect(ask({ ...s, insights: cost + price('perkOperations', 21) - 1 }, teach('perkOperations'))).toMatchObject({ allowed: false, reason: 'insufficientInsights' })
  })
  // @spec ECO-PERK-004
  test('a perk ends with its last level', () => {
    for (const k of perks.filter(k => k.most)) {
      const s = still(LAST, { ...some, skills: [owns(k.item, k.most! - 1)] }), last = play([learn(k.item, price(k.item, k.most!))], s).state; expect(last.skills[0]).toMatchObject({ level: k.most })
      expect(ask(last, teach(k.item)), k.item).toMatchObject({ allowed: false, reason: 'maxLevel' }); expect(attempt([learn(k.item, price(k.item, k.most! + 1))], last)).toEqual(refused('maxLevel'))
    }
  })
  // @spec ECO-PERK-005
  test('each stage opens two more levels until the ending opens all', () => {
    for (const k of perks) {
      const first = stages.indexOf(k.from!.split('.')[0]!), end = stages.indexOf('digitalSingularity')
      for (let stage = first; stage <= end; stage++) { const s = still(stage === first ? k.from! : `${stages[stage]}.1`, some); expect(room(s, k.item), `${k.item} at ${stages[stage]}`).toBe(Math.min(k.most ?? 99, 2 * (stage - first + 1))) }
    }
    expect(room(still('neuralNetwork.5'), 'perkCycles')).toBe(2); expect(room(still('digitalSingularity.4'), 'perkCycles')).toBeLessThan(40)
    expect(ask(still(LAST, { skills: [owns('perkCycles', 24)] }), teach('perkCycles'))).toMatchObject({ allowed: true }); expect(attempt([learn('perkCycles', price('perkCycles', 3))], still('neuralNetwork.5', { skills: [owns('perkCycles', 2)] }))).toEqual(refused('locked'))
  })
  // @spec ECO-PERK-006
  test('what grows with the number of skills counts the tree alone', () => {
    const grower = perked.tree.flatMap(b => b.places.flat()).find(s => s.effects[0]!.grows?.with === 'skills')!, points = (...more: NetworksState['skills']) => N.present(still(LAST, { skills: [...knows(grower.item, 'dense', 'masks'), ...more] }), perked).rates
    expect(points(owns('perkAway', 3), owns('perkOutposts', 2))).toEqual(points())
  })
  // @spec ECO-PERK-007
  test('a rebuild keeps perks and everything paid for them', () => {
    const skills = [...knows('dense', 'masks', 'twin'), owns('perkCycles', 3), owns('perkJobs', 2)], s = still(LAST, { rebuild: true, cores: '100', skills }), cost = skills.reduce((n, k) => n + k.cost, 0), swap = (items: string[]) => act({ kind: 'rebuild', skills: items, quotedInsights: cost })
    const turned = skills.map(k => k.item === 'twin' ? 'scaling' : k.item), r = play([swap(turned)], s).state; expect(r.skills.map(k => k.item)).toEqual(turned); expect(r.skills.slice(3)).toEqual(skills.slice(3))
    for (const items of [turned.slice(0, -1), [...turned, 'perkParts'], turned.map(k => k === 'perkJobs' ? 'perkParts' : k)]) expect(attempt([swap(items)], s)).toEqual(refused('locked'))
  })
  // @spec ECO-PERK-008
  test('levels beyond what is open stay and go on working', () => {
    const s = still('neuralNetwork.1', { skills: [owns('perkCycles', 9)] }), later = play([wait(60)], s).state; expect(later.skills).toEqual(s.skills)
    expect(N.present(s, perked).rates.cyclesMilli).not.toBe(N.present({ ...s, skills: [owns('perkCycles', 2)] }, perked).rates.cyclesMilli); expect(ask(s, teach('perkCycles'))).toMatchObject({ allowed: false, reason: 'locked' })
  })
})

describe('the list', () => {
  // @spec ECO-VER-064
  test('a list of perks that cannot be is turned down', () => {
    const s = still(LAST), wrong = (edit: (c: NetworksCatalog) => void) => expect(attempt([wait(1)], s, edited(edit))).toEqual(fault)
    expect(attempt([wait(1)], s)).toMatchObject({ result: 'complete' })
    wrong(c => { c.perks!.kinds = [] }); wrong(c => { c.perks!.each = 0 }); wrong(c => { c.perks!.free = 'digitalSingularity.9' }); wrong(c => { c.tree[0]!.places.at(-1)![0]!.most = 5 })
    const first = (edit: (k: NetworksCatalog['tree'][number]['places'][number][number]) => void) => wrong(c => edit(c.perks!.kinds[0]!))
    first(k => { delete k.from }); first(k => { k.from = 'adder.9' }); first(k => { delete k.levelBps }); first(k => { k.levelBps = 10_000 }); first(k => { k.most = 0 }); first(k => { k.item = 'dense' }); first(k => { k.item = 'perkCycles' }); first(k => { k.effects = [] }); first(k => { k.effects[0]!.grows = { with: 'skills', every: 1 } })
    expect(I.attempt([wait(1)], { catalog: I.edited(c => { c.perks = structuredClone(perked.perks!) }) })).toEqual(fault)
  })
  // @spec ECO-VER-065
  test.skipIf(beyondOracle)('the engine still returns the published bytes of tree.1', () => {
    const published = file('engine/corpus/tree-1.json'); expect(createHash('sha256').update(published).digest('hex')).toBe('18f002da971ab12d20cae242c85e6742934a004fbf3c0cf903b95154eaa1fa7d')
    for (const c of JSON.parse(published) as { name: string; call: 'evaluate' | 'quote'; input: string; output: string }[]) expect(text(engine[c.call](bytes(c.input))), c.name).toBe(c.output)
  })
  // @spec ECO-VER-066
  test('perks.1 is tree.2 with the perks and stars of the design', () => {
    const section = file('docs/intent/economy/economy-design.md').split('\n## Perks\n')[1]!.split('\n## ')[0]!, rows = section.split('\n').filter(l => l.startsWith('| ')).map(l => l.split('|').slice(1, -1).map(x => x.trim())), number = (t: string) => Number(t.replaceAll(',', ''))
    const id = (title: string) => title[0]!.toLowerCase() + title.slice(1).replace(/ (\w)/g, (_, c: string) => c.toUpperCase()), step = (t: string) => { const i = t.lastIndexOf(' '); return `${id(t.slice(0, i))}.${['I', 'II', 'III', 'IV', 'V'].indexOf(t.slice(i + 1)) + 1}` }
    const told = rows.filter(r => r.length === 5 && /^\w+ [\d,]+$/.test(r[1]!)).map(([name, raises, cost, most, from]) => { const [kind, bonus] = raises!.split(' '); return { item: `perk${name}`, name, cost: number(cost!), levelBps: 13_500, ...(most ? { most: number(most) } : {}), from: step(from!), effects: [{ raises: kind, bonus: number(bonus!) }] } })
    expect(perks).toEqual(told); expect(told).toHaveLength(10); expect(perked.perks).toMatchObject({ each: 2, free: LAST }); expect(perk('perkCycles')).toBeDefined(); expect(file('engine/catalogs/perks.1.json')).toBe(canonical(perked))
    const amount = (t: string): [number, number] => { const [, whole, part = '', zeros] = t.match(/^(?:(\d)(?:\.(\d+))? × )?10\^(\d+)$/)!; return [Number(`${whole ?? 1}${part}`), Number(zeros) - part.length] }
    expect(perked.universes!.stars).toEqual(rows.filter(r => /^\d+$/.test(r[0]!) && r[1]!.includes('10^')).flatMap(r => r.slice(1).filter(Boolean).map(amount))); expect(perked.universes!.stars).toHaveLength(100)
    expect(perked.universes!.after).toEqual(amount(section.match(/each is (.+?) times the one before/)![1]!))
    const { perks: _, ...rest } = structuredClone(perked), was = shipped('tree.2'); for (const c of [rest, was]) { delete (c.universes as Partial<typeof c.universes>)!.stars; delete (c.universes as Partial<typeof c.universes>)!.after }
    expect(rest).toEqual({ ...was, catalogId: 'perks.1', minimumBuild: rest.minimumBuild }); expect(rest.minimumBuild).toBeGreaterThan(was.minimumBuild)
  })
  // @spec ECO-VER-067
  test('perks.2 is perks.1 with lower amounts from the 46th star on', () => {
    const next = shipped('perks.2'), section = file('docs/intent/economy/economy-design.md').split('\n## Even late stars\n')[1]!.split('\n## ')[0]!, size = ([m, e]: [number, number]) => Math.log10(m) + e
    const amount = (t: string): [number, number] => { const [, whole, part = '', zeros] = t.match(/^(?:(\d)(?:\.(\d+))? × )?10\^(\d+)$/)!; return [Number(`${whole ?? 1}${part}`), Number(zeros) - part.length] }
    const told = section.split('\n').filter(l => /^\| \d+ \|/.test(l)).flatMap(l => l.split('|').slice(2, -1).map(x => x.trim()).filter(Boolean).map(amount)), was = perked.universes!, now = next.universes!
    expect(told).toHaveLength(56); expect(now.stars).toEqual([...was.stars.slice(0, 44), ...told]); expect(now.after).toEqual(amount(section.match(/each is (.+?) times the one before/)![1]!))
    now.stars.forEach((a, i) => { expect(size(a), `star ${i + 2}`).toBeLessThanOrEqual(size(was.stars[i]!)); if (i) expect(size(a)).toBeGreaterThan(size(now.stars[i - 1]!)) }); expect(size(now.after)).toBeLessThanOrEqual(size(was.after))
    expect(next).toEqual({ ...perked, catalogId: 'perks.2', universes: { ...was, stars: now.stars, after: now.after } }); expect(file('engine/catalogs/perks.2.json')).toBe(canonical(next))
  })
})
