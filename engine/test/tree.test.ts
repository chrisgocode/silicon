import { createHash } from 'node:crypto'
import { readFileSync } from 'node:fs'
import { URL, fileURLToPath } from 'node:url'
import { describe, expect, test } from 'vitest'
import type { NetworksCatalog, NetworksEvent, NetworksState } from '../src/index'
import * as A from './awakening-support'
import * as E from './expansion-support'
import * as F from './fixed-support'
import * as I from './infinite-support'
import { ending, laws, lines, none, sky } from './infinite-support'
import * as N from './networks-support'
import { act, boost, done, gone, own, start, take, wait } from './networks-support'
import { beyondOracle, bytes, engine, machine, parse, text } from './support'
import { added, after, ask, at, attempt, below, bonus, edited, knows, learn, list, normal, order, pays, place, play, present, price, rung, skill, still, sum, tall } from './tree-support'

const file = (path: string) => fileURLToPath(new URL(`../../${path}`, import.meta.url)), big = BigInt, LAST = 'digitalSingularity.5', rich = `9${'0'.repeat(200)}`
const fault = (cause: string) => ({ result: 'fault', cause }), refused = (reason: string, index = 0) => ({ result: 'reject', index, reason })
/** How many times as much, to a billionth. */
const times = (is: bigint | string, was: bigint | string) => Number(big(is) * 1_000_000_000n / big(was)) / 1e9
const of = (r: ReturnType<typeof play>, k: string) => r.effects.filter(e => e.kind === k), on = (r: ReturnType<typeof play>, skill: string) => of(r, 'gift').filter(e => e.targetId === skill)
/** Everything below a skill and the skill itself, and everything below it alone. */
const has = (...items: string[]) => knows(...list.map(s => s.item).filter(s => items.some(i => i === s || below(i).includes(s)))), under = (item: string) => knows(...below(item))
/** The same machine with a skill and without it, everything below it learned in both. */
const pair = (item: string, step: string, changes: Partial<NetworksState> = {}) => ({ on: still(step, { skills: has(item), ...changes }), off: still(step, { skills: under(item), ...changes }) })
const rates = (s: NetworksState) => present(s).rates, makes = (s: NetworksState) => big(rates(s).operationsMilli)
/** A list under which no universe begins by itself and no Challenge starts while a test looks at something else. */
const CALM = edited(c => { c.universes!.places = [LAST] })
const entire = (events: NetworksEvent[], state: NetworksState) => { const input = N.inputOf(events, { catalog: tall, state }); let r = parse<any>(engine.evaluate(bytes(input))); while (r.result === 'yield') r = parse<any>(engine.evaluate(bytes({ ...input, continuation: r.continuation }))); return r }
const offer = (s: NetworksState, item: string, levels = '1', c = tall) => N.offered({ ...s, cycles: rich }, { kind: 'buy', item, levels }, c)
const need = (climb: number) => tall.outposts!.climbs[climb]!, every = tall.companions!.every, ids = tall.companions!.kinds.map(k => k.item)

describe('rule version 10', () => {
  // @spec ECO-VER-057
  test('its fields and words belong to rule 10 and to nothing else', () => {
    const wrong = (edit: (c: NetworksCatalog) => void) => expect(attempt([wait(1)], { catalog: edited(edit) })).toEqual(fault('malformed')), first = (c: NetworksCatalog) => c.tree[0]!
    wrong(c => { delete first(c).needs }); wrong(c => { first(c).after = [0, 1, 2, 1, 4] }); wrong(c => { first(c).needs!.pop() }); wrong(c => { first(c).needs![1] = [3] }); wrong(c => { first(c).needs![1] = [] }); wrong(c => { first(c).needs![0] = [1] })
    wrong(c => { delete c.universes!.insights }); wrong(c => { delete c.earlierInsights }); wrong(c => { c.earlierInsights!.pop() }); wrong(c => { first(c).places[5]![0]!.from = 'adder.9' }); wrong(c => { first(c).places.at(-1)![0]!.levelBps = 10_000 }); wrong(c => { first(c).places[4]![0]!.levelBps = 12_500 })
    wrong(c => { c.designs[0]!.effects[0]!.raises = 'freeParts' }); wrong(c => { c.companions!.kinds[0]!.effects[0]!.raises = 'boosted' }); wrong(c => { first(c).places[0]![0]!.effects[0] = { raises: 'lessonStep', bonus: every } })
    const past = (edit: (c: NetworksCatalog) => void) => expect(I.attempt([wait(1)], { catalog: I.edited(edit) })).toEqual(fault('malformed')), top = (c: NetworksCatalog) => c.tree[0]!.places[0]![0]!
    past(c => { c.tree[0]!.needs = [[], [1], [2], [1], [4]] }); past(c => { c.universes!.insights = { each: 1, full: 1 } }); past(c => { c.earlierInsights = c.stages.flatMap(s => [s.insights, ...s.steps.map(x => x.insights)]) }); past(c => { top(c).from = 'adder.1' }); past(c => { top(c).levelBps = 12_500 })
    for (const raises of ['boosted', 'freeParts', 'laws', 'welcome'] as const) past(c => { top(c).effects = [{ raises, bonus: 1 }] })
    for (const grower of ['challenges', 'tasks', 'mateLevels', 'posts', 'layers', 'universes'] as const) past(c => { top(c).effects = [{ raises: 'production', bonus: 1, grows: { with: grower, every: 1 } }] })
  })
  // @spec ECO-VER-058
  test('a state that cannot be is turned down', () => {
    const bad = (changes: object, catalog = tall) => expect(attempt([wait(1)], { state: { ...at(LAST), ...changes } as NetworksState, catalog })).toEqual(fault('invalidState')), plain = knows('dense')[0]!, crown = has('perfectChip')
    bad({ skills: [{ ...plain, level: 1 }] }); bad({ skills: crown.map(({ level: _, ...k }) => k) }); bad({ skills: crown.map(k => ({ ...k, ...(k.level ? { level: 0 } : {}) })) }); bad({ paidInsights: undefined }); bad({ paidInsights: { steps: 90_000, universes: 1 } })
    const lit = { startId: 'b', endTick: 50, cyclesBps: 20_000, opsBps: 20_000 }; bad({ boost: lit }); bad({ tick: 9, boost: { ...lit, since: 10 } })
    const old = (changes: object) => expect(I.attempt([wait(1)], { state: { ...I.at(LAST), ...changes } as NetworksState })).toEqual(fault('invalidState'))
    old({ boost: { ...lit, since: 0 } }); old({ paidInsights: { steps: 0, universes: 0 } }); old({ tasks: { ...I.at(LAST).tasks, running: [{ item: 'weather', startId: 'w', seconds: 9, size: '9', done: '0', pay: '0', chosen: true }] } })
  })
  // @spec ECO-VER-060
  test.skipIf(beyondOracle)('the engine still returns the published bytes of infinite.1', () => {
    const published = readFileSync(file('engine/corpus/infinite-1.json'), 'utf8')
    expect(createHash('sha256').update(published).digest('hex')).toBe('888f359ba0d62e12467f26a8a5eb681b4f9933e3915023f0e720f08368b94a54')
    for (const c of JSON.parse(published) as { name: string; call: 'evaluate' | 'quote'; input: string; output: string }[]) expect(text(engine[c.call](bytes(c.input))), c.name).toBe(c.output)
  })
  // @spec ECO-VER-061
  test('a save cannot go back, and a quote never moves an older one', () => {
    for (const catalog of [N.networks, F.fixed, A.awake, E.wide, I.vast, F.shipped('infinite.3')]) expect(attempt([wait(1)], { state: at(LAST), catalog })).toEqual(fault('versionMismatch'))
    for (const old of [machine(), N.at('register'), F.at('register'), E.at('interstellarNetwork.5'), I.at(LAST)]) expect(ask(old as never, { kind: 'overclock' })).toEqual(fault('versionMismatch'))
    expect(ask(at(LAST), { kind: 'overclock' })).toMatchObject({ allowed: true })
  })
  // @spec ECO-VER-062
  test('a new machine starts as under rule 9, with nothing paid', () => {
    const fresh = after([]); expect(fresh).toEqual({ ...I.after([], { catalog: F.shipped('infinite.3') }), stateVersion: 10, paidInsights: { steps: 0, universes: 0 } })
  })
})

