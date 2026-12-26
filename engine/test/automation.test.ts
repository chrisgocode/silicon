import { describe, expect, test } from 'vitest'
import type { SkillsCatalog, SkillsState } from '../src/index'
import * as D from './designs-support'
import * as M from './machines-support'
import { act, after, allOrders, ask, at, at2, attempt, begin, boost, built, buying, done, edited, goalOf, gone, inputOf, knows, learn, names, offered, own, planOff, planOn, play, present, reached, rich, setOrders, skills, steps, take, wait } from './skills-support'
import type { Options, SkillsEvent } from './skills-support'
import { beyondOracle, bytes, canonical, engine, machine, parse, unlocked } from './support'

type Played = ReturnType<typeof play>
const fault = (cause: string) => ({ result: 'fault', cause }), refused = (reason: string, index = 0) => ({ result: 'reject', index, reason }), no = (reason: string) => ({ allowed: false, reason })
const much = { insights: 1000 }, off = { parts: false, upgrades: false, designs: false, reserveBps: 0 }
const starts = (r: Played) => r.effects.filter(e => e.kind === 'boostStarted').map(e => e.tick), orders = (r: Played) => [...new Set(r.effects.filter(e => e.sourceId.startsWith('auto.orders.')).map(e => e.tick))]
const job = (feature: string, level: number, dueTick: number, startId = 'j') => ({ startId, feature, level, dueTick, paid: '1', bonusBps: skills.research.find(p => p.feature === feature)!.bonusBps })

describe('two labs', () => {
  const labs = (changes: Partial<SkillsState> = {}) => at('server', { cycles: rich, ...much, skills: knows('labs', 'notes', 'refinement', 'secondLab'), ...changes }), study = { kind: 'startResearch', item: 'parallelism' } as const
  const price = (level: number) => String(200n * BigInt(level) * BigInt(at('server').priceLevel))
  // @spec ECO-SLOT-001, ECO-SLOT-002
  test('as many projects run as there are slots', () => {
    const one = after([begin('parallelism', price(1))], { state: labs({ skills: [] }) }), two = after([begin('parallelism', price(1))], { state: labs() })
    expect(ask(one, { kind: 'startResearch', item: 'cooling' })).toEqual(no('slotBusy'))
    const both = after([begin('cooling', offered(two, { kind: 'startResearch', item: 'cooling' }).price!)], { state: two })
    expect(both.jobs.map(j => j.feature)).toEqual(['parallelism', 'cooling'])
    expect(attempt([begin('pipelining', offered(two, { kind: 'startResearch', item: 'pipelining' }).price!)], { state: both })).toEqual(refused('slotBusy'))
    // A skill for three slots gives three.
    const wide = edited(c => { c.tree[2]!.places[3]![0]!.effects[0]!.bonus = 2 })
    expect(ask(both, { kind: 'startResearch', item: 'pipelining' }, wide)).toMatchObject({ allowed: true, labs: 3 })
  })
  // @spec ECO-SLOT-003
  test('both can work on one project, at levels that follow each other', () => {
    const s = labs({ research: [done('parallelism', 3)] }), r = after([begin('parallelism', price(4)), begin('parallelism', price(5), 10)], { state: s })
    expect(r.jobs).toMatchObject([{ level: 4, dueTick: 360, paid: price(4) }, { level: 5, dueTick: 10 + 450, paid: price(5) }])
    const next = after([wait(350)], { state: r })
    expect(next).toMatchObject({ research: [done('parallelism', 4)], jobs: [{ level: 5 }] })
    expect(after([begin('parallelism', price(6))], { state: next }).jobs).toMatchObject([{ level: 5 }, { level: 6 }])
    // Running levels count towards the last one.
    expect(ask(labs({ research: [done('parallelism', 9)], jobs: [job('parallelism', 10, 99)] }), study)).toEqual(no('maxLevel'))
  })
  // @spec ECO-SLOT-004
  test('projects that are due together finish in the order in which they started', () => {
    for (const jobs of [[job('cooling', 1, 5, 'x'), job('parallelism', 1, 5, 'y')], [job('parallelism', 1, 5, 'y'), job('cooling', 1, 5, 'x')], [job('parallelism', 1, 5, 'x'), job('parallelism', 2, 5, 'y')]]) {
      const r = play([wait(9)], { state: labs({ jobs }) })
      expect(r.effects.map(e => [e.sourceId, e.tick, e.ordinal])).toEqual(jobs.map((j, i) => [j.startId, 5, i]))
      expect(r.state.jobs).toEqual([])
      expect(r.state.research.map(x => x.feature)).toEqual(jobs[1]!.feature === jobs[0]!.feature ? ['parallelism'] : ['parallelism', 'cooling'])
    }
  })
  // @spec ECO-SLOT-005
  test('a plan fills every slot, one on each second, and counts running levels as done', () => {
    const begun = (r: Played) => r.effects.filter(e => e.kind === 'jobStarted').map(e => [e.sourceId, e.tick])
    expect(begun(play([planOn(['parallelism'], rich), wait(20)], { state: labs() }))).toEqual([['repeat.parallelism.1', 1], ['repeat.parallelism.2', 2]])
    expect(begun(play([planOn(['cooling', 'parallelism'], rich), wait(20)], { state: labs({ research: [done('cooling', 19)] }) }))).toEqual([['repeat.cooling.20', 1], ['repeat.parallelism.1', 2]])
    expect(begun(play([planOn(['parallelism'], price(1)), wait(80)], { state: labs() }))).toEqual([['repeat.parallelism.1', 1]])
    expect(begun(play([planOn(['parallelism'], rich), wait(20)], { state: labs({ skills: [] }) }))).toEqual([['repeat.parallelism.1', 1]])
    // It waits for the first possible project, as with one lab.
    expect(begun(play([planOn(['cooling', 'parallelism'], rich), wait(3)], { state: labs({ jobs: [job('cooling', 1, 900)], cycles: String(BigInt(price(1)) * 2n), speed: '1' }) }))).toEqual([])
    // A slot that becomes free is filled on the same second.
    expect(begun(play([planOn(['parallelism'], rich), wait(60)], { state: labs({ jobs: [job('cooling', 1, 50), job('cooling', 2, 70)] }) }))).toEqual([['repeat.parallelism.1', 50]])
  })
  // @spec ECO-SLOT-006
  test('faster research shortens both', () => {
    const jobs = [job('parallelism', 1, 101, 'x'), job('cooling', 3, 1000, 'y')], s = labs({ jobs, cores: 1500 })
    expect(after([take('scheduler', 1, buying(s, 'scheduler').price)], { state: s }).jobs.map(j => j.dueTick)).toEqual([71, 700]) // 70.7
    expect(after([learn('dense')], { state: s }).jobs).toEqual(jobs)
  })
  // @spec ECO-SLOT-007
  test('no level finishes before the one below it, even if research became much faster in between', () => {
    // A later list has sped up research, and running projects keep their time.
    const s = labs({ research: [done('parallelism', 3)], jobs: [job('parallelism', 4, 5000)] }), next = after([begin('parallelism', price(5), 10)], { state: s })
    expect(next.jobs.map(j => [j.level, j.dueTick])).toEqual([[4, 5000], [5, 5000]])
    expect(offered(s, study).seconds).toBe(5000)
    expect(play([wait(6000)], { state: next }).effects.filter(e => e.kind === 'jobFinished').map(e => e.level)).toEqual([4, 5])
    expect(after([learn('dense'), wait(1)], { state: next }).jobs).toEqual(next.jobs)
    // Another project is not held back.
    expect(offered(s, { kind: 'startResearch', item: 'cooling' }).seconds).toBe(300)
  })
})

