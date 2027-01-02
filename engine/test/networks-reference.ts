/**
 * The independent oracle for rule versions 5 to 13. Like the others it advances one second at a time, straight from the economy
 * requirements, and shares no code with the engine. Numbers of parts are big integers here.
 */
import type { Amount, Cause, DailyKind, DailyPrize, NetworkEffect, NetworkPart, NetworkRaises, NetworksAction, NetworkSkill, NetworksCatalog, NetworksEffect, NetworksEvent, NetworksOutput, NetworksProposal, NetworksQuote, NetworksState, PassKind, PassTrack, Reason, SkillsCatalog, SkillsReason, SkillsState } from '../src/contract'
import type { Fail } from './machines-reference'
import { enter } from './skills-reference'

type C = NetworksCatalog
type S = NetworksState
type A = NetworksAction | NetworksProposal
type Part = NetworkPart
type Ratio = [bigint, bigint]
const big = BigInt, ONE = 10_000n, LIMITS = [10n ** 256n, 10n ** 1024n, 10n ** 4096n], limitOf = (c: C) => LIMITS[Math.min(2, Math.max(0, c.ruleVersion - 7))]!
/** ECO-NUM-009: from rule 9 on a machine stops growing at the largest amount. */
/** Lab time: full at the largest whole number from rule 9 on. */
const lab = (c: C, n: bigint, fail: Fail) => { const most = big(Number.MAX_SAFE_INTEGER); if (n > most && c.ruleVersion < 9) fail('numericLimit'); return Number(n > most ? most : n) }
const capped = (c: C, n: bigint) => c.ruleVersion > 8 && n >= limitOf(c) ? limitOf(c) - 1n : n
const times = (a: Ratio, b: Ratio): Ratio => [a[0] * b[0], a[1] * b[1]], floor = ([n, d]: Ratio) => n / d, ceil = ([n, d]: Ratio) => (n + d - 1n) / d
const SECONDS: NetworkRaises[] = ['awaySeconds', 'overclockSeconds'], OFF: NetworkRaises[] = ['partPrices', 'researchTime'], INTERVALS: NetworkRaises[] = ['orders', 'autoOverclock']
const FIELD = { core: 'cores', memory: 'memory', supply: 'supplies', link: 'links' } as const

const has = (s: S, stage?: string) => stage === undefined || s.unlocks.some(u => u.feature === stage)
const count = (s: S, part: Part) => big(s[FIELD[part]])
const finished = (s: S) => s.research.reduce((n, r) => n + r.level, 0)
/** Every skill of the tree, then the perks beside it. */
const planted = (c: C) => c.tree.flatMap(b => b.places.flat()), listed = (c: C): NetworkSkill[] => [...planted(c), ...(c.perks?.kinds ?? [])]
const learnt = (s: S, item: string) => s.skills.find(k => k.item === item)

/** The bonus of something that grows as things stand. `bonus` is that of one step. */
function grown(s: S, c: C, grows: NetworkEffect['grows'], bonus: number, item?: string) {
  if (!grows) return big(bonus)
  // ECO-GROW-001 and -002.
  const g = grows.with, step = big(grows.every), many: Partial<Record<string, () => bigint>> = {
    challenges: () => big(s.challengesDone.length) + step, tasks: () => s.tasks.finished.reduce((n, f) => n + big(f.count), step), mateLevels: () => s.companions!.reduce((n, o) => n + big(rank(s, c, o.lessons)), 0n),
    posts: () => big(s.outposts!.length), layers: () => s.outposts!.reduce((n, o) => n + big(rings(c, o.climbed)), step), universes: () => big(s.universes!.done) + step,
    coolers: () => 1n + c.upgrades.filter(u => u.raises === 'awaySeconds').reduce((n, u) => n + level(s, c, u.item), 0n), running: () => 1n + big(s.jobs.length)
  }
  if (g === 'newDesigns' || g === 'newSteps') throw new Error('only for companions')
  const have = many[g] ? many[g]!() : grows.with === 'research' ? big(finished(s) + 1) : grows.with === 'designs' ? big(s.designs.length + 1) : grows.with === 'skills' ? big(s.skills.filter(k => planted(c).some(p => p.item === k.item)).length + Number(!learnt(s, item!))) : count(s, g as Part)
  const all = have / big(grows.every) * big(bonus)
  return grows.most !== undefined && all > big(grows.most) ? big(grows.most) : all
}
/** The layers that an outpost has finished after so many climbs: the first ends with its last climb. */
const rings = (c: C, climbed: number) => climbed < c.outposts!.climbs.length ? 0 : 1 + Math.floor((climbed - c.outposts!.climbs.length) / c.outposts!.layer.length)
/** What the learned skills give together to one of the words of rule 10. */
const sumOf = (s: S, c: C, raises: NetworkRaises) => c.ruleVersion < 10 ? 0 : listed(c).reduce((n, k) => { const mine = learnt(s, k.item); return n + (mine ? k.effects.reduce((m, e, i) => m + (e.raises === raises ? mine.bonuses[i]! * (mine.level ?? 1) : 0), 0) : 0) }, 0)
/** The skill that pays a gift. */
const giver = (s: S, c: C, raises: NetworkRaises) => listed(c).find(k => learnt(s, k.item) && k.effects.some(e => e.raises === raises))?.item
/** What the learned skills give to one kind of bonus, one entry for each effect and level. */
const taught = (s: S, c: C, raises: NetworkRaises) => listed(c).flatMap(k => { const mine = learnt(s, k.item); return mine ? k.effects.flatMap((e, i) => e.raises === raises ? Array.from({ length: mine.level ?? 1 }, () => grown(s, c, e.grows, mine.bonuses[i]!, k.item)) : []) : [] })
/** What the chosen Breakthroughs give to one kind of bonus. */
const broken = (s: S, c: C, raises: NetworkRaises) => c.breakthroughs.flatMap(b => { const mine = s.breakthroughs.find(o => o.item === b.item); return mine ? b.effects.flatMap((e, i) => e.raises === raises ? [rising(s, c, e, big(mine.bonuses[i]!))] : []) : [] })
/** The first stage that brings a companion. Designs and steps from there on are new. */
const dawn = (c: C) => c.stages.findIndex(x => c.companions!.kinds.some(k => k.from.startsWith(`${x.feature}.`)))
/** ECO-MATE-005: what a bonus of companions, pairs and Breakthroughs becomes with everything that it grows with. */
function rising(s: S, c: C, { grows }: NetworkEffect, bonus: bigint): bigint {
  if (!grows) return bonus
  const late = c.stages.slice(dawn(c) < 0 ? 0 : dawn(c)).map(x => x.feature), all: Partial<Record<string, () => number>> = {
    coolers: () => 1 + c.upgrades.filter(u => u.raises === 'awaySeconds').reduce((n, u) => n + (s.upgrades.find(o => o.item === u.item)?.level ?? 0), 0), running: () => 1 + s.jobs.length,
    newDesigns: () => 1 + s.designs.filter(o => late.includes(c.designs.find(d => d.item === o.item)!.from ?? '')).length, newSteps: () => Math.max(1, ladder(c).slice(0, s.steps).filter(x => late.includes(x.stage)).length)
  }
  const have = all[grows.with]?.()
  if (have === undefined) return grown(s, c, grows, Number(bonus))
  const value = big(Math.floor(have / grows.every)) * bonus
  return grows.most !== undefined && value > big(grows.most) ? big(grows.most) : value
}
/** ECO-LESSON-002: the largest level whose lessons are there. */
const gap = (s: S, c: C) => c.companions!.every - sumOf(s, c, 'lessonStep'), rank = (s: S, c: C, lessons: number) => { let l = 1; while (gap(s, c) * l * (l + 1) / 2 <= lessons) l++; return l }
/** The points of every effect of a companion with so many lessons. */
const points = (s: S, c: C, item: string, lessons: number) => c.companions!.kinds.find(k => k.item === item)!.effects.map(e => {
  const own = big(e.bonus) * (ONE + big(c.companions!.levelBps) * big(rank(s, c, lessons) - 1)) / ONE
  return rising(s, c, e, floor(times([own, 1n], factor(s, c, 'companions'))))
})
/** ECO-STAMP-009: what the results that were not chosen still give. */
const unchosen = (s: S, c: C, raises: NetworkRaises): bigint[] => { const share = raises === 'bothResults' ? 0 : sumOf(s, c, 'bothResults'); return !share ? [] : c.companions!.pairs.flatMap(p => p.results.some(x => s.pairs!.some(o => o.item === x.item)) ? p.results.filter(x => !s.pairs!.some(o => o.item === x.item)).flatMap(x => x.effects.filter(e => e.raises === raises).map(e => rising(s, c, e, big(e.bonus) * big(share) / ONE))) : []) }
/** What companions that are there and results of pairs give to one kind of bonus. */
const mates = (s: S, c: C, raises: NetworkRaises): bigint[] => !c.companions || raises === 'companions' ? [] : [
  ...unchosen(s, c, raises),
  ...c.companions.pairs.flatMap(p => p.results).flatMap(x => { const mine = s.pairs!.find(o => o.item === x.item); return mine ? x.effects.flatMap((e, i) => e.raises === raises ? [rising(s, c, e, big(mine.bonuses[i]!))] : []) : [] }),
  ...c.companions.kinds.flatMap(k => { const mine = s.companions!.find(o => o.item === k.item); return mine && k.effects.some(e => e.raises === raises) ? points(s, c, k.item, mine.lessons).filter((_, i) => k.effects[i]!.raises === raises) : [] })
]
/** ECO-POST-010: what leaders give to one kind of bonus. */
const leaders = (s: S, c: C, raises: NetworkRaises): bigint[] => [...athome(s, c, raises), ...(s.outposts ?? []).flatMap(o => c.companions!.kinds.find(k => k.item === o.companion)!.leads!.filter(e => e.raises === raises).map(e => big(e.bonus) * big(o.climbed + 1)))]
/** ECO-CLIMB-005: what those without an outpost give. */
function athome(s: S, c: C, raises: NetworkRaises): bigint[] {
  const share = raises === 'homeLeaders' || !s.outposts?.length ? 0 : sumOf(s, c, 'homeLeaders')
  if (!share) return []
  const stages = Math.floor(s.outposts!.reduce((n, o) => n + o.climbed + 1, 0) / s.outposts!.length)
  return s.companions!.filter(k => !s.outposts!.some(o => o.companion === k.item)).flatMap(k => c.companions!.kinds.find(x => x.item === k.item)!.leads!.filter(e => e.raises === raises).map(e => big(e.bonus) * big(stages) * big(share) / ONE))
}
type Post = NonNullable<S['outposts']>[number]
/** ECO-POST-009: the factor of an outpost in millionths. */
function outward(s: S, c: C, o: Post): bigint {
  const share = floor(times([big(o.bonus), 1n], factor(s, c, 'outposts')))
  let all: Ratio = [1_000_000n, 1n], late = 0n
  for (let stage = 1; stage <= o.climbed + 1; stage++) if (stage <= c.outposts!.climbs.length + 1) all = times(all, [ONE + share, ONE]); else late++
  return floor(times(all, [ONE + share * late, ONE]))
}
/** ECO-CLIMB-003. */
const faster = (s: S, c: C, seconds: number) => Math.ceil(seconds * 10_000 / (10_000 + sumOf(s, c, 'climbSpeed')))
/** The seconds until the next climb, or none for an outpost that has finished for now. */
const due = (s: S, c: C, o: Post) => { const { climbs, layer, layersFrom } = c.outposts!; const need = o.climbed < climbs.length ? climbs[o.climbed] : has(s, layersFrom) ? layer[(o.climbed - climbs.length) % layer.length] : undefined; return need && faster(s, c, need) }
/** ECO-POST-013: the outpost that a job of this companion would push. */
function pushTo(s: S, c: C, companion?: string) {
  const all = (s.outposts ?? []).filter(o => due(s, c, o) !== undefined), least = Math.min(...all.map(o => o.climbed))
  return all.find(o => o.companion === companion) ?? all.find(o => o.climbed === least)
}
/** ECO-POST-022, by trying one second after the other. */
function soonest(s: S, c: C, o: Post) {
  const need = due(s, c, o)
  if (need === undefined) return undefined
  const rate = work(s, c, false), pushes = s.tasks.running.filter(t => t.push !== undefined && pushTo(s, c, t.companion) === o).map(t => {
    const least = ceil([big(t.size), big(t.seconds)]), left = big(t.size) - big(t.done)
    return { end: left > 0n ? Number(ceil([left, rate > least ? rate : least])) : 1, push: t.push! }
  })
  for (let t = 1; ; t++) if (o.worked + t + pushes.filter(x => x.end <= t).reduce((n, x) => n + x.push, 0) >= need) return t
}
/** Every owned entry that raises something, with its bonus. */
function owned(s: S, c: C, raises: NetworkRaises): Ratio[] {
  const plain = SECONDS.includes(raises) || OFF.includes(raises), refined = (): Ratio => raises === 'levels' ? [1n, 1n] : factor(s, c, 'levels'), studied = (): Ratio => raises === 'projects' ? [1n, 1n] : factor(s, c, 'projects')
  return [
    ...c.upgrades.filter(u => u.raises === raises).flatMap(u => { const o = s.upgrades.find(o => o.item === u.item), more = raises === 'freeLevels' ? 0 : sumOf(s, c, 'freeLevels'); return more && has(s, u.from) ? [{ bonus: after(u, o?.bonus ?? 0, more) }] : o ? [o] : [] }).map((o): Ratio => plain ? [big(o.bonus), 1n] : times([big(o.bonus), 1n], refined())),
    ...c.designs.flatMap(d => s.designs.filter(o => o.item === d.item).flatMap(o => d.effects.flatMap((e, i): Ratio[] => e.raises === raises ? [[grown(s, c, e.grows, o.bonuses[i]!), 1n]] : []))),
    ...c.research.filter(p => p.raises === raises).flatMap(p => s.research.filter(o => o.feature === p.feature)).map((o): Ratio => OFF.includes(raises) ? [big(o.bonusBps), 1n] : times([big(o.bonusBps), 1n], studied())),
    ...[...taught(s, c, raises), ...broken(s, c, raises), ...mates(s, c, raises), ...leaders(s, c, raises)].map((b): Ratio => [b, 1n])
  ]
}
type Law = NonNullable<C['universes']>['laws'][number]
type Pair = [string, string]
/** ECO-UNI-017. */
const gift = (s: S, c: C, law: Law): Ratio => {
  const mine = s.universes!.laws.find(o => o.item === law.item), n = big(mine?.hearts ?? 0)
  // ECO-DAWN-003 and -007.
  const young = s.universes!.running.filter(w => w.laws.includes(law.item)).length * sumOf(s, c, 'youngLaws')
  return times(times([ONE + big(law.bonus) * big((mine?.marks ?? 0) + young), ONE], [big(law.heart) ** n, ONE ** n]), c.ruleVersion > 9 ? bonuses(s, c, 'laws') : [1n, 1n])
}
/** ECO-UNI-018: what the law for one kind of bonus gives. */
const lawful = (s: S, c: C, raises: Law['raises']): Ratio => { const law = c.universes?.laws.find(l => l.raises === raises); return law && s.universes ? gift(s, c, law) : [1n, 1n] }
const factor = (s: S, c: C, raises: NetworkRaises): Ratio => { const [n, d] = lawful(s, c, raises as Law['raises']); return times(bonuses(s, c, raises), raises === 'partPrices' ? [d, n] : [n, d]) }
/** No list that can be released comes near the whole price. One point of it would stay. */
const left = (n: bigint, d: bigint) => n < (ONE - 1n) * d ? ONE * d - n : d
const bonuses = (s: S, c: C, raises: NetworkRaises): Ratio => owned(s, c, raises).reduce((all, [n, d]) => times(all, [OFF.includes(raises) ? left(n, d) : ONE * d + n, ONE * d]), [1n, 1n] as Ratio)
const seconds = (s: S, c: C, raises: NetworkRaises) => owned(s, c, raises).reduce((sum, [n]) => sum + n, 0n)

