import { describe, expect, test } from 'vitest'
import type { Catalog, Event, State } from '../src/index'
import { active, away, beyondOracle, buy, canonical, evaluate, event, foundation, machine, overclock, quote, repeatOff, repeatOn, research, researcher, run, state, unlocked } from './support'

const job = (level: number, dueTick: number) => ({ startId: `job${level}`, level, dueTick, paid: String(200 * level), bonusBps: 500 })

describe('numbers', () => {
  // @spec ECO-NUM-005
  test('fractions of a unit are carried, never lost or paid early', () => {
    const s = machine({ researchBonusBps: 500, opsRemainder: 700, cyclesRemainder: 999 }) // 8.4 per second
    expect(state([active(1)], { state: s })).toMatchObject({ operations: '9', opsRemainder: 100, cycles: '109', cyclesRemainder: 399 })
    expect(state([active(10)], { state: s })).toMatchObject({ operations: '84', opsRemainder: 700, cycles: '184', cyclesRemainder: 999 })
  })
  // @spec ECO-NUM-006
  test('a purchase takes whole Cycles and leaves the fraction alone', () => {
    expect(state([buy('core', '40')], { state: machine({ cycles: '40', cyclesRemainder: 999 }) })).toMatchObject({ cycles: '0', cyclesRemainder: 999 })
  })
  // @spec ECO-NUM-007
  test('bonuses add within a category, multiply across categories and round down once', () => {
    // 8,000 milli × 1.0333 × 3 = 24,799.2. Rounding the bonus first would give 24,798.
    const q = quote(machine({ researchBonusBps: 333 }), { kind: 'overclock' })
    expect(q).toMatchObject({ rates: { operationsMilli: '24799', cyclesMilli: '16532' } })
  })
})

describe('time and order', () => {
  // @spec ECO-TIME-001
  test('time is whole seconds from creation and never moves back', () => {
    expect(state([active(5), away(7)]).tick).toBe(12)
    expect(evaluate([{ ...active(0), deltaSeconds: -1 }])).toMatchObject({ result: 'fault' })
  })
  // @spec ECO-TIME-002
  test('everything due on one second happens in the documented order', () => {
    const s = researcher({
      tick: 10, cycles: '392', operations: '9992', cores: 1, repeatCeiling: '1000', boost: { startId: 'b', endTick: 11, cyclesFactor: 1, opsFactor: 1 },
      job: job(1, 11), researchLevel: 0
    })
    const r = run([{ ...overclock(1), eventId: 'tap' }], { state: s })
    // Income first (400 Cycles, 10,000 Operations), then expiry, job, milestone, automation and finally the tap.
    expect(r.effects.map(e => [e.kind, e.targetId])).toEqual([['boostEnded', 'overclock'], ['jobFinished', 'parallelism'], ['unlock', 'register'], ['jobStarted', 'parallelism'], ['boostStarted', 'overclock']])
    expect(r.state.cycles).toBe('0')
  })
  // @spec ECO-TIME-004
  test('taps on one second are applied in journal order', () => {
    const s = machine({ cycles: '70' })
    expect(run([buy('memory', '30'), buy('core', '40')], { state: s }).effects.map(e => e.targetId)).toEqual(['memory', 'core'])
    expect(evaluate([buy('core', '40'), buy('core', '160'), buy('memory', '30')], { state: s })).toEqual({ result: 'reject', index: 1, reason: 'insufficientCycles' })
  })
  // @spec ECO-TIME-005
  test('a boost or finished job changes the rate only after its second', () => {
    expect(state([overclock(), active(10)]).operations).toBe('240')
    expect(state([overclock(), active(11)]).operations).toBe('248')
    const s = researcher({ cycles: '0', job: job(1, 10) })
    expect(state([active(10)], { state: s })).toMatchObject({ operations: '1080', opsRemainder: 0 })
    expect(state([active(11)], { state: s })).toMatchObject({ operations: '1088', opsRemainder: 400 })
  })
  // @spec ECO-TIME-006
  test('stopping exactly on a busy second does not repeat what happened there', () => {
    const s = researcher({ cycles: '0', operations: '9920', job: job(1, 10) })
    const first = run([active(10)], { state: s }), again = run([active(0), active(0)], { state: first.state })
    expect(first.effects.map(e => e.kind)).toEqual(['jobFinished', 'unlock'])
    expect(again.effects).toEqual([])
    expect(canonical(again.state)).toBe(canonical(first.state))
  })
  // @spec ECO-TIME-007, ECO-PERF-003
  test.skipIf(beyondOracle)('a quiet year takes one step per rate, milestone and cap', () => {
    const year = 365 * 86_400, quiet = run([active(year)], { state: machine({ operations: '10000', unlocks: ['parallelism', 'logicGate', 'register'].map(f => unlocked(f)) }) })
    expect(quiet.incomeIntervals).toBe(1)
    expect(quiet.state.operations).toBe(String(10000 + 8 * year))
    const fresh = run([away(year)])
    expect(fresh.incomeIntervals).toBeLessThanOrEqual(4) // two crossings, the end of the allowance and the capped tail
    expect(fresh.state).toMatchObject({ tick: year, operations: '57600' })
  })
  // @spec ECO-TIME-008
  test('research repeat over a year always finishes', () => {
    const r = run([away(365 * 86_400)], { state: researcher({ repeatCeiling: '2000' }) })
    expect(r.state).toMatchObject({ researchLevel: 10, tick: 365 * 86_400 })
    const broke = evaluate([away(365 * 86_400)], { state: researcher({ cycles: '0', repeatCeiling: '2000' }), allowance: 3 })
    expect(['complete', 'yield']).toContain(broke.result)
  }, 180_000)
  // @spec ECO-TIME-003
  test('the only slot in the first catalog finishes one job per second', () => {
    const r = run([active(180)], { state: researcher({ cycles: '1000', job: job(1, 180) }) })
    expect(r.effects.filter(e => e.kind === 'jobFinished').map(e => [e.sourceId, e.tick])).toEqual([['job1', 180]])
  })
})

