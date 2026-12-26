/** Histories as decisions on one shared clock, and the rules for combining two of them. No storage, no platform. */

export interface Body { action: { kind: string; [other: string]: unknown }; activity: 'active' | 'away'; deltaSeconds: number }
/** A decision at an exact tick. `active` describes the time that led up to it. A combined history can need a pause without an ID. */
export interface Item { id: string | null; tick: number; active: boolean; action: Body['action'] }
export interface EngineEvent { action: Body['action']; activity: 'active' | 'away'; deltaSeconds: number; eventId: string }

export function toEvents(items: Item[], start: number): EngineEvent[] {
  let tick = start
  return items.map((i, n) => { const deltaSeconds = i.tick - tick; tick = i.tick; return { action: i.action, activity: i.active ? 'active' : 'away', deltaSeconds, eventId: i.id ?? `pause.${n}` } })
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
export interface Trace { key: string; source: string; kind: string }
export const trace = (e: { kind: string; sourceId: string; targetId: string; level: number; cyclesDelta?: string }): Trace => ({ key: [e.kind, e.sourceId, e.targetId, e.kind === 'grant' ? 0 : e.level, e.cyclesDelta ?? ''].join(' '), source: e.sourceId, kind: e.kind })
/** The source of the first effect that differs, or undefined when both histories had the same outcomes in the same order. */
// @spec MCH-TIME-004, MCH-TIME-015
export function firstDifference(a: Trace[], b: Trace[]): string | undefined {
  for (let i = 0; i < Math.max(a.length, b.length); i++) if (a[i]?.key !== b[i]?.key) return (a[i] ?? b[i])!.source
  return undefined
}
/** Whether a combined history kept every outcome of both branches and spent nothing new on its own. Reaching a stage, a step or the end of a running timer sooner is not a change. `running` starts the Overclock that has not ended yet. */
// @spec MCH-MERGE-002, MCH-MERGE-003, MCH-MERGE-009, MCH-MERGE-010, MCH-MERGE-011, MCH-MERGE-013, MCH-MERGE-014, MCH-MERGE-016, MCH-MERGE-017
export function keepsAll(combined: Trace[], running: string | undefined, ...branches: Trace[][]): boolean {
  const have = new Set(combined.map(t => t.key)), before = new Set(branches.flat().filter(t => t.kind !== 'boostEnded' || t.source !== running).map(t => t.key))
  return !rebuiltApart(branches) && [...before].every(k => have.has(k)) && combined.every(t => before.has(t.key) || ['unlock', 'step', 'grant', 'boostEnded', 'jobFinished'].includes(t.kind))
}
/** Whether one branch rebuilt the tree while another changed it too. Which tree was wanted cannot be told then. What both share is not a difference. */
// @spec MCH-MERGE-012
function rebuiltApart(branches: Trace[][]): boolean {
  const own = branches.map((b, i) => { const others = new Set(branches.filter((_, j) => j !== i).flat().map(t => t.key)); return b.filter(t => (t.kind === 'learned' || t.kind === 'rebuilt') && !others.has(t.key)) })
  return own.every(b => b.length) && own.flat().some(t => t.kind === 'rebuilt')
}
