/** Histories as decisions on one shared clock, and the rules for combining two of them. No storage, no platform. */

export interface Body { action: { kind: string; [other: string]: unknown }; activity: 'active' | 'away'; deltaSeconds: number }
/** A decision at an exact tick. `active` describes the time that led up to it. A combined history can need a pause without an ID. */
export interface Item { id: string | null; tick: number; active: boolean; action: Body['action']; left?: string }
export interface EngineEvent { action: Body['action']; activity: 'active' | 'away'; deltaSeconds: number; eventId: string }

export function toEvents(items: Item[], start: number): EngineEvent[] {
  let tick = start
  return items.map((i, n) => { const deltaSeconds = i.tick - tick; tick = i.tick; return { action: i.left ? { kind: 'wait' } : i.action, activity: i.active ? 'active' : 'away', deltaSeconds, eventId: i.left ? `left.${n}` : i.id ?? `pause.${n}` } })
}
/** Limits every tick, keeping the order. */
export const clamp = (items: Item[], last: number): Item[] => items.map(i => i.tick > last ? { ...i, tick: last } : i)

/** One history from two. Shared decisions appear once, overlapping time counts once, and confirmed decisions go first on a tie. */
// @spec MCH-MERGE-001, MCH-MERGE-007, MCH-MERGE-008, MCH-TIME-011
export function combine(start: number, confirmed: Item[], pending: Item[]): Item[] {
  const known = new Set(confirmed.map(i => i.id)), rest = pending.filter(i => i.id === null || !known.has(i.id))
  // Each list covers its time without gaps, so the first item at or after an edge describes the time before it.
  const cover = [confirmed, pending].map(list => ({ list, at: 0 }))
  const activeBefore = (edge: number) => cover.map(c => { while (c.at < c.list.length && c.list[c.at]!.tick < edge) c.at++; return c.list[c.at]?.active ?? false }).some(Boolean)
  const edges = [...new Set([confirmed, pending].flatMap(list => list.map(i => i.tick)))].sort((a, b) => a - b), out: Item[] = []
  let tick = start, a = 0, b = 0
  for (const edge of edges) {
    const now: Item[] = []
    while (a < confirmed.length && confirmed[a]!.tick === edge) now.push(confirmed[a++]!)
    while (b < rest.length && rest[b]!.tick === edge) now.push(rest[b++]!)
    const active = activeBefore(edge) || edge === tick
    if (!now.length) now.push({ id: null, tick: edge, active, action: { kind: 'wait' } })
    now.forEach((i, n) => out.push({ ...i, tick: edge, active: n === 0 ? active : true }))
    tick = edge
  }
  return out
}