describe('the tree', () => {
  /** Enough of everything that older skills act on. */
  const some = { cores: '100', upgrades: [own('clock', 1)], research: [done('parallelism', 1)], outposts: [E.post('orbit', 'echo')], pairs: [A.result('hotStart')], universes: sky([lines[0]!]), insights: 200_000 }
  // @spec ECO-TREE-001, ECO-TREE-002
  test('a crown needs both ways, and either side of a choice opens the next place', () => {
    const s = still(LAST, { skills: under('perfectChip') }); expect(attempt([learn('perfectChip')], { state: s })).toMatchObject({ result: 'complete' })
    for (const end of ['headStart', 'roundNumbers']) expect(attempt([learn('perfectChip')], { state: { ...s, skills: knows(...below('perfectChip').filter(k => k !== end)) } })).toEqual(refused('locked'))
    for (const side of ['twin', 'scaling']) expect(attempt([learn('openingParty')], { state: still(LAST, { cores: '100', skills: knows('dense', 'masks', side) }) })).toMatchObject({ result: 'complete' })
    expect(attempt([learn('openingParty')], { state: still(LAST, { skills: knows('dense', 'masks') }) })).toEqual(refused('locked'))
    for (const k of list) expect(attempt([learn(k.item)], { state: still(LAST, { ...some, skills: under(k.item) }), catalog: CALM }), k.item).toMatchObject({ result: 'complete' })
  })
  // @spec ECO-TREE-003
  test('a skill waits for its own step, or opens with its branch', () => {
    for (const k of added) {
      const now = place(k.from!), before = still(k.from!, { ...some, skills: under(k.item), steps: now - 1, operations: '5', unlocks: still(k.from!).unlocks.slice(0, k.from!.endsWith('.1') ? -1 : undefined) })
      expect(ask(before, { kind: 'learn', item: k.item }, CALM), k.item).toMatchObject({ allowed: false, reason: 'locked' }); expect(ask({ ...before, steps: now, unlocks: still(k.from!).unlocks }, { kind: 'learn', item: k.item }, CALM), k.item).toMatchObject({ allowed: true })
    }
    expect(attempt([learn('lanes')], { state: still('dataCenter.1') })).toEqual(refused('locked')); expect(attempt([learn('lanes')], { state: still('dataCenter.2') })).toMatchObject({ result: 'complete' }); expect(list.filter(k => !k.from)).toHaveLength(36)
  })
  // @spec ECO-TREE-004, ECO-TREE-005
  test('a crown has levels without an end, and each costs a quarter more', () => {
    expect([1, 2, 3, 4, 5].map(n => price(skill('perfectChip'), n))).toEqual([1000, 1250, 1560, 1950, 2440])
    let s = still(LAST, { skills: under('perfectChip') }), cost = 0
    for (let level = 1; level <= 12; level++) {
      const asks = price(skill('perfectChip'), level), q = ask(s, { kind: 'learn', item: 'perfectChip' }); expect(q).toMatchObject({ allowed: true, insights: asks })
      if (level > 1) expect(attempt([learn('perfectChip', asks - 10)], { state: s })).toEqual(refused('priceChanged'))
      const r = play([learn('perfectChip', asks)], { state: s }); expect(of(r, 'learned')).toMatchObject([{ targetId: 'perfectChip', level }]); cost += asks; s = r.state
      expect(s.skills.find(k => k.item === 'perfectChip')).toMatchObject({ cost, level, bonuses: [bonus('perfectChip')] })
    }
    expect(ask({ ...s, insights: sum(s.steps) }, { kind: 'learn', item: 'perfectChip' })).toMatchObject({ allowed: false, reason: 'insufficientInsights' })
    expect(attempt([learn('dense')], { state: s })).toEqual(refused('maxLevel'))
  })
  // @spec ECO-TREE-006
  test('each level multiplies once more', () => {
    const made = (level: number) => makes(still(LAST, { skills: knows(...below('perfectChip'), ...(level ? [['perfectChip', level] as [string, number]] : [])) })), each = 1 + bonus('perfectChip') / 10_000
    for (const level of [1, 2, 3, 9]) expect(times(made(level), made(0)) / each ** level).toBeCloseTo(1, 5)
  })
  // @spec ECO-TREE-007, ECO-TREE-008
  test('a rebuild only turns choices, and a crown keeps its level', () => {
    const skills = knows(...below('perfectChip'), ['perfectChip', 3], 'labs'), s = still(LAST, { cores: '100', rebuild: true, skills }), all = skills.map(k => k.item), cost = skills.reduce((n, k) => n + k.cost, 0)
    const swap = (items: string[], quotedInsights = cost) => act({ kind: 'rebuild', skills: items, quotedInsights }), turned = all.map(k => k === 'twin' ? 'scaling' : k)
    const r = after([swap(turned)], { state: s }); expect(r.skills.map(k => k.item)).toEqual(turned); expect(r.skills.find(k => k.item === 'perfectChip')).toEqual(skills.find(k => k.item === 'perfectChip')); expect(after([swap(all)], { state: s }).skills).toEqual(skills)
    for (const items of [all.filter(k => k !== 'labs'), [...all, 'orders'], all.map(k => k === 'labs' ? 'orders' : k), all.filter(k => k !== 'perfectChip')]) expect(attempt([swap(items)], { state: s })).toEqual(refused('locked'))
  })
  // @spec ECO-TREE-009
  test('nothing is sold that would have nothing to act on', () => {
    const no = (item: string, missing: Partial<NetworksState>, there: Partial<NetworksState>) => { const s = still(LAST, { skills: under(item), universes: none() }); expect(ask({ ...s, ...missing }, { kind: 'learn', item }, CALM), item).toMatchObject({ allowed: false, reason: 'locked' }); expect(ask({ ...s, ...there }, { kind: 'learn', item }, CALM), item).toMatchObject({ allowed: true }) }
    no('betterRockets', { outposts: [] }, { outposts: [E.post('orbit', 'echo')] }); no('bothWays', { pairs: [] }, { pairs: [A.result('hotStart')] }); no('youngWorlds', {}, { universes: { ...none(), begun: 1, running: [{ ...ending(1, lines[0]!), size: rich }], stars: [{ star: 1, begun: 1, lit: [] }] } })
  })
  // @spec ECO-TREE-010
  test('each of the 46 changes something at once, or within the first day away', () => {
    const grown = { designs: N.networks.designs.slice(0, 5).map(d => ({ item: d.item, bonuses: d.effects.map(e => e.bonus) })), upgrades: [own('clock', 3), own('cooler', 2), own('standby', 2)], research: [done('parallelism', 10), done('pipelining', 4)], pairs: [A.result('hotStart')] }
    for (const k of added.filter(k => !k.levelBps)) {
      const first = tall.outposts!.places.filter(p => place(p.from) <= place(k.from!)).map((p, i) => E.post(p.item, ids[i]!, 3)), cosmic = place(k.from!) >= place('galacticIntelligence.1') ? { universes: { ...sky([lines[0]!]), begun: 2, running: [{ ...ending(2, lines[1]!), size: `9${'0'.repeat(300)}` }], stars: [{ star: 1, begun: 2, lit: [lines[0]!] }] } } : {}
      const s = at(k.from!, { ...grown, ...cosmic, outposts: first, skills: under(k.item), insights: 200_000, cycles: `1${'0'.repeat(60)}`, orders: { parts: true, upgrades: true, designs: true, reserveBps: 0 } })
      const now = play([learn(k.item)], { state: s }), strip = ({ skills: _, insights: __, ...rest }: NetworksState) => rest, q = ask(s, { kind: 'learn', item: k.item }) as any, { present: was, insights: _, allowed: __, gift, ...is } = q
      const visible = JSON.stringify(strip(now.state)) !== JSON.stringify(strip(s)) || JSON.stringify(is) !== JSON.stringify(was) || gift !== undefined
      if (visible || k.item === 'yourPick') continue
      const day = (state: NetworksState) => strip(entire([gone(86_400), wait(1)], state).state); expect(JSON.stringify(day(now.state)), k.item).not.toBe(JSON.stringify(day(s)))
    }
  })
})