describe('milestones', () => {
  // @spec ECO-MILE-001
  test('an unlock is recorded on the second its total is reached, whenever anyone looks', () => {
    const at = (total: number) => state([active(total)]).unlocks.find(u => u.feature === 'logicGate')
    expect(at(124)).toBeUndefined() // 992 Operations
    for (const seconds of [125, 126, 5000]) expect(at(seconds)).toMatchObject({ tick: 125 })
  })
  // @spec ECO-MILE-002
  test('a rate change moves the unlock', () => {
    expect(state([active(100), overclock(), active(100)]).unlocks.find(u => u.feature === 'logicGate')!.tick).toBe(109) // 800 + 24 per second
    expect(state([overclock(), active(200)]).unlocks.find(u => u.feature === 'logicGate')!.tick).toBe(105) // 240 + 8 per second
  })
  // @spec ECO-MILE-003
  test('a threshold already met is recorded immediately, as after a rules change', () => {
    const lower: Catalog = { ...foundation, catalogId: 'foundation.2', milestones: [{ feature: 'logicGate', operations: '500' }, foundation.milestones[1]!] }
    const r = run([active(0)], { state: machine({ tick: 90, operations: '720' }), catalog: lower })
    expect(r.state.unlocks).toEqual([{ feature: 'logicGate', source: 'logicGate', catalogId: 'foundation.2', tick: 90 }])
  })
  // @spec ECO-MILE-004
  test('each unlock is granted once, even if the threshold later rises', () => {
    const once = state([active(2000)]), higher: Catalog = { ...foundation, milestones: [{ feature: 'logicGate', operations: '50000' }, { feature: 'register', operations: '60000' }] }
    const later = state([active(20_000)], { state: once, catalog: higher })
    expect(later.unlocks.map(u => u.feature).sort()).toEqual(['logicGate', 'parallelism', 'register'])
  })
  // @spec ECO-MILE-005, ECO-MILE-007, ECO-MILE-008
  test('unlocks on one second are ordered and name the feature, second and catalog', () => {
    const r = run([active(10)], { state: machine({ operations: '9999' }) })
    // 9,999 already meets 1,000, so research then Logic Gate unlock at once. Register follows one second later.
    expect(r.state.unlocks).toEqual([['parallelism', 0], ['logicGate', 0], ['register', 1]].map(([feature, tick]) => ({ feature, source: feature, catalogId: 'foundation.1', tick })))
    const together: Catalog = { ...foundation, milestones: [{ feature: 'logicGate', operations: '1000' }, { feature: 'register', operations: '1001' }] }
    expect(state([active(125), active(1)], { catalog: together, state: machine({ operations: '1' }) }).unlocks.map(u => u.feature)).toEqual(['parallelism', 'logicGate', 'register'])
  })
})

