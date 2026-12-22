import { mkdirSync, readFileSync, writeFileSync } from 'node:fs'
import { dirname } from 'node:path'
import { URL, fileURLToPath } from 'node:url'
import { describe, expect, test } from 'vitest'
import type { Event, State } from '../src/index'
import { referenceEngine } from './reference'
import { active, away, beyondOracle, buy, bytes, canonical, engine, foundation, inputFor, machine, overclock, repeatOff, repeatOn, research, researcher, text } from './support'

/**
 * Pinned calls with the exact bytes every build must return. The iOS package and the Worker read the same file.
 * Rebuild with `CORPUS=write npx vitest run --project engine corpus`, and only when a rule changes on purpose.
 */
const file = fileURLToPath(new URL('../corpus/foundation-1.json', import.meta.url))
interface Case { name: string; call: 'evaluate' | 'quote'; input: string; output: string }

if (process.env.CORPUS === 'write') {
  let n = 0
  const cases: Case[] = [], put = (name: string, call: Case['call'], value: unknown) => { const input = canonical(value); cases.push({ name, call, input, output: text(engine[call](bytes(input))) }) }
  const history = (name: string, events: Event[], state?: State, catalog = foundation) => put(name, 'evaluate', inputFor(events.map(e => ({ ...e, eventId: `c${++n}` })), { catalog, ...(state ? { state } : {}) }))
  history('new machine', [])
  history('worked example', [buy('core', '40', 5), overclock(), active(45), active(15)])
  history('two hours away then more', [away(7200), away(50_000)])
  history('absence ended by a tap', [away(9000), buy('memory', '30'), away(9000)])
  history('research and carried fractions', [research('200'), active(180), research('400'), active(777)], researcher())
  history('repeat up to a ceiling', [repeatOn('800'), away(20_000), repeatOff(), away(50)], researcher({ cycles: '0' }))
  history('everything on one second', [overclock(1)], researcher({ tick: 10, cycles: '392', operations: '9992', repeatCeiling: '1000', boost: { startId: 'b', endTick: 11, cyclesFactor: 1, opsFactor: 1 }, job: { startId: 'j', level: 1, dueTick: 11, paid: '200', bonusBps: 500 } }))
  history('very large amounts', [active(1)], machine({ cycles: '9'.repeat(255), operations: '9'.repeat(255) }))
  history('lower thresholds after a rules change', [active(3)], machine({ tick: 90, operations: '720' }), { ...foundation, catalogId: 'foundation.2', milestones: [{ feature: 'logicGate', operations: '500' }, { feature: 'register', operations: '10000' }] })
  for (const [name, e, s] of [['no money', buy('core', '40'), machine({ cycles: '0' })], ['old price', buy('core', '39'), machine()], ['cooling', overclock(), machine({ cooldownUntil: 9 })], ['locked', research('200'), machine()], ['level limit', buy('core', '40000000'), machine({ cores: 1000 })]] as [string, Event, State][]) history(`refused: ${name}`, [e], s)
  history('too large', [active(1)], machine({ cycles: '9'.repeat(256) }))
  put('quote a core', 'quote', { catalog: foundation, state: machine(), action: { kind: 'buy', item: 'core' } })
  put('quote research', 'quote', { catalog: foundation, state: researcher(), action: { kind: 'startResearch', item: 'parallelism' } })
  put('quote refused', 'quote', { catalog: foundation, state: machine(), action: { kind: 'startResearch', item: 'parallelism' } })
  mkdirSync(dirname(file), { recursive: true })
  writeFileSync(file, JSON.stringify(cases, null, 1) + '\n')
}

describe('pinned corpus', () => {
  const cases = JSON.parse(readFileSync(file, 'utf8')) as Case[]
  // @spec ECO-CON-017
  test.skipIf(beyondOracle).each(cases.map(c => [c.name, c] as const))('%s', (_name, c) => {
    expect(text(engine[c.call](bytes(c.input)))).toBe(c.output)
  })
  // The calculator does not skip quiet time, so it cannot count income intervals. Everything else must match.
  // @spec ECO-CON-017
  test.each(cases.map(c => [c.name, c] as const))('the calculator agrees: %s', (_name, c) => {
    const plain = (s: string) => s.replace(/"incomeIntervals":\d+/, '"incomeIntervals":0')
    expect(plain(text(referenceEngine[c.call](bytes(c.input))))).toBe(plain(c.output))
  })
})