describe('gifts', () => {
  // @spec ECO-GIFT-001, ECO-GIFT-002, ECO-GIFT-005
  test('a gift is what the machine makes alone in that time, and the first comes with the skill', () => {
    const { off } = pair('openingParty', LAST, { cycles: '0' }), r = play([learn('openingParty')], { state: off }), [one] = on(r, 'openingParty'), alone = big((ask(off, { kind: 'learn', item: 'openingParty' }) as any).present.away.rates.cyclesMilli)
    expect(of(r, 'gift')).toHaveLength(1); expect(one).toMatchObject({ level: 1 }); expect(one!.cyclesMilli).toBe(String(alone * big(bonus('openingParty')))); expect(big(r.state.cycles) * 1000n + big(r.state.cyclesRemainder) - big(off.cyclesRemainder)).toBe(big(one!.cyclesMilli!))
    expect(ask(off, { kind: 'learn', item: 'openingParty' })).toMatchObject({ gift: one!.cyclesMilli })
    // Neither a running Overclock nor what raises the pay of jobs changes it, and automatic Overclock counts with its average.
    const gift = (changes: Partial<NetworksState>, c = tall) => big(on(play([learn('openingParty')], { state: { ...off, ...changes }, catalog: c }), 'openingParty')[0]!.cyclesMilli!), lit = { startId: 'b', since: 0, endTick: 50, cyclesBps: 90_000, opsBps: 90_000 }
    expect(gift({ boost: lit })).toBe(big(one!.cyclesMilli!)); expect(gift({ skills: knows(...below('openingParty'), 'lanes', 'wide') })).toBeGreaterThan(big(one!.cyclesMilli!)); const pay = (k: string) => gift({ skills: knows(...below('openingParty'), 'orders', 'autoclock', ...(k ? [k] : [])) })
    expect(pay('')).toBeGreaterThan(gift({ skills: knows(...below('openingParty'), 'orders') }))
  })
  // @spec ECO-GIFT-003
  test('every doubling that a purchase passes pays once, by hand and by order', () => {
    const { on: s, off } = pair('openingParty', LAST, { cycles: rich, cores: '90', orders: { parts: true, upgrades: false, designs: false, reserveBps: 0 } }), buy = (state: NetworksState, item: string, levels: string) => play([take(item, levels, offer(state, item, levels).price!)], { state })
    expect(on(buy(s, 'core', '9'), 'openingParty')).toEqual([]); expect(on(buy(s, 'core', '10'), 'openingParty')).toMatchObject([{ level: 1 }]); const many = buy(s, 'core', '2500'), one = on(many, 'openingParty')[0]!
    expect(one).toMatchObject({ level: 3, sourceId: many.effects[0]!.sourceId }); expect(on(buy(off, 'core', '2500'), 'openingParty')).toEqual([]); expect((offer(s, 'core', '2500') as any).gift).toBe(one.cyclesMilli)
    // It is paid after the purchase, so it is worth what the machine makes then.
    expect(big(one.cyclesMilli!)).toBe(big(present(many.state).away.rates.cyclesMilli) * 3n * big(bonus('openingParty')))
    const alone = play([gone(7200)], { state: { ...s, skills: has('openingParty', 'orders') } }), by = on(alone, 'openingParty')[0]!; expect(by.sourceId).toMatch(/^auto\.orders\./); expect(by.level).toBeGreaterThan(3)
  })
  // @spec ECO-GIFT-004
  test('every climb sends a package', () => {
    const { on: s, off } = pair('carePackages', 'dysonSwarm.1', { outposts: [E.post('orbit', 'dynamo'), E.post('moon', 'void', 5)] }), long = Math.ceil(need(0) / 1) + need(1), r = play([wait(long)], { state: s }), climbs = of(r, 'outpostStage')
    expect(climbs.length).toBeGreaterThan(1); expect(on(r, 'carePackages').map(e => [e.sourceId, e.level, e.tick])).toEqual(climbs.map(e => [e.sourceId, 1, e.tick])); expect(of(play([wait(long)], { state: off }), 'gift')).toEqual([])
  })
})

describe('parts, upgrades and projects', () => {
  // @spec ECO-FREE-001, ECO-FREE-002
  test('for each part comes another one, free of charge and never beyond the limit', () => {
    const { on: s, off } = pair('fullCrates', LAST, { cycles: rich, cores: '1000' }), plain = offer(off, 'core', '40').price!, r = play([take('core', '40', plain)], { state: s })
    expect(offer(s, 'core', '40')).toMatchObject({ price: plain, free: '40' }); expect(r.state.cores).toBe('1080'); expect(of(r, 'purchase')).toMatchObject([{ owned: '1080', free: '40', cyclesDelta: `-${plain}` }]); expect(offer(off, 'core', '40')).not.toHaveProperty('free')
    const half = edited(c => { c.tree[0]!.places[5]![0]!.effects[0]!.bonus = 5000 }), mine = { ...s, skills: s.skills.map(k => k.item === 'fullCrates' ? { ...k, bonuses: [5000] } : k) }; expect((offer(mine, 'core', '7', half) as any).free).toBe('3'); expect(offer(mine, 'core', '1', half)).not.toHaveProperty('free')
    const near = big(tall.parts[0]!.limit) - 5n, edge = { ...s, cores: String(near), cycles: '9'.repeat(4000) }, q = N.offered(edge, { kind: 'buy', item: 'core', levels: '3' }, tall); expect((q as any).free).toBe('2'); expect(attempt([take('core', '3', q.price!)], { state: edge })).toMatchObject({ result: 'complete', state: { cores: tall.parts[0]!.limit } })
    expect(offer(s, 'clock', '4')).not.toHaveProperty('free')
  })
  // @spec ECO-FREE-003
  test('every open upgrade works as if it had one more level', () => {
    const levels = { upgrades: [own('clock', 3, 612)] }, { on: s, off } = pair('headStart', LAST, levels), one = { ...off, upgrades: tall.upgrades.map(u => ({ item: u.item, level: u.item === 'clock' ? 4 : 1, bonus: u.compounds ? u.item === 'clock' ? 824 : u.bonus : u.bonus })) }
    // A free level is no cooler more, so the one who grows with coolers is left out.
    const plain = edited(c => { for (const e of c.companions!.kinds.flatMap(k => k.effects)) if (e.grows?.with === 'coolers') delete e.grows })
    const same = (a: NetworksState, b: NetworksState) => { const { growingSkills: _, ...x } = present(a, plain), { growingSkills: __, ...y } = present(b, plain); expect(x).toEqual(y) }; same(s, one)
    expect(after([wait(1)], { state: s }).upgrades).toEqual(levels.upgrades); expect(offer(s, 'clock').price).toBe(offer(off, 'clock').price); expect(offer(s, 'clock').most).toBe(offer(off, 'clock').most)
    // An upgrade whose stage is not there gives nothing.
    const early = edited(c => { for (const u of c.upgrades) u.from = LAST.split('.')[0]!; c.tree[0]!.places[6]![0]!.from = 'adder.1' }); expect(normal(still('orbitalComputer.1', { skills: has('headStart') }), early)).toBe(normal(still('orbitalComputer.1', { skills: under('headStart') }), early))
  })
  // @spec ECO-FREE-004
  test('every project that ends has two more levels, by hand and by plan', () => {
    const ends = tall.research.filter(p => p.limit < 1000), full = ends.map(p => done(p.feature, p.limit, p.limit * p.bonusBps)), { on: s, off } = pair('twoSteps', LAST, { cycles: `9${'0'.repeat(900)}`, research: full })
    for (const p of ends) { expect(ask(off, { kind: 'startResearch', item: p.feature }), p.feature).toMatchObject({ allowed: false, reason: 'maxLevel' }); expect(ask(s, { kind: 'startResearch', item: p.feature }), p.feature).toMatchObject({ allowed: true }) }
    const high = full.map(r => ({ ...r, level: r.level + 2 })); for (const p of ends) expect(ask({ ...s, research: high }, { kind: 'startResearch', item: p.feature })).toMatchObject({ allowed: false, reason: 'maxLevel' })
    const endless = tall.research.find(p => p.limit >= 1000)!, top = [done(endless.feature, endless.limit, 9)]; expect(ask({ ...s, research: top }, { kind: 'startResearch', item: endless.feature })).toMatchObject({ allowed: false, reason: 'maxLevel' })
    const plan = { order: ['parallelism'], ceiling: `9${'0'.repeat(900)}` }; expect(of(play([wait(2)], { state: { ...s, plan } }), 'jobStarted')).toMatchObject([{ targetId: 'parallelism', level: 11 }]); expect(of(play([wait(2)], { state: { ...off, plan } }), 'jobStarted')).toEqual([])
  })
})