describe('time away', () => {
  const short: Catalog = { ...foundation, awaySeconds: 60 }
  // @spec ECO-RULE-013
  test('foundation.1 pays for the first two hours of an absence', () => {
    expect(state([away(7200)])).toMatchObject({ operations: '57600', away: { used: 7200, allowance: 7200 } })
    expect(state([away(8 * 3600)])).toMatchObject({ operations: '57600', tick: 28_800 })
  })
  // @spec ECO-AWAY-001
  test('an absence opens on its first away second, even before any play', () => {
    expect(state([active(10)]).away).toBeUndefined()
    expect(state([away(0)]).away).toBeUndefined()
    expect(state([away(1)]).away).toEqual({ used: 1, allowance: 7200 })
  })
  // @spec ECO-AWAY-002
  test('income stops at the allowance', () => {
    expect(state([away(90)], { catalog: short })).toMatchObject({ operations: '480', cycles: '580', tick: 90, away: { used: 60, allowance: 60 } })
  })
  // @spec ECO-AWAY-003
  test('jobs, boosts, cooldowns and paid-for automation continue past the allowance', () => {
    const s = researcher({ cycles: '1000', repeatCeiling: '400', job: job(1, 180), cooldownUntil: 100 })
    const r = run([away(1000)], { state: s, catalog: { ...foundation, awaySeconds: 1 } })
    expect(r.effects.map(e => [e.kind, e.tick])).toEqual([['jobFinished', 180], ['jobStarted', 180], ['jobFinished', 540]])
    expect(evaluate([overclock()], { state: r.state })).toMatchObject({ result: 'complete' })
  })
  // @spec ECO-AWAY-004
  test('wait markers and separate calls do not restart the allowance', () => {
    const first = state([away(40), away(10)], { catalog: short })
    expect(first.away).toEqual({ used: 50, allowance: 60 })
    expect(state([away(500), away(500)], { state: first, catalog: short }).operations).toBe('480')
  })
  // @spec ECO-AWAY-005
  test('active time or a tap ends the absence, and the next one starts fresh', () => {
    expect(state([away(90), active(1), away(90)], { catalog: short }).operations).toBe(String(480 + 8 + 480))
    expect(state([away(90), buy('memory', '30'), away(90)], { catalog: short }).operations).toBe('960')
    expect(state([away(90), active(0), away(90)], { catalog: short }).operations).toBe('480')
  })
  // @spec ECO-AWAY-006
  test.each([10, 100_000])('a new allowance of %i seconds waits for the next absence', awaySeconds => {
    const gone = state([away(40)], { catalog: short }), next: Catalog = { ...foundation, catalogId: 'foundation.2', awaySeconds }
    const back = state([away(50)], { state: gone, catalog: next })
    expect(back).toMatchObject({ operations: '480', away: { used: 60, allowance: 60 } })
    expect(state([active(1), away(1)], { state: back, catalog: next }).away).toEqual({ used: 1, allowance: awaySeconds })
  })
  // @spec ECO-AWAY-007
  test('a season credits all elapsed time', () => {
    const s = state([away(20_000)], { mode: 'season' })
    expect(s.operations).toBe('160000')
    expect(s.away).toBeUndefined()
  })
})

