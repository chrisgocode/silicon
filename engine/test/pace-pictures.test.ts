import { readFileSync } from 'node:fs'
import { URL } from 'node:url'
import { expect, test } from 'vitest'
import type { NetworksState } from '../src/index'
import { play } from './pace-awakening-support'

// The tables of the design say how many places a part has and with how many parts the first and the last of them fill. The app's tests compare its own tables with them.
const design = readFileSync(new URL('../../docs/intent/client/client-design.md', import.meta.url), 'utf8')
const feature = (name: string) => name[0]!.toLowerCase() + name.slice(1).replaceAll(' ', '')
const rows = (head: string) => { const from = design.slice(design.indexOf(head)).split('\n').slice(2); return from.slice(0, from.findIndex(l => !l.startsWith('|'))).map(l => l.split('|').slice(1, -1).map(x => x.trim())) }
const number = (text: string) => { const m = /^(?:([\d.]+) × )?10\^(\d+)$/.exec(text); return m ? Number(m[1] ?? 1) * 10 ** Number(m[2]) : Number(text.replaceAll(',', '')) }
const table = rows('| Stage | Compute, first to full |').map(([name, ...parts]) => ({ stage: feature(name!), parts: parts.map(p => p ? p.split(' to ').map(number) as [number, number] : undefined) }))
const fields = ['cores', 'memory', 'supplies', 'links'] as const
/** The share of the way from the first place to the last. */
const filled = (s: NetworksState, stage: string) => table.find(r => r.stage === stage)!.parts.flatMap((p, i) => p ? [Math.min(1, Math.max(0, Math.log(Number(s[fields[i]!]) / p[0]) / Math.log(p[1] / p[0])))] : [])

// @spec CLI-PIC-075
test('every picture from Computer on starts almost empty and ends almost full', () => {
  const late = table.map(r => r.stage).slice(table.findIndex(r => r.stage === 'computer')), wrong: string[] = []
  expect(late).toHaveLength(15)
  let state: NetworksState | undefined
  for (const [i, stage] of late.entries()) {
    state = play({ until: `${stage}.1`, ...(state ? { state: structuredClone(state) } : {}) }).state
    const now = filled(state, stage), before = i ? filled(state, late[i - 1]!) : []
    if (now.some(x => x > 0.25) || before.some(x => x < 0.75)) wrong.push(`${stage}: ${now.map(x => x.toFixed(2))} after ${before.map(x => x.toFixed(2))}`)
  }
  expect(wrong).toEqual([])
}, 600_000)