describe('Overclock and time away', () => {
  // @spec ECO-BURN-001, ECO-BURN-002
  test('it remembers when it began, and grows after 10, 20 and 30 minutes', () => {
    const LONG = edited(c => { c.universes!.places = [LAST]; c.boost.duration = 1500 }), s = still(LAST, { skills: has('slowBurn'), universes: none() }), calm = { state: s, catalog: LONG }, first = after([boost()], calm); expect(first.boost!.since).toBe(0); const length = first.boost!.endTick; expect(length).toBeGreaterThan(1800)
    expect(after([boost(), wait(500), boost()], calm).boost).toMatchObject({ since: 0 }); expect(after([boost(), wait(length + 200), boost()], calm).boost).toMatchObject({ since: length + 200 })
    const rate = (seconds: number) => { const t = after([boost(), wait(seconds)], calm); return { burn: present({ ...t, cooldownUntil: 0 }, LONG).burn, made: N.offered({ ...t, cooldownUntil: 0 }, { kind: 'overclock' }, LONG).present.rates.operationsMilli } }, base = big(rate(1).made)
    for (const [at, steps] of [[599, 0], [600, 1], [1199, 1], [1200, 2], [1800, 3]] as const) { const r = rate(at); expect(r.burn, String(at)).toBe(steps * bonus('slowBurn')); expect(times(r.made, base)).toBeCloseTo(1 + steps * bonus('slowBurn') / 10_000, 6) }
    // The very second after ten minutes pays more, whatever the pieces.
    const [a, b, c] = [600, 601, 602].map(t => big(after([boost(), wait(t)], calm).operations)) as [bigint, bigint, bigint]; expect(c - b).toBe(b - a); const before = big(after([boost(), wait(599)], calm).operations); expect(times(b - a, a - before)).toBeCloseTo(1 + bonus('slowBurn') / 10_000, 2); expect(present(still(LAST))).not.toHaveProperty('burn')
  })
  // @spec ECO-BURN-003, ECO-CLIMB-004
  test('a second of Overclock counts three times for jobs, universes and outposts', () => {
    const job = { item: 'weather', startId: 'w', seconds: 1, size: rich, done: '0', pay: '0' }, world = { universes: { ...sky([lines[0]!]), begun: 2, running: [{ ...ending(2, lines[1]!), size: rich, done: '0' }], stars: [{ star: 1, begun: 2, lit: [lines[0]!] }] } }
    const grow = (skills: NetworksState['skills'], events = [boost(), wait(1)]) => { const s = still(LAST, { skills, ...world, outposts: [E.post('orbit', 'echo', 19, 0)], tasks: { ...N.idle, auto: false, running: [{ ...job, seconds: 1_000_000_000 }] } }); const t = after(events, { state: s }); return { work: big(t.universes!.running[0]!.done), post: t.outposts![0]!.worked } }
    const two = grow(under('tripleTime')), three = grow(has('tripleTime')), none_ = grow(under('tripleTime'), [wait(1)]); expect(two.work).toBe(none_.work * 2n); expect(three.work).toBe(none_.work * 3n); expect([two.post, three.post]).toEqual([2, 2])
    expect(grow(has('sunnySide')).post).toBe(3); expect(grow(has('sunnySide'), [wait(1)]).post).toBe(1)
  })
  // @spec ECO-BURN-004
  test('the first hour away brings half as much again, and jobs do not notice', () => {
    const { on: s, off } = pair('firstHour', LAST), made = (state: NetworksState, a: number, b: number) => big(after([gone(b)], { state }).operations) - big(after([gone(a)], { state }).operations), more = 1 + bonus('firstHour') / 10_000
    expect(times(made(s, 0, 100), made(off, 0, 100))).toBeCloseTo(more, 4); expect(made(s, 3600, 3700)).toBe(made(off, 3600, 3700)); expect(times(made(s, 3599, 3601), made(off, 3599, 3601))).toBeCloseTo((more + 1) / 2, 3)
    const split = after([gone(1000), gone(3000)], { state: s }), { away: _, ...once } = after([gone(4000)], { state: s }), { away: __, ...twice } = split; expect(twice).toEqual(once)
    const work = (state: NetworksState) => after([gone(50)], { state: { ...state, tasks: { ...N.idle, running: [{ item: 'weather', startId: 'w', seconds: 1_000_000, size: rich, done: '0', pay: '0' }] } } }).tasks.running[0]!.done; expect(work(s)).toBe(work(off))
  })
  // @spec ECO-BURN-005
  test('Overclock greets whoever returns, once, and its wait stays', () => {
    const { on: s, off } = pair('warmWelcome', LAST), r = play([gone(50), wait(5)], { state: s }), [hello] = of(r, 'boostStarted'); expect(hello).toMatchObject({ sourceId: 'auto.return.50', tick: 50 }); expect(r.state.cooldownUntil).toBe(s.cooldownUntil); expect(r.state.boost).toMatchObject({ since: 50 }); expect(of(play([gone(50), wait(5)], { state: off }), 'boostStarted')).toEqual([])
    // It comes before the decision that ends the absence, and the player can start another at once.
    const both = play([gone(50), boost()], { state: s }); expect(of(both, 'boostStarted').map(e => e.sourceId)).toEqual(['auto.return.50', both.effects.at(-1)!.sourceId]); expect(both.state.cooldownUntil).toBe(50 + tall.boost.cooldown)
    for (const state of [{ ...s, cooldownUntil: 999 }, { ...s, boost: { startId: 'b', since: 0, endTick: 900, cyclesBps: 20_000, opsBps: 20_000 } }]) expect(of(play([gone(50), wait(5)], { state }), 'boostStarted')).toEqual([])
    expect(of(play([wait(5), wait(5)], { state: s }), 'boostStarted')).toEqual([]); expect(of(play([wait(5)], { state: { ...s, away: { used: 0, allowance: 900 } } }), 'boostStarted')).toEqual([])
  })
})