describe('Overclock while away', () => {
  const clock = (changes: Partial<SkillsState> = {}, ...more: string[]) => at('server', { ...much, skills: knows('orders', 'autoclock', ...more), orders: off, ...changes }), long = { upgrades: [own('cooler', 24)] }, HOUR = 3600
  // @spec ECO-AUTO-002, ECO-AUTO-016
  test('it starts at half an interval and after each further one, the shortest interval counts', () => {
    expect(starts(play([gone(40_000)], { state: clock(long) }))).toEqual([1, 3, 5, 7].map(h => h * HOUR))
    expect(starts(play([gone(40_000)], { state: clock(long, 'tuning', 'rhythm') }))).toEqual([1, 3, 5, 7, 9, 11, 13, 15].map(h => h * HOUR / 2))
    expect(starts(play([gone(40_000)], { state: clock() }))).toEqual([HOUR])
    // The seconds of this absence count, not the time of day.
    expect(starts(play([wait(100), gone(9000), wait(5), gone(9000)], { state: clock({ tick: 50 }) }))).toEqual([50 + 100 + HOUR, 50 + 100 + 9000 + 5 + HOUR])
  })
  // @spec ECO-AUTO-002
  test('it needs paid time after its start, and an odd interval is halved downwards', () => {
    const c = (awaySeconds: number, every = 7200) => edited(c => { c.awaySeconds = awaySeconds; c.tree[3]!.places[1]![0]!.effects[0]!.bonus = every })
    const s = (every = 7200) => clock({ skills: [...knows('orders'), { item: 'autoclock', cost: 3, bonuses: [every] }] })
    expect(starts(play([gone(9000)], { state: s(), catalog: c(3600) }))).toEqual([])
    expect(starts(play([gone(9000)], { state: s(), catalog: c(3601) }))).toEqual([3600])
    expect(starts(play([gone(9000)], { state: s(2001), catalog: c(5002, 2001) }))).toEqual([1000, 3001])
    expect(starts(play([gone(9000)], { state: s(2001), catalog: c(5003, 2001) }))).toEqual([1000, 3001, 5002])
  })
  // @spec ECO-AUTO-001
  test('nothing happens by itself while the player is there, in a season or after paid time', () => {
    const s = clock({ orders: allOrders, cycles: '9'.repeat(30), ...long }), own_ = (r: Played) => r.effects.filter(e => e.sourceId.startsWith('auto.')).length
    expect(own_(play([gone(28_800)], { state: s }))).toBeGreaterThan(8)
    expect(own_(play([wait(28_800)], { state: s }))).toBe(0)
    expect(own_(play([gone(28_800)], { state: s, mode: 'season' }))).toBe(0)
    expect(own_(play([gone(100_000)], { state: { ...s, away: { used: 28_800, allowance: 28_800 } } }))).toBe(0)
    expect(own_(play([gone(28_800)], { state: { ...s, skills: knows('dense') } }))).toBe(0)
    expect(own_(play([gone(100_000)], { state: s }))).toBe(own_(play([gone(28_800)], { state: s })))
  })
  // @spec ECO-AUTO-003
  test('a start that would come too early is left out, not put off', () => {
    const s = (cooldownUntil: number) => clock({ ...long, cooldownUntil })
    expect(starts(play([gone(40_000)], { state: s(3600) }))[0]).toBe(3600)
    expect(starts(play([gone(40_000)], { state: s(3601) }))).toEqual([3, 5, 7].map(h => h * HOUR))
  })
  // @spec ECO-AUTO-004, ECO-AUTO-013, ECO-AUTO-019
  test('it is a start like any other, but the absence goes on', () => {
    const s = clock({ upgrades: [own('capacitor', 4), own('voltage', 5)], away: { used: 3599, allowance: 7200 } }), r = play([gone(1)], { state: s }), hand = after([boost(1)], { state: s })
    expect(r.effects).toEqual([{ sourceId: 'auto.overclock.1', kind: 'boostStarted', targetId: 'overclock', tick: 1, ordinal: 0, level: 1 }])
    expect(r.state.boost).toEqual({ ...hand.boost, startId: 'auto.overclock.1' })
    expect(r.state).toMatchObject({ cooldownUntil: 121, away: { used: 3600, allowance: 7200 } })
    // A longer and stronger one that still runs is kept, and its end is reported once.
    const strong = { startId: 'b', endTick: 500, cyclesBps: 90_000, opsBps: 90_000 }, kept = play([gone(1000)], { state: { ...s, boost: strong } })
    expect(after([gone(1)], { state: { ...s, boost: strong } }).boost).toEqual({ ...strong, startId: 'auto.overclock.1' })
    expect(kept.effects.filter(e => e.kind === 'boostEnded')).toMatchObject([{ sourceId: 'auto.overclock.1', tick: 500 }])
    // It pays as any Overclock does.
    expect(BigInt(after([gone(9000)], { state: clock() }).operations)).toBeGreaterThan(BigInt(after([gone(9000)], { state: clock({ skills: knows('orders') }) }).operations))
  })
  // @spec ECO-AUTO-017
  test('a shorter interval in a later list counts from the seconds already used', () => {
    const faster = edited(c => { c.tree[3]!.places[1]![0]!.effects[0]!.bonus = 3600 }), at_ = (used: number) => starts(play([gone(28_800)], { state: clock({ away: { used, allowance: 14_400 } }), catalog: faster })).map(t => t + used)
    expect(at_(0)).toEqual([1800, 5400, 9000, 12_600])
    expect(at_(1799)).toEqual([1800, 5400, 9000, 12_600])
    expect(at_(1800)).toEqual([5400, 9000, 12_600])
    expect(at_(3000)).toEqual([5400, 9000, 12_600])
  })
})