const milestones = (s: S, c: C, part: Part) => {
  let n = c.milestones.filter(m => count(s, part) >= big(m)).length
  if (c.milestonesEvery) for (let next = big(c.milestones.at(-1)!) * 10n ** big(c.milestonesEvery); count(s, part) >= next; next *= 10n ** big(c.milestonesEvery)) n++
  return n
}
const contribution = (s: S, c: C, part: Part): Ratio => {
  const [n, d] = factor(s, c, 'doublings'), m = big(milestones(s, c, part))
  return times([count(s, part) * big(c.parts.find(p => p.item === part)!.rate) * (2n * n) ** m, d ** m], factor(s, c, part))
}
const counted = (s: S, c: C) => c.parts.filter(p => has(s, p.from)).map(p => p.item)
const sum = (all: Ratio[]): Ratio => all.reduce(([a, b], [n, d]) => [a * d + n * b, b * d], [0n, 1n] as Ratio)
/** ECO-BURN-002: the points by which a running Overclock has grown. */
const burnt = (s: S, c: C) => s.boost && s.tick < s.boost.endTick && c.ruleVersion > 9 ? [600, 1200, 1800].filter(n => s.tick - s.boost!.since! >= n).length * sumOf(s, c, 'burn') : 0
function rates(s: S, c: C, away: boolean, boosted = true, first = false) {
  const base = times(sum(counted(s, c).map(p => contribution(s, c, p))), [1000n * big(s.speed), 1n]), on = boosted && s.boost && s.tick < s.boost.endTick ? s.boost : { opsBps: 10_000, cyclesBps: 10_000 }
  const posts = (s.outposts ?? []).reduce((all, o) => times(all, [outward(s, c, o), 1_000_000n]), [1n, 1n] as Ratio), driven = boosted && s.boost && s.tick < s.boost.endTick ? times(factor(s, c, 'boosted'), [ONE + big(burnt(s, c)), ONE]) : [1n, 1n] as Ratio, shared = times(times(times(times(times(base, factor(s, c, 'production')), posts), away ? factor(s, c, 'away') : [1n, 1n]), driven), first ? factor(s, c, 'firstHour') : [1n, 1n]), rate = (raises: NetworkRaises, bps: number) => String(capped(c, floor(times(times(shared, factor(s, c, raises)), [big(bps), ONE]))))
  return { operationsMilli: rate('operations', on.opsBps), cyclesMilli: rate('cycles', on.cyclesBps) }
}
const allowance = (s: S, c: C) => c.awaySeconds + Number(seconds(s, c, 'awaySeconds')) + c.stages.filter(x => has(s, x.feature)).reduce((n, x) => n + (x.awaySeconds ?? 0), 0)
const slots = (s: S, c: C) => 1 + Number(taught(s, c, 'labs').reduce((a, b) => a + b, 0n))
/** Normal production, and what a second counts for jobs. */
const normal = (s: S, c: C) => big(rates(s, c, false, false).operationsMilli)
const burning = (s: S, c: C) => s.boost && s.tick < s.boost.endTick ? big(c.tasks.overclock + sumOf(s, c, 'overclockWork')) : 1n
const work = (s: S, c: C, boosted = true) => floor(times([normal(s, c) * (boosted ? burning(s, c) : 1n), 1n], factor(s, c, 'taskWork')))
const working = (s: S, c: C) => 1 + Number(taught(s, c, 'taskSlots').reduce((a, b) => a + b, 0n))
const doneTimes = (s: S, item: string) => s.tasks.finished.find(f => f.item === item)?.count ?? 0
/** One kind of each length: the one done least often of those that do not run. The first in the catalog wins a draw. */
const offers = (s: S, c: C, but?: string) => !has(s, c.tasks.from) ? [] : c.tasks.lengths.flatMap(({ length }) => {
  const free = c.tasks.kinds.filter(k => k.length === length && !k.by && (!k.from || has(s, k.from)) && k.item !== but && !s.tasks.running.some(t => t.item === k.item)), least = Math.min(...free.map(k => doneTimes(s, k.item)))
  return free.filter(k => doneTimes(s, k.item) === least).slice(0, 1)
})
/** ECO-LESSON-004: whom each of these offers trains. */
function faces(s: S, c: C, list: { item: string }[]) {
  const there = c.companions?.kinds.filter(k => s.companions!.some(o => o.item === k.item)).map(k => k.item) ?? [], used = new Set<string>()
  return list.map(({ item }) => {
    if (!there.length) return undefined
    const first = (c.tasks.kinds.findIndex(k => k.item === item) + doneTimes(s, item)) % there.length, order = [...there.slice(first), ...there.slice(0, first)], face = order.find(x => !used.has(x)) ?? order[0]!
    used.add(face)
    return face
  })
}
const faceOf = (s: S, c: C, item: string) => { const list = offers(s, c); return faces(s, c, list)[list.findIndex(k => k.item === item)] }
/** Jobs that use a slot. */
const busy = (s: S, c: C) => s.tasks.running.filter(t => !c.tasks.kinds.find(k => k.item === t.item)!.by).length
const lessonsOf = (s: S, c: C, item: string) => { const plain = c.tasks.lengths.find(l => l.length === c.tasks.kinds.find(k => k.item === item)!.length)!.lessons; return plain === undefined ? undefined : Math.floor(plain * (10_000 + sumOf(s, c, 'lessons')) / 10_000) }
const pairOf = (c: C, result: string) => c.companions!.pairs.find(p => p.results.some(x => x.item === result))!
const heldBy = (s: S, c: C, result: string) => s.pairs!.find(o => pairOf(c, result).results.some(x => x.item === o.item))
const cost6 = (s: S, c: C, result: string) => heldBy(s, c, result) ? 0 : pairOf(c, result).results.find(x => x.item === result)!.cost
/** Insights that pairs and outposts do not hold. */
const unpaired = (s: S) => s.insights - [...s.pairs ?? [], ...s.outposts ?? []].reduce((n, k) => n + k.cost, 0)
/** ECO-MATE-008: what comes back from the price of an upgrade. */
const back = (s: S, c: C, item: string, price: bigint) => !c.companions || !c.upgrades.some(u => u.item === item) ? 0n : price - ceil((([n, d]: Ratio): Ratio => [price * d, n])(factor(s, c, 'refunds')))
/** A job as it would start now, in thousandths. */
function task(s: S, c: C, item: string) {
  const kind = c.tasks.kinds.find(k => k.item === item)!, { seconds, cyclesBps, labBps } = c.tasks.lengths.find(l => l.length === kind.length)!, size = capped(c, big(seconds) * normal(s, c))
  if (kind.pays === 'labTime') return { kind, seconds, size, pay: big(seconds) * 1000n * big(labBps) / ONE }
  return { kind, seconds, size, pay: capped(c, floor(times(alone(s, c), [big(seconds) * big(cyclesBps), ONE]))) }
}
/** What the machine makes alone in a second, with the average of automatic Overclock, in thousandths. */
function alone(s: S, c: C): Ratio {
  const rate = big(rates(s, c, true, false).cyclesMilli), every = interval(s, c, 'autoOverclock'), on = overclock(s, c)
  // Without a skill that starts Overclock by itself nothing is added. An Overclock never covers more than its interval.
  if (!every) return [rate, 1n]
  const covered = Math.min(on.seconds, every), hot = [600, 1200, 1800].reduce((n, at) => n + Math.max(0, covered - at), 0) * sumOf(s, c, 'burn')
  const [n, d] = times(times([big(on.cyclesBps), ONE], factor(s, c, 'boosted')), covered ? [big(covered) * ONE + big(hot), big(covered) * ONE] : [1n, 1n])
  return sum([[rate, 1n], [rate * (n > d ? n - d : 0n) * big(covered), d * big(every)]])
}
/** ECO-GIFT-001. */
const present = (s: S, c: C, raises: NetworkRaises) => capped(c, floor(times(alone(s, c), [big(sumOf(s, c, raises)), 1n])))
/** What a job pays with the bonuses of this moment, in thousandths. Lab time comes in whole seconds. */
function paid(s: S, c: C, kind: C['tasks']['kinds'][number], pay: bigint, chosen = false) {
  const all = times(times(times([pay, 1n], factor(s, c, 'taskPay')), kind.by ? factor(s, c, 'ownTask') : [1n, 1n]), chosen ? [ONE + big(sumOf(s, c, 'chosenPay')), ONE] : [1n, 1n])
  return kind.pays === 'cycles' ? floor(all) : floor(times(all, [1n, 1000n])) * 1000n
}
const interval = (s: S, c: C, kind: 'orders' | 'autoOverclock') => { const all = taught(s, c, kind).map(Number); return all.length ? Math.min(...all) : undefined }
/** What an Overclock would be if it started now. */
const overclock = (s: S, c: C) => {
  const strength = factor(s, c, 'overclock'), bps = (n: number) => Number(floor(times([big(n) * ONE, 1n], strength)))
  return { seconds: Number(floor(times([big(c.boost.duration) + seconds(s, c, 'overclockSeconds'), 1n], factor(s, c, 'overclockLength')))), cyclesBps: bps(c.boost.cyclesFactor), opsBps: bps(c.boost.opsFactor) }
}
export function output(s: S, c: C): NetworksOutput {
  const parts = counted(s, c), each = parts.map(p => contribution(s, c, p)), [n, d] = sum(each), millionths = (raises: NetworkRaises) => Number(floor(times([1_000_000n, 1n], factor(s, c, raises))))
  return {
    rates: rates(s, c, false), shares: parts.map((item, i) => ({ item, bps: Number(each[i]![0] * d * ONE / (each[i]![1] * n)) })),
    away: { rates: rates(s, c, true, false), seconds: allowance(s, c) }, overclock: overclock(s, c), partPrices: millionths('partPrices'), researchTime: millionths('researchTime'),
    growing: c.designs.filter(d => d.effects.some(e => e.grows)).map(d => ({ item: d.item, bonuses: d.effects.map((e, i) => Number(grown(s, c, e.grows, s.designs.find(o => o.item === d.item)?.bonuses[i] ?? e.bonus))) })), labs: slots(s, c),
    growingSkills: listed(c).filter(k => k.effects.some(e => e.grows)).map(k => ({ item: k.item, bonuses: k.effects.map((e, i) => Number(grown(s, c, e.grows, learnt(s, k.item)?.bonuses[i] ?? e.bonus, k.item))) })),
    tasks: { slots: working(s, c), pay: millionths('taskPay'), work: millionths('taskWork') },
    ...(c.companions ? { companions: c.companions.kinds.map(({ item }) => ({ item, bonuses: points(s, c, item, s.companions!.find(o => o.item === item)?.lessons ?? average(s)).map(Number) })) } : {}),
    ...(c.outposts ? { outposts: s.outposts!.map(o => { const seconds = soonest(s, c, o); return { item: o.item, climbed: o.climbed, factor: Number(outward(s, c, o)), points: c.companions!.kinds.find(k => k.item === o.companion)!.leads!.map(e => e.bonus * (o.climbed + 1)), ...(seconds === undefined ? {} : { seconds }) } }) } : {}),
    ...(c.universes ? { universes: sky(s, c) } : {}), ...(c.ruleVersion > 9 && giver(s, c, 'burn') ? { burn: burnt(s, c) } : {})
  }
}
const same = (a: Pair, b: Pair) => a[0] === b[0] && a[1] === b[1], tidy = (c: C, laws: Pair): Pair => c.universes!.laws.map(l => l.item).filter(l => laws.includes(l)) as Pair
/** All pairs of laws that are open, in catalog order. */
const pairsOf = (s: S, c: C) => { const open = c.universes!.laws.filter(l => l.from === undefined || climbed(s, c).includes(l.from)).map(l => l.item); return open.flatMap((a, i) => open.slice(i + 1).map((b): Pair => [a, b])) }
const climbed = (s: S, c: C) => ladder(c).slice(0, s.steps).map(x => `${x.stage}.${x.number}`)
const places = (s: S, c: C) => { const n = c.universes!.places.filter(from => climbed(s, c).includes(from)).length; return n && n + sumOf(s, c, 'worldPlaces') }
/** ECO-UNI-007: the star of the next universe, what is taken there and what is free. */
function sights(s: S, c: C) {
  const u = s.universes!
  if (!places(s, c)) return undefined
  for (const { star, begun, lit } of [...u.stars, { star: u.full + u.stars.length + 1, begun: 0, lit: [] as Pair[] }]) {
    const runs = u.running.filter(w => w.star === star).map(w => w.laws), taken = [...lit, ...runs.filter(r => !lit.some(l => same(l, r)))], free = pairsOf(s, c).filter(p => !taken.some(t => same(t, p)))
    if (free.length || taken.length < 15) return { star, begun, lit, taken, free }
  }
  return undefined
}
const whole = ([n, zeros]: [number, number]) => big(n) * 10n ** big(zeros)
/** ECO-UNI-009 and -010, in thousandths. */
function needs(c: C, star: number, before: number) {
  const { first, stars, after, shares } = c.universes!, over = star - 1 - stars.length
  if (star === 1) return first[before] && whole(first[before]) * 1000n
  if (shares[before] === undefined) return undefined
  const size = ceil([whole(over > 0 ? stars.at(-1)! : stars[star - 2]!) * (over > 0 ? whole(after) ** big(over) : 1n) * big(shares[before]), ONE]) * 1000n
  return size < limitOf(c) ? size : undefined
}
/** ECO-UNI-005, -006 and -008. */
function nextUniverse(s: S, c: C) {
  const at = sights(s, c), u = s.universes!, size = at && needs(c, at.star, at.begun)
  if (!at || size === undefined) return undefined
  const { star, lit, taken, free } = at
  if (!free.length) return lit.length ? { star, size, laws: lit[(at.begun - taken.length) % lit.length]! } : undefined
  const wish = u.next && free.find(p => same(p, u.next!))
  if (wish) return { star, size, laws: wish }
  const lines = (law: string) => taken.filter(p => p.includes(law)).length, able = c.universes!.laws.map(l => l.item).filter(l => free.some(p => p.includes(l))), most = Math.max(...able.map(lines))
  const law = star > 1 && u.heart && able.includes(u.heart) ? u.heart : able.find(l => lines(l) === most)!
  return { star, size, laws: free.find(p => p.includes(law))! }
}
const sky = (s: S, c: C): NonNullable<NetworksOutput['universes']> => {
  const next = nextUniverse(s, c), rate = normal(s, c)
  return {
    gifts: c.universes!.laws.map(l => ({ item: l.item, factor: String(floor(times([1_000_000n, 1n], gift(s, c, l)))) })), places: places(s, c), ...(next ? { next: { number: s.universes!.begun + 1, star: next.star, laws: next.laws, size: String(next.size) } } : {}),
    running: s.universes!.running.map(w => { const seconds = rate ? ceil([big(w.size) - big(w.done), rate]) : undefined; return { ...w, ...(seconds !== undefined && seconds <= big(Number.MAX_SAFE_INTEGER) ? { seconds: Number(seconds) } : {}) } })
  }
}

