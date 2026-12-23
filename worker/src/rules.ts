/** What a catalog has to meet before saves can use it. The shape of each rule version is checked before, by the API contract. */
import type { DesignsCatalog, MachinesCatalog, Part } from '../../engine/src/index'
import { digest } from './crypto'
import type { Env } from './env'
import { Problem, canonical } from './http'

export interface FoundationCatalog { catalogId: string; ruleVersion: number; stateVersion: number; minimumBuild: number; maxLevel: number; boost: { duration: number; cooldown: number }; research: { feature: string; unlock: string }; milestones: { feature: string; operations: string }[]; [other: string]: unknown }
export type Catalog = FoundationCatalog | MachinesCatalog | DesignsCatalog
/** The shape decides, not the number, because a later rule version can use any of them. */
export const isMachines = (c: Catalog): c is MachinesCatalog => 'cooler' in c
export const isDesigns = (c: Catalog): c is DesignsCatalog => 'designs' in c

/** What each known ID means, for ever. A stage is known by its place among the stages. */
const MEANING: Record<string, string> = {
  core: 'part', memory: 'part', supply: 'part', cooler: 'cooler', overclock: 'boost',
  clock: 'upgrade core', vector: 'upgrade operations', bandwidth: 'upgrade memory', cache: 'upgrade cycles', regulator: 'upgrade supply', capacitor: 'upgrade overclock',
  parallelism: 'project production', lowPower: 'project efficiency', pipelining: 'project production'
}
/** The same from rule 3 on. The first three do what they always did, in the words of that rule. */
const DESIGNS_MEANING: Record<string, string> = {
  cooler: 'upgrade awaySeconds', capacitor: 'upgrade overclockSeconds', lowPower: 'project supply',
  branch: 'upgrade operations', balancing: 'upgrade core', prefetch: 'upgrade cycles', correction: 'upgrade memory', voltage: 'upgrade overclock', standby: 'upgrade away', hotswap: 'upgrade supply',
  copper: 'design core', refresh: 'design memory', bus: 'design core', trench: 'design overclockLength', carry: 'design core', ground: 'design memory', batch: 'design partPrices', heatsink: 'design overclock',
  dualRail: 'design supply', scheduler: 'design researchTime', sleep: 'design away', paging: 'design memory', dualSocket: 'design operations', process: 'design levels', knowledge: 'design production', grid: 'design supply',
  cluster: 'design core', racks: 'design supply', pool: 'design memory', contract: 'design partPrices', nightShift: 'design away', mesh: 'design production', fabric: 'design production',
  lithography: 'project partPrices', cooling: 'project away', distributed: 'project production'
}
const STAGES = ['logicGate', 'register', 'adder', 'processor', 'computer', 'workstation', 'server', 'supercomputer']
const wrong = (reason: string) => new Problem('illegalAction', { reason })
const rising = <T extends number | bigint>(list: T[]) => list.every((x, i) => i === 0 || x > list[i - 1]!)

