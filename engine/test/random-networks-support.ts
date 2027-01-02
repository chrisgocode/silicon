import { expect } from 'vitest'
import type { DailyKind, DesignsState, MachinesState, NetworkEffect, NetworkPart, NetworkRaises, NetworkSkill, NetworksCatalog, NetworksEvent, NetworksProposal, NetworksState, PassLevel, PassReward, SkillsState, State } from '../src/index'
import { act, inputOf, networks } from './networks-support'
import type { Options } from './networks-support'
import { bytes, canonical, engine, parse, random } from './support'
import { DEEDS, earned } from './networks-reference'
import { referenceEngine } from './reference'

const KINDS: NetworkRaises[] = ['core', 'memory', 'supply', 'link', 'production', 'operations', 'cycles', 'away', 'awaySeconds', 'overclock', 'overclockSeconds', 'overclockLength', 'partPrices', 'researchTime']
const NEW: NetworkRaises[] = ['doublings', 'projects', 'levels', 'labs', 'orders', 'autoOverclock', 'taskSlots', 'taskPay', 'taskWork', 'autoTasks', 'autoTasks']
const PARTS: NetworkPart[] = ['core', 'memory', 'supply', 'link'], TIMES = ['orders', 'autoOverclock'], NUMBERS = ['labs', 'taskSlots', 'autoTasks']
// The same idea as random-skills.test.ts for rule 5. Jobs of a few seconds and small goals make everything happen often.
/** One call from beginning to end. Short jobs that start by themselves can make so many effects that the engine pauses. */
function whole(input: ReturnType<typeof inputOf>) {
  const effects: unknown[] = []; let r = parse<any>(engine.evaluate(bytes(input)))
  while (r.result === 'yield') { effects.push(...r.effects); r = parse<any>(engine.evaluate(bytes({ ...input, continuation: r.continuation }))) }
  // A move turned down after a pause has no effects of its own.
  return effects.length && r.effects ? { ...r, effects: [...effects, ...r.effects] } : r
}
/** What only a skill of rule 10 raises, with the largest bonus that a game gives it. */
const TALL: [NetworkRaises, number][] = [['boosted', 9000], ['companions', 6000], ['freeParts', 25_000], ['freeLevels', 2], ['partyPay', 300], ['firstHour', 9000], ['burn', 5000], ['overclockWork', 2], ['projectLevels', 2], ['orderNow', 1], ['smartOrders', 9000], ['welcome', 1], ['stampPay', 4], ['chosenPay', 12_000], ['alsoTrains', 1],
  ['ownTasks', 2], ['lessonStep', 2], ['lessons', 9000], ['anyFace', 1], ['bothResults', 9000], ['headStart', 2], ['climbSpeed', 9000], ['outpostWork', 2], ['homeLeaders', 9000], ['climbPay', 300], ['dawn', 1200], ['youngLaws', 2], ['worldPlaces', 2], ['weakLaw', 3], ['laws', 9000]]