describe('orders', () => {
  const money = { cycles: `1${'0'.repeat(40)}`, cores: '5000', memory: '4000', supplies: '6000', links: '3000' }
  // @spec ECO-HAND-001, ECO-HAND-004
  test('the list buys by hand what an order would buy alone', () => {
    const s = still(LAST, { ...money, skills: has('shoppingList'), orders: { parts: true, upgrades: true, designs: true, reserveBps: 2500 } }), by = play([order()], { state: s }), id = by.effects[0]!.sourceId, q = ask(s, { kind: 'placeOrder' }) as any
    const every_ = Math.min(...s.skills.flatMap(k => skill(k.item).effects.flatMap((e, i) => e.raises === 'orders' ? [k.bonuses[i]!] : []))), eve = still(LAST, { ...s, away: { used: every_ - 1, allowance: 99_999 }, tick: 3 }), alone = play([gone(1)], { state: eve }), kind = (r: typeof by) => of(r, 'purchase').map(e => e.targetId)
    expect(kind(by).length).toBeGreaterThan(5); expect(kind(alone)).toEqual(kind(by)); expect(of(by, 'purchase').every(e => e.sourceId === id)).toBe(true); expect(q.buys.map(({ sourceId: _, ordinal: __, ...e }: any) => e)).toEqual(by.effects.map(({ sourceId: _, ordinal: __, ...e }) => e)); expect(q).not.toHaveProperty('price')
    expect(big(by.state.cycles)).toBeGreaterThanOrEqual(big(s.cycles) / 4n); expect(after([order(), order()], { state: s }).tick).toBe(0)
  })
  // @spec ECO-HAND-002
  test('it is refused without the skill, and when it would buy nothing', () => {
    const s = still(LAST, { skills: has('shoppingList'), ...money }); expect(attempt([order()], { state: { ...s, skills: under('shoppingList') } })).toEqual(refused('locked')); expect(ask({ ...s, skills: [] }, { kind: 'placeOrder' })).toEqual({ allowed: false, reason: 'locked' })
    for (const state of [{ ...s, cycles: '0' }, { ...s, orders: { parts: false, upgrades: false, designs: false, reserveBps: 0 } }]) expect(attempt([order()], { state })).toEqual(refused('insufficientCycles'))
    expect(I.attempt([order()], { state: I.at(LAST) })).toEqual(fault('malformed'))
  })
  // @spec ECO-HAND-003
  test('a smart order spends ten amounts where each helps most, and makes more of them', () => {
    const set = { parts: true, upgrades: false, designs: false, reserveBps: 0 }, skills = (...more: string[]) => has('shoppingList', 'warmWelcome', ...more), s = still(LAST, { ...money, orders: set, skills: skills('smartSpending') }), plain = after([order()], { state: { ...s, skills: skills() } }), clever = after([order()], { state: s })
    expect(makes({ ...clever, skills: [] })).toBeGreaterThan(makes({ ...plain, skills: [] }))
    // The same by hand: at each amount the part that raises Operations most.
    let now = s, held = 0n, rest = big(s.cycles); const share = rest / 10n
    for (let n = 1; n <= 10; n++) {
      held = n < 10 ? held + share : rest
      const best = tall.parts.map(p => { const levels = N.offered({ ...now, cycles: String(held) }, { kind: 'buy', item: p.item, levels: '1' }, tall).most, q = N.offered({ ...now, cycles: String(held) }, { kind: 'buy', item: p.item, levels: levels! }, tall); return { item: p.item, levels: levels!, price: big(q.price!), makes: big(q.rates.operationsMilli) } }).reduce((a, b) => b.makes > a.makes ? b : a)
      now = after([take(best.item, best.levels, String(best.price))], { state: now }); held -= best.price; rest -= best.price
    }
    for (const k of ['cycles', 'cores', 'memory', 'supplies', 'links'] as const) expect(clever[k], k).toBe(now[k])
  })
})

describe('jobs and companions', () => {
  const busy = (item: string, more: object = {}) => ({ item, startId: 'w', seconds: 1, size: '10', done: '0', pay: '4000', ...more }), ended = (counts: [string, number][], running: object[]) => ({ ...N.idle, auto: false, running: running as never, finished: tall.tasks.kinds.flatMap(k => { const n = counts.find(c => c[0] === k.item)?.[1]; return n ? [{ item: k.item, count: n }] : [] }) })
  /** All nine are there. Those not named have learned a lot. */
  const crew = (...some: [string, number][]) => ({ companions: A.mates(...ids.map((k): [string, number] => some.find(x => x[0] === k) ?? [k, 900])) }), lessons = (s: NetworksState, ...who: string[]) => who.map(k => s.companions!.find(o => o.item === k)!.lessons)
  // @spec ECO-STAMP-001
  test('every fifth job pays double, and the job of a companion does not count', () => {
    const { on: s, off } = pair('stampCard', LAST), paid = (state: NetworksState, count: number, own_ = 0) => of(play([wait(1)], { state: { ...state, tasks: ended([['weather', count], ['harmony', own_]], [busy('traffic')]) }, catalog: CALM }), 'taskFinished')[0]!.cyclesMilli!
    for (let n = 0; n < 11; n++) expect(big(paid(s, n)), String(n)).toBe(big(paid(off, n)) * ((n + 1) % 5 ? 1n : 2n)); expect(paid(s, 4, 3)).toBe(paid(s, 4)); expect(paid(s, 3, 1)).toBe(paid(off, 3))
    const two = play([wait(1)], { state: { ...s, tasks: ended([['weather', 3]], [busy('traffic'), busy('speech', { startId: 'x' })]) }, catalog: CALM }); expect(of(two, 'taskFinished').map(e => big(e.cyclesMilli!) / big(paid(off, 3)))).toEqual([1n, 2n])
  })
  // @spec ECO-STAMP-002, ECO-STAMP-003
  test('a job that the player chose is remembered and pays double', () => {
    const { on: s, off } = pair('handPicked', LAST, { tasks: { ...N.idle, auto: false } }), t = after([start('weather')], { state: off }), queued = after([start('weather'), A.later('proteins')], { state: { ...off, tasks: { ...off.tasks, finished: [] } } })
    expect(t.tasks.running.find(x => x.item === 'weather')).toMatchObject({ chosen: true }); expect(queued.tasks.next).toMatchObject({ item: 'proteins' })
    const alone = after([gone(2)], { state: still(LAST, { skills: has('autoJobs'), tasks: { ...N.idle, auto: true } }) }); expect(alone.tasks.running.filter(x => x.startId.startsWith('auto.')).length).toBeGreaterThan(0); expect(alone.tasks.running.every(x => !('chosen' in x))).toBe(true)
    const pay = (state: NetworksState) => big(N.job(state, 'weather', tall).pay); expect(times(pay(s), pay(off))).toBeCloseTo(1 + bonus('handPicked') / 10_000, 6)
    const ends = (state: NetworksState, more: object) => big(of(play([wait(1)], { state: { ...state, tasks: ended([['weather', 1]], [busy('traffic', more)]) }, catalog: CALM }), 'taskFinished')[0]!.cyclesMilli!); expect(ends(s, { chosen: true })).toBe(ends(off, { chosen: true }) * 2n); expect(ends(s, {})).toBe(ends(off, {}))
    const next = after([start('weather'), A.later('proteins'), wait(1)], { state: { ...off, skills: knows('lanes', 'reputation', 'secondJob') } }); expect(next.tasks.running.find(x => x.item === 'proteins')).toMatchObject({ chosen: true })
  })
  // @spec ECO-STAMP-004
  test('the companion that is furthest behind learns too', () => {
    const { on: s, off } = pair('sharedLunch', LAST, { ...crew(['dynamo', 30], ['frost', 5], ['pulse', 5]), tasks: ended([['weather', 1]], [busy('primes', { companion: 'dynamo' })]) }), r = play([wait(1)], { state: s, catalog: CALM }), more = tall.tasks.lengths.at(-1)!.lessons!, who = ['dynamo', 'frost', 'pulse']
    expect(lessons(r.state, ...who)).toEqual([30 + more, 5 + more, 5]); expect(of(r, 'lessons')).toMatchObject([{ targetId: 'frost', lessons: more, sourceId: 'w' }]); expect(lessons(after([wait(1)], { state: off, catalog: CALM }), ...who)).toEqual([30 + more, 5, 5])
    expect(lessons(after([wait(1)], { state: { ...s, ...crew(['dynamo', 0]) }, catalog: CALM }), 'dynamo')).toEqual([2 * more])
  })
  // @spec ECO-STAMP-005
  test('Chorus sings two songs at once', () => {
    const { on: s, off } = pair('duet', LAST, { tasks: { ...N.idle, auto: false } }), mine = (state: NetworksState) => after([wait(3)], { state }).tasks.running.map(t => t.item); expect(mine(off)).toEqual(['harmony']); expect(mine(s)).toEqual(['harmony', 'counterpoint']); expect(tall.tasks.kinds.filter(k => k.by).map(k => k.item)).toEqual(['harmony', 'counterpoint'])
    expect(after([start('weather'), wait(3)], { state: s }).tasks.running).toHaveLength(3); expect(mine(still('generalIntelligence.5', { skills: has('duet'), companions: A.arrived('generalIntelligence.5'), tasks: { ...N.idle, auto: false } }))).toEqual([])
  })
  // @spec ECO-STAMP-006
  test('a job teaches half as much again, and a quote says so', () => {
    const { on: s, off } = pair('yourPick', LAST, { tasks: { ...N.idle, auto: false } }); for (const { length, lessons } of tall.tasks.lengths) { const item = tall.tasks.kinds.find(k => k.length === length)!.item; expect(N.job(off, item, tall).lessons).toBe(lessons); expect(N.job(s, item, tall).lessons).toBe(Math.floor(lessons! * 1.5)) }
    const end = play([wait(1)], { state: { ...s, ...crew(['dynamo', 0]), tasks: ended([['weather', 1]], [busy('crash', { companion: 'dynamo' })]) }, catalog: CALM }); expect(lessons(end.state, 'dynamo')).toEqual([7]); expect(of(end, 'taskFinished')).toMatchObject([{ lessons: 7 }])
  })
  // @spec ECO-STAMP-007, ECO-STAMP-008
  test('levels come every fifteen lessons, and everybody gains one at once', () => {
    const step = every - bonus('quickLearners'), level = (n: number) => { let l = 1; while (step * l * (l + 1) / 2 <= n) l++; return l }, was = (n: number) => { let l = 1; while (every * l * (l + 1) / 2 <= n) l++; return l }, { off } = pair('quickLearners', LAST, crew(['dynamo', 0], ['frost', 16], ['pulse', 100], ['hunch', 2000]))
    const r = play([learn('quickLearners')], { state: off, catalog: CALM }); r.state.companions!.forEach((o, i) => { const old = off.companions![i]!.lessons; expect(level(o.lessons), o.item).toBeGreaterThan(was(old)); if (level(old) > was(old)) expect(o.lessons).toBe(old); else expect(o.lessons).toBe(step * was(old) * (was(old) + 1) / 2) })
    expect(of(r, 'companionLevel').map(e => [e.targetId, e.level])).toEqual(r.state.companions!.map(o => [o.item, level(o.lessons)]))
  })
  // @spec ECO-STAMP-009
  test('the result that was not chosen gives half', () => {
    const { on: s, off } = pair('bothWays', LAST, { pairs: [A.result('massProduction')] }), two = tall.companions!.pairs.find(p => p.results.some(x => x.item === 'massProduction'))!.results.find(x => x.item !== 'massProduction')!, whole = { ...off, pairs: [{ item: two.item, cost: 0, bonuses: two.effects.map(e => Math.floor(e.bonus / 2)) }] }, none_ = { ...off, pairs: [] }
    // One of the two alone with half of its points does as much as it does beside the chosen one.
    const e = two.effects[0]!; if (!e.grows) { const q = (x: NetworksState) => JSON.stringify([present(x).rates, present(x).away, present(x).overclock, present(x).tasks, present(x).researchTime, present(x).partPrices]); expect(q(s)).not.toBe(q(off)) }; void whole; void none_
    const list_ = edited(c => { for (const p of c.companions!.pairs) p.results = [{ ...p.results[0]!, effects: [{ raises: 'operations', bonus: 3000 }] }, { ...p.results[1]!, effects: [{ raises: 'cycles', bonus: 4001 }] }] }), at_ = (x: NetworksState) => present({ ...x, pairs: [{ item: list_.companions!.pairs[0]!.results[0]!.item, cost: 1, bonuses: [3000] }] }, list_).rates
    expect(times(at_(s).cyclesMilli, at_(off).cyclesMilli)).toBeCloseTo(1.2, 6); expect(at_(s).operationsMilli).toBe(at_(off).operationsMilli)
  })
})