/** Everything besides parts and stages that has an ID of its own, with what it does. */
function entries(c: Catalog): { id: string; meaning: string }[] {
  if (!isMachines(c) && !isDesigns(c)) return [{ id: c.research.feature, meaning: 'project production' }]
  return [...c.upgrades.map(u => ({ id: u.item, meaning: `upgrade ${u.raises}` })), ...(isDesigns(c) ? c.designs.map(d => ({ id: d.item, meaning: `design ${d.raises}` })) : []), ...c.research.map(p => ({ id: p.feature, meaning: `project ${p.raises}` }))]
}
/** Refuses a catalog that breaks a rule the shape alone cannot express. */
// @spec CAT-PUB-002, CAT-PUB-003, CAT-PUB-004, CAT-PUB-007, CAT-PUB-001, CAT-PUB-017
export async function checkCatalog(env: Env, catalog: Catalog, claimed: string) {
  if (digest(canonical(catalog)) !== claimed) throw wrong('digestMismatch')
  const stages = isMachines(catalog) || isDesigns(catalog) ? catalog.stages : catalog.milestones, names = stages.map(s => s.feature), others = entries(catalog)
  const known = isDesigns(catalog) ? { ...MEANING, ...DESIGNS_MEANING } : { ...DESIGNS_MEANING, ...MEANING }
  if (others.some(o => STAGES.includes(o.id) || (known[o.id] ?? o.meaning) !== o.meaning) || names.some(s => s in known)) throw wrong('reusedId')
  if (new Set([...names, ...others.map(o => o.id)]).size !== names.length + others.length) throw wrong('repeatedId')
  if (!rising(names.filter(s => STAGES.includes(s)).map(s => STAGES.indexOf(s)))) throw wrong('reusedId')
  if (!rising(stages.map(s => BigInt(s.operations)))) throw wrong('unorderedThresholds')
  if (catalog.boost.cooldown < catalog.boost.duration) throw wrong('shortCooldown')
  if (isMachines(catalog)) checkMachines(catalog, names)
  else if (isDesigns(catalog)) checkDesigns(catalog, names)
  else if (catalog.research.feature !== 'parallelism') throw wrong('reusedId') // The only project that rule 1 knows.
  const stored = await env.DB.prepare('select digest from catalog where id = ?').bind(catalog.catalogId).first<{ digest: string }>()
  if (stored && stored.digest !== claimed) throw new Problem('conflict', { reason: 'catalogExists' })
}
// @spec CAT-PUB-008, CAT-PUB-009, CAT-PUB-010, CAT-PUB-011, CAT-PUB-014, CAT-PUB-015
function checkMachines(c: MachinesCatalog, stages: string[]) {
  if (new Set(c.parts.map(p => p.item)).size !== 3 || c.parts.length !== 3) throw wrong('wrongParts')
  const opening = [...c.parts, c.cooler, ...c.upgrades, ...c.research].map(x => x.from)
  if ([...opening, c.planFrom].some(f => f !== undefined && !stages.includes(f))) throw wrong('unknownStage')
  if (c.stages.some(s => s.prices > s.speed)) throw wrong('slowerStage')
  const power = c.parts.find(p => p.item === 'supply')!.from, early = (from: string) => stages.indexOf(from) < stages.indexOf(power!)
  if (!power || c.upgrades.some(u => u.raises === 'supply' && early(u.from)) || c.research.some(p => p.raises === 'efficiency' && early(p.from))) throw wrong('emptyPurchase')
  // The smallest gain is the bonus on one part of a new machine, in thousandths of an Operation. Below 1 it can disappear.
  const rate = (item: string) => c.parts.find(p => p.item === item)!.rate, all = rate('core') + rate('memory')
  const gains = [...c.upgrades.filter(u => u.raises !== 'overclock').map(u => [u.raises, u.bonus] as const), ...c.research.map(p => [p.raises === 'efficiency' ? 'supply' : 'all', p.bonusBps] as const)]
  if (gains.some(([raises, bonus]) => (['core', 'memory', 'supply'].includes(raises) ? rate(raises) : all) * bonus < 10)) throw wrong('emptyPurchase')
}

type Design = DesignsCatalog['designs'][number]
const lowers = (raises: string) => raises === 'partPrices' || raises === 'researchTime'
/** What a design that grows gives at a number owned. */
function grown({ bonus, grows }: Design, owned: number) {
  const all = BigInt(Math.floor(owned / grows!.every)) * BigInt(bonus)
  return grows!.most !== undefined && all > BigInt(grows!.most) ? BigInt(grows!.most) : all
}
// @spec CAT-PUB-016, CAT-PUB-018, CAT-PUB-019, CAT-PUB-020, CAT-PUB-021, CAT-PUB-022, CAT-PUB-028
function checkDesigns(c: DesignsCatalog, stages: string[]) {
  if (new Set(c.parts.map(p => p.item)).size !== 3) throw wrong('wrongParts')
  const levelled = [...c.upgrades, ...c.research.map(p => ({ ...p, bonus: p.bonusBps }))], all = [...levelled, ...c.designs]
  const part = (item: Part) => c.parts.find(p => p.item === item)!, opens = (from?: string) => from === undefined ? -1 : stages.indexOf(from)
  if ([...c.parts, ...all].some(x => x.from !== undefined && !stages.includes(x.from)) || !stages.includes(c.planFrom)) throw wrong('unknownStage')
  if (c.stages.some(s => s.prices > s.speed)) throw wrong('slowerStage')
  if (all.some(x => /\p{C}/u.test(x.name))) throw wrong('badName')
  if (c.upgrades.some(u => u.limit > 1000)) throw wrong('tooManyLevels')
  if (!rising(c.milestones)) throw wrong('unorderedMilestones')
  if (c.parts.some(p => c.milestones.at(-1)! > p.limit)) throw wrong('unreachableMilestone')

  // Nothing on sale may give nothing. The smallest gain is the bonus on one part of a new machine, in thousandths of an
  // Operation, or a second of Overclock. Below 1 it can disappear.
  const power = opens(part('supply').from), gain = ({ raises, bonus }: { raises: string; bonus: number }) => {
    if (raises === 'core' || raises === 'memory' || raises === 'supply') return part(raises).rate * bonus / 10
    if (raises === 'overclockLength') return c.boost.duration * bonus / 10_000
    return ['production', 'operations', 'cycles', 'away'].includes(raises) ? (part('core').rate + part('memory').rate) * bonus / 10 : 1
  }
  if (power < 0 || all.some(x => gain(x) < 1 || x.raises === 'supply' && opens(x.from) < power)) throw wrong('emptyPurchase')
  for (const d of c.designs) {
    if (d.needs.some(n => opens(d.from) < opens(part(n.item).from) || n.count > part(n.item).limit)) throw wrong('impossibleNeed')
    // The smallest number a player can own at that point. The first level of research counts as one before it is finished.
    const { grows } = d, least = grows && (d.needs.find(n => n.item === grows.with)?.count ?? (grows.with === 'supply' ? 0 : 1))
    if (least !== undefined && !grown(d, least)) throw wrong('emptyPurchase')
  }
  const discounts = [...levelled.filter(x => lowers(x.raises)).map(x => x.bonus * x.limit), ...c.designs.filter(d => lowers(d.raises)).map(d => d.grows ? d.grows.most ?? Infinity : d.bonus)]
  if (discounts.some(points => points >= 9000)) throw wrong('largeDiscount')
}