const average = (s: S) => s.companions!.length ? Math.floor(s.companions!.reduce((n, o) => n + o.lessons, 0) / s.companions!.length) : 0
const level = (s: S, c: C, item: string): bigint => item in FIELD ? count(s, item as Part) : big(c.designs.some(d => d.item === item) ? Number(s.designs.some(o => o.item === item)) : s.upgrades.find(u => u.item === item)?.level ?? 0)
const squares = (from: bigint, to: bigint) => { const f = (n: bigint) => (n - 1n) * n * (2n * n - 1n) / 6n; return f(to) - f(from) }
function cost(s: S, c: C, item: string, levels: bigint): bigint {
  const part = c.parts.find(p => p.item === item), upgrade = c.upgrades.find(u => u.item === item), own = level(s, c, item), all = big(s.priceLevel)
  if (part) return ceil(times([big(part.baseCost) * squares(own, own + levels) * all, 1n], factor(s, c, 'partPrices')))
  if (!upgrade) return big(c.designs.find(d => d.item === item)!.baseCost) * all
  let total = 0n
  for (let n = own; n < own + levels; n++) total += big(upgrade.baseCost) * big(upgrade.growth) ** n / 10n ** n
  return total * all
}
const limit = (c: C, item: string) => big([...c.parts, ...c.upgrades].find(x => x.item === item)?.limit ?? 1)
function most(s: S, c: C, item: string, money = big(s.cycles)) {
  const room = limit(c, item) - level(s, c, item)
  let low = 0n, high = room > 0n ? room : 0n
  while (low < high) { const middle = (low + high + 1n) / 2n; if (cost(s, c, item, middle) <= money) low = middle; else high = middle - 1n }
  return low
}
/** ECO-FREE-001: what comes with so many parts. */
const freebies = (s: S, c: C, item: string, levels: bigint, ordered = false) => { const more = levels * big(sumOf(s, c, 'freeParts') + (ordered ? sumOf(s, c, 'smartOrders') : 0)) / ONE, room = limit(c, item) - level(s, c, item) - levels; return !(item in FIELD) || room < 0n ? 0n : more < room ? more : room }
/** ECO-FREE-004. */
const lastOf = (s: S, c: C, p: C['research'][number]) => p.limit < 1000 ? p.limit + sumOf(s, c, 'projectLevels') : p.limit
/** The first level of a project that is neither finished nor running. */
const project = (s: S, c: C, feature: string) => {
  const p = c.research.find(p => p.feature === feature)!, running = s.jobs.filter(j => j.feature === feature), level = (s.research.find(r => r.feature === feature)?.level ?? 0) + running.length + 1
  const own = Number(ceil(times([big(p.seconds) * big(level), 1n], factor(s, c, 'researchTime'))))
  // A level never finishes before the one below it, also when a later catalog made research faster in between.
  return { p, level, cost: big(p.baseCost) * big(level) ** big(p.costPower) * big(s.priceLevel), seconds: Math.max(own, ...running.map(j => j.dueTick - s.tick)) }
}
const price = (s: S, c: C, a: A) => a.kind === 'startResearch' ? project(s, c, a.item).cost : a.kind === 'buy' ? cost(s, c, a.item, big(a.levels)) : 0n
const isPerk = (c: C, item: string) => !!c.perks?.kinds.some(k => k.item === item)
/** ECO-TREE-005 and ECO-PERK-003: what level n of a skill costs, in tens, and of a perk in whole Insights. */
const priceOf = (k: { cost: number; levelBps?: number }, n: number, unit = 10n) => n < 2 || !k.levelBps ? k.cost : Number(big(k.cost) * big(k.levelBps) ** big(n - 1) / ONE ** big(n - 1) / unit * unit)
/** What learning it costs now: its first level or the next one. */
const asked = (s: S, c: C, item: string) => priceOf(listed(c).find(k => k.item === item)!, (learnt(s, item)?.level ?? 0) + 1, isPerk(c, item) ? 1n : 10n)
/** ECO-PERK-005: how many levels of a perk the stages have opened. */
function opened(s: S, c: C, item: string) {
  const { each, free, kinds } = c.perks!, steps = climbed(s, c), stage = (step: string) => c.stages.findIndex(x => x.feature === step.split('.')[0])
  return steps.includes(free) ? Infinity : each * (stage(steps.at(-1)!) - stage(kinds.find(k => k.item === item)!.from!) + 1)
}
/** What a skill costs now: what is held for it, or what the catalog asks. */
const held = (s: S, c: C, item: string) => learnt(s, item)?.cost ?? listed(c).find(k => k.item === item)!.cost