describe('orders', () => {
  type Settings = Partial<typeof allOrders>
  /** A machine one second before an order, with speed and prices at 1, that will hold exactly `total` Cycles when the order is placed. */
  function due(stage: string, total: number | bigint, orders: Settings, changes: Partial<SkillsState> = {}, catalog = skills) {
    const s = at(stage, { ...much, speed: '1', priceLevel: '1', skills: knows('orders'), away: { used: 3599, allowance: 7200 }, ...changes, orders: { ...off, ...orders } })
    const gain = BigInt(after([gone(1)], { state: { ...s, orders: off, cycles: '0' }, catalog }).cycles)
    return { ...s, cycles: String(BigInt(total) - gain) }
  }
  const bought = (r: Played) => Object.fromEntries(r.effects.filter(e => e.sourceId.startsWith('auto.orders.')).map(e => [e.targetId, e.levels])), run = (s: SkillsState, catalog = skills) => bought(play([gone(1)], { state: s, catalog }))
  // @spec ECO-AUTO-005, ECO-AUTO-006
  test('an order follows each full interval, also one that ends with paid time', () => {
    const s = (cooler: number) => at('server', { ...much, skills: knows('orders'), cycles: '9'.repeat(30), upgrades: [own('cooler', cooler)] })
    expect(orders(play([gone(40_000)], { state: s(24) }))).toEqual([1, 2, 3, 4, 5, 6, 7, 8].map(h => h * 3600))
    expect(orders(play([gone(40_000)], { state: s(3) }))).toEqual([3600, 7200]) // 9,900 seconds
    expect(orders(play([gone(40_000)], { state: s(4) }))).toEqual([3600, 7200, 10_800])
    expect(orders(play([gone(3599), wait(1), gone(3599)], { state: s(0) }))).toEqual([])
    expect(orders(play([gone(3600)], { state: s(0) }))).toEqual([3600])
    const short = edited(c => { c.awaySeconds = 3599 })
    expect(orders(play([gone(9999)], { state: s(0), catalog: short }))).toEqual([])
  })
  // @spec ECO-AUTO-007
  test.each([[0, 1200], [1000, 1334], [5000, 2400], [9000, 12_000]])('with a reserve of %i an order can spend 1,200 from a balance of %i', (reserveBps, total) => {
    const r = play([gone(1)], { state: due('logicGate', total, { designs: true, reserveBps }, { cores: 4 }) })
    expect(bought(r)).toEqual({ copper: 1 })
    expect(Number(r.state.cycles)).toBe(total - 1200)
    // One Cycle less, and the reserve does not allow it. It is rounded up: 10% of 1,333 are 134.
    expect(run(due('logicGate', total - 1, { designs: true, reserveBps }, { cores: 4 }))).toEqual({})
  })
  // @spec ECO-AUTO-008
  test('designs come first, once through the list, each that the rest pays for', () => {
    const with_ = (total: number, changes: Partial<SkillsState> = {}) => run(due('register', total, { designs: true }, { cores: 15, memory: 20, ...changes })) // 1,200, 3,000, 20,000 and 50,000
    expect(with_(1199)).toEqual({})
    expect(with_(4199)).toEqual({ copper: 1 })
    expect(with_(4200)).toEqual({ copper: 1, refresh: 1 })
    expect(with_(51_200)).toEqual({ copper: 1, refresh: 1, bus: 1 }) // Copper leaves 50,000, but Refresh comes before Trench.
    expect(with_(54_200, { memory: 19 })).toEqual({ copper: 1, refresh: 1, trench: 1 }) // Shared bus is closed.
    expect(with_(74_200)).toEqual({ copper: 1, refresh: 1, bus: 1, trench: 1 })
    expect(with_(1_000_000, { designs: built('copper', 'trench') })).toEqual({ refresh: 1, bus: 1 })
  })
  // @spec ECO-AUTO-009
  test('then the cheapest upgrade again and again, for at most a third of the rest', () => {
    const with_ = (total: number, changes: Partial<SkillsState> = {}, c = skills) => run(due('register', total, { upgrades: true }, changes, c), c) // 1,500 and 1,200, doubling
    expect(with_(3599)).toEqual({})
    expect(with_(3600)).toEqual({ bandwidth: 1 })
    expect(with_(5699)).toEqual({ bandwidth: 1 }) // Clock speed needs 4,500 after 1,200.
    expect(with_(5700)).toEqual({ clock: 1, bandwidth: 1 })
    expect(with_(22_499)).toEqual({ clock: 2, bandwidth: 2 }) // 8,100 are gone, and the next costs 4,800.
    expect(with_(22_500)).toEqual({ clock: 2, bandwidth: 3 })
    expect(with_(20_000, { upgrades: [own('bandwidth', 150)] })).toEqual({ clock: 2 })
    const equal = edited(c => { c.upgrades.find(u => u.item === 'bandwidth')!.baseCost = '1500' })
    expect(with_(4500, {}, equal)).toEqual({ clock: 1 })
    const cheap = edited(c => { for (const u of c.upgrades) { u.baseCost = '1'; u.growth = 11 } }), many = with_(10 ** 9, {}, cheap)
    expect((many.clock ?? 0) + (many.bandwidth ?? 0)).toBe(100)
    expect(many.clock).toBe(50)
  })
  // @spec ECO-AUTO-010
  test('then parts in equal shares', () => {
    const with_ = (stage: string, total: number, changes: Partial<SkillsState> = {}, c = skills) => run(due(stage, total, { parts: true }, changes, c), c)
    expect(with_('register', 1000)).toEqual({ core: 2, memory: 3 }) // 200 and 420 of 500 each, not shared again
    expect(with_('register', 839)).toEqual({ core: 2, memory: 2 }) // 419 each
    expect(with_('register', 841)).toEqual({ core: 2, memory: 3 })
    expect(with_('adder', 1260)).toEqual({ core: 2, memory: 3, supply: 3 })
    expect(with_('adder', 1259)).toEqual({ core: 2, memory: 2, supply: 2 })
    expect(with_('register', 60)).toEqual({ memory: 1 })
    expect(with_('register', 59)).toEqual({})
    // A part at its last level leaves its share to the others, but one that reaches it does not.
    const least = edited(c => { c.parts[0]!.limit = 2 })
    expect(with_('register', 420, { cores: 2 }, least)).toEqual({ memory: 3 })
    expect(with_('register', 10_000, {}, least)).toEqual({ core: 1, memory: 7 }) // 4,200 of 5,000
    expect(play([gone(1)], { state: due('register', 1000, { parts: true }) }).state.cycles).toBe('380')
  })
  // @spec ECO-AUTO-011
  test('what is not allowed is left out, and its money goes to the later steps', () => {
    const with_ = (settings: Settings) => run(due('register', 4500, settings, { cores: 4 }))
    expect(with_({ designs: true, upgrades: true, parts: true })).toEqual({ copper: 1, core: 2, memory: 5 }) // 3,300 are left: no upgrade for a third, and 1,650 for each part
    expect(with_({ upgrades: true, parts: true })).toEqual({ bandwidth: 1, core: 2, memory: 5 })
    expect(with_({ parts: true })).toEqual({ core: 2, memory: 5 }) // 2,250 each
    expect(with_({})).toEqual({})
    expect(orders(play([gone(1)], { state: due('register', 4500, {}, { cores: 4 }) }))).toEqual([])
  })
  // @spec ECO-AUTO-012, ECO-AUTO-019
  test('it buys as the player would have done on that second', () => {
    const s = at('server', {
      ...much, skills: knows('orders'), cycles: '9'.repeat(24), cores: 3000, memory: 900, supplies: 700, upgrades: [own('clock', 9), own('capacitor', 3)], designs: built('copper'), away: { used: 3599, allowance: 7200 }, orders: { ...allOrders, reserveBps: 1000 },
      boost: { startId: 'b', endTick: 90, cyclesBps: 20_000, opsBps: 30_000 }, jobs: [job('parallelism', 1, 400)]
    })
    const r = play([gone(1)], { state: s }), lines = r.effects.filter(e => e.sourceId === 'auto.orders.1')
    expect(lines).toHaveLength(r.effects.length)
    expect(new Set(lines.map(e => e.targetId)).size).toBe(lines.length)
    for (const kind of [skills.designs, skills.upgrades, skills.parts]) expect(lines.some(e => kind.some(x => x.item === e.targetId))).toBe(true)
    // The same purchases by hand, in the same order, at the prices that a quote gives.
    let hand = after([gone(1)], { state: { ...s, orders: off } })
    for (const e of lines) {
      const price = buying(hand, e.targetId, e.levels).price
      expect(e).toEqual({ sourceId: 'auto.orders.1', kind: 'purchase', targetId: e.targetId, tick: 1, ordinal: e.ordinal, cyclesDelta: `-${price}`, levels: e.levels, level: expect.any(Number) })
      hand = after([take(e.targetId, e.levels!, price)], { state: hand })
    }
    expect(r.state).toEqual({ ...hand, away: { used: 3600, allowance: 7200 }, orders: s.orders })
    expect(r.state.boost!.endTick).toBeGreaterThan(90) // Capacitors and Trench capacitor were among them.
    expect(r.state.jobs[0]!.dueTick).toBeLessThan(400)
    const levels = Object.fromEntries(lines.map(e => [e.targetId, e.level]))
    expect([levels.core, levels.clock, levels.trench]).toEqual([r.state.cores, r.state.upgrades[0]!.level, 1])
    // What is still closed is not bought.
    expect(run({ ...s, speed: '1', unlocks: s.unlocks.slice(0, 3), steps: 5, operations: goalOf('adder').operations, goal: goalOf('processor') })).not.toHaveProperty('capacitor')
  })
  // @spec ECO-AUTO-012
  test('a discount that an order buys counts for the parts of the same order', () => {
    const s = due('processor', 2_000_000_000 + 3000, { designs: true, parts: true }, { memory: 150, designs: built('copper', 'refresh', 'bus', 'trench', 'carry', 'ground', 'heatsink', 'dualRail') })
    const r = run(s) // Batch production takes 2 × 10^9 and leaves 40% of the price: 1,000 for each part
    expect(r).toEqual({ batch: 1, core: 5, supply: 5 }) // 40 × 55 × 0.4 = 880 and 30 × 55 × 0.4 = 660. At full price they would be 3 each.
  })
  // @spec ECO-AUTO-013
  test('the absence goes on with the same allowance', () => {
    const s = due('processor', 10 ** 12, { designs: true, upgrades: true, parts: true }), r = after([gone(1)], { state: s })
    expect(r.upgrades.some(u => u.item === 'cooler')).toBe(true)
    expect(r.away).toEqual({ used: 3600, allowance: 7200 })
    expect(after([gone(20_000)], { state: s }).away).toEqual({ used: 7200, allowance: 7200 })
  })
  // @spec ECO-AUTO-014
  test('it does not wait for a project that a plan is saving for', () => {
    const plan = { order: ['parallelism'], ceiling: rich }, s = { ...due('register', 1000, { parts: true, reserveBps: 5000 }, { research: [done('parallelism', 9)] }), plan } // Level 10 costs 2,000.
    expect(run(s)).toEqual({ core: 2, memory: 2 })
    // A reserve is what protects it: 2,100 are kept, and the project starts first when it can.
    const rich_ = { ...due('register', 4200, { parts: true, reserveBps: 5000 }, { research: [done('parallelism', 9)] }), plan }, r = play([gone(1)], { state: rich_ })
    expect(r.effects.map(e => e.kind)[0]).toBe('jobStarted')
    expect(BigInt(r.state.cycles)).toBeGreaterThanOrEqual(1100n)
  })
  // @spec ECO-AUTO-015
  test('everything on one second happens in the order of the design', () => {
    const c = edited(c => { c.stages[3]!.steps[0]!.operations = '6000000001' })
    const s = at('adder', {
      ...much, cycles: '9'.repeat(20), operations: String(6 * 10 ** 9 - 1), steps: 5, skills: knows('orders', 'autoclock'), away: { used: 3599, allowance: 7200 }, plan: { order: ['parallelism'], ceiling: rich },
      boost: { startId: 'b', endTick: 1, cyclesBps: 20_000, opsBps: 30_000 }, jobs: [job('parallelism', 1, 1)]
    })
    const hand = act({ kind: 'planOff' }), r = play([gone(1), hand, learn('dense')], { state: s, catalog: c }), kinds = r.effects.map(e => [e.kind, e.sourceId])
    const orders = kinds.filter(([, id]) => id === 'auto.orders.1')
    expect(orders.length).toBeGreaterThan(3)
    expect(kinds).toEqual([
      ['boostEnded', 'b'], ['jobFinished', 'j'], ['unlock', 'processor'], ['step', 'processor.1'], ['step', 'processor.2'], ['jobStarted', 'repeat.parallelism.2'], ['boostStarted', 'auto.overclock.1'], ...orders, ['learned', r.effects.at(-1)!.sourceId]
    ])
    // The new stage's upgrades and prices already count.
    expect(r.effects.some(e => e.targetId === 'branch' && e.sourceId === 'auto.orders.1')).toBe(true)
    expect(r.effects.every((e, i) => e.tick === 1 && e.ordinal === i)).toBe(true)
  })
  // @spec ECO-AUTO-016
  test('the shortest of several intervals counts', () => {
    const c = edited(c => { c.tree[3]!.places[1]![0]!.effects = [{ raises: 'orders', bonus: 2400 }] }), s = at('server', { ...much, cycles: '9'.repeat(30), skills: [...knows('orders'), { item: 'autoclock', cost: 3, bonuses: [2400] }] })
    expect(orders(play([gone(9000)], { state: s, catalog: c }))).toEqual([2400, 4800, 7200])
  })
  // @spec ECO-AUTO-017
  test('a shorter interval between two orders in a later list', () => {
    const c = edited(c => { c.tree[3]!.places[0]![0]!.effects[0]!.bonus = 1800 }), s = at('server', { ...much, cycles: '9'.repeat(30), skills: knows('orders'), away: { used: 1800, allowance: 7200 } })
    expect(orders(play([gone(9000)], { state: s, catalog: c })).map(t => t + 1800)).toEqual([3600, 5400, 7200])
  })
  // @spec ECO-AUTO-018
  test('splitting an absence changes nothing', () => {
    const s = at('processor', { ...much, cores: 40, memory: 30, supplies: 20, cycles: '9'.repeat(12), upgrades: [own('cooler', 10)], skills: knows('orders', 'autoclock', 'tuning', 'rhythm'), plan: { order: ['lithography', 'parallelism'], ceiling: rich }, orders: { ...allOrders, reserveBps: 2500 } })
    const whole = play([gone(30_000)], { state: s })
    expect(orders(whole).length).toBe(4)
    expect(starts(whole).length).toBe(4)
    for (const pieces of [[1799, 1, 1799, 1, 26_400], [3601, 3599, 1, 22_799], [15_000, 15_000]]) {
      expect(play(pieces.map(gone), { state: s }).state).toEqual(whole.state)
      let state = s; const seen: object[] = []
      for (const piece of pieces) { const r = play([gone(piece)], { state }); state = r.state; seen.push(...r.effects.map(e => ({ ...e, ordinal: 0 }))) }
      expect(state).toEqual(whole.state)
      expect(seen).toEqual(whole.effects.map(e => ({ ...e, ordinal: 0 })))
    }
  })
  // @spec ECO-AUTO-020, ECO-AUTO-021, ECO-AUTO-022
  test('the settings are kept, and need the skill', () => {
    const s = at('adder', { ...much, skills: knows('orders') }), mine = { parts: false, upgrades: true, designs: false, reserveBps: 7500 }
    expect(play([setOrders(mine)], { state: s })).toMatchObject({ state: { ...s, orders: mine }, effects: [] })
    expect(after([setOrders({ reserveBps: 0 }), wait(5), setOrders({ reserveBps: 9000 })], { state: s }).orders).toEqual({ ...allOrders, reserveBps: 9000 })
    expect(after([setOrders({})], { state: s })).toEqual(s)
    expect(attempt([setOrders(mine)], { state: { ...s, skills: knows('dense', 'longBurst') } })).toEqual(refused('locked'))
    expect(attempt([setOrders({})], { state: { ...s, skills: [] } })).toEqual(refused('locked'))
  })
  // @spec ECO-AUTO-023
  test('a reserve above 90% is no setting', () => {
    const s = at('adder', { ...much, skills: knows('orders') })
    expect(attempt([setOrders({ reserveBps: 9000 })], { state: s })).toMatchObject({ result: 'complete' })
    for (const reserveBps of [9001, 10_000, -1, 0.5]) expect(attempt([setOrders({ reserveBps })], { state: s })).toEqual(fault('malformed'))
  })
  // @spec ECO-AUTO-024
  test.each([1, 2, 5])('with an allowance of %i no order is divided', allowance => {
    const state = at('server', { ...much, cores: 3000, memory: 900, supplies: 700, cycles: '9'.repeat(26), skills: knows('orders', 'autoclock'), upgrades: [own('cooler', 8)] }), events = [gone(20_000), boost(5)], whole = play(events, { state })
    const input = inputOf(events, { state, allowance }), pieces: Played['effects'][] = []
    let continuation: unknown
    for (;;) {
      const r = parse<any>(engine.evaluate(bytes(continuation ? { ...input, continuation } : input)))
      expect(['complete', 'yield']).toContain(r.result)
      pieces.push(r.effects)
      if (r.result === 'complete') { expect(canonical(r.state)).toBe(canonical(whole.state)); break }
      continuation = r.continuation
    }
    expect(pieces.length).toBeGreaterThan(2)
    expect(pieces.flat()).toEqual(whole.effects)
    for (const tick of orders(whole)) expect(pieces.filter(p => p.some(e => e.sourceId === `auto.orders.${tick}`))).toHaveLength(1)
  })
  // @spec ECO-PERF-007
  test.skipIf(beyondOracle)('a full absence with eight large orders takes less than 100 ms', () => {
    const c = edited(c => { for (const u of c.upgrades) { u.baseCost = '1'; u.growth = 11; u.limit = 10_000 } }), state = at('server', { ...much, cycles: '9'.repeat(200), cores: 500_000, memory: 500_000, supplies: 500_000, designs: built('knowledge', 'grid', 'process'), upgrades: skills.upgrades.map(u => u.item === 'cooler' ? own('cooler', 24) : own(u.item, 1)), skills: knows('orders', 'autoclock', 'tuning', 'rhythm', 'teamwork') })
    const events = [gone(28_800)]
    play(events, { state, catalog: c }) // The first call may still be warming up.
    const start = performance.now(), r = play(events, { state, catalog: c }), took = performance.now() - start
    expect(starts(r)).toHaveLength(8)
    expect(orders(r)).toHaveLength(8)
    const levels = new Map<number, number>()
    for (const e of r.effects) if (skills.upgrades.some(u => u.item === e.targetId)) levels.set(e.tick, (levels.get(e.tick) ?? 0) + e.levels!)
    expect([...levels.values()]).toEqual(Array(8).fill(100))
    expect(took).toBeLessThan(100)
  })
})