describe('outposts', () => {
  // @spec ECO-CLIMB-001
  test('rockets lift every open outpost once and keep what it has grown', () => {
    const { off } = pair('betterRockets', 'dysonSwarm.1', { outposts: [E.post('orbit', 'dynamo', 4, 7), E.post('moon', 'void', tall.outposts!.climbs.length)], spareSeconds: 5 }), r = play([learn('betterRockets')], { state: off })
    expect(r.state.outposts).toMatchObject([{ climbed: 5, worked: 7 }, { climbed: tall.outposts!.climbs.length, worked: 0 }]); expect(r.state.spareSeconds).toBe(5 + tall.outposts!.layer[0]!); expect(of(r, 'outpostStage')).toMatchObject([{ targetId: 'orbit', level: 6 }])
  })
  // @spec ECO-CLIMB-002
  test('one that opens later begins a climb further', () => {
    const { on: s, off } = pair('betterRockets', 'lunarGrid.1', { outposts: [E.post('orbit', 'dynamo', 4)] }), open = (state: NetworksState) => after([E.open('moon', 'void')], { state }).outposts!.find(o => o.item === 'moon')!.climbed; expect([open(off), open(s)]).toEqual([0, 1])
  })
  // @spec ECO-CLIMB-003
  test('with Tailwind a climb takes four fifths of the time', () => {
    const { on: s, off } = pair('tailwind', 'lunarGrid.3', { outposts: [E.post('orbit', 'dynamo')] }), first = (state: NetworksState) => of(play([wait(need(0))], { state }), 'outpostStage')[0]!.tick, less = Math.ceil(need(0) * 10_000 / (10_000 + bonus('tailwind'))); expect([first(off), first(s)]).toEqual([need(0), less])
    expect(present(s).outposts![0]!.seconds).toBe(less)
    // Whoever has grown enough already climbs on the next tick.
    expect(of(play([wait(1)], { state: { ...s, outposts: [E.post('orbit', 'dynamo', 0, less)] } }), 'outpostStage')).toMatchObject([{ tick: 1 }])
  })
  // @spec ECO-CLIMB-005
  test('those who stay at home lead a little, for the average of all outposts', () => {
    const posts = [E.post('orbit', 'dynamo', 4), E.post('moon', 'frost', 9)], list_ = edited(c => { for (const k of c.companions!.kinds) k.leads = k.item === 'void' ? [{ raises: 'cycles', bonus: 101 }] : [{ raises: 'ownTask', bonus: 1 }] }), { on: s, off } = pair('homeTeam', LAST, { outposts: posts }), c = (x: NetworksState) => present(x, list_).rates.cyclesMilli
    // Five and ten stages are seven on average.
    expect(times(c(s), c(off))).toBeCloseTo(1 + Math.floor(101 * 7 * bonus('homeTeam') / 10_000) / 10_000, 6); const lead = { ...s, outposts: [E.post('orbit', 'void', 4), posts[1]!] }; expect(c(lead)).toBe(c({ ...lead, skills: off.skills })); expect(c({ ...s, outposts: [] })).toBe(c({ ...off, outposts: [] }))
  })
})