const DAY = 86_400
/** ECO-DAY-008: how many of a kind are left for the machine to do. */
function leftOf(s: S, c: C, kind: DailyKind): number {
  if (kind === 'steps') return ladder(c).length - s.steps
  if (kind === 'projects') return c.research.filter(p => has(s, p.from)).reduce((n, p) => n + Math.max(0, lastOf(s, c, p) - project(s, c, p.feature).level + 1), 0)
  if (kind === 'upgrades') return [...c.upgrades, ...c.designs].filter(x => has(s, x.from)).filter(x => !('needs' in x) || x.needs.every(n => count(s, n.item) >= big(n.count))).reduce((n, x) => n + Math.max(0, Number(limit(c, x.item) - level(s, c, x.item))), 0)
  if (kind === 'companions') return s.companions!.length ? Infinity : 0
  if (kind === 'climbs') return s.outposts!.reduce((n, o) => n + (has(s, c.outposts!.layersFrom) ? Infinity : Math.max(0, c.outposts!.climbs.length - o.climbed)), 0)
  return Infinity
}
/** ECO-DAY-007: the next kind in turn. */
function turned(s: S, c: C) {
  const { kinds } = c.daily!, d = s.daily!, passed = climbed(s, c)
  for (let i = 0; i < kinds.length; i++) {
    const at = (d.next + i) % kinds.length, kind = kinds[at]!, amount = kind.amounts.filter(a => passed.includes(a.from)).at(-1)
    if (!amount || kind.until && passed.includes(kind.until) || d.goals.some(g => g.item === kind.item) || leftOf(s, c, kind.item) < (amount.count ?? 1)) continue
    return { at, item: kind.item, amount }
  }
  return undefined
}
const income = (s: S, c: C, seconds: number) => capped(c, floor(times(alone(s, c), [big(seconds), 1n])))
/** ECO-DAY-009. */
function draw(s: S, c: C) {
  const next = turned(s, c)
  if (!next) return undefined
  const { at, item, amount } = next
  s.daily!.next = (at + 1) % c.daily!.kinds.length
  const need = amount.count ? big(amount.count) * 1000n : item === 'spend' ? income(s, c, amount.seconds!) : capped(c, big(rates(s, c, true, false).operationsMilli) * big(amount.seconds!))
  return { item, need: String(need || 1n), done: '0' }
}
function deal(s: S, c: C) {
  s.daily!.goals = []
  for (let i = 0; i < c.daily!.goals; i++) { const goal = draw(s, c); if (goal) s.daily!.goals.push(goal) }
}
/** ECO-DAY-013: what a prize is worth now. */
const worth = (s: S, c: C, { at, seconds, steps }: NonNullable<C['daily']>['prizes'][number]): DailyPrize => ({ at, ...(seconds ? { cycles: String(income(s, c, seconds)) } : { insights: steps! * (ladder(c)[s.steps - 1]?.insights ?? 0) }) })
/** The track of a season. */
const trackOf = (c: C, item: string) => { const season = c.pass!.seasons.find(x => x.item === item); return season && c.pass!.tracks.find(t => t.item === season.track) }
/** The levels of a season that so many goals or so much XP completes, and the rewards after the last one. */
function climbedTo({ levels, extra }: PassTrack, points: number) {
  const takes = (l: PassTrack['extra']) => l.xp ?? l.goals!
  let left = points
  for (const [level, l] of levels.entries()) { if (left < takes(l)) return { level, more: 0 }; left -= takes(l) }
  return { level: levels.length, more: Math.floor(left / takes(extra)) }
}
/** ECO-XP-004: whether a step is reached. */
const climbedPast = (s: S, c: C, step: string) => ladder(c).slice(0, s.steps).some(x => `${x.stage}.${x.number}` === step)
/** What the goals or the XP of a season complete by now. */
const standing = (s: S, c: C) => c.pass!.from && !climbedPast(s, c, c.pass!.from) ? { level: 0, more: 0 } : climbedTo(trackOf(c, s.pass!.item)!, s.pass!.xp ?? s.pass!.goals!)
/** ECO-XP-014: goal after goal, each worth its share of the level that it filled. */
function inXp({ levels, extra }: PassTrack, goals: number) {
  let xp = 0, left = goals
  for (let i = 0; ; i++) { const l = levels[i] ?? extra; if (left < l.goals!) return xp + Math.floor(left * l.xp! / l.goals!); left -= l.goals!; xp += l.xp! }
}
/** ECO-PASS-011. */
const upcoming = (c: C, had: string[]) => c.pass!.seasons.map(x => x.item).find(x => !had.includes(x)) ?? had[0]!
/** ECO-PASS-013. */
function kindsOf(s: S, c: C) {
  const { levels, extra } = trackOf(c, s.pass!.item)!, all = [...levels, extra].map(l => l.free).filter(f => !f.medal)
  return all.filter((f, i) => all.findIndex(o => o.seconds === f.seconds && o.steps === f.steps) === i).map(f => { const { at: _, ...now } = worth(s, c, { at: 0, ...f }); return { ...f, ...now } })
}
/** ECO-PASS-002. */
function seasons(c: C, fail: Fail) {
  if ((c.ruleVersion > 11) !== (c.pass !== undefined)) fail('malformed')
  if (!c.pass) return
  const { seasons: all, tracks, from, gains } = c.pass, fair = (n = 0) => n > 0 && n <= 1000, wide = (n = 0) => n > 0 && n <= 100_000, twice = (l: string[]) => new Set(l).size < l.length
  // ECO-XP-002.
  const earns = c.ruleVersion > 12, known = ladder(c).map(x => `${x.stage}.${x.number}`), rung = (id: string) => known.indexOf(id)
  if (earns !== (from !== undefined) || earns !== (gains !== undefined) || earns && rung(from!) < 0 || twice((gains ?? []).map(g => g.item))) fail('malformed')
  for (const { xp, amounts, until } of gains ?? []) {
    const at = amounts.map(a => rung(a.from)), end = until === undefined ? Infinity : rung(until)
    if (!wide(xp) || !amounts.length || amounts.some(a => !wide(a.count)) || at.some((n, i) => n < 0 || i > 0 && n <= at[i - 1]!) || at[0]! >= end) fail('malformed')
  }
  if (!all.length || twice(all.map(x => x.item)) || twice(tracks.map(x => x.item)) || all.some(x => !trackOf(c, x.item))) fail('malformed')
  for (const { weeks, levels, extra } of tracks) {
    const given = [...levels, extra].map(l => Object.entries(l.free))
    if (!fair(weeks) || !fair(levels.length) || [...levels, extra].some(l => earns ? !wide(l.xp) || (l.goals === undefined) !== (extra.goals === undefined) || l.goals !== undefined && !fair(l.goals) : !fair(l.goals) || l.xp !== undefined) || given.some(g => g.length !== 1 || g[0]![1] === false || g[0]![1] === 0 || g[0]![0] === 'steps' && !fair(g[0]![1] as number))) fail('malformed')
    if (extra.free.medal || levels.filter(l => l.free.medal).length > 1) fail('malformed')
  }
}
/** ECO-DAY-002. */
function calendar(c: C, fail: Fail) {
  if ((c.ruleVersion > 10) !== (c.daily !== undefined)) fail('malformed')
  if (!c.daily) return
  const { from, goals, pays, kinds, prizes } = c.daily, all = ladder(c).map(x => `${x.stage}.${x.number}`), at = (id: string) => { const i = all.indexOf(id); if (i < 0) fail('malformed'); return i }, rises = (l: number[]) => l.every((n, i) => !i || n > l[i - 1]!)
  at(from)
  if (!goals || goals > 10 || !pays || !kinds.length || new Set(kinds.map(k => k.item)).size < kinds.length || !rises(prizes.map(p => p.at)) || prizes.some(p => !p.at || !p.seconds === !p.steps)) fail('malformed')
  for (const k of kinds) if (!['parts', 'overclocks', 'projects', 'steps', 'spend', 'tasks', 'upgrades', 'operations', 'companions', 'climbs'].includes(k.item) || !k.amounts.length || !rises(k.amounts.map(a => at(a.from))) || k.until && at(k.until) <= at(k.amounts[0]!.from) || k.amounts.some(a => k.item === 'spend' || k.item === 'operations' ? !a.seconds || a.count !== undefined : !a.count || a.seconds !== undefined)) fail('malformed')
}
export function shape(c: C, a: A | { kind: 'wait' }, fail: Fail) {
  if ((c.ruleVersion > 6) !== (c.companions !== undefined) || (c.ruleVersion > 7) !== (c.outposts !== undefined) || c.companions?.kinds.some(k => !!k.leads?.length !== c.ruleVersion > 7)) fail('malformed')
  calendar(c, fail); seasons(c, fail)
  if (a.kind === 'collectPass' && !c.pass) fail('malformed')
  if ((a.kind === 'startDaily' || a.kind === 'swapGoal' || a.kind === 'openPrize') && (!c.daily || (a.kind === 'swapGoal' ? !c.daily.kinds.some(k => k.item === a.item) : !Number.isSafeInteger(a.number) || a.number < Number(a.kind === 'openPrize') || a.kind === 'startDaily' && a.number > 7 * DAY))) fail('malformed')
  if (c.ruleVersion > 5 && c.stages.some(x => x.prices !== 1)) fail('malformed')
  if ((c.ruleVersion > 8) !== (c.universes !== undefined) || (c.ruleVersion > 8) !== !!c.milestonesEvery || c.universes && (c.universes.laws.length !== 6 || c.universes.shares.length !== 15)) fail('malformed')
  if ((a.kind === 'chooseUniverse' || a.kind === 'chooseHeart') && !(a.kind === 'chooseHeart' ? [a.item] : [...new Set(a.laws), ...a.laws.slice(2)]).every((l, _, all) => all.length === (a.kind === 'chooseHeart' ? 1 : 2) && c.universes?.laws.some(x => x.item === l))) fail('malformed')
  if (a.kind === 'chooseUniverse' && !(Number.isSafeInteger(a.number) && a.number >= 0)) fail('malformed')
  if (a.kind === 'buy' && (![...c.parts, ...c.upgrades, ...c.designs].some(x => x.item === a.item) || typeof a.levels !== 'string' || !/^[1-9][0-9]*$/.test(a.levels) || a.levels.length > String(limitOf(c)).length - 1)) fail('malformed')
  if (a.kind === 'startResearch' && !c.research.some(p => p.feature === a.item)) fail('malformed')
  if (a.kind === 'planOn' && (!a.order.length || new Set(a.order).size !== a.order.length || a.order.some(f => !c.research.some(p => p.feature === f)))) fail('malformed')
  const known = (item: string) => listed(c).some(k => k.item === item)
  if (c.planSkill !== undefined && !known(c.planSkill)) fail('malformed')
  if (a.kind === 'learn' && !known(a.item)) fail('malformed')
  if (a.kind === 'rebuild' && (new Set(a.skills).size !== a.skills.length || !a.skills.every(known))) fail('malformed')
  if (a.kind === 'setOrders' && !(a.orders.reserveBps >= 0 && a.orders.reserveBps <= 9000)) fail('malformed')
  if ((c.ruleVersion > 9) !== (c.earlierInsights !== undefined) || c.universes && (c.ruleVersion > 9) !== (c.universes.insights !== undefined) || c.tree.some(b => (c.ruleVersion > 9) !== (b.needs !== undefined))) fail('malformed')
  if (a.kind === 'placeOrder' && c.ruleVersion < 10) fail('malformed')
  if ((a.kind === 'nextTask' || a.kind === 'choosePair') && !c.companions) fail('malformed')
  if ((a.kind === 'startTask' || a.kind === 'nextTask') && (!c.tasks.kinds.some(k => k.item === a.item) || a.companion !== undefined && !c.companions?.kinds.some(k => k.item === a.companion))) fail('malformed')
  if (a.kind === 'choosePair' && !c.companions!.pairs.some(p => p.results.some(x => x.item === a.item))) fail('malformed')
  if ((a.kind === 'openOutpost' || a.kind === 'leadOutpost') && !(c.outposts?.places.some(x => x.item === a.item) && c.companions!.kinds.some(k => k.item === a.companion))) fail('malformed')
  if (a.kind === 'chooseBreakthrough' && !c.breakthroughs.some(b => b.item === a.item)) fail('malformed')
  if (a.kind === 'setAutoTasks' && typeof a.on !== 'boolean') fail('malformed')
  if (!['wait', 'placeOrder', 'startTask', 'setAutoTasks', 'chooseBreakthrough', 'nextTask', 'choosePair', 'openOutpost', 'leadOutpost', 'chooseUniverse', 'chooseHeart', 'buy', 'overclock', 'startResearch', 'planOn', 'planOff', 'learn', 'rebuild', 'setOrders', 'startDaily', 'swapGoal', 'openPrize', 'collectPass'].includes(a.kind)) fail('malformed')
}
/** Whether the places allow a skill next to those named, and the machine has something for it to act on. */
function open(s: S, c: C, item: string, named: string[]) {
  if (!s.insights) return false
  for (const { places, after, needs, from } of c.tree) for (const [depth, place] of places.entries()) {
    if (!place.some(k => k.item === item)) continue
    if (from !== undefined && !ladder(c).slice(0, s.steps).some(x => `${x.stage}.${x.number}` === from)) return false
    const own = place.find(k => k.item === item)!.from
    if (own !== undefined && !climbed(s, c).includes(own)) return false
    if ((needs ? needs[depth]! : [(after ?? places.map((_, i) => i))[depth]!]).some(opener => opener && !places[opener - 1]!.some(k => named.includes(k.item)))) return false
    if (place.some(k => k.item !== item && named.includes(k.item))) return false
  }
  const perk = c.perks?.kinds.find(k => k.item === item)
  if (perk && !climbed(s, c).includes(perk.from!)) return false
  return listed(c).find(k => k.item === item)!.effects.some(({ raises }) => {
    if (raises === 'doublings') return counted(s, c).some(p => milestones(s, c, p) > 0)
    if (raises === 'projects') return s.research.some(r => r.level > 0 && !OFF.includes(c.research.find(p => p.feature === r.feature)!.raises))
    if (raises === 'levels') return s.upgrades.some(o => o.level > 0 && ![...SECONDS, ...OFF].includes(c.upgrades.find(u => u.item === o.item)!.raises))
    if (raises === 'taskPay' || raises === 'taskWork' || raises === 'autoTasks') return has(s, c.tasks.from)
    // ECO-TREE-009.
    if (raises === 'headStart') return s.outposts!.length > 0
    if (raises === 'bothResults') return s.pairs!.length > 0
    if (raises === 'youngLaws') return s.universes!.begun > 0
    return (raises !== 'supply' && raises !== 'link') || has(s, c.parts.find(p => p.item === raises)!.from)
  })
}
function refusal(s: S, c: C, a: A, checkQuote: boolean): SkillsReason | undefined {
  if (a.kind === 'planOff') return undefined
  if (a.kind === 'startDaily') return s.daily!.shift === undefined && climbed(s, c).includes(c.daily!.from) ? undefined : 'locked'
  if (a.kind === 'swapGoal') return s.daily!.goals.some(g => g.item === a.item && g.done !== g.need) && turned(s, c) ? undefined : 'locked'
  if (a.kind === 'collectPass') return s.pass!.rewards.length ? undefined : 'locked'
  if (a.kind === 'openPrize') return s.daily!.prizes.some(p => p.at === a.number) ? undefined : 'locked'
  if (a.kind === 'planOn' && !s.plan && c.planSkill !== undefined && !learnt(s, c.planSkill)) return 'locked'
  if (a.kind === 'planOn') return has(s, c.planFrom) || (a.order.length === 1 && has(s, project(s, c, a.order[0]!).p.from)) ? undefined : 'locked'
  if (a.kind === 'overclock') return s.tick < s.cooldownUntil ? 'cooling' : undefined
  if (a.kind === 'setOrders') return interval(s, c, 'orders') === undefined ? 'locked' : undefined
  if (a.kind === 'learn') {
    if (learnt(s, a.item) && !listed(c).find(k => k.item === a.item)!.levelBps) return 'maxLevel'
    if (!open(s, c, a.item, s.skills.map(k => k.item))) return 'locked'
    if (isPerk(c, a.item)) {
      const level = learnt(s, a.item)?.level ?? 0
      if (level >= (listed(c).find(k => k.item === a.item)!.most ?? Infinity)) return 'maxLevel'
      if (level >= opened(s, c, a.item)) return 'locked'
    }
    const cost = asked(s, c, a.item)
    if (checkQuote && 'quotedInsights' in a && a.quotedInsights !== cost) return 'priceChanged'
    return unpaired(s) - s.skills.reduce((n, k) => n + k.cost, 0) < cost ? 'insufficientInsights' : undefined
  }
  if (a.kind === 'rebuild') {
    if (!s.rebuild || !a.skills.every(item => open(s, c, item, a.skills))) return 'locked'
    // ECO-TREE-007: the same places, however their choices stand.
    const spots = (items: string[]) => c.tree.flatMap(b => b.places.filter(p => p.some(k => items.includes(k.item))))
    if (c.ruleVersion > 9 && (a.skills.length !== s.skills.length || spots(a.skills).some((p, i) => p !== spots(s.skills.map(k => k.item))[i]) || s.skills.some(k => isPerk(c, k.item) && !a.skills.includes(k.item)))) return 'locked'
    const cost = a.skills.reduce((n, item) => n + held(s, c, item), 0)
    if (checkQuote && 'quotedInsights' in a && a.quotedInsights !== cost) return 'priceChanged'
    return unpaired(s) < cost ? 'insufficientInsights' : undefined
  }
  // ECO-HAND-002.
  if (a.kind === 'placeOrder') return !sumOf(s, c, 'orderNow') ? 'locked' : ordered(structuredClone(s), c).lines.length ? undefined : 'insufficientCycles'
  if (a.kind === 'setAutoTasks') return taught(s, c, 'autoTasks').length ? undefined : 'locked'
  if (a.kind === 'startTask' || a.kind === 'nextTask') return !offers(s, c).some(k => k.item === a.item) || a.companion !== undefined && !s.companions!.some(o => o.item === a.companion) ? 'locked' : a.kind === 'startTask' && busy(s, c) >= working(s, c) ? 'slotBusy' : undefined
  if (a.kind === 'choosePair') {
    const mine = heldBy(s, c, a.item)
    if (mine?.item === a.item) return 'maxLevel'
    if (mine ? !s.exchange : !pairOf(c, a.item).companions.every(id => s.companions!.some(o => o.item === id))) return 'locked'
    if (checkQuote && 'quotedInsights' in a && a.quotedInsights !== cost6(s, c, a.item)) return 'priceChanged'
    return unpaired(s) - s.skills.reduce((n, k) => n + k.cost, 0) < cost6(s, c, a.item) ? 'insufficientInsights' : undefined
  }
  if (a.kind === 'openOutpost') {
    const { from, cost } = c.outposts!.places.find(x => x.item === a.item)!
    if (s.outposts!.some(o => o.item === a.item)) return 'maxLevel'
    if (!ladder(c).slice(0, s.steps).some(x => `${x.stage}.${x.number}` === from) || !s.companions!.some(o => o.item === a.companion) || s.outposts!.some(o => o.companion === a.companion)) return 'locked'
    if (checkQuote && 'quotedInsights' in a && a.quotedInsights !== cost) return 'priceChanged'
    return unpaired(s) - s.skills.reduce((n, k) => n + k.cost, 0) < cost ? 'insufficientInsights' : undefined
  }
  if (a.kind === 'leadOutpost') {
    const mine = s.outposts!.find(o => o.item === a.item)
    return mine?.companion === a.companion ? 'maxLevel' : mine && s.leaderChange && s.companions!.some(o => o.item === a.companion) ? undefined : 'locked'
  }
  if (a.kind === 'chooseBreakthrough') return s.breakthroughs.some(b => b.item === a.item) ? 'maxLevel' : s.challengesDone.length + (s.universes?.full ?? 0) > s.breakthroughs.length && s.challengesDone.includes(c.breakthroughs.find(b => b.item === a.item)!.from) ? undefined : 'locked'
  if (a.kind === 'chooseHeart') return s.universes!.laws.reduce((n, l) => n + l.hearts, 0) < s.universes!.full ? undefined : 'locked'
  if (a.kind === 'chooseUniverse') {
    const at = sights(s, c), pair = tidy(c, a.laws)
    if (!at || a.number !== s.universes!.begun + 1 || !pairsOf(s, c).some(p => same(p, pair))) return 'locked'
    return at.taken.some(p => same(p, pair)) ? 'maxLevel' : undefined
  }
  if (a.kind === 'buy') {
    const d = c.designs.find(d => d.item === a.item), x = d ?? [...c.parts, ...c.upgrades].find(x => x.item === a.item)!, own = level(s, c, a.item)
    if (!(d && own) && (!has(s, x.from) || d?.needs.some(n => count(s, n.item) < big(n.count)))) return 'locked'
    if (own + big(a.levels) > limit(c, a.item)) return 'maxLevel'
  } else {
    const { p, level } = project(s, c, a.item)
    if (!has(s, p.from)) return 'locked'
    if (level > lastOf(s, c, p)) return 'maxLevel'
    if (s.jobs.length >= slots(s, c)) return 'slotBusy'
  }
  const cost = price(s, c, a)
  if (checkQuote && 'quotedCost' in a && big(a.quotedCost) !== cost) return 'priceChanged' satisfies Reason
  return big(s.cycles) < cost ? 'insufficientCycles' : undefined
}
function sort(s: S, c: C) {
  const place = (list: string[]) => (a: string, b: string) => list.indexOf(a) - list.indexOf(b)
  const upgrades = place(c.upgrades.map(u => u.item)), designs = place(c.designs.map(d => d.item)), research = place(c.research.map(p => p.feature)), skills = place(listed(c).map(k => k.item))
  s.upgrades.sort((a, b) => upgrades(a.item, b.item)); s.designs.sort((a, b) => designs(a.item, b.item)); s.research.sort((a, b) => research(a.feature, b.feature)); s.skills.sort((a, b) => skills(a.item, b.item))
}
/** The points of an upgrade after further levels. */
function after(u: C['upgrades'][number], points: number, levels: number) {
  if (!u.compounds) return points + levels * u.bonus
  let factor = 10_000n + big(points)
  for (let i = 0; i < levels; i++) factor = factor * big(10_000 + u.bonus) / 10_000n
  return Number(factor - 10_000n)
}
/** Adds what was bought, without charging for it. */
function install(s: S, c: C, item: string, levels: bigint) {
  const upgrade = c.upgrades.find(u => u.item === item), design = c.designs.find(d => d.item === item), mine = s.upgrades.find(u => u.item === item)
  if (item in FIELD) s[FIELD[item as Part]] = String(count(s, item as Part) + levels)
  else if (design) s.designs.push({ item, bonuses: design.effects.map(e => e.bonus) })
  else if (mine) { mine.level += Number(levels); mine.bonus = after(upgrade!, mine.bonus, Number(levels)) } else s.upgrades.push({ item, level: Number(levels), bonus: after(upgrade!, 0, Number(levels)) })
  sort(s, c)
}
function study(s: S, c: C, feature: string, level: number, bonusBps: number) {
  const mine = s.research.find(r => r.feature === feature)
  if (mine) { mine.level = level; mine.bonusBps += bonusBps } else s.research.push({ feature, level, bonusBps })
  sort(s, c)
}
/** The whole tree afterwards. What was learned before keeps what it holds. */
function plant(s: S, c: C, items: string[]) {
  s.skills = items.map(item => learnt(s, item) ?? { item, cost: held(s, c, item), bonuses: listed(c).find(k => k.item === item)!.effects.map(e => e.bonus), ...(listed(c).find(k => k.item === item)!.levelBps ? { level: 1 } : {}) })
  sort(s, c)
}
/** ECO-TREE-004: learns a skill, or one more level of it. */
function grow(s: S, c: C, item: string) {
  const mine = learnt(s, item)
  if (!mine) return plant(s, c, [...s.skills.map(k => k.item), item])
  const more = asked(s, c, item)
  mine.cost += more; mine.level!++
}
function choose(s: S, c: C, item: string) {
  const place = (x: { item: string }) => c.breakthroughs.findIndex(b => b.item === x.item)
  s.breakthroughs = [...s.breakthroughs, { item, bonuses: c.breakthroughs.find(b => b.item === item)!.effects.map(e => e.bonus) }].sort((a, b) => place(a) - place(b))
}
/** ECO-PAIR-001 and -004: a result in place of any other one of the pair, whose cost stays. */
function join(s: S, c: C, item: string) {
  const mine = heldBy(s, c, item), rule = pairOf(c, item).results.find(x => x.item === item)!, order = c.companions!.pairs.flatMap(p => p.results.map(x => x.item))
  s.pairs = [...s.pairs!.filter(o => o !== mine), { item, cost: mine?.cost ?? rule.cost, bonuses: rule.effects.map(e => e.bonus) }].sort((a, b) => order.indexOf(a.item) - order.indexOf(b.item))
}
/** ECO-POST-001 and -015. */
function settleAt(s: S, c: C, item: string, companion: string) {
  const { cost, bonus } = c.outposts!.places.find(x => x.item === item)!, order = c.outposts!.places.map(x => x.item)
  s.outposts = [...s.outposts!, { item, companion, climbed: 0, worked: 0, cost, bonus }].sort((a, b) => order.indexOf(a.item) - order.indexOf(b.item))
}
function handOver(s: S, item: string, companion: string) {
  const mine = s.outposts!.find(o => o.item === item)!, other = s.outposts!.find(o => o.companion === companion)
  if (other) other.companion = mine.companion
  mine.companion = companion; s.leaderChange = false
}
/** ECO-UNI-016. */
function treasure(s: S, c: C, item: string) { mine(s, c, item).hearts++; s.universes!.heart = item }
function mine(s: S, c: C, item: string) {
  const all = s.universes!.laws, order = c.universes!.laws.map(l => l.item)
  if (!all.some(l => l.item === item)) { all.push({ item, marks: 0, hearts: 0 }); all.sort((a, b) => order.indexOf(a.item) - order.indexOf(b.item)) }
  return all.find(l => l.item === item)!
}
/** Whatever changes the machine acts at once on a running Overclock and on running projects, and never against them. */
function change(s: S, c: C, apply: () => void) {
  const old = overclock(s, c), before = factor(s, c, 'researchTime')
  apply()
  const now = overclock(s, c), share = factor(s, c, 'researchTime')
  if (s.boost && s.tick < s.boost.endTick) {
    if (now.seconds > old.seconds) s.boost.endTick += now.seconds - old.seconds
    if (now.opsBps > old.opsBps) s.boost.opsBps = Math.max(s.boost.opsBps, now.opsBps)
    if (now.cyclesBps > old.cyclesBps) s.boost.cyclesBps = Math.max(s.boost.cyclesBps, now.cyclesBps)
  }
  if (share[0] * before[1] < before[0] * share[1]) for (const job of s.jobs) job.dueTick = s.tick + Number(ceil(times([big(job.dueTick - s.tick), 1n], times(share, [before[1], before[0]]))))
}
/** All steps in one list, every stage first among its own. */
const ladder = (c: C) => c.stages.flatMap(stage => [{ stage: stage.feature, number: 1, operations: stage.operations, insights: stage.insights }, ...stage.steps.map((x, i) => ({ stage: stage.feature, number: i + 2, ...x }))])
/** Bonuses that the catalog in force makes better are improved, and never made worse. */
function raise(s: S, c: C) {
  for (const o of s.upgrades) {
    const u = c.upgrades.find(u => u.item === o.item)!
    if (u.compounds) while (o.level < u.limit && after(u, 0, o.level) < o.bonus) o.level++
    o.bonus = Math.max(o.bonus, after(u, 0, Math.min(o.level, u.limit)))
  }
  // An effect that the catalog adds to an owned design comes with it.
  for (const o of s.designs) o.bonuses = c.designs.find(d => d.item === o.item)!.effects.map((e, i) => Math.max(o.bonuses[i] ?? 0, e.bonus))
  for (const o of s.breakthroughs) o.bonuses = c.breakthroughs.find(b => b.item === o.item)!.effects.map((e, i) => Math.max(o.bonuses[i] ?? 0, e.bonus))
  for (const o of s.pairs ?? []) {
    const rule = pairOf(c, o.item).results.find(x => x.item === o.item)!
    o.cost = Math.min(o.cost, rule.cost); o.bonuses = o.bonuses.map((b, i) => Math.max(b, rule.effects[i]!.bonus))
  }
  for (const o of s.outposts ?? []) { const x = c.outposts!.places.find(x => x.item === o.item)!; o.cost = Math.min(o.cost, x.cost); o.bonus = Math.max(o.bonus, x.bonus) }
  for (const o of s.research) { const p = c.research.find(p => p.feature === o.feature)!; o.bonusBps = Math.max(o.bonusBps, Math.min(o.level, lastOf(s, c, p)) * p.bonusBps) }
  for (const j of s.jobs) { const p = c.research.find(p => p.feature === j.feature)!; if (j.level <= lastOf(s, c, p)) j.bonusBps = Math.max(j.bonusBps, p.bonusBps) }
  for (const o of s.skills) {
    const k = listed(c).find(k => k.item === o.item)!
    o.cost = Math.min(o.cost, Array.from({ length: o.level ?? 1 }, (_, n) => priceOf(k, n + 1, isPerk(c, k.item) ? 1n : 10n)).reduce((a, b) => a + b, 0))
    o.bonuses = o.bonuses.map((b, i) => INTERVALS.includes(k.effects[i]!.raises) ? Math.min(b, k.effects[i]!.bonus) : Math.max(b, k.effects[i]!.bonus))
  }
  if (c.ruleVersion < 10) s.insights = Math.max(s.insights, ladder(c).slice(0, s.steps).reduce((n, x) => n + x.insights, 0))
  sort(s, c)
}
/** What the catalog pays for everything that the machine has reached. */
const owedTo = (s: S, c: C) => ({ steps: ladder(c).slice(0, s.steps).reduce((n, x) => n + x.insights, 0), universes: s.universes!.done * c.universes!.insights!.each + s.universes!.full * c.universes!.insights!.full })
/** Running jobs grow with prices, so that nothing is lost. Lab time does not. */
const swell = (s: S, c: C, by: bigint) => { s.tasks.running = s.tasks.running.map(t => ({ ...t, size: String(big(t.size) * by), done: String(big(t.done) * by), pay: c.tasks.kinds.find(k => k.item === t.item)!.pays === 'cycles' ? String(big(t.pay) * by) : t.pay })) }
const threshold = (c: C, feature: string) => c.stages.find(x => x.feature === feature)!.operations
const heading = (s: S, c: C) => (c.stages.find(x => !has(s, x.feature)) ?? c.stages.at(-1)!).feature
/** Takes the goals of the catalog. A higher one multiplies the machine, and the factor is returned. */
function moveGoal(s: S, c: C, fail: Fail) {
  const next = big(threshold(c, s.goal.feature)), kept = big(s.goal.operations), by = next > kept ? ceil([next, kept]) : 1n
  s.goal = { feature: s.goal.feature, operations: String(next) }
  if (by === 1n) return 1
  if (c.ruleVersion > 5) {
    // Only the share of the way stays.
    const milli = ceil([(big(s.operations) * 1000n + big(s.opsRemainder)) * next, kept])
    if (milli / 1000n >= limitOf(c)) fail('numericLimit')
    s.operations = String(milli / 1000n); s.opsRemainder = Number(milli % 1000n)
    return 1
  }
  for (const [whole, rest] of [['operations', 'opsRemainder'], ['cycles', 'cyclesRemainder']] as const) {
    const milli = (big(s[whole]) * 1000n + big(s[rest])) * by
    if (milli / 1000n >= limitOf(c)) fail('numericLimit')
    s[whole] = String(milli / 1000n); s[rest] = Number(milli % 1000n)
  }
  s.speed = String(big(s.speed) * by); s.priceLevel = String(big(s.priceLevel) * by)
  if (s.plan) s.plan = { ...s.plan, ceiling: String(big(s.plan.ceiling) * by) }
  swell(s, c, by)
  if (s.challenge) s.challenge = { item: s.challenge.item, goal: String(big(s.challenge.goal) * by), done: String(big(s.challenge.done) * by) }
  return Number(by)
}
/** A save from the time when prices rose with each stage gets fixed prices, and parts that more than make up for its speed. */
function settleDown(s: S, c: C, fail: Fail) {
  const all = ladder(c), old = big(s.speed), level = big(s.priceLevel), anew = c.stages.filter(x => has(s, x.feature)).reduce((n, x) => n * big(x.speed), 1n), plain = ceil([old, level]), speed = anew > plain ? anew : plain
  for (const field of Object.values(FIELD)) s[field] = String(big(s[field]) * ceil([old, speed]) * 20n)
  s.speed = String(speed); s.priceLevel = '1'; s.stateVersion = 6
  let passed = s.steps
  all.forEach((x, i) => { if (x.number === 1 && has(s, x.stage)) passed = Math.max(passed, i + 1) })
  const milli = big(s.operations) * 1000n + big(s.opsRemainder), feature = heading(s, c), last = big(all.at(-1)!.operations) * 1000n
  let goal = passed < all.length ? big(all[passed]!.operations) * 1000n : milli * big(threshold(c, feature)) / big(s.goal.operations)
  if (passed === all.length && goal < last) goal = last
  const operations = goal > milli ? goal : milli, cycles = big(s.cycles) * 1000n + big(s.cyclesRemainder), richer = cycles > operations ? cycles : operations
  if (operations / 1000n >= limitOf(c) || richer / 1000n >= limitOf(c)) fail('numericLimit')
  s.operations = String(operations / 1000n); s.opsRemainder = Number(operations % 1000n)
  s.cycles = String(richer / 1000n); s.cyclesRemainder = Number(richer % 1000n)
  if (s.plan && big(s.plan.ceiling) < big(s.cycles)) s.plan = { ...s.plan, ceiling: s.cycles }
  s.goal = { feature, operations: threshold(c, feature) }
}
const FIRST = () => ({ parts: true, upgrades: true, designs: true, reserveBps: 5000 })
const strictly = <T extends object>(o: T) => Object.fromEntries(Object.entries(o).filter(([, v]) => v !== undefined)) as T
/** The catalog as rule 4 would read it, for saves that are older still. What no such save can own is left out. */
function older(c: C): SkillsCatalog {
  const known = new Set(c.earlierGoals.map(g => g.feature)), old = (x: { from?: string }) => x.from === undefined || known.has(x.from)
  return {
    ...c, ruleVersion: 4, stateVersion: 4, milestones: c.milestones.map(Number), parts: c.parts.filter(p => p.item !== 'link').map(p => ({ ...p, limit: Number(p.limit) })), upgrades: c.upgrades.filter(u => old(u) && u.raises !== 'link'),
    research: c.research.filter(old), designs: c.designs.filter(old).map(({ effects: [e], needs, ...d }) => ({ ...d, raises: e!.raises, bonus: e!.bonus, ...(e!.grows ? { grows: e!.grows } : {}), needs: needs.map(n => ({ item: n.item, count: Number(n.count) })) }))
  } as SkillsCatalog
}
/** A save of rule 4 in the shape of rule 5. */
function convert({ cores, memory, supplies, designs, ...kept }: SkillsState): S {
  return { ...kept, stateVersion: 5, cores: String(cores), memory: String(memory), supplies: String(supplies), links: '0', designs: designs.map(d => ({ item: d.item, bonuses: [d.bonus] })), tasks: { running: [], finished: [], labSeconds: 0, auto: true }, challengesDone: [], breakthroughs: [] }
}
const UNBEGUN = (): NonNullable<S['universes']> => ({ begun: 0, done: 0, full: 0, laws: [], running: [], stars: [] })
/** What gives XP, in the order in which a state keeps it. */
export const DEEDS: PassKind[] = ['stages', 'steps', 'goals', 'designs', 'skills', 'projects', 'tasks', 'doublings', 'overclocks', 'challenges', 'companions', 'outposts', 'climbs', 'universes', 'stars']
/** What the last runs did for XP. The random games ask whether everything happened. */
export const earned: Record<string, number> = {}, seen = (what: string) => { earned[what] = 1 }
const NONE = () => ({ done: 0, goals: [], next: 0, prizes: [] }), FIRST_SEASON = (c: C) => ({ item: c.pass!.seasons[0]!.item, number: 1, ...(c.pass!.gains ? { xp: 0, counts: [] } : { goals: 0 }), rewards: [], medals: [], played: [] })
const genesis = (c: C): S => ({
  stateVersion: c.stateVersion, tick: 0, cycles: c.startCycles, operations: '0', cyclesRemainder: 0, opsRemainder: 0, speed: '1', priceLevel: '1', cores: '1', memory: '1', supplies: '0', links: '0', upgrades: [], designs: [], cooldownUntil: 0, research: [], unlocks: [],
  jobs: [], steps: 0, insights: 0, skills: [], rebuild: false, ...(c.ruleVersion > 6 ? { companions: [], pairs: [], exchange: false } : {}), ...(c.ruleVersion > 7 ? { outposts: [], spareSeconds: 0, leaderChange: false } : {}), ...(c.universes ? { universes: UNBEGUN() } : {}), ...(c.ruleVersion > 9 ? { paidInsights: { steps: 0, universes: 0 } } : {}), ...(c.daily ? { daily: NONE() } : {}), ...(c.pass ? { pass: FIRST_SEASON(c) } : {}), orders: FIRST(), goal: { feature: c.stages[0]!.feature, operations: c.stages[0]!.operations },
  tasks: { running: [], finished: [], labSeconds: 0, auto: true }, challengesDone: [], breakthroughs: []
})