describe('goals that move', () => {
  const further = (feature: string, operations: string) => edited(c => { c.catalogId = 'machines.4'; c.stages.find(s => s.feature === feature)!.operations = operations })
  // @spec ECO-GOAL-001
  test('the state names the next stage and its threshold, and the last one at the end', () => {
    for (const [i, name] of names.entries()) expect(after([wait(1)], { state: at(names[i - 1], { operations: String(BigInt(goalOf(name).operations) - 1n) }) }).goal).toEqual(goalOf(names[i + 1] ?? 'supercomputer'))
    expect(after([wait(5)], { state: at('supercomputer') }).goal).toEqual(goalOf('supercomputer'))
    // A later list with one more stage gives a finished machine a goal again.
    const longer = edited(c => { c.stages.push({ feature: 'cluster1', operations: '9'.repeat(60), speed: 2, prices: 2, insights: 1, steps: [] }) })
    expect(after([], { state: at('supercomputer'), catalog: longer })).toMatchObject({ goal: { feature: 'cluster1', operations: '9'.repeat(60) }, speed: at('supercomputer').speed })
  })
  // @spec ECO-GOAL-002, ECO-GOAL-006, ECO-GOAL-007
  test('a higher goal multiplies the numbers of the machine, and nothing else', () => {
    const s = at('processor', {
      ...much, tick: 40, cycles: '1234', cyclesRemainder: 567, operations: '7000000000', opsRemainder: 890, cores: 30, memory: 20, supplies: 10, upgrades: [own('clock', 3)], designs: built('copper'), research: [done('parallelism', 2)], skills: knows('dense'), plan: { order: ['parallelism'], ceiling: '41' },
      jobs: [{ ...job('parallelism', 3, 300), paid: '77' }], boost: { startId: 'b', endTick: 60, cyclesBps: 20_000, opsBps: 30_000 }, cooldownUntil: 90, away: { used: 9, allowance: 7200 }
    }), goal = String(BigInt(goalOf('computer').operations) * 3n), c = further('computer', goal), r = play([], { state: s, catalog: c })
    expect(r.state).toEqual({ ...s, cycles: '3703', cyclesRemainder: 701, operations: '21000000002', opsRemainder: 670, speed: String(BigInt(s.speed) * 3n), priceLevel: String(BigInt(s.priceLevel) * 3n), plan: { order: ['parallelism'], ceiling: '123' }, goal: { feature: 'computer', operations: goal } })
    expect(r.effects).toEqual([{ sourceId: 'computer', kind: 'goal', targetId: 'computer', tick: 40, ordinal: 0, level: 3 }])
    // Once is enough, and a quote sees the same machine.
    expect(play([], { state: r.state, catalog: c })).toMatchObject({ state: r.state, effects: [] })
    expect(present(s, c)).toEqual(present(r.state, c))
    expect(offered({ ...s, cycles: rich.slice(1) }, { kind: 'buy', item: 'core', levels: 2 }, c).price).toBe(buying(r.state, 'core', 2, c).price)
    // Other stages may move as they like.
    expect(play([], { state: s, catalog: further('workstation', '9'.repeat(30)) })).toMatchObject({ state: s, effects: [] })
  })
  // @spec ECO-GOAL-002
  test('the move comes before everything else', () => {
    const c = edited(c => { c.stages[4]!.operations = String(BigInt(c.stages[4]!.operations) * 2n); c.stages[3]!.steps[0]!.operations = '13000000000'; c.designs[0]!.bonus = 25_000 }), s = at('processor', { cores: 20, designs: built('copper'), operations: '6900000000' }), r = play([wait(1)], { state: s, catalog: c })
    // 13.8 × 10^9 already meets the second step, before the first second.
    expect(r.effects.map(e => [e.kind, e.sourceId, e.tick])).toEqual([['goal', 'computer', 0], ['step', 'processor.2', 0]])
    expect(BigInt(r.state.operations) - 13_800_000_000n).toBe(BigInt((20 * 5 * 3.5 + 10) * 100_000 * 2))
    // Reaching the goal at the new speed needs the new threshold.
    expect(after([], { state: at('processor', { operations: String(BigInt(goalOf('computer').operations) - 1n) }), catalog: c }).unlocks).toHaveLength(4)
    expect(attempt([], { state: at('processor', { operations: '9'.repeat(256) }), catalog: c })).toEqual(fault('numericLimit'))
  })
  // @spec ECO-GOAL-003, ECO-GOAL-005
  test.each([['1', 2], ['2', 2], ['1000000000000000000000', 1001]] as const)('a goal that is further by %s takes a factor of %i', (more, factor) => {
    const old = BigInt(goalOf('workstation').operations), next = factor === 1001 ? old * 1000n + 1n : old + BigInt(more), s = at('computer', { operations: String(old / 3n) }), r = after([], { state: s, catalog: further('workstation', String(next)) })
    expect(BigInt(r.speed) / BigInt(s.speed)).toBe(BigInt(factor))
    expect(BigInt(r.operations) * old >= BigInt(s.operations) * next).toBe(true)
  })
  // @spec ECO-GOAL-003
  test('an exact multiple takes exactly that factor', () => {
    const old = BigInt(goalOf('workstation').operations), s = at('computer')
    expect(after([], { state: s, catalog: further('workstation', String(old * 7n)) }).speed).toBe(String(BigInt(s.speed) * 7n))
    expect(after([], { state: s, catalog: further('workstation', String(old * 7n + 1n)) }).speed).toBe(String(BigInt(s.speed) * 8n))
  })
  // @spec ECO-GOAL-004
  test('a nearer goal multiplies nothing', () => {
    const s = at('computer', { cycles: '5' }), near = '30000000000000000000000', r = play([], { state: s, catalog: further('workstation', near) })
    expect(r).toMatchObject({ state: { ...s, goal: { feature: 'workstation', operations: near } }, effects: [] })
    // Moving back afterwards multiplies again, because the kept goal is the nearer one.
    expect(play([], { state: r.state }).effects).toMatchObject([{ kind: 'goal', level: 2 }])
    expect(play([], { state: at('computer', { operations: near }), catalog: further('workstation', near) }).effects.map(e => e.kind)).toEqual(['unlock', 'step', 'step', 'step'].slice(0, 1 + 3))
  })
})