const GROWERS = ['coolers', 'running', 'challenges', 'tasks', 'mateLevels', 'posts', 'layers', 'universes'] as const
/** What only games of rule 10 show. */
// Free parts come up too rarely to ask for. tree.test.ts looks at them.
const TALLER = ['from version 10', 'gift', 'lessons', 'auto.return', 'placeOrder', 'placeOrder locked', 'placeOrder insufficientCycles', 'another level', 'a stronger Overclock', 'the first hour', 'a doubled job', 'Insights of a star', 'what a list pays more', 'two jobs of their own']
const DAILY = ['from version 11', 'startDaily', 'startDaily locked', 'swapGoal', 'swapGoal locked', 'openPrize', 'openPrize locked', 'goalFinished', 'prize', 'a prize of the week', 'a new day', 'a new week', ...['parts', 'overclocks', 'projects', 'steps', 'spend', 'tasks', 'upgrades', 'operations', 'companions', 'climbs'].map(k => `goal ${k}`)]
const PASS = ['from version 12', 'collectPass', 'collectPass locked', 'passLevel', 'passReward', 'passEnded', 'a reward of the week', 'a medal', 'a reward after the last level', 'Insights of a level']
const XP = ['from version 13', 'several levels at once', 'levels that waited for their step', 'a batch of several', ...DEEDS.map(k => `XP for ${k}`)]
const PERKED = ['perk first', 'perk again', 'perk locked', 'perk maxLevel', 'perk insufficientInsights']
/** Plays every third game, beginning with this one. Each part has a file of its own, so they use several cores. */
export function randomGames(part: number, rule: 5 | 6 | 7 | 8 | 9 | 10 | 11 | 12 | 13 = 5, perked = false) {
  const seen: Record<string, number> = {}, count = (k: string) => { seen[k] = (seen[k] ?? 0) + 1 }
  for (let seed = part; seed <= Number(process.env.GAMES ?? (rule > 10 ? 300 : perked ? 270 : rule > 9 ? 540 : rule > 6 ? 600 : rule === 6 ? 450 : 300)); seed += 3) {
    if (process.env.SEED && seed !== Number(process.env.SEED)) continue
    const p = random(seed * 71_993), up = (n: number) => 1 + p(n), stages = networks.stages.map(s => s.feature).slice(0, 10), opens = () => stages[p(4)]!, pick = <T>(l: readonly T[]) => l[p(l.length)]!
    const seconds = (r: NetworkRaises) => r === 'awaySeconds' || r === 'overclockSeconds', off = (r: NetworkRaises) => r === 'partPrices' || r === 'researchTime', bonus = (r: NetworkRaises, levels: number) => up(seconds(r) ? 60 : off(r) ? Math.floor(8900 / levels) : 9000)
    const power = opens(), goals = stages.map((_, i) => 200 * 6 ** i + p(100))
    const catalog: NetworksCatalog = {
      catalogId: `fuzz.${rule}`, ruleVersion: rule, stateVersion: rule, minimumBuild: 1, startCycles: String(p(900)), awaySeconds: up(200), boost: { duration: up(60), cooldown: 20 + p(40), cyclesFactor: up(3), opsFactor: up(4) },
      parts: networks.parts.map(x => ({ ...x, baseCost: String(up(60)), rate: up(15), limit: String(up(60)), ...(x.item === 'supply' ? { from: power } : x.item === 'link' ? { from: stages[2 + p(4)]! } : {}) })), milestones: [3, 7, 20].map(n => String(n + p(3))),
      upgrades: networks.upgrades.slice(0, 11).map(u => { const raises = (u.item === 'cooler' ? 'awaySeconds' : pick(KINDS)) as NetworksCatalog['upgrades'][number]['raises'], limit = up(5), { compounds: _, ...plain } = u; return { ...plain, raises, from: opens(), baseCost: String(up(900)), growth: 11 + p(20), bonus: bonus(raises, limit), limit, ...(seconds(raises) || off(raises) || p(2) ? {} : { compounds: true as const }) } }),
      designs: networks.designs.slice(0, 8).map((d, i) => {
        const { item, name } = d, step = up(4), one = i === 5 ? 'levels' as const : pick(KINDS), kinds = p(3) || i === 5 ? [one] : [one, pick(KINDS)]
        return { item, name, ...(p(3) ? { from: opens() } : {}), needs: [{ item: pick(PARTS), count: String(up(4)) }], baseCost: String(up(2000)), effects: kinds.map((raises, k) => ({ raises, bonus: bonus(raises, 2), ...(p(3) || k || raises === 'levels' ? {} : { grows: { with: pick([...PARTS, 'research'] as const), every: step, ...(rule > 8 || p(4) || off(raises) ? { most: off(raises) ? up(4400) : up(20_000) } : {}) } }) })) }
      }),
      research: networks.research.map(r => { const raises = pick(KINDS.filter(k => !seconds(k) && k !== 'link')) as NetworksCatalog['research'][number]['raises'], limit = up(4); return { ...r, raises, from: opens(), baseCost: String(up(1500)), costPower: up(2), seconds: up(90), bonusBps: bonus(raises, limit), limit } }), planFrom: opens(),
      stages: stages.map((feature, i) => { const speed = up(6), room = 200 * 6 ** (i + 1) - goals[i]!; return { feature, operations: String(goals[i]), speed, prices: rule > 5 ? 1 : up(speed), insights: p(3), ...(p(4) ? {} : { awaySeconds: up(90) }), steps: Array.from({ length: p(3) }, (_, k) => ({ operations: String(goals[i]! + Math.floor(room * (k + 1) / 4)), insights: up(3) })) } }),
      earlierGoals: stages.slice(0, 8).map((feature, i) => ({ feature, operations: String(Math.max(1, Math.floor(goals[i]! / up(4)))) })),
      tree: networks.tree.slice(p(2), 2 + p(4)).map(({ branch, name, places, after }) => ({ branch, name, places, ...(p(4) ? { after: after! } : {}), ...(p(5) ? {} : { from: `${pick(stages.slice(0, 3))}.1` }) })).map(b => ({
        ...b, places: b.places.map(place => place.map(k => ({
          ...k, cost: up(p(4) ? 9 : 90), effects: Array.from({ length: up(2) }, () => {
            const raises = p(2) ? pick(NEW) : p(4) ? pick(KINDS) : 'researchTime', interval = TIMES.includes(raises)
            if (interval || NUMBERS.includes(raises)) return { raises, bonus: interval ? up(90) : up(2) }
            return { raises, bonus: off(raises) ? up(4000) : bonus(raises, 1), ...(p(3) ? {} : { grows: { with: pick([...PARTS, 'research', 'designs', 'skills'] as const), every: 1, ...(rule > 8 || p(4) || off(raises) ? { most: off(raises) ? up(8900) : up(20_000) } : {}) } }) }
          })
        }))) })),
      tasks: { from: stages[p(4)]!, overclock: up(3), lengths: (['short', 'medium', 'long'] as const).map((length, i) => ({ length, seconds: up(20) + 40 * i, cyclesBps: up(9000), labBps: up(20_000) })), kinds: networks.tasks.kinds.map(k => ({ ...k, pays: pick(['cycles', 'labTime'] as const), insights: p(4) })) },
      challenges: ['firstThought', 'second', 'third'].slice(0, up(3)).map((item, i) => ({ item, name: item, from: stages[p(3) + 2 * i]!, operations: String(up(3000)), taskBps: p(1500) })), breakthroughs: []
    }
    catalog.breakthroughs = [...networks.breakthroughs, { ...networks.breakthroughs[0]!, item: 'late' }].map(b => ({ ...b, from: pick(catalog.challenges).item, effects: Array.from({ length: up(2) }, () => { const raises = p(3) ? pick(KINDS) : pick(['doublings', 'projects', 'levels', 'taskPay', 'taskWork'] as const); return { raises, bonus: off(raises) ? up(4000) : bonus(raises, 1) } }) }))
    if (rule > 6) {
      const names = ['ada', 'bo', 'cy', 'di'].slice(0, up(4)), steps = catalog.stages.slice(0, 6).flatMap(s => [`${s.feature}.1`, ...s.steps.map((_, i) => `${s.feature}.${i + 2}`)])
      const effects = (n: number) => Array.from({ length: up(n) }, (): NetworkEffect => {
        const raises = p(2) ? pick(['overclockLabs', 'ownTask', 'refunds', 'taskPay', 'taskWork'] as const) : pick(KINDS), grows = p(2) && !off(raises) ? { grows: { with: pick(['coolers', 'running', 'newDesigns', 'newSteps', 'research', 'designs', 'core'] as const), every: up(2), ...(rule < 9 && p(3) ? {} : { most: up(9000) }) } } : {}
        return { raises, bonus: off(raises) ? up(900) : up(3000), ...grows }
      })
      const joined = names.slice(1).map((name, i) => ({ item: `${names[i]}-${name}`, companions: [names[i]!, name], results: ['x', 'y'].map(x => ({ item: `${name}-${x}`, name: x, cost: up(p(3) ? 9 : 60), effects: effects(2) })) }))
      catalog.companions = { every: up(9), levelBps: up(3000), kinds: names.map(item => ({ item, name: item, from: pick(steps), effects: effects(2) })), pairs: joined }
      catalog.tasks.lengths.forEach(l => { l.lessons = up(9) }); catalog.tasks.kinds.forEach(k => { if (!p(3)) k.from = pick(stages) }); if (p(4)) catalog.tasks.kinds.push({ ...networks.tasks.kinds[0]!, item: 'own', length: pick(['short', 'medium'] as const), by: pick(names) })
      if (p(2)) catalog.breakthroughs[0]!.effects = [{ raises: 'companions', bonus: up(9000) }]
      if (rule > 7) {
        // Every companion leads with something plain, as a real list does.
        for (const k of catalog.companions.kinds) k.leads = Array.from({ length: up(2) }, () => { const raises = p(2) ? pick(['overclockLabs', 'ownTask', 'refunds', 'taskPay', 'taskWork'] as const) : pick(KINDS.filter(r => !off(r))); return { raises, bonus: up(900) } })
        const climbs = Array.from({ length: up(4) }, (_, i) => up(20) + 9 * i)
        catalog.outposts = { overclockFrom: pick(stages.slice(0, 6)), layersFrom: pick(stages.slice(1, 7)), pushBps: up(10_000), climbs, layer: [up(30), ...climbs.map(n => n + up(30))], places: ['orbit', 'moon', 'sun'].slice(0, up(3)).map(item => ({ item, name: item, from: pick(steps), cost: up(p(4) ? 5 : 50), bonus: up(3000) })) }
        if (p(2)) catalog.breakthroughs[1]!.effects = [{ raises: 'outposts', bonus: up(9000) }, ...(p(2) ? [{ raises: 'production' as const, bonus: up(900) }] : [])]
      }
      if (rule > 8) {
        // Small amounts, so that whole stars are finished within a game.
        const raises = ['production', 'operations', 'cycles', 'away', 'boosted', 'partPrices'] as const, amount = (most: number): [number, number] => [up(most), p(4)]
        catalog.milestonesEvery = up(2)
        for (const part of catalog.parts) part.limit = String(5000 + p(90_000))
        catalog.universes = {
          laws: raises.map((r, i) => ({ item: `law${i}`, name: r, raises: r, bonus: up(3000), heart: 10_000 + p(20_000), ...(p(3) ? {} : { from: pick(steps) }) })), places: Array.from({ length: up(3) }, () => pick(steps.slice(0, 6))), gains: { first: up(3), later: up(3), full: up(5) },
          first: Array.from({ length: 15 + p(6) }, () => amount(900)), stars: Array.from({ length: up(2) }, () => amount(900)), after: [up(9), p(2)], shares: Array.from({ length: 15 }, () => up(20_000))
        }
      }
    }
    if (rule > 9) {
      const steps = catalog.stages.slice(0, 5).flatMap(s => [`${s.feature}.1`, ...s.steps.map((_, i) => `${s.feature}.${i + 2}`)]), all = catalog.stages.flatMap(s => [s, ...s.steps]), deck = [...TALL, ...TALL].map(x => [p(1000), x] as const).sort((a, b) => a[0] - b[0]).map(x => x[1])
      catalog.universes!.insights = { each: up(9), full: up(30) }; catalog.earlierInsights = all.map(x => Math.max(0, x.insights - p(3))); catalog.companions!.every = 20 + up(9)
      if (p(3)) { catalog.boost.duration = up(2400); catalog.boost.cooldown = up(60) }
      // A bonus that is taken off stays below the whole, also with the levels that skills add.
      const extra = (x: { raises: string; limit: number }, now: number) => off(x.raises as NetworkRaises) ? Math.ceil(now * x.limit / (x.limit + 9)) : now
      for (const u of catalog.upgrades) u.bonus = extra(u, u.bonus); for (const r of catalog.research) r.bonusBps = extra(r, r.bonusBps)
      if (!p(3)) { const endless = pick(catalog.research.filter(r => !off(r.raises))); if (endless) endless.limit = 1000 }
      if (p(2)) catalog.tasks.kinds.push({ ...networks.tasks.kinds[1]!, item: 'own2', length: 'short', by: catalog.tasks.kinds.find(k => k.by)?.by ?? pick(catalog.companions!.kinds).item })
      catalog.tree = catalog.tree.map(({ after: _, ...b }) => ({
        ...b, needs: b.places.map((_, i) => i ? [up(i), ...(i > 1 && !p(4) ? [up(i)] : [])].filter((n, k, l) => l.indexOf(n) === k).sort((x, y) => x - y) : []),
        places: b.places.map(place => place.map(k => {
          const [raises, most] = deck.pop() ?? TALL[0]!, other = p(3) > 0, grows = p(3) ? {} : { grows: { with: pick(GROWERS), every: up(2), ...(p(2) ? {} : { most: up(9000) }) } }
          const own = other ? { ...k, effects: [{ raises, bonus: raises === 'stampPay' ? 1 + up(most - 1) : up(most) }, ...(p(3) ? [] : k.effects.slice(0, 1))] } : { ...k, effects: k.effects.map(e => off(e.raises) || TIMES.includes(e.raises) || NUMBERS.includes(e.raises) || e.grows ? e : { ...e, bonus: Math.min(e.bonus, 2000), ...grows }) }
          const levels = place.length === 1 && !p(3) && own.effects.every(e => !e.grows && !off(e.raises) && e.raises !== 'dawn' && e.raises !== 'lessonStep' && !TIMES.includes(e.raises)) ? { levelBps: 10_001 + p(9000) } : {}
          return { ...own, ...levels, ...(p(4) ? {} : { from: pick(steps) }) }
        }))
      }))
      // Free parts come fast, so what grows with parts stays within numbers that a quote can tell.
      for (const e of [...catalog.designs, ...catalog.tree.flatMap(b => b.places.flat())].flatMap(x => x.effects)) if (e.grows && PARTS.includes(e.grows.with as NetworkPart)) e.grows.most ??= 20_000
    }
    const floors = catalog.stages.flatMap(s => [`${s.feature}.1`, ...s.steps.map((_, i) => `${s.feature}.${i + 2}`)])
    if (perked) catalog.perks = {
      each: up(3), free: pick(floors.slice(-4)), kinds: Array.from({ length: up(4) }, (_, i) => ({ item: `perk${i}`, name: 'Perk', cost: up(p(3) ? 4 : 90), from: pick(floors.slice(0, 12)), levelBps: 10_001 + p(9000), ...(p(2) ? {} : { most: up(4) }), effects: [{ raises: pick([...KINDS.filter(k => !off(k)), 'projects', 'companions', 'climbSpeed', 'laws'] as const), bonus: up(3000) }, ...(p(3) ? [] : [{ raises: 'taskPay' as const, bonus: up(3000) }])] }))
    }
    if (rule > 10) {
      // Small amounts, so that days of a few seconds of play finish goals.
      const order = ['parts', 'overclocks', 'projects', 'steps', 'spend', 'tasks', 'upgrades', 'operations', 'companions', 'climbs'].map(k => [p(1000), k as DailyKind] as const).sort((a, b) => a[0] - b[0]).map(x => x[1]), early = floors.slice(0, Math.min(12, floors.length - 1)), at = () => p(early.length)
      catalog.daily = {
        from: early[p(3)]!, goals: up(5), pays: up(600), prizes: Array.from({ length: up(6) }, (_, i) => i).map(i => ({ at: 1 + 2 * i, ...(p(2) ? { seconds: up(9000) } : { steps: up(3) }) })),
        kinds: order.slice(0, 5 + p(6)).map(item => {
          const first = p(3) ? 0 : at(), second = Math.min(floors.length - 1, first + up(8)), timed = item === 'spend' || item === 'operations', amount = (i: number) => ({ from: floors[i]!, ...(timed ? { seconds: up(120) } : { count: up(3) }) })
          return { item, name: item, amounts: [amount(first), ...(p(3) ? [] : [amount(second)])], ...(p(5) ? {} : { until: floors[Math.min(floors.length - 1, second + p(6))]! }) }
        })
      }
    }
    if (rule > 11) {
      const pays = (): PassReward => p(3) ? { seconds: up(9000) } : { steps: up(3) }
      const tracks = Array.from({ length: up(2) }, (_, i) => { const levels: PassLevel[] = Array.from({ length: up(6) }, () => ({ goals: up(2), free: pays() })); if (p(4)) levels[p(4) ? levels.length - 1 : p(levels.length)]!.free = { medal: true }; return { item: `t${i}`, weeks: up(2), levels, extra: { goals: up(2), free: pays() } } })
      catalog.pass = { tracks, seasons: ['copper', 'cobalt', 'jade'].slice(0, up(3)).map(item => ({ item, name: item, color: '808080', light: 'ffffff', track: pick(tracks).item })) }
    }
    if (rule > 12) {
      // The goals stay beside the XP for saves of rule 12.
      const early = floors.slice(0, 9)
      for (const { levels, extra } of catalog.pass!.tracks) for (const l of [...levels, extra]) l.xp = up(25)
      catalog.pass!.from = pick(early)
      catalog.pass!.gains = DEEDS.filter(() => p(8)).map(item => {
        const first = p(3) ? 0 : p(early.length), second = Math.min(floors.length - 1, first + up(8))
        return { item, name: item, xp: up(12), amounts: [{ count: up(3), from: floors[first]! }, ...(p(3) || second === first ? [] : [{ count: up(5), from: floors[second]! }])], ...(p(5) ? {} : { until: floors.at(-1) === floors[second] ? floors[second]! : floors[second + 1]! }) }
      }).sort(() => p(3) - 1).filter(g => g.amounts.every(a => a.from !== g.until))
    }
    const every = catalog.tree.flatMap(b => b.places.flat()); if (seed % 2) catalog.planSkill = every[seed % every.length]!.item
    const o: Options = { catalog, mode: p(8) ? 'solo' : 'season' }, tick = p(50) + (rule > 9 ? 4000 : 0), age = p(rule > 12 ? 50 : rule > 11 ? 40 : rule > 10 ? 30 : rule > 9 ? 20 : rule > 8 ? 14 : rule > 6 ? 11 : 8), fixed = rule > 5 && age > 5, awake = rule > 6 && age > 6, spread = rule > 7 && age > 7, endless = rule > 8 && age > 9, tall = rule > 9 && age > 11, reached = age < 4 ? p(4) : p(6), unlocks = stages.slice(0, reached).map(f => ({ feature: f, source: f, catalogId: 'foundation.1', tick: 0 })), known = catalog.tree.flatMap(b => b.places.slice(0, p(5)).map(pl => pick(pl))).filter(k => !(rule > 9 && age < 12 && 'levelBps' in k))
    const shared = { tick, cycles: String(p(20_000)), operations: String(p(9000)), cyclesRemainder: p(1000), opsRemainder: p(1000), cores: up(9), memory: up(9), cooldownUntil: rule > 9 ? 4000 + p(80) : p(80), unlocks, ...(p(3) ? {} : rule > 9 && p(6) ? { away: { used: 3500 + p(90), allowance: 3600 + p(300) } } : { away: { used: 3, allowance: 3 + p(150) } }) }
    const some = <T extends { item?: string; feature?: string }>(list: T[]) => list.filter(() => !p(3)), job = p(4) ? { job: { startId: 'j', feature: 'parallelism', level: 2, dueTick: tick + up(200), paid: '5', bonusBps: p(500) } } : {}, plan = p(3) ? {} : { plan: { order: ['parallelism'], ceiling: '90' } }
    const built = { speed: String(up(9)), priceLevel: String(up(3)), supplies: p(9), upgrades: some(catalog.upgrades.filter(u => u.item !== 'cooler')).map(u => ({ item: u.item, level: up(6), bonus: p(3000) })), research: some(catalog.research).map(r => ({ feature: r.feature, level: r.feature === 'parallelism' ? 1 : up(5), bonusBps: p(8000) })) }
    const on = p(3) === 0, boost3 = on ? { boost: { startId: 'b', endTick: tick + up(40), cyclesBps: 10_000 + p(30_000), opsBps: 10_000 + p(30_000) } } : {}, designs5 = some(catalog.designs).map(d => ({ item: d.item, bonuses: d.effects.map(f => up(off(f.raises) ? 4400 : 9000)) })), designs3 = designs5.filter(d => !['link'].includes(catalog.designs.find(x => x.item === d.item)!.effects[0]!.raises)).map(d => ({ item: d.item, bonus: d.bonuses[0]! }))
    // What a save of an earlier rule can hold: nothing about links, and nothing that opens later.
    const older = <T extends { upgrades: { item: string }[] }>(s: T): T => ({ ...s, upgrades: s.upgrades.filter(u => catalog.upgrades.find(x => x.item === u.item)!.raises !== 'link') })
    if (age === 0) o.state = { stateVersion: 1, ...shared, researchLevel: 1, researchBonusBps: p(500), ...('job' in job ? { job: (({ feature: _, ...j }) => j)(job.job!) } : {}), ...(p(2) ? { repeatCeiling: '90' } : {}) } as State
    if (age === 1) o.state = older({ stateVersion: 2, ...shared, ...built, ...job, ...plan, coolers: p(4), ...(on ? { boost: { startId: 'b', endTick: tick + up(40), cyclesFactor: up(3), opsFactor: up(3) } } : {}) } as MachinesState)
    if (age === 2) o.state = older({ stateVersion: 3, ...shared, ...built, ...job, ...plan, designs: designs3, ...boost3 } as DesignsState)
    if (age > 2) {
      const jobs_ = p(2) ? pick([0, 1, 2]) : 0
      const goal = stages[reached]!, second = p(3) ? [] : [{ startId: 'k', feature: 'parallelism', level: 3, dueTick: tick + 60 + p(60), paid: '5', bonusBps: p(500) }]
      const four = older({
        stateVersion: 4, ...shared, ...built, ...plan, ...boost3, designs: designs3, jobs: 'job' in job ? [job.job!, ...second] : [], steps: p(4), insights: up(60), rebuild: !p(3), orders: { parts: !!p(4), upgrades: !!p(4), designs: !!p(4), reserveBps: p(9001) }, goal: { feature: goal, operations: String(up(3) * Math.floor(goals[reached]! / 3)) },
        skills: known.map(k => ({ item: k.item, cost: up(3), bonuses: k.effects.map(e => rule > 9 && TALL.some(t => t[0] === e.raises) ? e.bonus : TIMES.includes(e.raises) ? up(90) : NUMBERS.includes(e.raises) ? 1 : up(off(e.raises) ? 4000 : 3000)) }))
      } as SkillsState)
      o.state = four
      if (age > 3) {
        const { cores, memory, supplies, designs: _, upgrades: __, ...kept } = four, kinds = catalog.tasks.kinds.filter(() => !p(3)).slice(0, jobs_)
        const ended = catalog.challenges.slice(0, p(catalog.challenges.length + 1)), next = catalog.challenges[ended.length], size = () => up(90_000) * 100, offered = catalog.breakthroughs.filter(b => ended.some(c => c.item === b.from))
        o.state = {
          ...kept, stateVersion: rule > 12 && age > 28 ? 13 : rule > 11 && age > 20 ? 12 : rule > 10 && age > 15 ? 11 : tall ? 10 : endless ? 9 : spread ? 8 : awake ? 7 : fixed ? 6 : 5, ...(fixed ? { priceLevel: '1' } : {}), cores: String(endless && p(2) ? up(5000) : cores), memory: String(memory), supplies: String(supplies), links: String(endless && p(2) ? up(5000) : p(9)), upgrades: built.upgrades, designs: designs5,
          tasks: { running: kinds.map((k, i) => ({ item: k.item, startId: `t${i}`, seconds: up(90), size: String(size()), done: String(p(100)), pay: String(p(90_000)) })), finished: catalog.tasks.kinds.filter(() => !p(3)).map(k => ({ item: k.item, count: up(3) })), labSeconds: p(3) ? 0 : p(200), auto: !!p(4) },
          challengesDone: ended.map(c => c.item), breakthroughs: offered.slice(0, p(ended.length + 1)).map(b => ({ item: b.item, bonuses: b.effects.map(f => up(off(f.raises) ? 4000 : 3000)) })), ...(next && p(2) ? { challenge: { item: next.item, goal: String(size() * 10), done: String(p(50)) } } : {})
        } as NetworksState
        if (awake) {
          const s = o.state as NetworksState, { kinds: who, pairs } = catalog.companions!
          s.companions = who.filter(() => p(3)).map(k => ({ item: k.item, lessons: p(90) })); s.exchange = !!p(2)
          s.pairs = pairs.filter(x => p(2) && x.companions.every(id => s.companions!.some(m => m.item === id))).map(x => pick(x.results)).map(x => ({ item: x.item, cost: up(3), bonuses: x.effects.map(f => up(off(f.raises) ? 900 : 3000)) }))
          if (spread) {
            const free = s.companions.map(o => o.item)
            s.outposts = catalog.outposts!.places.filter(() => free.length && p(3)).slice(0, free.length).map((x, i) => ({ item: x.item, companion: free[i]!, climbed: p(9), worked: p(9), cost: up(3), bonus: up(3000) }))
            s.spareSeconds = p(3) ? 0 : p(60); s.leaderChange = !!p(2)
            if (s.outposts.length) for (const t of s.tasks.running) if (p(3)) t.push = up(60)
          }
          if (endless) {
            // One star or two at any point of the way, whichever laws are open.
            const u = catalog.universes!, ids = u.laws.map(l => l.item), lines = ids.flatMap((a, i) => ids.slice(i + 1).map((b): [string, string] => [a, b])), full = p(4), sorted = () => [...lines].map(l => [p(1000), l] as const).sort((a, b) => a[0] - b[0]).map(x => x[1])
            const open = p(5) ? Array.from({ length: up(2) }, (_, i) => { const lit = sorted().slice(0, p(4) ? p(15) : 14); return { star: full + i + 1, lit, begun: lit.length } }) : [], ends = open.reduce((n, x) => n + x.begun, 15 * full)
            s.universes = { begun: ends, done: ends, full, laws: ids.filter(() => p(5)).map(item => ({ item, marks: p(30), hearts: 0 })), running: [], stars: open }
            for (const x of open) if (p(2)) { const laws = p(5) ? lines.find(l => !x.lit.some(o => String(o) === String(l)))! : x.lit[0]; if (laws) { x.begun++; s.universes.begun++; const size = 2 + p(900_000); s.universes.running.push({ number: s.universes.begun, star: x.star, laws, size: String(size), done: String(p(size)) }) } }
            for (let i = p(full + 1); i > 0 && s.universes.laws.length; i--) { const law = pick(s.universes.laws); law.hearts++; s.universes.heart = law.item }
            if (!p(4)) s.universes.next = pick(lines)
          }
          if (tall) {
            const rule10 = (item: string) => catalog.tree.flatMap(b => b.places.flat()).find(k => k.item === item)!
            s.skills = s.skills.map(k => { const r = rule10(k.item); return { item: k.item, cost: k.cost, bonuses: r.effects.map(e => TALL.some(t => t[0] === e.raises) ? e.bonus : TIMES.includes(e.raises) ? up(90) : NUMBERS.includes(e.raises) ? 1 : up(off(e.raises) ? 4000 : 3000)), ...(r.levelBps ? { level: up(3) } : {}) } })
            for (const k of catalog.perks?.kinds ?? []) if (!p(3)) s.skills.push({ item: k.item, cost: k.cost + p(9), bonuses: k.effects.map(() => up(6000)), level: up(6) })
            if (s.boost) { s.boost.since = tick - p(2000); if (p(2)) s.boost.endTick = tick + up(900) }
            for (const t of s.tasks.running) if (p(2)) t.chosen = true
            s.paidInsights = { steps: p(3), universes: p(3) }
            if (s.stateVersion > 10) {
              // A day and often a week end soon. Some goals are nearly done.
              const { kinds, prizes, goals } = catalog.daily!, done = p(12), started = p(6) > 0
              s.daily = !started ? { done: 0, goals: [], next: p(kinds.length), prizes: [] } : {
                done, next: p(kinds.length), shift: (70 * 86_400 - tick - up(900) + (p(2) ? 86_400 * p(7) : 0)) % (7 * 86_400), prizes: prizes.filter(x => x.at <= done && !p(3)).map(x => ({ at: x.at, ...(x.seconds ? { cycles: String(up(900_000)) } : { insights: up(9) }) })),
                goals: kinds.filter(() => p(3)).slice(0, goals).map(k => { const need = k.item === 'spend' || k.item === 'operations' ? up(900_000) : up(3) * 1000; return { item: k.item, need: String(need), done: String(p(4) ? 0 : need) } })
              }
              if (s.stateVersion > 11) {
                const { seasons, tracks } = catalog.pass!, now = pick(seasons), { levels, weeks } = tracks.find(t => t.item === now.track)!, finished = started ? p(levels.reduce((a, b) => a + b.goals!, 0) + 3) : 0
                let reached = 0; for (let left = finished; reached < levels.length && left >= levels[reached]!.goals!; reached++) left -= levels[reached]!.goals!
                const number = seasons.length + p(3), badge = levels.findIndex(l => l.free.medal) + 1, held = Array.from({ length: reached }, (_, i) => i + 1).filter(at => at !== badge && !p(3))
                s.pass = {
                  item: now.item, number, goals: finished, ...(started ? { weeks: up(weeks) } : {}), rewards: held.map(at => ({ at, ...(levels[at - 1]!.free.seconds ? { cycles: String(up(900_000)) } : { insights: up(9) }) })),
                  medals: Array.from({ length: number - 1 }, (_, i) => i + 1).filter(() => p(2)).map(n => ({ item: pick(seasons).item, number: n })).concat(badge && reached >= badge ? [{ item: now.item, number }] : []),
                  played: seasons.map(x => x.item).filter(x => x !== now.item && p(2)).sort(() => p(3) - 1)
                }
                if (s.stateVersion > 12) {
                  // The same place in the season, told in XP.
                  const { goals: _, ...rest } = s.pass
                  s.pass = { ...rest, xp: levels.slice(0, reached).reduce((a, b) => a + b.xp!, 0) + p(10), counts: DEEDS.filter(() => !p(4)).map(item => ({ item, done: 1 })) }
                }
                // A machine whose levels are still closed has no reward and no medal of this season.
                if (rule > 12 && floors.indexOf(catalog.pass!.from!) >= s.steps) { s.pass.rewards = []; s.pass.medals = s.pass.medals.filter(m => m.number < number) }
              }
            }
          }
          if (s.companions.length) { for (const t of s.tasks.running) if (p(2)) t.companion = pick(s.companions).item; if (p(2)) s.tasks.favorite = pick(s.companions).item }
        }
      }
      // A finished level that also runs would make no sense.
      if ('job' in job && !built.research.some(r => r.feature === 'parallelism')) (o.state as NetworksState).research.unshift({ feature: 'parallelism', level: 1, bonusBps: 3 })
      const spent = [...(o.state as NetworksState).skills, ...(o.state as NetworksState).pairs ?? [], ...(o.state as NetworksState).outposts ?? []].reduce((n, k) => n + k.cost, 0); (o.state as NetworksState).insights = Math.max(rule > 9 ? 4 : 1, spent + p(rule > 9 ? [60, 12, 2][p(3)]! : 12))
    }
    // Points off are banked too, and a real catalog never lets them reach the whole price.
    if (age) for (const x of [...(o.state as DesignsState).upgrades, ...(o.state as DesignsState).research] as { item?: string; feature?: string; bonus?: number; bonusBps?: number }[]) if (off([...catalog.upgrades, ...catalog.research].find(e => ('item' in e ? e.item : e.feature) === (x.item ?? x.feature))!.raises)) x.item ? x.bonus = p(500) : x.bonusBps = p(500)
    const events: NetworksEvent[] = [], list: NetworkSkill[] = [...catalog.tree.flatMap(b => b.places.flat()), ...catalog.perks?.kinds ?? []]
    let now: NetworksState | undefined
    for (let i = 0; i < 4 + p(20); i++) {
      const items = [...catalog.parts, ...catalog.upgrades, ...catalog.designs].map(x => x.item), projects = catalog.research.map(r => r.feature)
      const gap = p(4) ? p(30) : p(400), activity = p(3) ? 'away' as const : 'active' as const, kind = perked && !p(4) ? 9 : rule > 10 && !p(5) ? 50 : p(rule > 9 ? 48 : rule === 9 ? 45 : rule === 8 ? 33 : rule === 7 ? 27 : 21)
      const before = now?.daily
      const step = whole(inputOf([...events, act({ kind: 'wait' }, gap, activity)], o)); expect(['complete', 'reject'], `seed ${seed} ${step.cause} from ${o.state?.stateVersion}`).toContain(step.result)
      if (step.result !== 'complete') break
      now = step.state as NetworksState
      if (before?.shift !== undefined && now.daily?.shift !== undefined) { const day = (t: number) => Math.floor((t + now!.daily!.shift!) / 86_400); if (day(now.tick) > day(now.tick - gap)) count(day(now.tick) % 7 ? 'a new day' : 'a new week') }
      if (rule > 9) {
        const has = (raises: NetworkRaises) => now!.skills.some(k => list.find(x => x.item === k.item)!.effects.some(e => e.raises === raises))
        if (has('burn') && now.boost && now.tick - now.boost.since! > 600) count('a stronger Overclock'); if (has('firstHour') && now.away && now.away.used > 3600 && now.away.used - gap < 3600) count('the first hour')
        if (now.tasks.running.filter(t => t.item.startsWith('own')).length > 1) count('two jobs of their own'); if (has('stampPay') && (step.effects as { kind: string }[]).some(e => e.kind === 'taskFinished')) count('a doubled job')
      }
      let action: NetworksEvent['action'] = { kind: 'wait' }
      if (kind === 50) {
        if (rule > 11 && p(2)) {
          const call = bytes({ catalog, state: now, action: { kind: 'collectPass' } }), q = parse<any>(engine.quote(call))
          expect(q, `quote ${seed}`).toEqual(parse<any>(referenceEngine.quote(call))); count(q.allowed ? 'collectPass' : `collectPass ${q.reason}`)
          events.push(act({ kind: q.allowed || !p(25) ? 'collectPass' : 'wait' }, gap, activity))
          continue
        }
        const d = now.daily!, asks = p(4), ask: NetworksProposal = d.shift === undefined || !p(12) ? { kind: 'startDaily', number: p(3) ? p(604_801) : p(900) } : asks ? { kind: 'swapGoal', item: pick((d.goals.length && p(6) ? d.goals : catalog.daily!.kinds).map(x => x.item)) } : { kind: 'openPrize', number: d.prizes.length && p(6) ? pick(d.prizes).at : up(9) }
        const call = bytes({ catalog, state: now, action: ask }), q = parse<any>(engine.quote(call))
        expect(q, `quote ${seed}`).toEqual(parse<any>(referenceEngine.quote(call))); count(q.allowed ? ask.kind : `${ask.kind} ${q.reason}`)
        events.push(act(q.allowed || !p(25) ? ask as NetworksEvent['action'] : { kind: 'wait' }, gap, activity))
        continue
      }
      if (kind < 12) {
        // A tree that can stand, from the top of each branch, or now and then one that cannot.
        const wanted = () => rule > 9 && p(4) ? now!.skills.filter(k => !perked || !k.item.startsWith('perk') || p(12)).map(k => { const place = catalog.tree.flatMap(b => b.places).find(pl => pl.some(x => x.item === k.item)); return place ? pick(place).item : k.item }) : p(6) ? catalog.tree.flatMap(b => b.places.slice(0, p(4)).map(pl => pick(pl).item)) : list.filter(() => !p(4)).map(k => k.item)
        const ask: NetworksProposal = kind < 4 ? { kind: 'buy', item: pick(items), levels: String(up(p(3) ? 1 : 9)) } : kind < 5 ? { kind: 'overclock' } : kind < 7 ? { kind: 'startResearch', item: pick(projects) } : kind < 10 ? { kind: 'learn', item: perked && p(3) ? pick(catalog.perks!.kinds).item : pick(p(3) ? catalog.tree.map(b => b.places.find(pl => !pl.some(k => now!.skills.some(x => x.item === k.item))) ?? b.places[0]!) : [list]).map(k => k.item)[p(2)] ?? pick(list).item } : { kind: 'rebuild', skills: wanted() }
        const call = bytes({ catalog, state: now, action: ask }), q = parse<any>(engine.quote(call))
        expect(q, `quote ${seed}`).toEqual(parse<any>(referenceEngine.quote(call)))
        count(q.allowed ? ask.kind : `${ask.kind} ${q.reason}`); if (ask.kind === 'learn' && ask.item.startsWith('perk')) count(`perk ${q.allowed ? now.skills.some(k => k.item === ask.item) ? 'again' : 'first' : q.reason}`)
        if (q.allowed && now.jobs.length && ask.kind !== 'buy' && q.researchTime < q.present.researchTime) count('a skill speeds up a project')
        if (!q.allowed && p(25)) continue
        const wrong = !p(40)
        action = ask.kind === 'overclock' ? ask : ask.kind === 'learn' || ask.kind === 'rebuild' ? { ...ask, quotedInsights: q.allowed && !wrong ? q.insights : p(9) } : { ...ask, quotedCost: q.allowed && !wrong ? q.price : String(p(100)) }
      } else if (kind > 14) {
        const whom = rule > 6 && p(2) ? { companion: pick(catalog.companions!.kinds).item } : {}
        const mine = now.universes, ids = catalog.universes?.laws.map(l => l.item) ?? []
        if (kind > 44) {
          const call = bytes({ catalog, state: now, action: { kind: 'placeOrder' } }), q = parse<any>(engine.quote(call))
          expect(q, `quote ${seed}`).toEqual(parse<any>(referenceEngine.quote(call))); count(q.allowed ? 'placeOrder' : `placeOrder ${q.reason}`)
          if (q.allowed || !p(25)) events.push(act({ kind: 'placeOrder' }, gap, activity)); else events.push(act({ kind: 'wait' }, gap, activity))
          continue
        }
        const laws = kind > 32 ? ((a: string) => [a, pick(ids.filter(b => b !== a))])(pick(ids)) as [string, string] : undefined
        const swapped = rule > 8 && now.exchange === false && !!now.pairs!.length && !!p(2), ask: NetworksProposal = (kind > 42 || swapped) && catalog.companions!.pairs.length ? { kind: 'choosePair', item: pick((now.pairs!.length && p(2) ? catalog.companions!.pairs.find(x => x.results.some(o => now!.pairs!.some(h => h.item === o.item)))! : pick(catalog.companions!.pairs)).results).item } : kind > 40 ? { kind: 'chooseHeart', item: pick(ids) } : kind > 32 ? { kind: 'chooseUniverse', laws: laws!, number: mine!.begun + (p(9) ? 1 : p(3)) } : kind > 26 ? { kind: kind > 29 ? 'leadOutpost' : 'openOutpost', item: pick(catalog.outposts!.places).item, companion: pick(catalog.companions!.kinds).item } : kind > 23 ? { kind: 'choosePair', item: pick(catalog.companions!.pairs.flatMap(x => x.results).concat({ item: 'own' } as never).slice(0, 99)).item } : kind > 20 ? { kind: 'nextTask', item: pick(catalog.tasks.kinds).item, ...whom } : kind < 19 ? { kind: 'startTask', item: pick(catalog.tasks.kinds).item, ...whom } : { kind: 'chooseBreakthrough', item: pick(catalog.breakthroughs).item }
        if (kind === 20 && p(2)) action = { kind: 'setAutoTasks', on: !!p(2) }
        else {
          if (ask.kind === 'choosePair' && ask.item === 'own') continue
        const call = bytes({ catalog, state: now, action: ask }), q = parse<any>(engine.quote(call))
          expect(q, `quote ${seed}`).toEqual(parse<any>(referenceEngine.quote(call)))
          count(q.allowed ? ask.kind : `${ask.kind} ${q.reason}`)
          if (q.allowed || !p(25)) action = (ask.kind === 'choosePair' || ask.kind === 'openOutpost' ? { ...ask, quotedInsights: q.allowed && p(20) ? q.insights : p(9) } : ask) as NetworksEvent['action']
        }
        if (action.kind === 'setAutoTasks' && !now.skills.some(k => list.find(x => x.item === k.item)!.effects.some(e => e.raises === 'autoTasks'))) action = { kind: 'wait' }
      } else if (kind === 12) action = { kind: 'planOn', order: projects.filter(() => p(2)).sort(() => p(3) - 1), ceiling: String(p(3000)) }
      else if (kind === 13) action = { kind: 'planOff' }
      else if (now.skills.some(k => list.find(x => x.item === k.item)!.effects.some(e => e.raises === 'orders'))) action = { kind: 'setOrders', orders: { parts: !!p(3), upgrades: !!p(3), designs: !!p(3), reserveBps: p(9001) } }
      if (action.kind === 'planOn' && !action.order.length) action = { kind: 'planOff' }
      events.push(act(action, gap, activity))
    }
    const input = inputOf(events, o), mine = whole(input), theirs = parse<any>(referenceEngine.evaluate(bytes(input)))
    const wayOf = (season: string) => catalog.pass!.tracks.find(t => t.item === catalog.pass!.seasons.find(x => x.item === season)!.track)!
    for (const k of Object.keys(earned)) { count(k); delete earned[k] }
    count(mine.result); for (const e of mine.effects ?? []) { count(e.kind); if (e.kind === 'goalFinished') count(`goal ${e.targetId}`); if (e.kind === 'prize' && e.sourceId.startsWith('daily.')) count('a prize of the week'); if (e.kind === 'passReward') { if (e.sourceId.startsWith('daily.')) count('a reward of the week'); if (e.insights) count('Insights of a level'); if (e.level > wayOf(e.targetId).levels.length) count('a reward after the last level') } if (e.kind === 'passLevel' && wayOf(e.targetId).levels[e.level - 1]!.free.medal) count('a medal'); if (/^(auto|own)\./.test(e.sourceId)) count(e.sourceId.split('.', 2).join('.')); if (e.kind === 'boostStarted' && e.labSeconds) count('lab time from Overclock'); if (e.push) count(e.outpost ? 'a push' : 'a push that is kept'); if (e.kind === 'outpostStage' && e.level > (catalog.outposts?.climbs.length ?? 0) + 1) count('a later layer'); if (e.kind === 'universeStarted' && e.level > 15) count('a second star'); if (e.kind === 'universeFinished' && e.level < 15 && mine.effects.filter((x: any) => x.kind === 'universeFinished' && String(x.laws) === String(e.laws)).length > 1) count('a line more than once'); if (e.free) count('free parts'); if (e.kind === 'learned' && e.level > 1) count('another level'); if (e.targetId === 'star' && e.kind === 'insights') count('Insights of a star'); if (e.targetId === 'steps' && e.kind === 'insights') count('what a list pays more'); if (e.cyclesBack) count(e.bought ? 'orders with Cycles back' : 'Cycles back') }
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
  // What earlier rules refuse is counted in their own games, and with perks only what perks add.
  const missing = ['complete', 'reject', 'unlock', 'advance', 'grant', 'purchase', 'jobStarted', 'jobFinished', 'boostEnded', 'step', 'steps', rule > 5 ? 'fixedPrices' : 'goal', 'learned', 'rebuilt', 'auto.orders', 'auto.overclock', 'learn locked', 'learn maxLevel', 'learn insufficientInsights', 'rebuild locked', ...(rule > 9 ? [] : ['rebuild insufficientInsights']), 'startResearch slotBusy', ...(rule > 9 ? [] : ['a skill speeds up a project']), 'taskStarted', 'taskFinished', 'insights', 'challengeStarted', 'challengeFinished', 'breakthroughChosen', 'auto.task', 'startTask', 'startTask locked', 'startTask slotBusy', 'chooseBreakthrough', 'chooseBreakthrough locked', 'chooseBreakthrough maxLevel', 'from version 1', 'from version 2', 'from version 3', 'from version 4', 'from version 5', ...(rule > 5 ? ['from version 6'] : []), ...(rule > 9 ? TALLER : []), ...(perked && rule < 11 ? PERKED : []), ...(rule > 12 ? [...PASS, ...XP] : rule > 11 ? PASS : rule > 10 ? DAILY : []), ...(rule > 8 ? ['from version 9', 'chooseUniverse', 'chooseUniverse locked', 'chooseUniverse maxLevel', 'chooseHeart', 'chooseHeart locked', 'universeStarted', 'universeFinished', 'lawFilled', 'starFilled', 'heartChosen', 'a second star', 'a line more than once'] : []), ...(rule > 7 ? ['from version 8', 'openOutpost', 'openOutpost locked', 'openOutpost maxLevel', 'openOutpost insufficientInsights', 'leadOutpost', 'leadOutpost locked', 'leadOutpost maxLevel', 'outpostOpened', 'outpostStage', 'leaderChanged', 'a push', 'a push that is kept', 'a later layer'] : []), ...(rule > 6 ? ['from version 7', 'companionArrived', 'companionLevel', 'pairChosen', 'pairExchanged', 'nextTask', 'nextTask locked', 'own.task', 'choosePair', 'choosePair locked', 'choosePair maxLevel', 'choosePair insufficientInsights', 'lab time from Overclock', 'Cycles back', 'orders with Cycles back'] : [])].filter(k => rule < 10 || !k.includes(' ') || TALLER.includes(k) || PERKED.includes(k) || DAILY.includes(k) || PASS.includes(k) || XP.includes(k)).filter(k => !perked || PERKED.includes(k) || DAILY.includes(k) || PASS.includes(k) || XP.includes(k)).filter(k => !seen[k])
  expect(missing).toEqual([])
}