type Line = { item: string; levels: bigint; paid: bigint; again: bigint; free: bigint; doubled: number }
/** Buys what an order buys, and says what that was. */
function ordered(s: S, c: C) {
  let rest = big(s.cycles) - ceil([big(s.cycles) * big(s.orders.reserveBps), ONE])
  const bought = new Map<string, Line>()
  const buy = (item: string, levels: bigint) => {
    const paid = cost(s, c, item, levels), line = bought.get(item) ?? { item, levels: 0n, paid: 0n, again: 0n, free: 0n, doubled: 0 }, again = back(s, c, item, paid), free = freebies(s, c, item, levels, true), old = item in FIELD ? milestones(s, c, item as Part) : 0
    s.cycles = String(big(s.cycles) - paid + again); rest += again - paid
    change(s, c, () => install(s, c, item, levels + free))
    bought.set(item, { item, levels: line.levels + levels, paid: line.paid + paid, again: line.again + again, free: line.free + free, doubled: line.doubled + (item in FIELD ? milestones(s, c, item as Part) - old : 0) })
    return paid
  }
  if (s.orders.designs) for (const d of c.designs) if (!refusal({ ...s, cycles: String(rest) }, c, { kind: 'buy', item: d.item, levels: '1' }, false)) buy(d.item, 1n)
  if (s.orders.upgrades) for (let n = 0; n < 100; n++) {
    const sale = c.upgrades.filter(u => has(s, u.from) && level(s, c, u.item) < big(u.limit)).map(u => ({ item: u.item, cost: cost(s, c, u.item, 1n) })), cheapest = sale.reduce<typeof sale[number] | undefined>((a, b) => a && a.cost <= b.cost ? a : b, undefined)
    if (!cheapest || cheapest.cost * 3n > rest) break
    buy(cheapest.item, 1n)
  }
  if (s.orders.parts) {
    const all = c.parts.filter(p => has(s, p.from) && level(s, c, p.item) < big(p.limit)), share = all.length ? rest / big(all.length) : 0n
    for (const { item } of all) { const levels = most(s, c, item, share); if (levels) buy(item, levels) }
  }
  const order = [...c.designs, ...c.upgrades, ...c.parts].map(x => x.item), lines = [...bought.values()].sort((a, b) => order.indexOf(a.item) - order.indexOf(b.item))
  return { lines, doublings: lines.reduce((n, x) => n + x.doubled, 0) }
}
export interface Run { context: { mode: string; initialTick: number; targetTick: number }; catalog: C; state?: S | { stateVersion: number }; events: NetworksEvent[] }
export function evaluate({ catalog: c, events, context, state }: Run, fail: Fail) {
  let filled: NonNullable<S['daily']>['goals'] = [], effects: NetworksEffect[] = [], s: S, now: Record<string, ReturnType<typeof rates>> = {}, pace: { work: bigint; normal: bigint; burning: bigint } | undefined, rules: { fast?: number; often?: number; alone: boolean; slots: number; labs: number } | undefined
  const entering = !!state && state.stateVersion < c.stateVersion, solo = context.mode !== 'season'
  // Everything that changes a rate also has an effect, so rates are worked out again only then.
  const emit = (e: Omit<NetworksEffect, 'tick' | 'ordinal'>) => { now = {}; pace = rules = undefined; effects.push({ ...e, tick: s.tick, ordinal: effects.length }) }
  const balance = (whole: 'cycles' | 'operations', rest: 'cyclesRemainder' | 'opsRemainder', milli: bigint) => {
    if (c.ruleVersion > 8 && milli / 1000n >= limitOf(c)) milli = limitOf(c) * 1000n - 1n
    if (milli / 1000n >= limitOf(c)) fail('numericLimit')
    s[whole] = String(milli / 1000n); s[rest] = Number(milli % 1000n)
  }
  const supply = c.parts.find(p => p.item === 'supply')!.from
  let fresh = false, steps = 0, stood = { level: 0, more: 0 }, gained = 0
  const place = (companion: string) => c.companions!.kinds.findIndex(k => k.item === companion)
  /** `later` is true on every tick on which no Challenge ended. */
  const reach = (moving = false, later = false) => {
    for (const [index, stage] of c.stages.entries()) if (!has(s, stage.feature) && big(s.operations) >= big(stage.operations)) {
      s.unlocks.push({ feature: stage.feature, source: stage.feature, catalogId: c.catalogId, tick: s.tick })
      emit({ sourceId: stage.feature, kind: 'unlock', targetId: stage.feature, level: 1 })
      s.speed = String(capped(c, big(s.speed) * big(stage.speed))); s.priceLevel = String(big(s.priceLevel) * big(stage.prices))
      balance('cycles', 'cyclesRemainder', (big(s.cycles) * 1000n + big(s.cyclesRemainder)) * big(stage.prices))
      if (s.plan) s.plan = { ...s.plan, ceiling: String(big(s.plan.ceiling) * big(stage.prices)) }
      if (s.challenge === undefined) fresh = true
      swell(s, c, big(stage.prices))
      for (const { item, from } of c.parts) if (from === stage.feature && count(s, 'core') > count(s, item)) { s[FIELD[item]] = s.cores; emit({ sourceId: stage.feature, kind: 'grant', targetId: item, owned: s.cores }) }
      // Rebuilds come with the stage that opens power and every later one: "from Adder on".
      if (index >= c.stages.findIndex(x => x.feature === supply)) s.rebuild = true
      if (c.companions) s.exchange = true
      if (c.outposts) s.leaderChange = true
    }
    s.goal = goalOf(heading(s, c))
    // One at a time, in catalog order. After one has ended the next waits for the following tick.
    const next = c.challenges.find(x => has(s, x.from) && !s.challengesDone.includes(x.item))
    if (!s.challenge && next && (fresh || later)) { s.challenge = { item: next.item, goal: String(big(next.operations) * 1000n), done: '0' }; emit({ sourceId: next.from, kind: 'challengeStarted', targetId: next.item }) }
    fresh = false
    const banked = s.insights, all = ladder(c), last = all.findLastIndex(x => x.number === 1 && has(s, x.stage)), met = all.findLastIndex(x => big(s.operations) >= big(x.operations)), to = Math.max(s.steps, last + 1, met + 1), from = s.steps
    for (const step of all.slice(from, to)) {
      s.steps++; s.insights += step.insights; if (s.paidInsights) s.paidInsights.steps += step.insights
      if (!moving) { emit({ sourceId: `${step.stage}.${step.number}`, kind: 'step', targetId: step.stage, level: step.number, insights: step.insights }); steps++; deed('steps'); if (step.number === 1) deed('stages') }
    }
    if (moving && to > from) { const top = all[to - 1]!; emit({ sourceId: `${top.stage}.${top.number}`, kind: 'steps', targetId: top.stage, level: to, insights: s.insights - banked }) }
    // ECO-MATE-001 and -002.
    const lessons = c.companions ? average(s) : 0, known = all.slice(0, s.steps).map(x => `${x.stage}.${x.number}`)
    for (const k of c.companions?.kinds ?? []) if (known.includes(k.from) && !s.companions!.some(o => o.item === k.item)) {
      s.companions!.push({ item: k.item, lessons }); s.companions!.sort((a, b) => place(a.item) - place(b.item))
      emit({ sourceId: k.from, kind: 'companionArrived', targetId: k.item, lessons }); if (!moving) deed('companions')
    }
  }
  const goalOf = (feature: string) => ({ feature, operations: threshold(c, feature) })
  if (!state) s = genesis(c)
  else if (state.stateVersion >= 5) s = structuredClone(state as S)
  else {
    const old = enter(state as SkillsState, older(c), context, fail)
    s = convert(old.state); effects = old.effects as NetworksEffect[]
  }
  if (context.initialTick !== s.tick) fail('invalidState')
  if (s.stateVersion > 5 && s.priceLevel !== '1') fail('invalidState')
  if (s.paidInsights && s.paidInsights.steps + s.paidInsights.universes > s.insights) fail('invalidState')
  const settles = c.ruleVersion > 5 && s.stateVersion === 5
  if (settles) { settleDown(s, c, fail); emit({ sourceId: s.goal.feature, kind: 'fixedPrices', targetId: s.goal.feature }) }
  if (s.stateVersion < 7 && c.companions) { s.companions = []; s.pairs = []; s.exchange = false }
  if (s.stateVersion < 8 && c.outposts) { s.outposts = []; s.spareSeconds = 0; s.leaderChange = false }
  if (s.stateVersion < 9 && c.universes) s.universes = UNBEGUN()
  if (s.stateVersion < 10 && c.earlierInsights) {
    // ECO-MOVE-053.
    const steps = c.earlierInsights.slice(0, s.steps).reduce((a, b) => a + b, 0)
    s.insights = Math.max(s.insights, steps); s.paidInsights = { steps, universes: 0 }
    if (s.boost) s.boost.since = s.tick
  }
  if (s.stateVersion < 11 && c.daily) s.daily = NONE()
  const entersSeasons = s.stateVersion < 12 && c.pass
  if (entersSeasons) { if (s.pass) fail('invalidState'); s.pass = FIRST_SEASON(c) }
  else if (s.stateVersion === 12 && c.pass?.gains) {
    const { goals, ...kept } = s.pass ?? fail('invalidState'), track = trackOf(c, kept.item)
    if (goals === undefined || kept.xp !== undefined || kept.counts || !track || track.extra.goals === undefined) return fail('invalidState')
    s.pass = { ...kept, xp: inXp(track, goals), counts: [] }
  }
  const days = s.daily
  if (!days !== !c.daily || days && (days.goals.some((g, i) => big(g.done) > big(g.need) || g.need === '0' || !c.daily!.kinds.some(k => k.item === g.item) || days.goals.findIndex(o => o.item === g.item) < i) || days.next >= c.daily!.kinds.length || days.shift !== undefined && days.shift >= 7 * DAY
    || days.shift === undefined && (days.goals.length > 0 || days.done > 0) || days.prizes.some((x, i) => !x.at || x.at > days.done || !x.cycles === (x.insights === undefined) || i > 0 && days.prizes[i - 1]!.at >= x.at))) fail('invalidState')
  if (entersSeasons && days!.shift !== undefined) s.pass!.weeks = trackOf(c, s.pass!.item)!.weeks + Number((s.tick + days!.shift) % (7 * DAY) > 0)
  const pass = s.pass
  if (!pass !== !c.pass) fail('invalidState')
  // ECO-PASS-014.
  if (pass) {
    const track = trackOf(c, pass.item), numbers = pass.medals.map(m => m.number)
    if (!track || [...pass.played, ...pass.medals.map(m => m.item)].some(x => !trackOf(c, x)) || pass.played.includes(pass.item) || new Set(pass.played).size < pass.played.length || pass.played.length >= pass.number) return fail('invalidState')
    // ECO-XP-013.
    const earns = !!c.pass!.gains, order = DEEDS.filter(k => pass.counts?.some(x => x.item === k))
    if ([pass.xp !== undefined, !!pass.counts, pass.goals === undefined].some(x => x !== earns) || pass.counts?.some((x, i) => !x.done || x.item !== order[i])) fail('invalidState')
    const badge = track.levels.findIndex(l => l.free.medal) + 1
    if (earns && pass.medals.some(m => m.number === pass.number) && !(badge && standing(s, c).level >= badge)) fail('invalidState')
    const { level, more } = standing(s, c), begun = days!.shift !== undefined, rising = (l: number[]) => l.every((n, i) => !i || n > l[i - 1]!)
    if (!pass.number || begun !== (pass.weeks !== undefined) || begun && !(pass.weeks! > 0 && pass.weeks! <= track.weeks + 1) || !begun && !earns && (pass.goals! > 0 || pass.rewards.length > 0)) fail('invalidState')
    if (!rising(pass.rewards.map(x => x.at)) || pass.rewards.some(x => !x.at || track.levels[x.at - 1]?.free.medal || x.at > level + more || !x.cycles === (x.insights === undefined)) || !rising(numbers) || pass.medals.some(m => !m.number || m.number > pass.number || m.number === pass.number && m.item !== pass.item)) fail('invalidState')
  }
  if (s.pass) stood = standing(s, c)
  s.stateVersion = c.stateVersion
  const by = settles ? 1 : moveGoal(s, c, fail)
  if (by > 1) emit({ sourceId: s.goal.feature, kind: 'goal', targetId: s.goal.feature, level: by })
  raise(s, c)
  if (s.paidInsights) {
    // ECO-PAY-003.
    const { steps, universes } = owedTo(s, c)
    for (const [targetId, insights] of [['steps', steps - s.paidInsights.steps], ['universes', universes - s.paidInsights.universes]] as const) if (insights > 0) { s.insights += insights; s.paidInsights[targetId] += insights; emit({ sourceId: c.catalogId, kind: 'insights', targetId, insights }) }
  }

  /** ECO-DAY-010, in thousandths. */
  const achieve = (kind: DailyKind, by: bigint) => {
    const goal = s.daily?.goals.find(g => g.item === kind)
    if (goal && goal.done !== goal.need) { const all = big(goal.done) + by; goal.done = all < big(goal.need) ? String(all) : goal.need; if (goal.done === goal.need) filled.push(goal) }
  }
  /** ECO-PASS-004 to -007, ECO-XP-004 and -008. */
  const rise = (p: NonNullable<S['pass']>, by: number) => {
    const track = trackOf(c, p.item)!
    if (p.xp === undefined) p.goals! += by; else p.xp += by
    const is = standing(s, c), rose = is.level + is.more - stood.level - stood.more
    if (rose > 1) seen('several levels at once'); if (rose > 0 && !by) seen('levels that waited for their step')
    for (let at = stood.level + stood.more + 1; at <= is.level + is.more; at++) {
      const own = at <= track.levels.length, { seconds, steps } = (own ? track.levels[at - 1]! : track.extra).free
      if (seconds || steps) {
        // ECO-XP-011.
        const more = worth(s, c, { at, seconds, steps }), last = p.rewards.at(-1), joins = p.xp !== undefined && last && last.at > track.levels.length && !last.cycles === !more.cycles
        if (!joins) p.rewards.push(more)
        else p.rewards[p.rewards.length - 1] = more.cycles ? { at, cycles: String(capped(c, big(last.cycles!) + big(more.cycles))) } : { at, insights: last.insights! + more.insights! }
      } else p.medals.push({ item: p.item, number: p.number })
      if (own) emit({ sourceId: `daily.${s.tick}`, kind: 'passLevel', targetId: p.item, level: at })
    }
    stood = is
  }
  /** ECO-XP-003, -005 and -006. */
  const deed = (kind: PassKind, times = 1) => {
    const gain = c.pass?.gains?.find(g => g.item === kind), amount = gain?.amounts.findLast(a => climbedPast(s, c, a.from))
    if (!gain || !amount || times < 1) return
    const counts = s.pass!.counts!, all = (counts.find(x => x.item === kind)?.done ?? 0) + times, rest = all % amount.count
    gained += gain.xp * (all - rest) / amount.count
    if (all > rest) { seen(`XP for ${kind}`); if (amount.count > 1) seen('a batch of several') }
    s.pass!.counts = DEEDS.flatMap(k => { const done = k === kind ? rest : counts.find(x => x.item === k)?.done ?? 0; return done ? [{ item: k, done }] : [] })
  }
  /** ECO-PASS-008. */
  const gather = (sourceId: string) => { for (const x of s.pass!.rewards.splice(0)) payOut(x, sourceId, 'passReward', s.pass!.item) }
  /** ECO-PASS-009 and -010. */
  const endWeek = (p: NonNullable<S['pass']>) => {
    gather(`daily.${s.tick}`)
    if (--p.weeks!) return
    emit({ sourceId: `daily.${s.tick}`, kind: 'passEnded', targetId: p.item, level: standing(s, c).level })
    const had = [...p.played, p.item]; p.item = upcoming(c, had); p.played = had.filter(x => x !== p.item)
    p.number++; p.weeks = trackOf(c, p.item)!.weeks; stood = { level: 0, more: 0 }
    if (p.xp === undefined) p.goals = 0; else p.xp = 0
  }
  /** ECO-PASS-003. */
  const openSeason = () => { if (s.pass && s.daily!.shift !== undefined) s.pass.weeks = trackOf(c, s.pass.item = s.pass.xp ? s.pass.item : upcoming(c, s.pass.played))!.weeks + Number((s.tick + s.daily!.shift) % (7 * DAY) > 0) }
  /** ECO-DAY-012 and -013. */
  const reward = () => {
    for (const goal of s.daily?.goals.filter(g => filled.includes(g)) ?? []) {
      const pay = income(s, c, c.daily!.pays), d = s.daily!
      balance('cycles', 'cyclesRemainder', big(s.cycles) * 1000n + big(s.cyclesRemainder) + pay)
      d.done++
      emit({ sourceId: `daily.${s.tick}`, kind: 'goalFinished', targetId: goal.item, cyclesMilli: String(pay), level: d.done })
      const prize = c.daily!.prizes.find(p => p.at === d.done)
      if (prize) d.prizes.push(worth(s, c, prize))
      if (s.pass?.goals !== undefined) rise(s.pass, 1)
      deed('goals')
    }
    filled = []
    if (s.pass?.xp !== undefined) { const by = gained; gained = 0; rise(s.pass, by) }
  }
  const payOut = ({ at, cycles, insights }: DailyPrize, sourceId: string, kind: 'prize' | 'passReward' = 'prize', targetId = 'daily') => {
    if (cycles) balance('cycles', 'cyclesRemainder', big(s.cycles) * 1000n + big(s.cyclesRemainder) + big(cycles))
    s.insights += insights ?? 0
    emit({ sourceId, kind, targetId, level: at, ...(cycles ? { cyclesMilli: cycles } : { insights: insights! }) })
  }
  /** ECO-DAY-005, -006 and -015. */
  const turn = () => {
    const d = s.daily
    if (d?.shift === undefined || (s.tick + d.shift) % DAY) return
    if ((s.tick + d.shift) % (7 * DAY) === 0) { d.done = 0; for (const x of d.prizes.splice(0)) payOut(x, `daily.${s.tick}`); if (s.pass) endWeek(s.pass) }
    deal(s, c)
  }
  const begin = (feature: string, startId: string) => {
    const { p, level, cost, seconds } = project(s, c, feature)
    s.cycles = String(big(s.cycles) - cost); achieve('spend', cost * 1000n)
    s.jobs.push({ startId, feature, level, dueTick: s.tick + seconds, paid: String(cost), bonusBps: p.bonusBps })
    emit({ sourceId: startId, kind: 'jobStarted', targetId: feature, cyclesDelta: `-${cost}`, level })
  }
  const hurry = (startId: string) => {
    const fresh = overclock(s, c), on = s.boost, before = Math.max(s.tick, on?.endTick ?? 0)
    s.boost = { startId, endTick: Math.max(s.tick + fresh.seconds, on?.endTick ?? 0), cyclesBps: Math.max(fresh.cyclesBps, on?.cyclesBps ?? 0), opsBps: Math.max(fresh.opsBps, on?.opsBps ?? 0), ...(c.ruleVersion > 9 ? { since: on?.since ?? s.tick } : {}) }
    s.cooldownUntil = s.tick + c.boost.cooldown; achieve('overclocks', 1000n)
    // ECO-MATE-006: only what moves the end counts.
    const [n, d] = factor(s, c, 'overclockLabs'), labSeconds = lab(c, big(s.boost.endTick - before) * (n - d) / d, fail)
    s.tasks.labSeconds = lab(c, big(s.tasks.labSeconds) + big(labSeconds), fail)
    emit({ sourceId: startId, kind: 'boostStarted', targetId: 'overclock', level: 1, ...(labSeconds ? { labSeconds } : {}) })
  }
  const order = (sourceId: string) => {
    const { lines, doublings } = ordered(s, c)
    for (const { item, levels, paid } of lines) { achieve(item in FIELD ? 'parts' : 'upgrades', levels * 1000n); achieve('spend', paid * 1000n) }
    for (const { item, levels, paid, again, free } of lines) emit({ sourceId, kind: 'purchase', targetId: item, cyclesDelta: `-${paid}`, owned: String(level(s, c, item)), bought: String(levels), ...(again ? { cyclesBack: String(again) } : {}), ...(free ? { free: String(free) } : {}) })
    deed('doublings', doublings); deed('designs', lines.filter(x => c.designs.some(d => d.item === x.item)).length)
    bring('partyPay', sourceId, doublings)
  }
  /** ECO-GIFT-002: so many gifts of a skill, if it is there. */
  const bring = (raises: NetworkRaises, sourceId: string, n: number) => {
    const from = c.ruleVersion > 9 && n ? giver(s, c, raises) : undefined
    if (!from) return
    const pay = capped(c, present(s, c, raises) * big(n))
    balance('cycles', 'cyclesRemainder', big(s.cycles) * 1000n + big(s.cyclesRemainder) + pay)
    emit({ sourceId, kind: 'gift', targetId: from, cyclesMilli: String(pay), level: n })
  }
  const teach = (sourceId: string, item: string, more: number) => {
    const o = s.companions!.find(o => o.item === item)!, old = rank(s, c, o.lessons)
    o.lessons += more
    if (rank(s, c, o.lessons) > old) { achieve('companions', big(rank(s, c, o.lessons) - old) * 1000n); emit({ sourceId, kind: 'companionLevel', targetId: item, level: rank(s, c, o.lessons) }) }
  }
  /** One climb, with everything that comes with it. */
  const climb = (o: Post, need: number, sourceId: string) => {
    change(s, c, () => { o.worked -= need; o.climbed++ })
    emit({ sourceId, kind: 'outpostStage', targetId: o.item, level: o.climbed + 1 }); achieve('climbs', 1000n); deed('climbs')
    if (due(s, c, o) === undefined) { s.spareSeconds! += o.worked; o.worked = 0 }
    bring('climbPay', sourceId, 1)
  }
  /** ECO-CLIMB-001 and -002. */
  const lift = (o: Post, sourceId: string) => {
    for (let n = sumOf(s, c, 'headStart'); n > 0; n--) {
      const { climbs, layer } = c.outposts!
      if (due(s, c, o) !== undefined) climb(o, 0, sourceId); else s.spareSeconds! += faster(s, c, layer[(o.climbed - climbs.length) % layer.length]!)
    }
  }
  /** ECO-DAWN-005: so many marks for the weakest open law, one by one. */
  const mark = (n: number) => {
    const open = c.universes!.laws.filter(l => l.from === undefined || climbed(s, c).includes(l.from)).map(l => l.item), have = (item: string) => s.universes!.laws.find(l => l.item === item)?.marks ?? 0
    for (; n > 0 && open.length; n--) mine(s, c, open.reduce((a, b) => have(b) < have(a) ? b : a)).marks++
  }
  /** What a skill does once when it is learned. */
  const greet = (item: string, sourceId: string, before: number[]) => {
    if (c.ruleVersion < 10) return
    listed(c).find(k => k.item === item)!.effects.forEach(({ raises, bonus }) => {
      if (raises === 'partyPay' || raises === 'climbPay') bring(raises, sourceId, 1)
      if (raises === 'lessonStep') s.companions!.forEach((o, i) => {
        const now = rank(s, c, o.lessons)
        if (now > before[i]!) emit({ sourceId, kind: 'companionLevel', targetId: o.item, level: now }); else teach(sourceId, o.item, gap(s, c) * now * (now + 1) / 2 - o.lessons)
      })
      if (raises === 'headStart') for (const o of s.outposts!) lift(o, sourceId)
      if (raises === 'dawn') for (const w of s.universes!.running) { const all = big(w.size), more = big(w.done) + all * big(bonus) / ONE; w.done = String(more < all ? more : all - 1n) }
      if (raises === 'weakLaw') mark(bonus * s.universes!.done)
    })
  }
  /** ECO-BURN-005. */
  const comeBack = () => {
    const greets = !!s.away?.used && sumOf(s, c, 'welcome') > 0 && !s.boost && s.tick >= s.cooldownUntil, wait = s.cooldownUntil
    delete s.away
    if (greets) { hurry(`auto.return.${s.tick}`); s.cooldownUntil = wait }
  }
  const start = (item: string, startId: string, companion?: string, chosen = false) => {
    const { seconds, size, pay } = task(s, c, item), whom = companion ? { companion } : {}
    s.tasks.running.push({ item, startId, seconds, size: String(size), done: '0', pay: String(pay), ...whom, ...(chosen && c.ruleVersion > 9 ? { chosen: true as const } : {}), ...(s.outposts?.length ? { push: Math.ceil(Math.min(seconds, Number(ceil([size, work(s, c, false)]))) * c.outposts!.pushBps / 10_000) } : {}) })
    emit({ sourceId: startId, kind: 'taskStarted', targetId: item, ...whom })
  }
  /** Pays jobs whose work is done, first started first. True if a Challenge ended. */
  const settle = () => {
    for (const t of [...s.tasks.running]) {
      if (big(t.done) < big(t.size)) continue
      const kind = c.tasks.kinds.find(k => k.item === t.item)!, every = sumOf(s, c, 'stampPay'), number = 1 + s.tasks.finished.filter(f => !c.tasks.kinds.find(k => k.item === f.item)!.by).reduce((n, f) => n + f.count, 0)
      const pay = paid(s, c, kind, big(t.pay), t.chosen) * (every && !kind.by && number % every === 0 ? 2n : 1n), mine = s.tasks.finished.find(f => f.item === t.item)
      s.tasks.running.splice(s.tasks.running.indexOf(t), 1); achieve('tasks', 1000n); deed('tasks')
      if (kind.pays === 'cycles') balance('cycles', 'cyclesRemainder', big(s.cycles) * 1000n + big(s.cyclesRemainder) + pay)
      else s.tasks.labSeconds = lab(c, big(s.tasks.labSeconds) + big(lab(c, pay / 1000n, fail)), fail)
      const to = t.push === undefined ? undefined : pushTo(s, c, t.companion)
      if (to) to.worked += t.push!; else if (t.push !== undefined) s.spareSeconds! += t.push
      emit({ sourceId: t.startId, kind: 'taskFinished', targetId: t.item, ...(kind.pays === 'cycles' ? { cyclesMilli: String(pay) } : { labSeconds: lab(c, pay / 1000n, fail) }), ...(t.companion ? { companion: t.companion, ...(lessonsOf(s, c, t.item) === undefined ? {} : { lessons: lessonsOf(s, c, t.item)! }) } : {}), ...(t.push === undefined ? {} : { push: t.push }), ...(to ? { outpost: to.item } : {}) })
      const learner = s.companions?.find(o => o.item === t.companion), more = lessonsOf(s, c, t.item)
      if (learner && more) {
        teach(t.startId, learner.item, more)
        // ECO-STAMP-004.
        if (sumOf(s, c, 'alsoTrains')) { const last = s.companions!.reduce((a, b) => b.lessons < a.lessons ? b : a); emit({ sourceId: t.startId, kind: 'lessons', targetId: last.item, lessons: more }); teach(t.startId, last.item, more) }
      }
      if (mine) mine.count++
      else {
        s.tasks.finished.push({ item: t.item, count: 1 })
        const place = (item: string) => c.tasks.kinds.findIndex(k => k.item === item)
        s.tasks.finished.sort((a, b) => place(a.item) - place(b.item)); s.insights += kind.insights
        if (kind.insights) emit({ sourceId: t.startId, kind: 'insights', targetId: t.item, insights: kind.insights })
      }
      const running = s.challenge && c.challenges.find(x => x.item === s.challenge!.item)
      if (running) s.challenge!.done = String(big(s.challenge!.done) + big(s.challenge!.goal) * big(running.taskBps) / ONE)
    }
    if (!s.challenge || big(s.challenge.done) < big(s.challenge.goal)) return false
    const { item } = s.challenge
    delete s.challenge; s.challengesDone.push(item)
    emit({ sourceId: item, kind: 'challengeFinished', targetId: item }); deed('challenges')
    return true
  }
  /** ECO-UNI-012 to -015. */
  const finish = () => {
    const u = s.universes!, { gains } = c.universes!
    for (const w of [...u.running]) {
      if (big(w.done) < big(w.size)) continue
      const star = u.stars.find(x => x.star === w.star)!, dark = !star.lit.some(l => same(l, w.laws)), closed: string[] = []
      u.running.splice(u.running.indexOf(w), 1); u.done++
      s.speed = String(capped(c, big(s.speed) * big(w.star === 1 ? gains.first : gains.later)))
      if (dark) {
        star.lit.push(w.laws)
        for (const law of w.laws) { mine(s, c, law).marks++; if (star.lit.filter(l => l.includes(law)).length === 5) { mine(s, c, law).marks += 5; closed.push(law) } }
      }
      mark(sumOf(s, c, 'weakLaw'))
      const full = star.lit.length === 15
      if (full) { u.stars.splice(u.stars.indexOf(star), 1); u.full++; s.speed = String(capped(c, big(s.speed) * big(gains.full))); s.rebuild = s.exchange = s.leaderChange = true }
      emit({ sourceId: `universe.${w.number}`, kind: 'universeFinished', targetId: 'universe', laws: w.laws, level: star.lit.length }); deed('universes')
      for (const law of closed) emit({ sourceId: `star.${w.star}`, kind: 'lawFilled', targetId: law })
      if (full) { emit({ sourceId: `star.${w.star}`, kind: 'starFilled', targetId: 'star', level: w.star }); deed('stars') }
      // ECO-PAY-002.
      const pays = c.universes!.insights, earn = (sourceId: string, targetId: string, insights: number) => { s.insights += insights; s.paidInsights!.universes += insights; emit({ sourceId, kind: 'insights', targetId, insights }) }
      if (pays) { earn(`universe.${w.number}`, 'universe', pays.each); if (full) earn(`star.${w.star}`, 'star', pays.full) }
    }
  }
  /** ECO-UNI-001 and -004. */
  const dawnings = () => {
    const u = s.universes!
    while ((u.begun || u.next) && u.running.length < places(s, c)) {
      const next = nextUniverse(s, c)
      if (!next) return
      delete u.next; u.begun++
      const star = u.stars.find(x => x.star === next.star)
      if (star) star.begun++; else u.stars.push({ star: next.star, begun: 1, lit: [] })
      u.running.push({ number: u.begun, star: next.star, laws: next.laws, size: String(next.size), done: String(next.size * big(sumOf(s, c, 'dawn')) / ONE) })
      emit({ sourceId: `universe.${u.begun}`, kind: 'universeStarted', targetId: 'universe', laws: next.laws, level: u.begun })
    }
  }
  /** Lab time takes the project that ends first to its last second, then the next one. */
  const shorten = () => {
    for (const job of [...s.jobs].sort((a, b) => a.dueTick - b.dueTick)) { const by = Math.min(s.tasks.labSeconds, job.dueTick - s.tick - 1); job.dueTick -= by; s.tasks.labSeconds -= by }
  }
  const second = (activity: 'active' | 'away') => {
    moment(activity)
    if (c.universes && solo && (activity === 'active' || s.away!.used < s.away!.allowance)) dawnings()
    reward(); turn()
  }
  const moment = (activity: 'active' | 'away') => {
    let paid = true
    if (activity === 'active') { comeBack(); reward() }
    else if (solo) {
      s.away ??= { used: 0, allowance: allowance(s, c) }
      paid = s.away.used < s.away.allowance
      if (paid) s.away.used++
    }
    const grows = paid && solo ? (s.outposts ?? []).filter(o => due(s, c, o) !== undefined) : [], twice8 = grows.length && has(s, c.outposts!.overclockFrom) && s.boost && s.tick < s.boost.endTick ? c.tasks.overclock + sumOf(s, c, 'outpostWork') : 1
    for (const o of grows) o.worked += twice8
    if (paid) {
      // ECO-BURN-004: this second is one of the first hour if at most so many are used with it.
      const first = c.ruleVersion > 9 && activity === 'away' && solo && s.away!.used <= 3600, { operationsMilli, cyclesMilli } = now[`${activity} ${first} ${burnt(s, c)}`] ??= rates(s, c, activity === 'away' && solo, true, first)
      balance('operations', 'opsRemainder', big(s.operations) * 1000n + big(s.opsRemainder) + big(operationsMilli)); achieve('operations', big(operationsMilli))
      balance('cycles', 'cyclesRemainder', big(s.cycles) * 1000n + big(s.cyclesRemainder) + big(cyclesMilli))
      const { work: rate, normal: plain, burning: twice } = pace ??= { work: work(s, c), normal: normal(s, c), burning: burning(s, c) }
      for (const t of s.tasks.running) { const least = ceil([big(t.size), big(t.seconds)]); t.done = String(big(t.done) + (rate > least ? rate : least)) }
      if (s.challenge) s.challenge.done = String(big(s.challenge.done) + plain * twice)
      if (solo) for (const w of s.universes?.running ?? []) w.done = String(big(w.done) + plain * twice)
    }
    s.tick++
    if (s.boost && s.boost.endTick <= s.tick) { emit({ sourceId: s.boost.startId, kind: 'boostEnded', targetId: 'overclock', level: 0 }); delete s.boost }
    for (;;) {
      const i = s.jobs.findIndex(j => j.dueTick <= s.tick)
      if (i < 0) break
      const [{ feature, level, bonusBps, startId }] = s.jobs.splice(i, 1) as [S['jobs'][number]]
      change(s, c, () => study(s, c, feature, level, bonusBps))
      emit({ sourceId: startId, kind: 'jobFinished', targetId: feature, level }); achieve('projects', 1000n); deed('projects')
    }
    const ended = settle(); steps = 0
    if (paid && solo && s.outposts) {
      // ECO-POST-014, then ECO-POST-006 and -007.
      const next = s.spareSeconds ? pushTo(s, c) : undefined
      if (next) { next.worked += s.spareSeconds!; s.spareSeconds = 0 }
      for (const o of s.outposts) {
        const need = due(s, c, o)
        if (need === undefined || o.worked < need) continue
        climb(o, need, o.item)
      }
    }
    if (paid && solo && s.universes) finish()
    reach(false, !ended); achieve('steps', big(steps) * 1000n)
    shorten()
    // What learned skills allow by themselves changes only with an effect.
    const can = () => rules ??= { fast: interval(s, c, 'autoOverclock'), often: interval(s, c, 'orders'), alone: taught(s, c, 'autoTasks').length > 0, slots: working(s, c), labs: slots(s, c) }
    const alone = activity === 'away' && solo && paid && s.away!.used < s.away!.allowance
    if (c.companions && solo && (activity === 'active' || alone)) {
      // ECO-QUEUE-007: the job of a companion, for whoever has learned least.
      const rivals = (k: C['tasks']['kinds'][number]) => c.tasks.kinds.filter(o => o.by === k.by).indexOf(k)
      const own = c.tasks.kinds.find(k => k.by && (c.ruleVersion < 10 || rivals(k) <= sumOf(s, c, 'ownTasks')) && s.companions!.some(o => o.item === k.by) && !s.tasks.running.some(t => t.item === k.item)), least = Math.min(...s.companions!.map(o => o.lessons))
      if (own && has(s, c.tasks.from)) start(own.item, `own.task.${s.tick}`, s.companions!.find(o => o.lessons === least)!.item)
      // ECO-QUEUE-003: then what the player chose.
      const { next } = s.tasks
      if (next && busy(s, c) < can().slots && !s.tasks.running.some(t => t.item === next.item)) { delete s.tasks.next; start(next.item, next.startId, next.companion, true) }
    }
    if (alone && s.tasks.auto && can().alone && busy(s, c) < can().slots) {
      const list = offers(s, c, s.tasks.next?.item), who = faces(s, c, list), liked = who.findIndex(x => x !== undefined && x === s.tasks.favorite)
      const least = list[liked] ?? [...list].sort((a, b) => doneTimes(s, a.item) - doneTimes(s, b.item) || c.tasks.kinds.indexOf(a) - c.tasks.kinds.indexOf(b))[0]
      if (least) start(least.item, `auto.task.${s.tick}`, who[list.indexOf(least)])
    }
    if (s.plan && s.jobs.length < can().labs) {
      const next = s.plan.order.map(f => project(s, c, f)).find(x => has(s, x.p.from) && x.level <= lastOf(s, c, x.p) && x.cost <= big(s.plan!.ceiling))
      if (next && next.cost <= big(s.cycles)) begin(next.p.feature, `repeat.${next.p.feature}.${next.level}`)
    }
    if (activity === 'active' || !solo || !paid) return
    const { used, allowance: all } = s.away!, { fast, often } = can(), half = fast && Math.floor(fast / 2)
    if (fast && used >= half! && (used - half!) % fast === 0 && used < all && s.tick >= s.cooldownUntil) hurry(`auto.overclock.${s.tick}`)
    if (often && used % often === 0) order(`auto.orders.${s.tick}`)
  }
  reach(entering); achieve('steps', big(steps) * 1000n); reward()
  for (const [index, e] of events.entries()) {
    reward()
    for (let i = 0; i < e.deltaSeconds; i++) second(e.activity)
    const a = e.action
    if (a.kind === 'wait') continue
    const reason = refusal(s, c, a, true)
    if (reason) return { result: 'reject' as const, index, reason }
    comeBack()
    if (a.kind === 'buy') {
      const paid = price(s, c, a), again = back(s, c, a.item, paid), free = freebies(s, c, a.item, big(a.levels)), doubled = () => a.item in FIELD ? milestones(s, c, a.item as Part) : 0, had = doubled()
      s.cycles = String(big(s.cycles) - paid + again); achieve(a.item in FIELD ? 'parts' : 'upgrades', big(a.levels) * 1000n); achieve('spend', paid * 1000n)
      change(s, c, () => install(s, c, a.item, big(a.levels) + free))
      emit({ sourceId: e.eventId, kind: 'purchase', targetId: a.item, cyclesDelta: `-${paid}`, owned: String(level(s, c, a.item)), ...(again ? { cyclesBack: String(again) } : {}), ...(free ? { free: String(free) } : {}) })
      deed('doublings', doubled() - had); if (c.designs.some(d => d.item === a.item)) deed('designs')
      bring('partyPay', e.eventId, doubled() - had)
    } else if (a.kind === 'overclock') { hurry(e.eventId); deed('overclocks') }
    else if (a.kind === 'startResearch') begin(a.item, e.eventId)
    else if (a.kind === 'learn') {
      const before = c.ruleVersion > 9 ? s.companions!.map(o => rank(s, c, o.lessons)) : []
      change(s, c, () => grow(s, c, a.item))
      emit({ sourceId: e.eventId, kind: 'learned', targetId: a.item, level: learnt(s, a.item)!.level ?? 1 })
      change(s, c, () => greet(a.item, e.eventId, before)); deed('skills')
    } else if (a.kind === 'placeOrder') order(e.eventId)
    else if (a.kind === 'rebuild') {
      const drops = s.skills.some(k => !a.skills.includes(k.item)), planned = () => c.planSkill !== undefined && !!learnt(s, c.planSkill), had = planned()
      change(s, c, () => plant(s, c, a.skills))
      if (drops) s.rebuild = false
      if (had && !planned()) delete s.plan
      emit({ sourceId: e.eventId, kind: 'rebuilt', targetId: 'skills', level: a.skills.length })
    } else if (a.kind === 'startTask' || a.kind === 'nextTask') {
      if (a.companion) s.tasks.favorite = a.companion
      const whom = a.companion ?? faceOf(s, c, a.item)
      if (a.kind === 'nextTask') { s.tasks.next = { item: a.item, startId: e.eventId, ...(whom ? { companion: whom } : {}) }; continue }
      if (s.tasks.next?.item === a.item) delete s.tasks.next
      start(a.item, e.eventId, whom, true)
    } else if (a.kind === 'choosePair') {
      const other = !!heldBy(s, c, a.item)
      change(s, c, () => join(s, c, a.item))
      if (other) s.exchange = false
      emit({ sourceId: e.eventId, kind: other ? 'pairExchanged' : 'pairChosen', targetId: a.item })
    }
    else if (a.kind === 'openOutpost' || a.kind === 'leadOutpost') {
      change(s, c, () => a.kind === 'openOutpost' ? settleAt(s, c, a.item, a.companion) : handOver(s, a.item, a.companion))
      emit({ sourceId: e.eventId, kind: a.kind === 'openOutpost' ? 'outpostOpened' : 'leaderChanged', targetId: a.item, companion: a.companion })
      if (a.kind === 'openOutpost') deed('outposts')
      if (a.kind === 'openOutpost') lift(s.outposts!.find(o => o.item === a.item)!, e.eventId)
    }
    else if (a.kind === 'startDaily') { s.daily!.shift = (7 * DAY - (s.tick + a.number) % (7 * DAY)) % (7 * DAY); openSeason(); deal(s, c) }
    else if (a.kind === 'collectPass') gather(e.eventId)
    else if (a.kind === 'swapGoal') { const i = s.daily!.goals.findIndex(g => g.item === a.item), goal = draw(s, c)!; s.daily!.goals[i] = goal }
    else if (a.kind === 'openPrize') payOut(s.daily!.prizes.splice(s.daily!.prizes.findIndex(x => x.at === a.number), 1)[0]!, e.eventId)
    else if (a.kind === 'setAutoTasks') s.tasks.auto = a.on
    else if (a.kind === 'chooseUniverse') s.universes!.next = tidy(c, a.laws)
    else if (a.kind === 'chooseHeart') {
      change(s, c, () => treasure(s, c, a.item))
      emit({ sourceId: e.eventId, kind: 'heartChosen', targetId: a.item })
    }
    else if (a.kind === 'chooseBreakthrough') {
      change(s, c, () => choose(s, c, a.item))
      emit({ sourceId: e.eventId, kind: 'breakthroughChosen', targetId: a.item })
    } else if (a.kind === 'setOrders') s.orders = { ...a.orders }
    else if (a.kind === 'planOn') s.plan = { order: a.order, ceiling: a.ceiling }
    else delete s.plan
  }
  reward()
  if (s.tick !== context.targetTick) fail('malformed')
  return { result: 'complete' as const, state: s, effects, incomeIntervals: 0 }
}