describe('entering rule 4', () => {
  const old = (stage = 'computer', changes: Partial<D.Options['state'] & object> = {}) => D.at(stage, { tick: 70, ...changes } as never)
  // @spec ECO-MOVE-013, ECO-MOVE-014, ECO-MOVE-015
  test('everything is kept, and the new things start', () => {
    const running = { startId: 'j', feature: 'parallelism', level: 3, dueTick: 99, paid: '600', bonusBps: 500 }
    // Processor heads for Computer, whose goal rises by 80.
    const s = old('adder', { cycles: '12345', operations: '7000000', cyclesRemainder: 12, opsRemainder: 321, cores: 30, memory: 25, supplies: 11, cooldownUntil: 180, away: { used: 9, allowance: 9900 }, upgrades: [own('clock', 3, 9000)], designs: built('copper', 'carry'), research: [done('parallelism', 2)], job: running, plan: { order: ['parallelism'], ceiling: '9' }, boost: { startId: 'b', endTick: 75, cyclesBps: 20_000, opsBps: 30_000 } })
    const { job: _, plan: __, ...kept } = s as any, r = play([], { state: s })
    expect(r.state).toEqual({ ...kept, stateVersion: 4, jobs: [running], steps: 3, insights: 0, skills: [], rebuild: true, orders: allOrders, goal: goalOf('processor') })
    expect(r.effects.map(e => e.kind)).toEqual(['steps'])
    expect(after([], { state: old('register') })).toMatchObject({ jobs: [], rebuild: true })
    // The time that follows is paid under the new rules.
    expect(after([wait(10)], { state: s })).toEqual(after([wait(10)], { state: r.state }))
    expect(after([gone(500)], { state: old('computer', { cycles: rich.slice(9), plan: { order: ['parallelism'], ceiling: rich } }) }).jobs).toEqual([])
  })
  // @spec ECO-MOVE-016
  test.each(names.map((n, i) => [n, i, [1, 1, 1, 80, 280, 200, 10_000, 10_000][i]!] as const))('a machine at %s moves with its goal', (name, i, factor) => {
    const s = old(name, { cycles: '700', cyclesRemainder: 5 }), r = play([], { state: s }), by = BigInt(factor)
    expect(r.state).toMatchObject({ operations: String(BigInt(s.operations) * by), cycles: String(700n * by + 5n * by / 1000n), cyclesRemainder: 5 * factor % 1000, speed: String(BigInt(s.speed) * by), priceLevel: String(BigInt(s.priceLevel) * by), goal: goalOf(names[i + 1] ?? 'supercomputer') })
    expect(r.effects.filter(e => e.kind === 'goal')).toEqual(factor > 1 ? [{ sourceId: names[i + 1] ?? 'supercomputer', kind: 'goal', targetId: names[i + 1] ?? 'supercomputer', tick: 70, ordinal: 0, level: factor }] : [])
    // The goals of rule 3 come from the list, not from the engine.
    const c = edited(c => { for (const g of c.earlierGoals) g.operations = goalOf(g.feature).operations })
    expect(after([], { state: s, catalog: c }).speed).toBe(s.speed)
  })
  // @spec ECO-MOVE-017, ECO-MOVE-018
  test('goal, bonuses, stages and steps follow each other on the same second', () => {
    const c = edited(c => { c.stages[3]!.operations = '6500000'; c.stages[3]!.steps = []; c.stages[2]!.steps = []; c.designs[0]!.bonus = 25_000 }), s = old('adder', { operations: '6600000', cycles: '3', designs: built('copper') }), r = play([], { state: s, catalog: c })
    expect(r.effects).toEqual([{ sourceId: 'processor', kind: 'unlock', targetId: 'processor', tick: 70, ordinal: 0, level: 1 }, { sourceId: 'processor.1', kind: 'steps', targetId: 'processor', tick: 70, ordinal: 1, level: 4, insights: 1 }])
    expect(r.state).toMatchObject({ designs: [{ item: 'copper', bonus: 25_000 }], cycles: '240', steps: 4, insights: 1, goal: goalOf('computer', c) })
    const far = play([], { state: old('server', { operations: `2${'0'.repeat(36)}` }) }) // 2 × 10^40 passes the fourth step of Server.
    expect(far.effects.map(e => [e.kind, e.sourceId, e.level, e.insights])).toEqual([['goal', 'supercomputer', 10_000, undefined], ['steps', 'server.4', 18, 34]])
    expect(far.state).toMatchObject({ steps: 18, insights: 34 })
    // Nothing reached, nothing said.
    expect(play([], { state: D.at(undefined) }).effects).toEqual([])
  })
  // @spec ECO-MOVE-019
  test('saves of the first two rules pass through rule 3', () => {
    const past = ['parallelism', 'logicGate', 'register'].map((f, i) => unlocked(f, i)), first = machine({ tick: 5, operations: '7000000000', cores: 300, memory: 200, cycles: '1', researchLevel: 2, researchBonusBps: 1000, repeatCeiling: '900', unlocks: past })
    const second = M.at('computer', { tick: 9, cycles: '44', cores: 60, memory: 50, supplies: 40, coolers: 3, operations: '4'.repeat(18), upgrades: [{ item: 'clock', level: 9, bonus: 4500 }], plan: { order: ['lowPower'], ceiling: '9' } })
    for (const s of [first, second]) {
      const three = D.play([], { state: s, catalog: { ...D.designs, catalogId: 'machines.3' } }), direct = play([], { state: s }), later = play([], { state: three.state })
      expect(direct.state).toEqual(later.state)
      expect(direct.effects.map(({ ordinal: _, ...e }) => e)).toEqual([...three.effects, ...later.effects].map(({ ordinal: _, ...e }) => e))
      expect(direct.effects.map(e => e.ordinal)).toEqual(direct.effects.map((_, i) => i))
      expect(direct.state.rebuild).toBe(true)
    }
    // Processor counts for the first one with the goal that both rules share, and it heads for Computer.
    expect(play([], { state: first }).effects.map(e => e.kind)).toEqual(['advance', 'advance', 'unlock', 'grant', 'unlock', 'goal', 'steps'])
  })
  // @spec ECO-MOVE-020
  test('no save is weaker after the move', () => {
    const wealth = names.flatMap((name, i) => [[1, 1, 1], [24, 9_999, 300], [10 ** 8, 10 ** 7, 10 ** 8]].flatMap(([cores, memory, supplies]) => [false, true].map(full => {
      const open = <T extends { from?: string }>(all: T[]) => full ? all.filter(x => !x.from || names.indexOf(x.from) <= i) : []
      return D.at(name, { cores: cores!, memory: memory!, supplies: i >= 2 ? supplies! : 0, upgrades: open(D.designs.upgrades).map(u => own(u.item, u.limit)), designs: D.built(...open(D.designs.designs).map(d => d.item)), research: open(D.designs.research).map(p => D.done(p.feature, Math.min(p.limit, 40))) })
    })))
    const check = (state: Options['state'], was: { rates: { operationsMilli: string; cyclesMilli: string }; seconds: number; length: number; opsBps: number; cyclesBps: number }) => {
      const r = play([], { state: state! }), by = BigInt(r.effects.find(e => e.kind === 'goal')?.level ?? 1), now = present({ ...r.state })
      for (const of of ['operationsMilli', 'cyclesMilli'] as const) expect(BigInt(now.rates[of]) >= BigInt(was.rates[of]) * by).toBe(true)
      expect([now.away.seconds >= was.seconds, now.overclock.seconds >= was.length, now.overclock.opsBps >= was.opsBps, now.overclock.cyclesBps >= was.cyclesBps]).toEqual([true, true, true, true])
    }
    for (const s of wealth) { const was = D.present(s); check(s, { rates: was.rates, seconds: was.away.seconds, length: was.overclock.seconds, opsBps: was.overclock.opsBps, cyclesBps: was.overclock.cyclesBps }) }
    for (const name of M.names) { const s = M.at(name, { cores: 90, memory: 80, supplies: 9, coolers: 4 }), was = M.offered(s, { kind: 'overclock' }).present; check(s, { rates: was.rates, seconds: 7200 + 3600, length: 10, opsBps: 30_000, cyclesBps: 20_000 }) }
  })
  // @spec ECO-MOVE-021
  test('between two rule 4 lists bonuses only rise, promises are kept and timers go on', () => {
    const c = edited(c => {
      c.catalogId = 'machines.4'; c.upgrades[0]!.bonus = 1300; c.designs[0]!.bonus = 25_000; c.designs[1]!.bonus = 1; c.research[0]!.bonusBps = 700; c.tree[0]!.places[0]![0]!.effects[0]!.bonus = 30_000; c.tree[0]!.places[1]![0]!.effects[0]!.bonus = 5; c.tree[1]!.places[0]![0]!.effects[0]!.bonus = 9999
      c.upgrades.reverse(); c.designs.reverse(); c.research.reverse(); c.tree.reverse()
    })
    const s = at('server', { ...much, upgrades: [own('clock', 2), own('cooler', 1)], designs: built('copper', 'refresh'), research: [done('parallelism', 2), done('cooling', 1)], skills: knows('dense', 'wide', 'longBurst', 'orders'), jobs: [job('parallelism', 3, 500, 'x'), job('cooling', 2, 600, 'y')], boost: { startId: 'b', endTick: 30, cyclesBps: 20_000, opsBps: 30_000 }, plan: { order: ['cooling'], ceiling: '8' } })
    const r = play([], { state: s, catalog: c })
    expect(r.effects).toEqual([])
    expect(r.state).toEqual({
      ...s, upgrades: [own('cooler', 1), own('clock', 2, 2600)], designs: [{ item: 'refresh', bonus: 20_000 }, { item: 'copper', bonus: 25_000 }], research: [done('cooling', 1), done('parallelism', 2, 1400)],
      skills: [...knows('orders'), { item: 'longBurst', cost: 2, bonuses: [9999] }, { item: 'dense', cost: 2, bonuses: [30_000] }, ...knows('wide')], jobs: [{ ...job('parallelism', 3, 500, 'x'), bonusBps: 700 }, job('cooling', 2, 600, 'y')]
    })
    expect(present(s, c)).toEqual(present(r.state, c))
    // A list that ends below the running level says nothing about it, so its promise stays.
    const shorter = edited(c => { c.catalogId = 'machines.4'; Object.assign(c.research[0]!, { bonusBps: 700, limit: 2 }) })
    expect(after([], { state: s, catalog: shorter }).jobs).toEqual(s.jobs)
  })
  // @spec ECO-MOVE-022
  test('an interval gets shorter and never longer', () => {
    const of = (every: number, more = 2500) => after([], { state: at('server', { ...much, skills: knows('orders', 'autoclock') }), catalog: edited(c => { for (const p of c.tree[3]!.places.slice(0, 2)) p[0]!.effects[0]!.bonus = every; c.tree[3]!.places[0]![0]!.effects[1]!.bonus = more }) }).skills.map(k => k.bonuses)
    expect(of(1800, 3000)).toEqual([[1800, 3000], [1800]])
    expect(of(7200, 2000)).toEqual([[3600, 2500], [7200]])
    expect(of(9000)).toEqual([[3600, 2500], [7200]])
  })
  // @spec ECO-MOVE-023
  test('the cost that is held falls with the list and never rises', () => {
    const of = (cost: number) => after([], { state: at('server', { ...much, skills: knows('dense', 'wide') }), catalog: edited(c => { for (const p of c.tree[0]!.places) p[0]!.cost = cost }) }).skills.map(k => k.cost)
    expect(of(1)).toEqual([1, 1])
    expect(of(3)).toEqual([2, 3])
    expect(of(9)).toEqual([2, 3])
  })
  // @spec ECO-MOVE-024
  test('steps that pay more pay it to everyone who reached them, and nothing is taken back', () => {
    const s = at('processor'), of = (insights: number, steps_ = s.steps) => after([], { state: { ...s, steps: steps_ }, catalog: edited(c => { c.stages[2]!.steps[1]!.insights = insights; c.stages[4]!.insights = 99 }) }).insights
    expect(s.insights).toBe(4)
    expect(of(1)).toBe(4)
    expect(of(5)).toBe(8)
    expect(after([], { state: { ...s, insights: 6 } }).insights).toBe(6)
    const less = edited(c => { for (const x of c.stages) { x.insights = 0; for (const y of x.steps) y.insights = 1 } })
    expect(after([], { state: s, catalog: less }).insights).toBe(4)
    expect(ask({ ...s, skills: knows('dense'), research: [done('parallelism', 1)] }, { kind: 'learn', item: 'wide' })).toEqual(no('insufficientInsights'))
    expect(ask({ ...s, skills: knows('dense') }, { kind: 'learn', item: 'wide' }, edited(c => { c.stages[2]!.steps[1]!.insights = 2 }))).toMatchObject({ allowed: true }) // A quote sees it too.
  })
  // @spec ECO-MOVE-025
  test('the example of the design comes out exactly', () => {
    const s = old('computer', { operations: `3${'0'.repeat(19)}` }), r = play([], { state: s })
    expect(r.state).toMatchObject({ operations: `84${'0'.repeat(20)}`, speed: String(BigInt(s.speed) * 280n), priceLevel: String(BigInt(s.priceLevel) * 280n), insights: 12, goal: { feature: 'workstation', operations: `42${'0'.repeat(21)}` } })
    expect(r.effects).toMatchObject([{ kind: 'goal', targetId: 'workstation', level: 280 }, { kind: 'steps', sourceId: 'computer.3', insights: 12 }])
    expect(BigInt(present(r.state).rates.operationsMilli)).toBe(BigInt(D.present(s).rates.operationsMilli) * 280n)
  })
  // @spec ECO-MOVE-026
  test('a stage stays reached, with every step up to its first', () => {
    // 1.5 × 10^20 times 200 is less than Workstation asks for now.
    const s = old('workstation'), r = play([wait(1)], { state: s })
    expect(BigInt(r.state.operations) < BigInt(goalOf('workstation').operations)).toBe(true)
    expect(r.state.unlocks.map(u => u.feature)).toEqual(names.slice(0, 6))
    expect(r.state).toMatchObject({ steps: 12, insights: 14, goal: goalOf('server') })
    expect(steps()[11]!.id).toBe('workstation.1')
  })
  // @spec ECO-MOVE-027
  test('a stage that rule 3 never had is no goal of an old save, but it is the next one', () => {
    const c = edited(c => { c.catalogId = 'machines.4'; c.stages.push({ feature: 'dataCenter', operations: `1${'0'.repeat(60)}`, speed: 2, prices: 2, insights: 3, steps: [] }) })
    const end = play([], { state: old('supercomputer'), catalog: c }), before = play([], { state: old('server'), catalog: c })
    expect(end.effects).toMatchObject([{ kind: 'goal', targetId: 'supercomputer', level: 10_000 }, { kind: 'steps' }])
    expect(end.state.goal).toEqual({ feature: 'dataCenter', operations: `1${'0'.repeat(60)}` })
    expect(before.state.goal).toEqual(goalOf('supercomputer'))
    const first = after([], { state: at2('adder'), catalog: c })
    expect(first.goal).toEqual(goalOf('processor'))
    expect(first.unlocks.map(u => u.feature)).toEqual(names.slice(0, 3))
  })
  // @spec CAT-MIG-019, CAT-MIG-020, CAT-MIG-021
  test('between two rule 4 lists a save keeps its factors, skills and settings, and a later stage brings the new ones', () => {
    const c = edited(c => { c.catalogId = 'machines.4'; for (const s of c.stages) if (['register', 'processor'].includes(s.feature)) [s.speed, s.prices] = [500, 300] })
    const s = at('adder', { cycles: '700', operations: String(BigInt(goalOf('processor').operations) - 1n), steps: 5, insights: 3, skills: knows('dense'), orders: { ...allOrders, reserveBps: 100 }, rebuild: true })
    expect(after([], { state: s, catalog: c })).toEqual(s)
    const next = after([wait(1)], { state: s, catalog: c })
    expect(next).toMatchObject({ speed: String(BigInt(s.speed) * 500n), priceLevel: String(BigInt(s.priceLevel) * 300n), skills: s.skills, orders: s.orders, unlocks: [...s.unlocks, reached('processor', 1, 'machines.4')] })
    expect(BigInt(next.cycles)).toBe((700n + BigInt(present(s).rates.cyclesMilli) / 1000n) * 300n)
  })
})