describe('the first machine', () => {
  // @spec ECO-RULE-001
  test('starts with one core, one memory bank and 100 Cycles', () => {
    expect(state([])).toEqual(machine())
  })
  // @spec ECO-RULE-002, ECO-RULE-003
  test.each([[1, 1, 8], [2, 1, 12], [2, 2, 16], [3, 2, 24], [4, 2, 24], [1, 9, 8]])('%i cores and %i memory banks make %i of each per second', (cores, memory, rate) => {
    expect(state([active(1)], { state: machine({ cores, memory, cycles: '0' }) })).toMatchObject({ operations: String(rate), cycles: String(rate) })
  })
  // @spec ECO-RULE-004
  test('names the smaller capacity, or both when equal', () => {
    const limit = (cores: number, memory: number) => (quote(machine({ cores, memory }), { kind: 'overclock' }) as any).limiting
    expect([limit(1, 1), limit(2, 1), limit(3, 2)]).toEqual([['core'], ['memory'], ['core', 'memory']])
  })
  // @spec ECO-RULE-005, ECO-RULE-006
  test.each([[1, '40', '30'], [2, '160', '120'], [10, '4000', '3000'], [999, '39920040', '29940030']])('level %i costs %s for a core and %s for memory', (level, core, memory) => {
    const s = machine({ cores: level, memory: level, cycles: '100000000' })
    expect(quote(s, { kind: 'buy', item: 'core' })).toMatchObject({ price: core })
    expect(quote(s, { kind: 'buy', item: 'memory' })).toMatchObject({ price: memory })
  })
  // @spec ECO-RULE-007
  test('level 1,000 is the last', () => {
    const s = machine({ cores: 999, memory: 999, cycles: '1000000000' })
    const full = state([buy('core', '39920040'), buy('memory', '29940030')], { state: s })
    expect(full).toMatchObject({ cores: 1000, memory: 1000 })
    for (const item of ['core', 'memory'] as const) expect(quote(full, { kind: 'buy', item })).toEqual({ allowed: false, reason: 'maxLevel' })
  })
  // @spec ECO-RULE-008
  test('Overclock is free, triples Operations and doubles Cycles for ten seconds', () => {
    expect(state([overclock(), active(10)])).toMatchObject({ operations: '240', cycles: '260' })
    expect(state([overclock(), active(20)])).toMatchObject({ operations: '320', cycles: '340' })
  })
  // @spec ECO-RULE-009
  test('Overclock can start again after exactly 120 seconds', () => {
    expect(evaluate([overclock(), overclock(119)])).toEqual({ result: 'reject', index: 1, reason: 'cooling' })
    expect(evaluate([overclock(), overclock(120)])).toMatchObject({ result: 'complete' })
  })
  // @spec ECO-RULE-010, ECO-RULE-011
  test('1,000 Operations unlock research and Logic Gate, and 10,000 unlock Register', () => {
    expect(state([active(125)]).unlocks.map(u => u.feature)).toEqual(['parallelism', 'logicGate'])
    expect(state([active(1249)]).unlocks).toHaveLength(2)
    expect(state([active(1250)]).unlocks[2]).toMatchObject({ feature: 'register', tick: 1250 })
  })
  // @spec ECO-RULE-012
  test('the worked history in the design comes out exactly', () => {
    const bought = state([buy('core', '40', 5)])
    expect(bought).toMatchObject({ tick: 5, operations: '40', cycles: '100' })
    const later = state([overclock(), active(15)], { state: bought })
    expect(later).toMatchObject({ tick: 20, operations: '460', cycles: '400', cooldownUntil: 125 })
    expect(state([active(45)], { state: later }).unlocks.find(u => u.feature === 'logicGate')).toMatchObject({ tick: 65 })
    expect(state([away(3600)], { state: later }).unlocks.find(u => u.feature === 'logicGate')).toMatchObject({ tick: 65 })
  })
})