export function quote(given: S, c: C, a: NetworksProposal, fail: Fail): NetworksQuote {
  const s = structuredClone(given)
  if (s.stateVersion > 5 && s.priceLevel !== '1') fail('invalidState')
  moveGoal(s, c, fail)
  raise(s, c)
  const reason = refusal(s, c, a, false)
  if ((a.kind === 'startTask' || a.kind === 'nextTask') && (!reason || reason === 'slotBusy')) {
    const whom = a.companion ?? faceOf(s, c, a.item), { kind, seconds, size, pay } = task(s, c, a.item), offer = { size: String(size), pay: String(paid(s, c, kind, pay, c.ruleVersion > 9)), seconds: Math.min(seconds, Number(ceil([size, work(s, c, false)]))), insights: doneTimes(s, a.item) ? 0 : kind.insights, ...(whom ? { companion: whom, ...(lessonsOf(s, c, a.item) === undefined ? {} : { lessons: lessonsOf(s, c, a.item)! }) } : {}), ...(s.outposts && pushTo(s, c, whom) ? { outpost: pushTo(s, c, whom)!.item } : {}) }
    return reason ? { allowed: false, reason, ...offer } : { allowed: true, ...offer }
  }
  if (reason) return { allowed: false, reason }
  const next = structuredClone(s), present = { ...output(s, c), ...(c.daily ? { daily: { pays: String(income(s, c, c.daily.pays)), prizes: c.daily.prizes.map(x => worth(s, c, x)) } } : {}), ...(c.pass ? { pass: { pays: kindsOf(s, c) } } : {}) }
  if (a.kind === 'collectPass') {
    const all = s.pass!.rewards, paid = all.filter(x => x.cycles), known = all.filter(x => x.insights !== undefined)
    return { allowed: true, present, ...(paid.length ? { gift: String(paid.reduce((n, x) => n + big(x.cycles!), 0n)) } : {}), ...(known.length ? { insights: known.reduce((n, x) => n + x.insights!, 0) } : {}), ...output(next, c) }
  }
  if (a.kind === 'startDaily' || a.kind === 'swapGoal' || a.kind === 'openPrize') { const x = a.kind === 'openPrize' ? s.daily!.prizes.find(x => x.at === a.number)! : undefined; return { allowed: true, present, ...(x?.cycles ? { gift: x.cycles } : x ? { insights: x.insights! } : {}), ...output(next, c) } }
  if (c.ruleVersion > 9 && ['buy', 'learn', 'openOutpost', 'placeOrder'].includes(a.kind)) {
    // What these do at once under rule 10 is exactly what the decision does.
    const { away: _, ...start } = s, price_ = price(s, c, a), insights = a.kind === 'learn' ? asked(s, c, a.item) : a.kind === 'openOutpost' ? c.outposts!.places.find(x => x.item === a.item)!.cost : undefined
    const action = { ...a, ...(a.kind === 'buy' ? { quotedCost: String(price_) } : a.kind === 'placeOrder' ? {} : { quotedInsights: insights }) } as NetworksAction
    const r = evaluate({ catalog: c, state: start, context: { mode: 'solo', initialTick: s.tick, targetTick: s.tick }, events: [{ eventId: 'order', deltaSeconds: 0, activity: 'active', action }] }, fail)
    if (r.result !== 'complete') throw new Error(`refused after all: ${JSON.stringify(r)}`)
    const gift = a.kind === 'buy' || a.kind === 'learn' && listed(c).find(k => k.item === a.item)!.effects.some(e => e.raises === 'partyPay' || e.raises === 'climbPay') ? r.effects.find(e => e.kind === 'gift')?.cyclesMilli : undefined, again = a.kind === 'buy' ? back(s, c, a.item, price_) : 0n, free = r.effects.find(e => e.kind === 'purchase')?.free
    return { allowed: true, present, ...(a.kind === 'buy' ? { price: String(price_), most: String(most(s, c, a.item)) } : {}), ...(insights === undefined ? {} : { insights }), ...(again ? { back: String(again) } : {}), ...(a.kind === 'buy' && free ? { free } : {}), ...(gift ? { gift } : {}), ...(a.kind === 'placeOrder' ? { buys: r.effects.filter(e => e.kind !== 'goalFinished' && e.kind !== 'passLevel') } : {}), ...output(r.state, c) }
  }
  if (a.kind === 'learn' || a.kind === 'rebuild') {
    const items = a.kind === 'rebuild' ? a.skills : [...s.skills.map(k => k.item), a.item], insights = a.kind === 'rebuild' ? items.reduce((n, item) => n + held(s, c, item), 0) : held(s, c, a.item)
    change(next, c, () => plant(next, c, items))
    return { allowed: true, insights, present, ...output(next, c) }
  }
  const charge = String(price(s, c, a)), on = s.boost && s.tick < s.boost.endTick ? s.boost : undefined
  if (a.kind === 'overclock') { const { seconds: _, ...strength } = overclock(s, c); next.boost = { ...(c.ruleVersion > 9 ? { since: on?.since ?? s.tick } : {}), startId: 'quote', endTick: s.tick + 1, cyclesBps: Math.max(strength.cyclesBps, on?.cyclesBps ?? 0), opsBps: Math.max(strength.opsBps, on?.opsBps ?? 0) } }
  if (a.kind === 'startResearch') {
    const { p, seconds } = project(s, c, a.item), done = s.research.find(r => r.feature === a.item)?.level ?? 0
    // As if this level alone had finished, whatever else runs.
    change(next, c, () => study(next, c, a.item, done + 1, p.bonusBps))
    return { allowed: true, price: charge, present, seconds, ...output(next, c) }
  }
  if (a.kind === 'chooseBreakthrough') { change(next, c, () => choose(next, c, a.item)); return { allowed: true, present, ...output(next, c) } }
  if (a.kind === 'choosePair') { const insights = cost6(s, c, a.item); change(next, c, () => join(next, c, a.item)); return { allowed: true, insights, present, ...output(next, c) } }
  if (a.kind === 'openOutpost') { change(next, c, () => settleAt(next, c, a.item, a.companion)); return { allowed: true, insights: c.outposts!.places.find(x => x.item === a.item)!.cost, present, ...output(next, c) } }
  if (a.kind === 'leadOutpost') { change(next, c, () => handOver(next, a.item, a.companion)); return { allowed: true, present, ...output(next, c) } }
  if (a.kind === 'chooseUniverse') { next.universes!.next = tidy(c, a.laws); return { allowed: true, present, ...output(next, c) } }
  if (a.kind === 'chooseHeart') { change(next, c, () => treasure(next, c, a.item)); return { allowed: true, present, ...output(next, c) } }
  if (a.kind !== 'buy') return { allowed: true, price: charge, present, ...output(next, c) }
  change(next, c, () => install(next, c, a.item, big(a.levels)))
  const again = back(s, c, a.item, big(charge))
  return { allowed: true, price: charge, present, most: String(most(s, c, a.item)), ...(again ? { back: String(again) } : {}), ...output(next, c) }
}