// Machines at every stage from one on, balanced and lopsided, bare and with nearly everything, skills included.
describe('every purchase adds something under rule 4', () => {
  const machines = (from: string | undefined, c: SkillsCatalog = skills) => names.slice(from ? names.indexOf(from) : 0).flatMap(name => [[1, 1, 1], [10 ** 11, 1, 1], [300, 200, 250]].flatMap(([cores, memory, supplies]) => [false, true].map(full => {
    const open = <T extends { from?: string }>(all: T[]) => full ? all.filter(x => !x.from || names.indexOf(x.from) <= names.indexOf(name)) : []
    return at(name, {
      ...much, cycles: rich, cores: cores!, memory: memory!, supplies: names.indexOf(name) >= 2 ? supplies! : 0, upgrades: open(c.upgrades).map(u => own(u.item, u.limit - 1)), designs: built(...open(c.designs).map(d => d.item)), research: open(c.research).map(p => done(p.feature, Math.min(p.limit, 60) - 1)),
      skills: full && names.indexOf(name) >= 2 ? knows(...c.tree.flatMap(b => b.places.map(p => p.at(-1)!.item))) : []
    })
  })))
  // @spec ECO-GAIN-014
  test.each([...skills.parts.map(p => [p.item, p.item] as const), ...skills.upgrades.map(u => [u.item, u.raises] as const), ...skills.designs.map(d => [d.item, d.raises] as const), ...skills.research.map(p => [p.feature, p.raises] as const)])('one more of %s improves %s', (item, raises) => {
    const entry = [...skills.parts, ...skills.upgrades, ...skills.designs].find(x => x.item === item), study = skills.research.find(p => p.feature === item), need = Object.fromEntries((entry && 'needs' in entry ? entry.needs : []).map(n => [n.item, n.count]))
    for (const s of machines((entry ?? study)!.from).map(s => ({ ...s, cores: Math.max(s.cores, need.core ?? 0), memory: Math.max(s.memory, need.memory ?? 0), supplies: Math.max(s.supplies, need.supply ?? 0), designs: s.designs.filter(d => d.item !== item) }))) {
      const q = study ? offered(s, { kind: 'startResearch', item }) : buying(s, item), higher = (pick: (o: typeof q.present) => string | number) => BigInt(pick(q)) > BigInt(pick(q.present)), better = {
        operations: higher(o => o.rates.operationsMilli), cycles: higher(o => o.rates.cyclesMilli), away: higher(o => o.away.rates.operationsMilli) && higher(o => o.away.rates.cyclesMilli), awaySeconds: higher(o => o.away.seconds),
        overclock: higher(o => o.overclock.opsBps) && higher(o => o.overclock.cyclesBps), overclockSeconds: higher(o => o.overclock.seconds), overclockLength: higher(o => o.overclock.seconds), partPrices: q.partPrices < q.present.partPrices, researchTime: q.researchTime < q.present.researchTime
      } as Record<string, boolean>
      expect(raises in better ? better[raises] : raises === 'levels' ? Object.values(better).some(Boolean) || !s.upgrades.length : better.operations && better.cycles, `${item} at ${s.unlocks.length} stages, ${s.cores} ${s.memory} ${s.supplies}, ${s.skills.length} skills`).toBe(true)
    }
  })
})

