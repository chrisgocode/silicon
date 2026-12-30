import { readFileSync } from 'node:fs'
import { URL } from 'node:url'
import type { NetworksState } from '../src/index'

// The tables of the design say how many places a part has and with how many parts the first and the last of them fill. The app's tests compare its own tables with them.
const design = readFileSync(new URL('../../docs/intent/client/client-design.md', import.meta.url), 'utf8')
const feature = (name: string) => name[0]!.toLowerCase() + name.slice(1).replaceAll(' ', '')
const rows = (head: string) => { const from = design.slice(design.indexOf(head)).split('\n').slice(2); return from.slice(0, from.findIndex(l => !l.startsWith('|'))).map(l => l.split('|').slice(1, -1).map(x => x.trim())) }
const number = (text: string) => { const m = /^(?:([\d.]+) × )?10\^(\d+)$/.exec(text); return m ? Number(m[1] ?? 1) * 10 ** Number(m[2]) : Number(text.replaceAll(',', '')) }
const table = rows('| Stage | Compute, first to full |').map(([name, ...parts]) => ({ stage: feature(name!), parts: parts.map(p => p ? p.split(' to ').map(number) as [number, number] : undefined) }))
const fields = ['cores', 'memory', 'supplies', 'links'] as const
/** The share of the way from the first place to the last. */
const filled = (s: NetworksState, stage: string) => table.find(r => r.stage === stage)!.parts.flatMap((p, i) => p ? [Math.min(1, Math.max(0, Math.log(Number(s[fields[i]!]) / p[0]) / Math.log(p[1] / p[0])))] : [])

/** The stages between these two that start with more than a quarter of their places filled, or end with less than three quarters. */
export function unlike(play: (o: { until: string; state?: NetworksState }) => { state: NetworksState }, first: string, last: string) {
  const all = table.map(r => r.stage), stages = all.slice(all.indexOf(first), all.indexOf(last) + 1), wrong: string[] = []
  let state: NetworksState | undefined
  for (const [i, stage] of stages.entries()) {
    state = play({ until: `${stage}.1`, ...(state ? { state: structuredClone(state) } : {}) }).state
    const now = filled(state, stage), before = i ? filled(state, stages[i - 1]!) : []
    if (now.some(x => x > 0.25) || before.some(x => x < 0.75)) wrong.push(`${stage}: ${now.map(x => x.toFixed(2))} after ${before.map(x => x.toFixed(2))}`)
  }
  return { stages: stages.length, wrong }
}