/** Whether a save that moves between two catalogs could lose something it owns or become slower. Rule 1 saves have nothing of the kind. */
export function setsBack(from: Catalog, to: MachinesCatalog | DesignsCatalog): boolean {
  if (isDesigns(to)) return !(isMachines(from) || isDesigns(from)) ? false : slower(from, to) || lacks(from, to) || (isDesigns(from) && weaker(from, to))
  return isMachines(from) && (slower(from, to) || to.cooler.seconds < from.cooler.seconds || missing([...from.upgrades.map(u => u.item), ...from.research.map(p => p.feature), ...from.stages.map(s => s.feature)], to))
}
/** Parts, the allowance and Overclock are not banked, so their numbers may not fall. */
// @spec CAT-PUB-012, CAT-PUB-023
function slower(from: MachinesCatalog | DesignsCatalog, to: MachinesCatalog | DesignsCatalog) {
  const fell = (pick: (c: MachinesCatalog | DesignsCatalog) => number) => pick(to) < pick(from)
  return fell(c => c.awaySeconds) || (isDesigns(to) && fell(c => c.boost.duration)) || fell(c => c.boost.opsFactor) || fell(c => c.boost.cyclesFactor) || from.parts.some(p => fell(c => c.parts.find(q => q.item === p.item)!.rate))
}
// @spec CAT-PUB-013
const missing = (ids: string[], to: MachinesCatalog | DesignsCatalog) => { const kept = new Set([...entries(to).map(e => e.id), ...to.stages.map(s => s.feature)]); return ids.some(id => !kept.has(id)) }
/** What rule 2 called differently. */
const RENAMED: Record<string, string> = { 'upgrade overclock': 'upgrade overclockSeconds', 'project efficiency': 'project supply' }
/** Whether something is gone or means something else. A save keeps a bare number, whose meaning comes from the catalog. */
// @spec CAT-PUB-026, CAT-PUB-029
function lacks(from: MachinesCatalog | DesignsCatalog, to: DesignsCatalog) {
  const now = new Map(entries(to).map(e => [e.id, e.meaning])), before = isMachines(from) ? [...entries(from).map(e => ({ ...e, meaning: RENAMED[e.meaning] ?? e.meaning })), { id: 'cooler', meaning: DESIGNS_MEANING.cooler! }] : entries(from)
  return missing(from.stages.map(s => s.feature), to) || before.some(e => now.get(e.id) !== e.meaning)
}
/** What depends on the number owned, or could together reach a whole price. Both catalogs have the same entries here. */
// @spec CAT-PUB-024, CAT-PUB-025, CAT-PUB-029, CAT-PUB-030
function weaker(from: DesignsCatalog, to: DesignsCatalog) {
  if (from.milestones.some((m, i) => !(to.milestones[i]! <= m))) return true
  if (from.upgrades.some(u => lowers(u.raises) && to.upgrades.find(v => v.item === u.item)!.bonus < u.bonus)) return true
  if (from.research.some(p => lowers(p.raises) && to.research.find(q => q.feature === p.feature)!.bonusBps < p.bonusBps)) return true
  return from.designs.some(old => {
    const next = to.designs.find(d => d.item === old.item)!, a = old.grows, b = next.grows
    if (!a || !b) return a !== b
    if (a.with !== b.with || (b.most !== undefined && b.most < (a.most ?? Infinity))) return true
    // Only the steps of the old design can show a loss, up to its highest value or until both patterns repeat.
    const steps = Math.min(b.every, a.most === undefined ? Infinity : Math.ceil(a.most / old.bonus))
    if (steps > 100_000) return true // Too many to look at. No sensible catalog needs them.
    return Array.from({ length: steps }, (_, i) => (i + 1) * a.every).some(owned => grown(next, owned) < grown(old, owned))
  })
}
