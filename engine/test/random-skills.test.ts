import { expect, test } from 'vitest'
import type { DesignsState, MachinesState, Part, Raises, SkillRaises, SkillsCatalog, SkillsProposal, SkillsState, State } from '../src/index'
import { act, inputOf, skills } from './skills-support'
import type { Options, SkillsEvent } from './skills-support'
import { bytes, canonical, engine, parse, random } from './support'
import { referenceEngine } from './reference'

const KINDS: Raises[] = ['core', 'memory', 'supply', 'production', 'operations', 'cycles', 'away', 'awaySeconds', 'overclock', 'overclockSeconds', 'overclockLength', 'partPrices', 'researchTime']
const NEW: SkillRaises[] = ['doublings', 'projects', 'levels', 'labs', 'orders', 'autoOverclock']
// The same idea as random-designs.test.ts for rule 4. Intervals of a few seconds make automation frequent.
// @spec ECO-COMP-001, ECO-COMP-002, ECO-COMP-004, ECO-PLAN-015, ECO-PLAN-016, ECO-PLAN-017, ECO-CON-006, ECO-CON-017, ECO-VER-012, ECO-MOVE-013, ECO-MOVE-019, ECO-AUTO-018, ECO-AUTO-024
test('random games under rule 4 match the calculator, also when paused', () => {
  const seen: Record<string, number> = {}, count = (k: string) => { seen[k] = (seen[k] ?? 0) + 1 }
  for (let seed = 1; seed <= Number(process.env.GAMES ?? 300); seed++) {
    const p = random(seed * 86_453), up = (n: number) => 1 + p(n), stages = skills.stages.map(s => s.feature), opens = () => stages[p(4)]!, pick = <T>(l: readonly T[]) => l[p(l.length)]!
    const seconds = (r: SkillRaises) => r === 'awaySeconds' || r === 'overclockSeconds', off = (r: SkillRaises) => r === 'partPrices' || r === 'researchTime', bonus = (r: SkillRaises, levels: number) => up(seconds(r) ? 60 : off(r) ? Math.floor(8900 / levels) : 9000)
    const power = opens(), goals = stages.map((_, i) => 200 * 6 ** i + p(100))
    const catalog: SkillsCatalog = {
      catalogId: 'fuzz.4', ruleVersion: 4, stateVersion: 4, minimumBuild: 1, startCycles: String(p(900)), awaySeconds: up(200), boost: { duration: up(60), cooldown: 20 + p(40), cyclesFactor: up(3), opsFactor: up(4) },
      parts: skills.parts.map(x => ({ ...x, baseCost: String(up(60)), rate: up(15), limit: up(60), ...(x.item === 'supply' ? { from: power } : {}) })), milestones: [3, 7, 20].map(n => n + p(3)),
      upgrades: skills.upgrades.slice(0, 11).map(u => { const raises = u.item === 'cooler' ? 'awaySeconds' : pick(KINDS), limit = up(5); return { ...u, raises, from: opens(), baseCost: String(up(900)), growth: 11 + p(20), bonus: bonus(raises, limit), limit, ...(seconds(raises) || off(raises) || p(2) ? {} : { compounds: true as const }) } }),
      designs: skills.designs.slice(0, 8).map((d, i) => {
        const raises = i === 5 ? 'levels' as const : pick(KINDS), { from, grows, ...rest } = d, step = up(4)
        return { ...rest, raises, ...(p(3) ? { from: opens() } : {}), needs: [{ item: pick(['core', 'memory', 'supply'] as Part[]), count: up(4) }], baseCost: String(up(2000)), bonus: bonus(raises, 1), ...(p(3) || raises === 'levels' ? {} : { grows: { with: pick(['core', 'memory', 'supply', 'research'] as const), every: step, ...(p(4) || off(raises) ? { most: off(raises) ? up(8900) : up(20_000) } : {}) } }) }
      }),
      research: skills.research.map(r => { const raises = pick(KINDS.filter(k => !seconds(k))), limit = up(4); return { ...r, raises, from: opens(), baseCost: String(up(1500)), costPower: up(2), seconds: up(90), bonusBps: bonus(raises, limit), limit } }), planFrom: opens(),
      stages: stages.map((feature, i) => { const speed = up(6), room = 200 * 6 ** (i + 1) - goals[i]!; return { feature, operations: String(goals[i]), speed, prices: up(speed), insights: p(3), steps: Array.from({ length: p(3) }, (_, k) => ({ operations: String(goals[i]! + Math.floor(room * (k + 1) / 4)), insights: up(3) })) } }),
      earlierGoals: stages.map((feature, i) => ({ feature, operations: String(Math.max(1, Math.floor(goals[i]! / up(4)))) })),
      tree: skills.tree.slice(0, 1 + p(4)).map(b => ({
        ...b, places: b.places.map(place => place.map(k => ({
          ...k, cost: up(9), effects: Array.from({ length: up(2) }, () => {
            const raises = p(2) ? pick(NEW) : pick(KINDS), interval = raises === 'orders' || raises === 'autoOverclock'
            if (interval || raises === 'labs') return { raises, bonus: interval ? up(90) : up(2) }
            return { raises, bonus: off(raises) ? up(4000) : bonus(raises, 1), ...(p(3) ? {} : { grows: { with: pick(['core', 'memory', 'supply', 'research', 'designs', 'skills'] as const), every: 1, ...(p(4) || off(raises) ? { most: off(raises) ? up(8900) : up(20_000) } : {}) } }) }
          })
        }))) }))
    }
    const every = catalog.tree.flatMap(b => b.places.flat()); if (seed % 2) catalog.planSkill = every[seed % every.length]!.item
    const o: Options = { catalog, mode: p(8) ? 'solo' : 'season' }, tick = p(50), reached = p(4), unlocks = stages.slice(0, reached).map(f => ({ feature: f, source: f, catalogId: 'foundation.1', tick: 0 })), known = catalog.tree.flatMap(b => b.places.slice(0, p(5)).map(pl => pick(pl)))
    const shared = { tick, cycles: String(p(20_000)), operations: String(p(9000)), cyclesRemainder: p(1000), opsRemainder: p(1000), cores: up(9), memory: up(9), cooldownUntil: p(80), unlocks, ...(p(3) ? {} : { away: { used: 3, allowance: 3 + p(150) } }) }
    const some = <T extends { item?: string; feature?: string }>(list: T[]) => list.filter(() => !p(3)), job = p(2) ? { job: { startId: 'j', feature: 'parallelism', level: 2, dueTick: tick + up(60), paid: '5', bonusBps: p(500) } } : {}, plan = p(3) ? {} : { plan: { order: ['parallelism'], ceiling: '90' } }
    const built = { speed: String(up(9)), priceLevel: String(up(3)), supplies: p(9), upgrades: some(catalog.upgrades.filter(u => u.item !== 'cooler')).map(u => ({ item: u.item, level: up(6), bonus: p(3000) })), research: some(catalog.research).map(r => ({ feature: r.feature, level: r.feature === 'parallelism' ? 1 : up(5), bonusBps: p(8000) })) }
    const age = p(6), on = p(3) === 0, boost3 = on ? { boost: { startId: 'b', endTick: tick + up(40), cyclesBps: 10_000 + p(30_000), opsBps: 10_000 + p(30_000) } } : {}, designs3 = some(catalog.designs).map(d => ({ item: d.item, bonus: up(off(d.raises) ? 8900 : 9000) }))
    if (age === 0) o.state = { stateVersion: 1, ...shared, researchLevel: 1, researchBonusBps: p(500), ...('job' in job ? { job: (({ feature: _, ...j }) => j)(job.job!) } : {}), ...(p(2) ? { repeatCeiling: '90' } : {}) } as State
    if (age === 1) o.state = { stateVersion: 2, ...shared, ...built, ...job, ...plan, coolers: p(4), ...(on ? { boost: { startId: 'b', endTick: tick + up(40), cyclesFactor: up(3), opsFactor: up(3) } } : {}) } as MachinesState
    if (age === 2) o.state = { stateVersion: 3, ...shared, ...built, ...job, ...plan, designs: designs3, ...boost3 } as DesignsState
    if (age > 2) {
      const goal = stages[reached]!, second = p(3) ? [] : [{ startId: 'k', feature: 'parallelism', level: 3, dueTick: tick + 60 + p(60), paid: '5', bonusBps: p(500) }]
      o.state = {
        stateVersion: 4, ...shared, ...built, ...plan, ...boost3, designs: designs3, jobs: 'job' in job ? [job.job!, ...second] : [], steps: p(4), insights: up(60), rebuild: !p(3), orders: { parts: !!p(4), upgrades: !!p(4), designs: !!p(4), reserveBps: p(9001) }, goal: { feature: goal, operations: String(up(3) * Math.floor(goals[reached]! / 3)) },
        skills: known.map(k => ({ item: k.item, cost: up(3), bonuses: k.effects.map(e => e.raises === 'orders' || e.raises === 'autoOverclock' ? up(90) : e.raises === 'labs' ? 1 : up(off(e.raises) ? 4000 : 3000)) }))
      } as SkillsState
      // A finished level that also runs would make no sense.
      if ('job' in job && !built.research.some(r => r.feature === 'parallelism')) (o.state as SkillsState).research.unshift({ feature: 'parallelism', level: 1, bonusBps: 3 })
      const spent = (o.state as SkillsState).skills.reduce((n, k) => n + k.cost, 0); (o.state as SkillsState).insights = Math.max(1, spent + p(12))
    }
    // Points off are banked too, and a real catalog never lets them reach the whole price.
    if (age) for (const x of [...(o.state as DesignsState).upgrades, ...(o.state as DesignsState).research] as { item?: string; feature?: string; bonus?: number; bonusBps?: number }[]) if (off([...catalog.upgrades, ...catalog.research].find(e => ('item' in e ? e.item : e.feature) === (x.item ?? x.feature))!.raises)) x.item ? x.bonus = p(500) : x.bonusBps = p(500)
    const events: SkillsEvent[] = [], list = catalog.tree.flatMap(b => b.places.flat())
    let now: SkillsState | undefined
    for (let i = 0; i < 4 + p(20); i++) {
      const items = [...catalog.parts, ...catalog.upgrades, ...catalog.designs].map(x => x.item), projects = catalog.research.map(r => r.feature)
      const gap = p(4) ? p(30) : p(400), activity = p(3) ? 'away' as const : 'active' as const, kind = p(15)
      const step = parse<any>(engine.evaluate(bytes(inputOf([...events, act({ kind: 'wait' }, gap, activity)], o)))); expect(['complete', 'reject'], `seed ${seed}`).toContain(step.result)
      if (step.result !== 'complete') break
      now = step.state as SkillsState
      let action: SkillsEvent['action'] = { kind: 'wait' }
      if (kind < 12) {
        // A tree that can stand, from the top of each branch, or now and then one that cannot.
        const wanted = () => p(6) ? catalog.tree.flatMap(b => b.places.slice(0, p(4)).map(pl => pick(pl).item)) : list.filter(() => !p(4)).map(k => k.item)
        const ask: SkillsProposal = kind < 4 ? { kind: 'buy', item: pick(items), levels: up(p(3) ? 1 : 9) } : kind < 5 ? { kind: 'overclock' } : kind < 7 ? { kind: 'startResearch', item: pick(projects) } : kind < 10 ? { kind: 'learn', item: pick(list).item } : { kind: 'rebuild', skills: wanted() }
        const call = bytes({ catalog, state: now, action: ask }), q = parse<any>(engine.quote(call))
        expect(q, `quote ${seed}`).toEqual(parse<any>(referenceEngine.quote(call)))
        count(q.allowed ? ask.kind : `${ask.kind} ${q.reason}`)
        if (q.allowed && now.jobs.length && ask.kind !== 'buy' && q.researchTime < q.present.researchTime) count('a skill speeds up a project')
        if (!q.allowed && p(25)) continue
        const wrong = !p(40)
        action = ask.kind === 'overclock' ? ask : ask.kind === 'learn' || ask.kind === 'rebuild' ? { ...ask, quotedInsights: q.allowed && !wrong ? q.insights : p(9) } : { ...ask, quotedCost: q.allowed && !wrong ? q.price : String(p(100)) }
      } else if (kind === 12) action = { kind: 'planOn', order: projects.filter(() => p(2)).sort(() => p(3) - 1), ceiling: String(p(3000)) }
      else if (kind === 13) action = { kind: 'planOff' }
      else if (now.skills.some(k => list.find(x => x.item === k.item)!.effects.some(e => e.raises === 'orders'))) action = { kind: 'setOrders', orders: { parts: !!p(3), upgrades: !!p(3), designs: !!p(3), reserveBps: p(9001) } }
      if (action.kind === 'planOn' && !action.order.length) action = { kind: 'planOff' }
      events.push(act(action, gap, activity))
    }
    const input = inputOf(events, o), mine = parse<any>(engine.evaluate(bytes(input))), theirs = parse<any>(referenceEngine.evaluate(bytes(input)))
    count(mine.result); for (const e of mine.effects ?? []) { count(e.kind); if (e.sourceId.startsWith('auto.')) count(e.sourceId.split('.', 2).join('.')) }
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
  for (const kind of ['complete', 'reject', 'unlock', 'advance', 'grant', 'purchase', 'jobStarted', 'jobFinished', 'boostEnded', 'step', 'steps', 'goal', 'learned', 'rebuilt', 'auto.orders', 'auto.overclock', 'learn locked', 'learn maxLevel', 'learn insufficientInsights', 'rebuild locked', 'rebuild insufficientInsights', 'startResearch slotBusy', 'a skill speeds up a project', 'from version 1', 'from version 2', 'from version 3', 'from version 4']) expect(seen[kind] ?? 0, kind).toBeGreaterThan(5)
}, 600_000)