/** What an effect did, without when it happened. */
/** `lab` marks an Overclock that paid lab time. */
export interface Trace { key: string; source: string; kind: string; lab?: true }
export const trace = (e: { kind: string; sourceId: string; targetId: string; level?: number; owned?: string; cyclesDelta?: string; labSeconds?: number }): Trace => ({ key: [e.kind, e.sourceId, e.targetId, e.kind === 'grant' ? 0 : e.level ?? e.owned ?? '', e.cyclesDelta ?? ''].join(' '), source: e.sourceId, kind: e.kind, ...(e.kind === 'boostStarted' && e.labSeconds ? { lab: true as const } : {}) })
const FREE = new Set(['taskStarted', 'taskFinished', 'insights', 'challengeStarted', 'challengeFinished', 'companionArrived', 'companionLevel', 'outpostStage', 'universeStarted', 'universeFinished', 'lawFilled', 'starFilled', 'gift', 'lessons', 'goalFinished', 'prize', 'passLevel', 'passReward', 'passEnded'])
/** An Overclock that starts by itself when the player comes back belongs to that return and not to a decision. */
const freely = (t: Trace) => FREE.has(t.kind) || (t.kind === 'boostStarted' || t.kind === 'boostEnded') && t.source.startsWith('auto.return.')
/** Without what jobs, Challenges, companions, outposts, universes, the goals of the day and the season do by themselves. A job or an Overclock that paid lab time can also move the end of a project. */
// @spec MCH-MERGE-019, MCH-MERGE-021, MCH-MERGE-031, MCH-MERGE-034, MCH-MERGE-037, MCH-MERGE-040, MCH-MERGE-043, MCH-MERGE-045
export const plain = (all: Trace[]) => { const lab = all.some(t => t.kind === 'taskFinished' || t.lab); return all.filter(t => !freely(t) && !(lab && t.kind === 'jobFinished')) }
/** Whether a decision may be left out of a combined history for this reason. `pair` names the pair to which a result belongs. */
// @spec MCH-MERGE-020, MCH-MERGE-022, MCH-MERGE-027, MCH-MERGE-028, MCH-MERGE-032, MCH-MERGE-033, MCH-MERGE-035, MCH-MERGE-036, MCH-MERGE-038, MCH-MERGE-039, MCH-MERGE-041, MCH-MERGE-044, MCH-MERGE-046
export const spare = (all: Item[], at: number, reason: string, pair: (result: string) => string | undefined = () => undefined): boolean => {
  const { kind, item } = all[at]!.action as { kind: string; item?: string }, before = (same: (id: string) => boolean) => all.slice(0, at).some(i => i.action.kind === kind && same(i.action.item as string))
  if (kind === 'placeOrder') return true
  if (kind === 'startTask') return reason === 'locked' || reason === 'slotBusy'
  if (kind === 'setOrders' || kind === 'setAutoTasks' || kind === 'nextTask') return reason === 'locked'
  if (kind === 'choosePair') return ['maxLevel', 'priceChanged', 'locked'].includes(reason) && before(id => pair(id) === pair(item!))
  // An outpost keeps the earlier opening and the earlier leader. What the later one would have paid stays unspent.
  if (kind === 'openOutpost' || kind === 'leadOutpost') return reason === 'locked' || reason === 'maxLevel'
  // The choice of a pair is for one universe and the union may have begun it. A heart that found no star is not lost, the star already has one.
  if (kind === 'chooseUniverse') return reason === 'locked' || reason === 'maxLevel'
  // The union may have started Daily, finished or swapped the goal, or opened the prize already, and collected what waited.
  if (kind === 'startDaily' || kind === 'swapGoal' || kind === 'openPrize' || kind === 'collectPass' || kind === 'chooseHeart') return reason === 'locked'
  return kind === 'chooseBreakthrough' && reason === 'maxLevel' && before(id => id === item)
}
/** The source of the first effect that differs, or undefined when both histories had the same outcomes in the same order. */
// @spec MCH-TIME-004, MCH-TIME-015, MCH-TIME-016
export function firstDifference(a: Trace[], b: Trace[]): string | undefined {
  [a, b] = [plain(a), plain(b)]
  for (let i = 0; i < Math.max(a.length, b.length); i++) if (a[i]?.key !== b[i]?.key) return (a[i] ?? b[i])!.source
  return undefined
}
/** Whether a combined history kept every outcome of both branches and spent nothing new on its own. Reaching a stage, a step or the end of a running timer sooner is not a change. `running` starts the Overclock that has not ended yet. An order placed by hand buys what it finds, so nothing of `ordered` counts. */
// @spec MCH-MERGE-002, MCH-MERGE-003, MCH-MERGE-009, MCH-MERGE-010, MCH-MERGE-011, MCH-MERGE-013, MCH-MERGE-014, MCH-MERGE-016, MCH-MERGE-017, MCH-MERGE-023, MCH-MERGE-024, MCH-MERGE-041, MCH-MERGE-042
export function keepsAll(combined: Trace[], running: string | undefined, left: Set<string | null>, ordered: Set<string | null>, ...branches: Trace[][]): boolean {
  combined = combined.filter(t => !freely(t) && !ordered.has(t.source)); branches = branches.map(b => plain(b).filter(t => !left.has(t.source) && !ordered.has(t.source)))
  const have = new Set(combined.map(t => t.key)), before = new Set(branches.flat().filter(t => t.kind !== 'boostEnded' || t.source !== running).map(t => t.key))
  return !rebuiltApart(branches) && [...before].every(k => have.has(k)) && combined.every(t => before.has(t.key) || ['unlock', 'step', 'grant', 'boostEnded', 'jobFinished'].includes(t.kind))
}
/** Whether one branch rebuilt the tree while another changed it too. Which tree was wanted cannot be told then. What both share is not a difference. */
// @spec MCH-MERGE-012
function rebuiltApart(branches: Trace[][]): boolean {
  const own = branches.map((b, i) => { const others = new Set(branches.filter((_, j) => j !== i).flat().map(t => t.key)); return b.filter(t => (t.kind === 'learned' || t.kind === 'rebuilt') && !others.has(t.key)) })
  return own.every(b => b.length) && own.flat().some(t => t.kind === 'rebuilt')
}
