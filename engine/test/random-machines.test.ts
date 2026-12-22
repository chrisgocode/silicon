import { expect, test } from 'vitest'
import type { MachinesCatalog, MachinesProposal, MachinesState } from '../src/index'
import { bytes, canonical, engine, parse, random } from './support'
import { act, inputOf, machines } from './machines-support'
import type { MachinesEvent, Options } from './machines-support'
import { referenceEngine } from './reference'
// The same idea as random-rules.test.ts for rule 2: small numbers make every stage, limit and plan happen within minutes.
// @spec ECO-CON-006, ECO-CON-017, ECO-VER-001
test('random games under rule 2 match the calculator, also when paused', () => {
  const seen: Record<string, number> = {}, count = (k: string) => { seen[k] = (seen[k] ?? 0) + 1 }
  for (let seed = 1; seed <= Number(process.env.GAMES ?? 400); seed++) {
    const p = random(seed * 104_729), up = (n: number) => 1 + p(n), stages = machines.stages.map(s => s.feature), opens = () => stages[p(4)]!
    const catalog: MachinesCatalog = {
      catalogId: 'fuzz.2', ruleVersion: 2, stateVersion: 2, minimumBuild: 1, startCycles: String(p(400)), awaySeconds: up(200), boost: { duration: up(20), cooldown: 20 + p(40), cyclesFactor: up(3), opsFactor: up(4) },
      parts: machines.parts.map(x => ({ ...x, baseCost: String(p(400)), rate: up(15), limit: up(8), ...(x.item === 'supply' ? { from: opens() } : {}) })),
      cooler: { baseCost: String(p(2000)), seconds: up(50), limit: up(4), from: opens() },
      upgrades: machines.upgrades.map(u => ({ ...u, from: opens(), baseCost: String(p(900)), costPower: up(3), bonus: up(u.raises === 'overclock' ? 30 : 4000), limit: up(5) })),
      research: machines.research.map(r => ({ ...r, from: opens(), baseCost: String(p(1500)), costPower: up(2), seconds: up(40), bonusBps: up(4000), limit: up(4) })), planFrom: opens(),
      stages: stages.map((feature, i) => { const speed = up(6); return { feature, operations: String(200 * 5 ** i + p(100)), speed, prices: up(speed) } })
    }
    const o: Options = { catalog, mode: p(6) ? 'solo' : 'season' }
    if (p(3) === 0) o.state = { stateVersion: 1, tick: p(50), cycles: String(p(2000)), operations: String(p(9000)), cyclesRemainder: p(1000), opsRemainder: p(1000), cores: up(4), memory: up(4), cooldownUntil: p(80), researchLevel: 1, researchBonusBps: p(2000), unlocks: stages.slice(0, p(3)).map(f => ({ feature: f, source: f, catalogId: 'foundation.1', tick: 0 })), ...(p(2) ? { job: { startId: 'j', level: 2, dueTick: 50 + p(50), paid: '5', bonusBps: p(900) } } : {}), ...(p(2) ? { repeatCeiling: '90' } : {}) }
    const events: MachinesEvent[] = []
    let now: MachinesState | undefined
    for (let i = 0; i < 2 + p(16); i++) {
      const items = [...catalog.parts, ...catalog.upgrades].map(x => x.item).concat('cooler'), projects = catalog.research.map(r => r.feature), pick = <T>(l: T[]) => l[p(l.length)]!
      const gap = p(3) ? p(40) : p(400), activity = p(2) ? 'active' as const : 'away' as const, kind = p(9)
      const step = parse<any>(engine.evaluate(bytes(inputOf([...events, act({ kind: 'wait' }, gap, activity)], o)))); expect(['complete', 'reject'], `seed ${seed}`).toContain(step.result)
      if (step.result !== 'complete') break
      now = step.state as MachinesState
      let action: MachinesEvent['action'] = { kind: 'wait' }
      if (kind < 5) {
        const ask: MachinesProposal = kind < 4 ? { kind: 'buy', item: pick(items), levels: up(p(3) ? 1 : 4) } : p(2) ? { kind: 'startResearch', item: pick(projects) } : { kind: 'overclock' }
        const call = bytes({ catalog, state: now, action: ask }), q = parse<any>(engine.quote(call))
        expect(q, `quote ${seed}`).toEqual(parse<any>(referenceEngine.quote(call)))
        count(q.allowed ? ask.kind : q.reason)
        if (!q.allowed && p(6)) continue
        action = ask.kind === 'overclock' ? ask : { ...ask, quotedCost: q.allowed && p(15) ? q.price : String(p(100)) }
      } else if (kind === 5) action = { kind: 'planOn', order: projects.filter(() => p(2)).concat().sort(() => p(3) - 1), ceiling: String(p(3000)) }
      else if (kind === 6) action = { kind: 'planOff' }
      if (action.kind === 'planOn' && !action.order.length) action = { kind: 'planOff' }
      events.push(act(action, gap, activity))
    }
    const input = inputOf(events, o), mine = parse<any>(engine.evaluate(bytes(input))), theirs = parse<any>(referenceEngine.evaluate(bytes(input)))
    count(mine.result); for (const e of mine.effects ?? []) count(e.kind)
    delete mine.incomeIntervals; delete theirs.incomeIntervals
    expect(canonical(mine), `seed ${seed}`).toBe(canonical(theirs))
    if (mine.result !== 'complete') continue
    const effects: any[] = []; let continuation: unknown
    for (;;) {
      const small = { ...input, context: { ...input.context, eventAllowance: 1 + (seed % 4) } }, r = parse<any>(engine.evaluate(bytes(continuation ? { ...small, continuation } : small)))
      effects.push(...r.effects)
      if (r.result === 'complete') { expect(canonical({ effects, state: r.state })).toBe(canonical({ effects: mine.effects, state: mine.state })); break }
      continuation = r.continuation
    }
  }
  if (process.env.SHOW) console.log(seen)
  for (const kind of ['complete', 'reject', 'unlock', 'advance', 'grant', 'purchase', 'jobStarted', 'jobFinished', 'boostEnded', 'locked', 'maxLevel', 'insufficientCycles']) expect(seen[kind] ?? 0, kind).toBeGreaterThan(5)
}, 600_000)
