import { expect, test } from 'vitest'
import { bytes, canonical, engine, event, foundation, inputFor, machine, parse, random } from './support'
import { referenceEngine } from './reference'
// Rules nobody would publish reach corners that the foundation rules never do.
// @spec ECO-CON-006, ECO-CON-017
test('random games with random rules match the calculator, also when paused', () => {
  const seen: Record<string, number> = {}
  for (let seed = 1; seed <= Number(process.env.GAMES ?? 400); seed++) {
    const p = random(seed * 7919), big = (n: number) => String(p(n))
    const catalog = p(2) ? foundation : { ...foundation, catalogId: 'fuzz.1', coreRate: p(20), memoryRate: 1 + p(20), coreBase: big(60), memoryBase: big(60), maxLevel: 1 + p(6), awaySeconds: p(200), startCycles: big(500),
      boost: { duration: 1 + p(40), cooldown: p(60), cyclesFactor: p(5), opsFactor: p(5) }, research: { feature: 'parallelism', unlock: big(300), baseCost: big(300), seconds: 1 + p(50), limit: p(6), bonusBps: p(3000) },
      milestones: [{ feature: 'logicGate', operations: big(800) }, { feature: 'register', operations: big(3000) }] }
    const s = p(4) ? undefined : machine({ tick: p(50), cycles: big(2000), operations: big(2000), cyclesRemainder: p(1000), opsRemainder: p(1000), cores: 1 + p(4), memory: 1 + p(4), researchBonusBps: p(2000), cooldownUntil: p(80),
      ...(p(2) ? { boost: { startId: 'b', endTick: p(100), cyclesFactor: p(4), opsFactor: p(4) } } : {}), ...(p(2) ? { job: { startId: 'j', level: 1, dueTick: p(100), paid: '5', bonusBps: p(900) } } : {}), ...(p(2) ? { away: { used: p(50), allowance: 50 } } : {}), ...(p(2) ? { repeatCeiling: big(900) } : {}) })
    const events = []
    for (let i = 0; i < 1 + p(12); i++) {
      const kinds = [{ kind: 'wait' }, { kind: 'wait' }, { kind: 'overclock' }, { kind: 'repeatOff' }, { kind: 'repeatOn', ceiling: big(1500) }, { kind: 'buy', item: p(2) ? 'core' : 'memory' }, { kind: 'startResearch', item: 'parallelism' }] as any[]
      const a = { ...kinds[p(kinds.length)] }, gap = p(3) ? p(60) : p(900)
      if (a.kind === 'buy' || a.kind === 'startResearch') {
        const now = parse<any>(engine.evaluate(bytes(inputFor([...events, event(gap)], { catalog, ...(s ? { state: s } : {}) }))))
        if (now.result !== 'complete') continue
        const q = parse<any>(engine.quote(bytes({ catalog, state: now.state, action: a }))), r = parse<any>(referenceEngine.quote(bytes({ catalog, state: now.state, action: a })))
        expect(q, `quote ${seed}`).toEqual(r)
        a.quotedCost = q.allowed && p(12) ? q.price : big(100)
        if (!q.allowed && p(5)) continue
      }
      events.push(event(gap, a, p(2) ? 'active' : 'away'))
    }
    const o = { catalog, mode: p(5) ? 'solo' as const : 'season' as const, ...(s ? { state: s } : {}) }, input = inputFor(events, o)
    const mine = parse<any>(engine.evaluate(bytes(input))), theirs = parse<any>(referenceEngine.evaluate(bytes(input)))
    seen[mine.result] = (seen[mine.result] ?? 0) + 1
    delete mine.incomeIntervals; delete theirs.incomeIntervals
    expect(canonical(mine), `seed ${seed}`).toBe(canonical(theirs))
    if (mine.result !== 'complete') continue
    // The same input in small pieces.
    const effects: any[] = []; let continuation: any
    for (;;) { const small = { ...input, context: { ...input.context, eventAllowance: 1 + (seed % 4) } }
      const r = parse<any>(engine.evaluate(bytes(continuation ? { ...small, continuation } : small))); effects.push(...r.effects); if (r.result === 'complete') { expect(canonical({ effects, result: 'complete', state: r.state })).toBe(canonical(mine)); break }; expect(r.result).toBe('yield'); continuation = r.continuation }
  }
  for (const kind of ['complete', 'reject']) expect(seen[kind], kind).toBeGreaterThan(10)
}, 600_000)