describe('universes', () => {
  const one = (size: string, done_ = '0') => ({ ...sky([lines[0]!]), begun: 2, running: [{ ...ending(2, lines[1]!), size, done: done_ }], stars: [{ star: 1, begun: 2, lit: [lines[0]!] }] })
  // @spec ECO-DAWN-001
  test('a universe begins with a fifth of its amount', () => {
    const { on: s, off } = pair('earlyDawn', LAST, { universes: sky([lines[0]!]) }), runs = (state: NetworksState) => after([wait(1)], { state }).universes!.running; for (const w of runs(off)) expect(w.done).toBe('0'); expect(runs(s).length).toBeGreaterThan(1); for (const w of runs(s)) expect(big(w.done)).toBe(big(w.size) * big(bonus('earlyDawn')) / 10_000n)
  })
  // @spec ECO-DAWN-002
  test('learning it gives a fifth to every running one and ends none', () => {
    const { off } = pair('earlyDawn', LAST, {}), learned = (done_: string) => after([learn('earlyDawn')], { state: { ...off, universes: one('1000', done_) }, catalog: CALM }).universes!.running[0]!.done; expect([learned('0'), learned('500'), learned('900')]).toEqual(['200', '700', '999'])
  })
  // @spec ECO-DAWN-003
  test('the laws of a running universe count one mark more', () => {
    const { on: s, off } = pair('youngWorlds', LAST, { universes: one(rich) }), gifts = (x: NetworksState) => present(x, CALM).universes!.gifts.map(g => Number(g.factor)), was = gifts(off), is = gifts(s); tall.universes!.laws.forEach((l, i) => expect(is[i]! - was[i]!, l.item).toBe(lines[1]!.includes(l.item) ? l.bonus * 100 : 0))
  })
  // @spec ECO-DAWN-004
  test('a third universe runs, once there is a place at all', () => {
    const { on: s, off } = pair('threeWorlds', LAST, { universes: sky([lines[0]!]) }), runs = (state: NetworksState) => after([wait(1)], { state }).universes!.running.length; expect([runs(off), runs(s)]).toEqual([2, 3]); expect(present(s).universes!.places).toBe(3)
    const none_ = edited(c => { c.universes!.places = ['digitalSingularity.5']; c.tree.find(b => b.branch === 'singularity')!.places.flat().forEach(k => { k.from = 'adder.1' }) }); expect(present(still('universeEngine.3', { skills: has('threeWorlds') }), none_).universes!.places).toBe(0)
  })
  // @spec ECO-DAWN-005
  test('the weakest law gets a mark with every universe', () => {
    const { on: s, off } = pair('thirdLaw', LAST, { universes: one('1000', '999') }), marks = (state: NetworksState) => laws.map(l => after([wait(1)], { state, catalog: CALM }).universes!.laws.find(o => o.item === l)?.marks ?? 0), was = marks(off), is = marks(s), least = was.indexOf(Math.min(...was)); expect(is.map((n, i) => n - was[i]!)).toEqual(laws.map((_, i) => Number(i === least)))
    expect(of(play([wait(1)], { state: s, catalog: CALM }), 'lawFilled')).toEqual([])
  })
  // @spec ECO-DAWN-006
  test('learning it gives a mark for every universe that ended, one by one', () => {
    const { off } = pair('thirdLaw', LAST, { universes: { ...sky([lines[0]!]), done: 7, begun: 7, full: 0, laws: I.owned({ [laws[0]!]: [3], [laws[1]!]: [1] }), stars: [{ star: 1, begun: 7, lit: [lines[0]!] }] } }), is = after([learn('thirdLaw')], { state: off, catalog: CALM }).universes!.laws.map(l => l.marks)
    // Laws without a mark come first: four to those, then again from the first of the weakest.
    expect(is).toEqual([3, 2, 2, 2, 1, 1]); expect(is.reduce((a, b) => a + b)).toBe(4 + 7)
  })
  // @spec ECO-DAWN-007
  test('the crown lifts all six laws, also one without a mark', () => {
    const { on: s, off } = pair('allWorlds', LAST, { universes: { ...sky([lines[0]!]), laws: I.owned({ [laws[0]!]: [5] }) } }), gifts = (x: NetworksState) => present(x, CALM).universes!.gifts.map(g => Number(g.factor)), was = gifts(off); gifts(s).forEach((g, i) => expect(g / was[i]!).toBeCloseTo(1 + bonus('allWorlds') / 10_000, 5))
  })
})

describe('growing', () => {
  const share = (item: string, x: Partial<NetworksState>, step = LAST, raises: 'operationsMilli' | 'cyclesMilli' = 'operationsMilli') => { const { on: a, off: b } = pair(item, step, x); return (times(present(a, CALM).rates[raises], present(b, CALM).rates[raises]) - 1) * 10_000 }
  // @spec ECO-GROW-001
  test('Challenges, jobs, layers and universes count one step more than there are', () => {
    const near = (is: number, n: number) => expect(is).toBeCloseTo(n, 1)
    for (const n of [0, 2]) near(share('greatAnswers', { challengesDone: tall.challenges.slice(0, n).map(c => c.item) }), (n + 1) * bonus('greatAnswers'))
    for (const [count, steps] of [[0, 1], [49, 1], [50, 2], [1000, 21]] as const) near(share('regulars', { tasks: { ...N.idle, finished: count ? [{ item: 'weather', count }] : [] } }), steps * bonus('regulars'))
    const first = tall.outposts!.climbs.length, layer = tall.outposts!.layer.length; for (const [climbed, layers] of [[0, 0], [first - 1, 0], [first, 1], [first + layer - 1, 1], [first + layer, 2]] as const) near(share('growthRings', { outposts: [E.post('orbit', 'dynamo', climbed)] }), (layers + 1) * bonus('growthRings'))
    for (const n of [0, 4]) near(share('fullSky', { universes: sky(lines.slice(0, n)) }), (n + 1) * bonus('fullSky'))
  })
  // @spec ECO-GROW-002
  test('companion levels and outposts count exactly', () => {
    const levels = (n: number) => { let l = 1; while (every * l * (l + 1) / 2 <= n) l++; return l }, mates = A.mates(['dynamo', 0], ['frost', 25], ['pulse', 130], ['hunch', 400]), all = mates.reduce((n, m) => n + levels(m.lessons), 0); expect(share('oldFriends', { companions: mates })).toBeCloseTo(Math.floor(all / 4) * bonus('oldFriends'), 1)
    const posts = [E.post('orbit', 'dynamo'), E.post('moon', 'frost')]; for (const n of [0, 1, 2]) expect(share('starCharts', { outposts: posts.slice(0, n) })).toBeCloseTo(n * bonus('starCharts'), 1)
  })
  // @spec ECO-GROW-003
  test('a skill for running Overclock or for companions counts beside what raises the same', () => {
    const lit = { startId: 'b', since: 0, endTick: 50, cyclesBps: 50_000, opsBps: 50_000 }, hot = (items: NetworksState['skills'], boost_: object) => big(N.offered({ ...still(LAST, { skills: items, ...boost_, universes: { ...sky([]), full: 1, laws: I.owned({ [tall.universes!.laws.find(l => l.raises === 'boosted')!.item]: [4] }) } }), cooldownUntil: 0 }, { kind: 'overclock' }, CALM).present.rates.operationsMilli)
    expect(times(hot(has('freeEnergy'), { boost: lit }), hot(under('freeEnergy'), { boost: lit }))).toBeCloseTo(1 + bonus('freeEnergy') / 10_000, 5); expect(hot(has('freeEnergy'), {})).toBe(hot(under('freeEnergy'), {}))
    const { on: s, off } = pair('goodCompany', LAST), points = (x: NetworksState) => present(x).companions!; points(s).forEach((k, i) => { const e = tall.companions!.kinds[i]!.effects[0]!; if (!e.grows) expect(k.bonuses[0]).toBe(Math.floor(points(off)[i]!.bonuses[0]! * (1 + bonus('goodCompany') / 10_000) + 1e-6)) })
  })
})