describe('research', () => {
  const start = (level: number): [State, Event] => [researcher({ researchLevel: level - 1, researchBonusBps: 500 * (level - 1) }), { ...research(String(200 * level)), eventId: 'go' }]
  // @spec ECO-RES-001
  test.each([1, 2, 10])('level %i costs 200 and takes 180 seconds per level', level => {
    const [s, go] = start(level)
    expect(state([go], { state: s })).toMatchObject({ cycles: String(100000 - 200 * level), job: { startId: 'go', level, dueTick: 180 * level, paid: String(200 * level), bonusBps: 500 } })
  })
  // @spec CAT-MIG-006
  test('a running job and boost keep what they promised after a rules change', () => {
    const [s, go] = start(1), running = state([go, overclock()], { state: s })
    const next: Catalog = { ...foundation, catalogId: 'foundation.2', research: { ...foundation.research, bonusBps: 100 }, boost: { ...foundation.boost, opsFactor: 1, cyclesFactor: 1 } }
    const second = (catalog: Catalog) => BigInt(state([active(1)], { state: running, catalog }).cycles) - BigInt(running.cycles)
    expect(second(next)).toBe(second(foundation))
    expect(state([active(180)], { state: running, catalog: next })).toMatchObject({ researchLevel: 1, researchBonusBps: 500 })
  })
  // @spec ECO-RES-002
  test('a finished level adds five percent to both rates', () => {
    const [s, go] = start(1), done = state([go, active(180)], { state: s })
    expect(done).toMatchObject({ researchLevel: 1, researchBonusBps: 500 })
    expect(done.job).toBeUndefined()
    expect(quote(done, { kind: 'buy', item: 'memory' })).toMatchObject({ rates: { operationsMilli: '8400', cyclesMilli: '8400' } })
  })
  // @spec ECO-RES-003
  test('one job runs at a time', () => {
    const [s, go] = start(1)
    expect(evaluate([go, research('400', 179)], { state: s })).toEqual({ result: 'reject', index: 1, reason: 'slotBusy' })
    expect(evaluate([go, research('400', 180)], { state: s })).toMatchObject({ result: 'complete' })
  })
  // @spec ECO-RES-004
  test('research needs its unlock and stops at level 10', () => {
    expect(evaluate([research('200')], { state: machine({ cycles: '1000' }) })).toMatchObject({ reason: 'locked' })
    expect(evaluate([research('2200')], { state: researcher({ researchLevel: 10 }) })).toMatchObject({ reason: 'maxLevel' })
  })
  // @spec ECO-RES-012
  test('an automatic start is named after its research and level', () => {
    const r = run([repeatOn('400'), active(600)], { state: researcher() })
    expect(r.effects.filter(e => e.kind === 'jobStarted').map(e => e.sourceId)).toEqual(['repeat.parallelism.1', 'repeat.parallelism.2'])
  })
  // @spec ECO-RES-005
  test('repeat starts the next level when it is affordable and within the ceiling', () => {
    const r = run([repeatOn('400'), active(60)], { state: researcher({ cycles: '0' }) }) // 8 per second reaches 200 at 25
    expect(r.effects).toEqual([{ sourceId: 'repeat.parallelism.1', kind: 'jobStarted', targetId: 'parallelism', tick: 25, ordinal: 0, cyclesDelta: '-200', level: 1 }])
  })
  // @spec ECO-RES-006
  test('the first automatic check is one second after the choice', () => {
    const on = run([repeatOn('200')], { state: researcher() })
    expect(on.state.job).toBeUndefined()
    expect(run([active(5)], { state: on.state }).effects[0]).toMatchObject({ kind: 'jobStarted', tick: 1 })
  })
  // @spec ECO-RES-007
  test('repeat stops at the ceiling and at the last level', () => {
    const r = run([repeatOn('400'), active(5000)], { state: researcher() })
    expect(r.state.researchLevel).toBe(2)
    expect(r.state.job).toBeUndefined()
    expect(run([repeatOn('9999'), active(500)], { state: researcher({ researchLevel: 10 }) }).effects.filter(e => e.kind === 'jobStarted')).toEqual([])
  })
  // @spec ECO-RES-008
  test('turning repeat off keeps the current job', () => {
    const on = state([repeatOn('2000'), active(5)], { state: researcher() })
    const r = run([repeatOff(), active(1000)], { state: on })
    expect(on.job).toMatchObject({ level: 1 })
    expect(r.state).toMatchObject({ researchLevel: 1 })
    expect(r.effects.filter(e => e.kind === 'jobStarted')).toEqual([])
  })
  // @spec ECO-RES-009
  test('waiting for funds reacts to a faster rate', () => {
    const slow = researcher({ cycles: '40', memory: 2, repeatCeiling: '200' })
    expect(run([active(60)], { state: slow }).effects[0]).toMatchObject({ kind: 'jobStarted', tick: 20 })
    const faster = run([buy('core', '40'), active(60)], { state: slow }).effects.find(e => e.kind === 'jobStarted')
    expect(faster).toMatchObject({ tick: 13 }) // 16 per second from zero
  })
  // @spec ECO-RES-010
  test('repeat cannot be turned on before research unlocks', () => {
    expect(evaluate([repeatOn('200')])).toEqual({ result: 'reject', index: 0, reason: 'locked' })
  })
})
