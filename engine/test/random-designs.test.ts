import { expect, test } from 'vitest'
import type { DesignsCatalog, DesignsState, MachinesProposal, MachinesState, Part, Raises, State } from '../src/index'
import { act, designs, inputOf } from './designs-support'
import type { MachinesEvent, Options } from './designs-support'
import { bytes, canonical, engine, parse, random } from './support'
import { referenceEngine } from './reference'

const KINDS: Raises[] = ['core', 'memory', 'supply', 'production', 'operations', 'cycles', 'away', 'awaySeconds', 'overclock', 'overclockSeconds', 'overclockLength', 'partPrices', 'researchTime']
// The same idea as random-rules.test.ts for rule 3. Every entry raises something else in every game, so rare combinations come up too.
// @spec ECO-CON-006, ECO-CON-017, ECO-VER-001, ECO-MOVE-001, ECO-MOVE-008
test('random games under rule 3 match the calculator, also when paused', () => {
  const seen: Record<string, number> = {}, count = (k: string) => { seen[k] = (seen[k] ?? 0) + 1 }
  for (let seed = 1; seed <= Number(process.env.GAMES ?? 400); seed++) {
    const p = random(seed * 104_729), up = (n: number) => 1 + p(n), stages = designs.stages.map(s => s.feature), opens = () => stages[p(4)]!, pick = <T>(l: readonly T[]) => l[p(l.length)]!
    const seconds = (r: Raises) => r === 'awaySeconds' || r === 'overclockSeconds', off = (r: Raises) => r === 'partPrices' || r === 'researchTime', bonus = (r: Raises, levels: number) => up(seconds(r) ? 60 : off(r) ? Math.floor(8900 / levels) : 9000)
    const catalog: DesignsCatalog = {
      catalogId: 'fuzz.3', ruleVersion: 3, stateVersion: 3, minimumBuild: 1, startCycles: String(p(900)), awaySeconds: up(200), boost: { duration: up(60), cooldown: 60 + p(40), cyclesFactor: up(3), opsFactor: up(4) },
      parts: designs.parts.map(x => ({ ...x, baseCost: String(p(60)), rate: up(15), limit: up(60), ...(x.item === 'supply' ? { from: opens() } : {}) })), milestones: [3, 7, 20].map(n => n + p(3)),
      upgrades: designs.upgrades.slice(0, 11).map(u => { const raises = u.item === 'cooler' ? 'awaySeconds' : pick(KINDS), limit = up(5); return { ...u, raises, from: opens(), baseCost: String(p(900)), growth: 11 + p(20), bonus: bonus(raises, limit), limit } }),
      designs: designs.designs.slice(0, 12).map((d, i) => {
        const raises = i === 5 ? 'levels' as const : pick(KINDS), { from, grows, ...rest } = d, step = up(4)
        return { ...rest, raises, ...(p(3) ? { from: opens() } : {}), needs: [{ item: pick(['core', 'memory', 'supply'] as Part[]), count: up(4) }], baseCost: String(p(2000)), bonus: bonus(raises, 1), ...(p(3) || raises === 'levels' ? {} : { grows: { with: pick(['core', 'memory', 'supply', 'research'] as const), every: step, ...(p(4) || off(raises) ? { most: off(raises) ? up(8900) : up(20_000) } : {}) } }) }
      }),
      research: designs.research.map(r => { const raises = pick(KINDS.filter(k => !seconds(k))), limit = up(4); return { ...r, raises, from: opens(), baseCost: String(p(1500)), costPower: up(2), seconds: up(90), bonusBps: bonus(raises, limit), limit } }), planFrom: opens(),
      stages: stages.map((feature, i) => { const speed = up(6); return { feature, operations: String(200 * 6 ** i + p(100)), speed, prices: up(speed) } })
    }
    const o: Options = { catalog, mode: p(6) ? 'solo' : 'season' }, tick = p(50), unlocks = stages.slice(0, p(4)).map(f => ({ feature: f, source: f, catalogId: 'foundation.1', tick: 0 }))
    const shared = { tick, cycles: String(p(20_000)), operations: String(p(9000)), cyclesRemainder: p(1000), opsRemainder: p(1000), cores: up(9), memory: up(9), cooldownUntil: p(80), unlocks, ...(p(3) ? {} : { away: { used: 3, allowance: 3 + p(50) } }) }
    const some = <T extends { item?: string; feature?: string }>(list: T[]) => list.filter(() => !p(3)), job = p(2) ? { job: { startId: 'j', feature: 'parallelism', level: 2, dueTick: tick + up(60), paid: '5', bonusBps: p(500) } } : {}, plan = p(3) ? {} : { plan: { order: ['parallelism'], ceiling: '90' } }
    const built = { speed: String(up(9)), priceLevel: String(up(3)), supplies: p(9), upgrades: some(catalog.upgrades.filter(u => u.item !== 'cooler')).map(u => ({ item: u.item, level: up(6), bonus: p(3000) })), research: some(catalog.research).map(r => ({ feature: r.feature, level: r.feature === 'parallelism' ? 1 : up(5), bonusBps: p(8000) })) }
    const age = p(5), on = p(3) === 0
    if (age === 0) o.state = { stateVersion: 1, ...shared, researchLevel: 1, researchBonusBps: p(500), ...('job' in job ? { job: (({ feature: _, ...j }) => j)(job.job!) } : {}), ...(p(2) ? { repeatCeiling: '90' } : {}) } as State
    if (age === 1) o.state = { stateVersion: 2, ...shared, ...built, ...job, ...plan, coolers: p(4), ...(on ? { boost: { startId: 'b', endTick: tick + up(40), cyclesFactor: up(3), opsFactor: up(3) } } : {}) } as MachinesState
    if (age === 2) o.state = { stateVersion: 3, ...shared, ...built, ...job, ...plan, designs: some(catalog.designs).map(d => ({ item: d.item, bonus: up(off(d.raises) ? 8900 : 9000) })), ...(on ? { boost: { startId: 'b', endTick: tick + up(40), cyclesBps: 10_000 + p(30_000), opsBps: 10_000 + p(30_000) } } : {}) } as DesignsState
    // Points off are banked too, and a real catalog never lets them reach the whole price.
    if (age) for (const x of [...(o.state as DesignsState | undefined)?.upgrades ?? [], ...(o.state as DesignsState | undefined)?.research ?? []] as { item?: string; feature?: string; bonus?: number; bonusBps?: number }[]) if (off([...catalog.upgrades, ...catalog.research].find(e => ('item' in e ? e.item : e.feature) === (x.item ?? x.feature))!.raises)) x.item ? x.bonus = p(500) : x.bonusBps = p(500)
    const events: MachinesEvent[] = []
    let now: DesignsState | undefined
    for (let i = 0; i < 4 + p(24); i++) {
      const items = [...catalog.parts, ...catalog.upgrades, ...catalog.designs].map(x => x.item), projects = catalog.research.map(r => r.feature)
      const gap = p(4) ? p(30) : p(400), activity = p(2) ? 'active' as const : 'away' as const, kind = p(11)
      const step = parse<any>(engine.evaluate(bytes(inputOf([...events, act({ kind: 'wait' }, gap, activity)], o)))); expect(['complete', 'reject'], `seed ${seed}`).toContain(step.result)
      if (step.result !== 'complete') break
      now = step.state as DesignsState
      let action: MachinesEvent['action'] = { kind: 'wait' }
      if (kind < 8) {
        const ask: MachinesProposal = kind < 5 ? { kind: 'buy', item: pick(items), levels: up(p(3) ? 1 : 9) } : kind < 7 ? { kind: 'overclock' } : { kind: 'startResearch', item: pick(projects) }
        const call = bytes({ catalog, state: now, action: ask }), q = parse<any>(engine.quote(call))
        expect(q, `quote ${seed}`).toEqual(parse<any>(referenceEngine.quote(call)))
        count(q.allowed ? ask.kind : q.reason)
        if (q.allowed && now.boost && ask.kind === 'buy' && (q.overclock.seconds > q.present.overclock.seconds || q.overclock.opsBps > q.present.overclock.opsBps)) count('better Overclock while it runs')
        if (q.allowed && now.job && ask.kind === 'buy' && q.researchTime < q.present.researchTime) count('faster project while it runs')
        if (!q.allowed && p(25)) continue
        action = ask.kind === 'overclock' ? ask : { ...ask, quotedCost: q.allowed && p(40) ? q.price : String(p(100)) }
      } else if (kind === 8) action = { kind: 'planOn', order: projects.filter(() => p(2)).sort(() => p(3) - 1), ceiling: String(p(3000)) }
      else if (kind === 9) action = { kind: 'planOff' }
      if (action.kind === 'planOn' && !action.order.length) action = { kind: 'planOff' }
      events.push(act(action, gap, activity))
    }
    const input = inputOf(events, o), mine = parse<any>(engine.evaluate(bytes(input))), theirs = parse<any>(referenceEngine.evaluate(bytes(input)))
    count(mine.result); for (const e of mine.effects ?? []) { count(e.kind); if (catalog.designs.some(d => d.item === e.targetId)) count('design') }
    if (o.state && mine.result === 'complete') count(`from version ${o.state.stateVersion}`)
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
  for (const kind of ['complete', 'reject', 'unlock', 'advance', 'grant', 'purchase', 'design', 'jobStarted', 'jobFinished', 'boostEnded', 'locked', 'maxLevel', 'insufficientCycles', 'better Overclock while it runs', 'faster project while it runs', 'from version 1', 'from version 2', 'from version 3']) expect(seen[kind] ?? 0, kind).toBeGreaterThan(5)
}, 600_000)