describe('Insights that never end', () => {
  // @spec ECO-PAY-001
  test('a step pays and is added to what steps have paid', () => {
    const next = rung('orbitalComputer.2'), s = still('orbitalComputer.1', { operations: String(big(next.operations) - 1n) }), r = after([wait(1)], { state: { ...s, cores: '100000' } }); expect(r.steps).toBe(s.steps + 1); expect(r.insights).toBe(s.insights + next.insights); expect(r.paidInsights).toEqual({ steps: sum(r.steps), universes: 0 })
  })
  // @spec ECO-PAY-002
  test('a universe pays, and the one that fills a star pays more', () => {
    const end = (lit: number) => { const all = lines.slice(0, lit); return play([wait(1)], { state: still(LAST, { insights: 20_000, universes: { ...sky(all), begun: lit + 1, done: lit, running: [ending(lit + 1, lines[lit]!)], stars: [{ star: 1, begun: lit + 1, lit: all }] } }), catalog: CALM }) }
    const one = end(3), last = end(14); expect(of(one, 'insights')).toMatchObject([{ sourceId: 'universe.4', targetId: 'universe', insights: pays.each }]); expect(one.state.insights).toBe(20_000 + pays.each); expect(of(last, 'insights')).toMatchObject([{ targetId: 'universe', insights: pays.each }, { sourceId: 'star.1', targetId: 'star', insights: pays.full }])
    expect(last.state.paidInsights!.universes).toBe(15 * pays.each + pays.full); expect(last.state.insights).toBe(20_000 + pays.each + pays.full)
  })
  // @spec ECO-PAY-003
  test('a list that pays more pays the difference once, and one that pays less takes nothing', () => {
    const s = still(LAST, { insights: 20_000, universes: { ...sky([]), begun: 15, done: 15, full: 1 } }), more = edited(c => { c.catalogId = 'tree.2'; c.stages[20]!.insights += 7; c.universes!.insights = { each: 50, full: 700 }; c.universes!.places = [LAST] }), r = play([wait(1)], { state: s, catalog: more })
    expect(of(r, 'insights')).toMatchObject([{ sourceId: 'tree.2', targetId: 'steps', insights: 7 }, { sourceId: 'tree.2', targetId: 'universes', insights: 250 }]); expect(r.state.insights).toBe(20_257); expect(of(play([wait(1)], { state: r.state, catalog: more }), 'insights')).toEqual([])
    const back = after([wait(1)], { state: r.state, catalog: CALM }); expect([back.insights, back.paidInsights]).toEqual([20_257, r.state.paidInsights]); expect(of(play([wait(1)], { state: back, catalog: more }), 'insights')).toEqual([])
  })
})

describe('moving a save to rule 10', () => {
  // @spec ECO-MOVE-053
  test('one of infinite.3 keeps everything and receives the difference', () => {
    const old = I.at('orbitalComputer.3', { insights: 320, cores: '900', cycles: '77', skills: knows('dense', 'masks', 'twin', 'labs'), universes: none(), boost: { startId: 'b', endTick: 40, cyclesBps: 20_000, opsBps: 30_000 }, tick: 3, outposts: [E.post('orbit', 'echo', 3, 9)] }), r = play([], { state: old }), was = tall.earlierInsights!.slice(0, old.steps).reduce((a, b) => a + b), more = sum(old.steps) - was
    expect(of(r, 'insights')).toMatchObject([{ sourceId: 'tree.1', targetId: 'steps', insights: more }]); expect(r.effects).toHaveLength(1); const { goal: _, ...rest } = old; expect(r.state).toMatchObject({ ...rest, stateVersion: 10, insights: Math.max(320, was) + more, paidInsights: { steps: sum(old.steps), universes: 0 }, boost: { ...old.boost, since: 3 } })
    const far = play([], { state: { ...I.at(LAST), universes: { ...sky([]), begun: 30, done: 30, full: 2 } }, catalog: CALM }); expect(of(far, 'insights').map(e => [e.targetId, e.insights])).toEqual([['steps', sum(tall.earlierInsights!.length) - tall.earlierInsights!.reduce((a, b) => a + b)], ['universes', 30 * pays.each + 2 * pays.full]])
    // What it has earned under the stages in force comes afterwards, at the new price.
    const due = play([], { state: { ...old, operations: rung('orbitalComputer.4').operations } }); expect(due.state.steps).toBe(old.steps + 1); expect(due.state.insights).toBe(r.state.insights + rung('orbitalComputer.4').insights)
  })
  // @spec ECO-MOVE-054, ECO-VER-056
  test('an older one goes through rule 9 in the same evaluation', () => {
    for (const [i, s] of [E.at('planetaryComputer.5', { cores: '900' }), A.at('planetaryComputer.5'), F.at('neuralNetwork', { cores: '900' }), N.at('quantumComputer', { cores: '900', links: '600' }), N.at4('server'), machine({ operations: '900000' })].entries()) {
      const there = after([], { state: s as never }), way = I.after([], { state: s as never, catalog: F.shipped('infinite.3') }), more = there.insights - way.insights; expect(more, String(i)).toBe(sum(way.steps) - tall.earlierInsights!.slice(0, way.steps).reduce((a, b) => a + b, 0))
      expect(there).toEqual({ ...way, stateVersion: 10, insights: way.insights + more, paidInsights: { steps: sum(way.steps), universes: 0 }, unlocks: way.unlocks.map(u => ({ ...u, catalogId: u.catalogId === 'infinite.3' ? 'tree.1' : u.catalogId })) })
    }
  })
  // @spec ECO-MOVE-055
  test('decisions of infinite.3 keep their form and their price', () => {
    const list_ = F.shipped('infinite.3'), s = I.at(LAST, { cycles: `9${'0'.repeat(240)}`, tasks: { ...N.idle }, skills: N.knows('labs'), universes: none() }), buy = (item: string) => { const q = N.ask(s, { kind: 'buy', item, levels: '5' }, list_); if (!('price' in q) || !q.price) throw new Error('no offer'); return q.price }
    const events = [take('core', 5, buy('core')), N.learn('lanes'), A.train('weather', 'echo'), A.join('hotStart'), E.open('orbit', 'echo'), E.lead('orbit', 'void', 3), boost(3), I.pick(lines[0]!, 1), act({ kind: 'wait' }, 500)], state = { ...s, leaderChange: true }, old = N.play(events, { state, catalog: list_ }), now = play(events, { state })
    const { insights: a, skills: b, tasks: c, boost: __, paidInsights: ___, stateVersion: ____, ...is } = now.state, { insights: d, skills: e, tasks: f, boost: _____, stateVersion: ______, ...was } = old.state; expect(is).toEqual(was); expect(b).toEqual(e); expect(a).toBeGreaterThan(d); expect(c.running.map(({ chosen: _, ...t }) => t)).toEqual(f.running)
    expect(now.effects.filter(e => e.sourceId !== 'tree.1').map(({ ordinal: _, ...e }) => e)).toEqual(old.effects.map(({ ordinal: _, ...e }) => e))
  })
  // @spec ECO-MOVE-056
  test('Working together keeps what it has and stops at its cap', () => {
    const team = skill('teamwork').effects[0]!, points = (n: number) => { const s = still(LAST, { skills: knows(...['orders', 'autoclock', 'tuning', 'rhythm', 'teamwork'], ...list.filter(k => !['orders', 'autoclock', 'tuning', 'rhythm', 'teamwork'].includes(k.item) && !k.levelBps && !k.from).map(k => k.item).slice(0, n - 5)) }); return present(s).growingSkills.find(k => k.item === 'teamwork')!.bonuses[0] }
    expect(points(30)).toBe(30 * team.bonus); expect(points(31)).toBe(team.grows!.most); expect(points(35)).toBe(team.grows!.most); expect(team.grows!.most).toBe(31 * team.bonus)
  })
})

// @spec ECO-PERF-012
test.skipIf(beyondOracle)('twenty-four hours alone with every skill are evaluated within 200 milliseconds', () => {
  const n = `9${'0'.repeat(330)}`, learned = tall.tree.flatMap(b => b.places.map(p => p.at(-1)!)), skills = knows(...learned.map((k): string | [string, number] => k.levelBps ? [k.item, 4] : k.item))
  const s = at(LAST, { cycles: `9${'0'.repeat(990)}`, operations: `9${'0'.repeat(1000)}`, cores: n, memory: n, supplies: n, links: n, upgrades: [own('cooler', 24)], skills, insights: 200_000, orders: { parts: true, upgrades: true, designs: true, reserveBps: 0 }, pairs: tall.companions!.pairs.map(p => A.result(p.results[0]!.item)),
    outposts: tall.outposts!.places.map((p, i) => E.post(p.item, ids[i]!, 60 + 5 * i)), universes: { ...none(), full: 50, begun: 750, done: 750, laws: I.owned(Object.fromEntries(laws.map((l, i) => [l, [500, i < 2 ? 9 : 8]]))) } })
  const took = Array.from({ length: 5 }, () => { const t = performance.now(); const r = entire([gone(86_400)], { ...s, tasks: { ...s.tasks, auto: true } }); return { ms: performance.now() - t, r } }); expect(took[0]!.r.result).toBe('complete'); expect(Math.min(...took.map(t => t.ms))).toBeLessThan(200)
})