// The engine's general promises hold for rule 4 as well.
describe('calls under rule 4', () => {
  // @spec ECO-CON-010
  test.each([['speed', '0'], ['cores', 0], ['cyclesRemainder', 1000]])('a state with an impossible %s is refused', (field, value) => {
    expect(attempt([wait(0)], { state: at('register') })).toMatchObject({ result: 'complete' })
    expect(attempt([wait(0)], { state: at('register', { [field]: value }) })).toEqual(fault('invalidState'))
  })
  // @spec ECO-TIME-007
  test.skipIf(beyondOracle)('a quiet year with automation takes few steps', () => {
    const r = play([gone(365 * 86_400)], { state: at('supercomputer', { ...much, skills: knows('orders', 'autoclock'), plan: { order: ['parallelism'], ceiling: '1' } }) })
    expect(r.incomeIntervals).toBeLessThanOrEqual(12)
  })
  // @spec ECO-AUTO-020
  test('a plan can still be turned off, and unknown decisions are refused', () => {
    const s = at('server', { ...much, plan: { order: ['parallelism'], ceiling: '1' } }), events: SkillsEvent[] = [planOff()]
    expect(after(events, { state: s })).not.toHaveProperty('plan')
    expect(attempt([act({ kind: 'dream' } as never)], { state: s })).toEqual(fault('malformed'))
  })
})
