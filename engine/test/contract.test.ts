import { createHash } from 'node:crypto'
import { readFileSync } from 'node:fs'
import { URL, fileURLToPath } from 'node:url'
import { describe, expect, test } from 'vitest'
import { parse as parseYaml } from 'yaml'
import { EngineHost } from '../src/index'
import type { Engine, Event, State } from '../src/index'
import { active, away, beyondOracle, buy, bytes, canonical, describeEngine, engine, evaluate, event, foundation, inputFor, machine, overclock, parse, quote, random, repeatOff, repeatOn, research, researcher, resumed, run, state, text } from './support'

const raw = (input: string) => parse<any>(engine.evaluate(new TextEncoder().encode(input)))
const busy = (): Event[] => [active(20), buy('core', '40'), overclock(3), away(400), buy('memory', '30'), research('200', 30), repeatOn('2000'), away(9000), active(600)]

// Pins: published rules never change, and these are the ones the API documents (content, catalog lifecycle).
// @spec ECO-CON-017
test('the engine is tested with the published foundation rules', () => {
  const api = parseYaml(readFileSync(fileURLToPath(new URL('../../docs/intent/access/openapi.yaml', import.meta.url)), 'utf8')), example = (path: string, method: string) => api.paths[path][method].responses['200'].content['application/json'].example
  expect(foundation).toEqual(example('/v1/catalogs/{catalogId}', 'get'))
  expect(createHash('sha256').update(canonical(foundation)).digest('hex')).toBe(example('/v1/replays', 'post').head.catalog.digest)
  expect(quote(machine(), { kind: 'buy', item: 'core' })).toMatchObject({ price: foundation.coreBase })
})

describe('calls and results', () => {
  // @spec ECO-CON-001
  test('describe names the contract version, build, supported versions, features and limits', () => {
    const d = describeEngine()
    expect(d.abiMajor).toBe(1)
    expect(d.engineBuild).toMatch(/\S/)
    expect(d.stateVersions).toContain(1)
    expect(d.ruleVersions).toContain(1)
    expect(d.features).toBeInstanceOf(Array)
    expect(d.limits).toEqual({ inputBytes: 1_048_576, outputBytes: 1_048_576 })
  })

  // @spec ECO-CON-002
  test('evaluate returns exactly one kind of result', () => {
    const kinds = [
      evaluate([active(5)]), evaluate(busy(), { state: researcher(), allowance: 1 }),
      evaluate([buy('core', '41')]), evaluate([active(1)], { state: machine({ cores: 0 }) })
    ]
    expect(kinds.map(r => r.result)).toEqual(['complete', 'yield', 'reject', 'fault'])
    const fields: Record<string, string[]> = { complete: ['effects', 'incomeIntervals', 'result', 'state'], yield: ['continuation', 'effects', 'result'], reject: ['index', 'reason', 'result'], fault: ['cause', 'result'] }
    for (const r of kinds) expect(Object.keys(r).sort()).toEqual(fields[r.result])
  })

  // @spec ECO-CON-003, ECO-CON-004
  test('a completed evaluation lists every effect in order with its exact change', () => {
    const r = run([buy('core', '40', 5), overclock(), active(15)].map((e, i) => ({ ...e, eventId: `tap${i}` })))
    expect(r.state.tick).toBe(20)
    expect(r.effects).toEqual([
      { sourceId: 'tap0', kind: 'purchase', targetId: 'core', tick: 5, ordinal: 0, cyclesDelta: '-40', level: 2 },
      { sourceId: 'tap1', kind: 'boostStarted', targetId: 'overclock', tick: 5, ordinal: 1, level: 1 },
      { sourceId: 'tap1', kind: 'boostEnded', targetId: 'overclock', tick: 15, ordinal: 2, level: 0 }
    ])
  })

  // @spec ECO-CON-005
  test('an evaluation that uses up its allowance yields the effects so far', () => {
    const r = evaluate(busy(), { state: researcher(), allowance: 2 })
    if (r.result !== 'yield') throw new Error(`expected yield, got ${r.result}`)
    expect(r.effects.length).toBeGreaterThan(0)
    expect(r.continuation).toBeDefined()
    expect(r.effects).toEqual(run(busy().map((e, i) => ({ ...e, eventId: `x${i}` })), { state: researcher() }).effects.slice(0, r.effects.length).map((e, i) => ({ ...e, sourceId: r.effects[i]!.sourceId })))
  })

  // @spec ECO-CON-006
  test.each([1, 2, 3, 7])('resuming with an allowance of %i matches one uninterrupted evaluation', allowance => {
    const events = busy(), whole = run(events, { state: researcher() }), parts = resumed(events, allowance, { state: researcher() })
    expect(parts.yields).toBeGreaterThan(0)
    expect(canonical(parts.state)).toBe(canonical(whole.state))
    expect(parts.effects).toEqual(whole.effects)
  })

  // @spec ECO-CON-007
  test('a continuation cannot be used with different input', () => {
    const events = busy(), first = evaluate(events, { state: researcher(), allowance: 1 })
    if (first.result !== 'yield') throw new Error(`expected yield, got ${first.result}`)
    const input = inputFor(events, { state: researcher({ cycles: '100001' }), allowance: 1 })
    expect(raw(canonical({ ...input, continuation: first.continuation }))).toMatchObject({ result: 'fault' })
  })
})

describe('refusals', () => {
  const rich = { cycles: '1000000' }
  // @spec ECO-CON-008
  test.each([
    ['insufficientCycles', machine({ cycles: '39' }), buy('core', '40')],
    ['maxLevel', machine({ ...rich, cores: 1000 }), buy('core', '40000000')],
    ['cooling', machine({ cooldownUntil: 1 }), overclock()],
    ['slotBusy', researcher({ job: { startId: 'j', level: 1, dueTick: 180, paid: '200', bonusBps: 500 } }), research('400')],
    ['locked', machine(rich), research('200')],
    ['priceChanged', machine(rich), buy('core', '39')]
  ] as [string, State, Event][])('%s is reported with the position of the refused event', (reason, s, refused) => {
    expect(evaluate([active(0), refused, active(5)], { state: s })).toEqual({ result: 'reject', index: 1, reason })
  })

  // @spec ECO-CON-009
  test('a quoted cost that is too high is refused as well as one that is too low', () => {
    for (const cost of ['39', '41']) expect(evaluate([buy('core', cost)])).toEqual({ result: 'reject', index: 0, reason: 'priceChanged' })
    expect(state([buy('core', '40')]).cores).toBe(2)
  })

  // @spec ECO-CON-020
  test.each([
    ['locked', machine({ cycles: '0', researchLevel: 10 }), research('1')],
    ['maxLevel', researcher({ researchLevel: 9, cycles: '0', job: { startId: 'j', level: 10, dueTick: 9, paid: '2000', bonusBps: 500 } }), research('1')],
    ['maxLevel', machine({ cores: 1000, cycles: '0' }), buy('core', '1')],
    ['slotBusy', researcher({ cycles: '0', job: { startId: 'j', level: 1, dueTick: 9, paid: '200', bonusBps: 500 } }), research('1')],
    ['priceChanged', machine({ cycles: '0' }), buy('core', '1')]
  ] as [string, State, Event][])('%s wins when several reasons apply', (reason, s, refused) => {
    expect(evaluate([refused], { state: s })).toMatchObject({ result: 'reject', reason })
  })
})

describe('faults', () => {
  // @spec ECO-CON-010
  test.each([
    ['malformed', canonical({ ...inputFor([]), events: 'none' })],
    ['malformed', '{'],
    ['versionMismatch', canonical(inputFor([], { catalog: { ...foundation, ruleVersion: 99 } }))],
    ['versionMismatch', canonical(inputFor([], { state: machine({ stateVersion: 99 }) }))],
    ['invalidState', canonical(inputFor([], { state: machine({ cyclesRemainder: 1000 }) }))]
  ])('%s input is a fault that names its cause', (cause, input) => {
    expect(raw(input)).toEqual({ result: 'fault', cause })
  })

  // @spec ECO-CON-018
  test('input above 1 MiB is refused and input just below it is not', () => {
    const pad = (size: number) => { const base = inputFor([event(0, { kind: 'wait' }, 'active', 'x')]); const room = size - canonical(base).length; return canonical({ ...base, events: [{ ...base.events[0]!, eventId: 'x'.repeat(room + 1) }] }) }
    expect(raw(pad(1_048_577))).toEqual({ result: 'fault', cause: 'exhaustedMemory' })
    expect(raw(pad(1_048_576)).result).not.toBe('yield')
    expect(raw(pad(1_048_576))).not.toEqual({ result: 'fault', cause: 'exhaustedMemory' })
  })

  // @spec ECO-NUM-002
  test.each([
    ['a duplicate key', (s: string) => s.replace('"cores":1', '"cores":1,"cores":1')],
    ['a fraction', (s: string) => s.replace('"cores":1', '"cores":1.5')],
    ['an exponent', (s: string) => s.replace('"cores":1', '"cores":1e0')],
    ['a leading zero in an amount', (s: string) => s.replace('"cycles":"100"', '"cycles":"0100"')],
    ['a signed amount', (s: string) => s.replace('"cycles":"100"', '"cycles":"+100"')]
  ])('%s is malformed', (_name, damage) => {
    const good = canonical(inputFor([], { state: machine() })), bad = damage(good)
    expect(bad).not.toBe(good)
    expect(raw(good).result).toBe('complete')
    expect(raw(bad)).toEqual({ result: 'fault', cause: 'malformed' })
  })
})

describe('quotes', () => {
  // @spec ECO-CON-013
  test('an allowed purchase shows its price, new rates and limiting resource', () => {
    expect(quote(machine(), { kind: 'buy', item: 'core' })).toEqual({ allowed: true, price: '40', rates: { operationsMilli: '12000', cyclesMilli: '12000' }, limiting: ['memory'] })
    expect(quote(machine({ cores: 2 }), { kind: 'buy', item: 'memory' })).toEqual({ allowed: true, price: '30', rates: { operationsMilli: '16000', cyclesMilli: '16000' }, limiting: ['core'] })
    expect(quote(machine(), { kind: 'overclock' })).toMatchObject({ allowed: true, price: '0', rates: { operationsMilli: '24000', cyclesMilli: '16000' } })
  })

  // @spec ECO-CON-014
  test('a refused quote gives the same reason as a refused event', () => {
    const cases: [State, Event][] = [
      [machine({ cycles: '1' }), buy('core', '40')], [machine({ cores: 1000 }), buy('core', '40000000')],
      [machine({ cooldownUntil: 50 }), overclock()], [machine(), research('200')], [researcher({ cycles: '0' }), research('200')]
    ]
    for (const [s, e] of cases) {
      const rejected = evaluate([e], { state: s })
      if (rejected.result !== 'reject') throw new Error(`expected reject, got ${rejected.result}`)
      const { quotedCost: _, ...proposal } = e.action as any
      expect(quote(s, proposal)).toEqual({ allowed: false, reason: rejected.reason })
    }
  })

  // @spec ECO-CON-015
  test('asking for a quote does not change what happens next', () => {
    const s = researcher(), before = canonical(s), untouched = canonical(state([active(60)], { state: s }))
    quote(s, { kind: 'startResearch', item: 'parallelism' })
    expect(canonical(s)).toBe(before)
    expect(canonical(state([active(60)], { state: s }))).toBe(untouched)
  })
})

describe('repeatable and exact', () => {
  // @spec ECO-CON-016
  test('the answer does not depend on the clock, randomness, locale or network of its host', () => {
    const input = bytes(inputFor(busy(), { state: researcher() })), first = text(engine.evaluate(input))
    const saved = { now: Date.now, random: Math.random, fetch: globalThis.fetch, locale: Number.prototype.toLocaleString }
    const forbidden = () => { throw new Error('the engine used its host') }
    try {
      Date.now = forbidden; Math.random = forbidden; globalThis.fetch = forbidden as never; Number.prototype.toLocaleString = forbidden
      expect(text(engine.evaluate(input))).toBe(first)
    } finally { Date.now = saved.now; Math.random = saved.random; globalThis.fetch = saved.fetch; Number.prototype.toLocaleString = saved.locale }
  })

  // @spec ECO-NUM-001
  test('results are canonical JSON', () => {
    const output = text(engine.evaluate(bytes(inputFor(busy(), { state: researcher() }))))
    expect(output).toBe(canonical(JSON.parse(output)))
    expect(text(engine.describe())).toBe(canonical(describeEngine()))
  })

  // @spec ECO-NUM-003
  test('amounts are whole decimal strings of up to 256 digits', () => {
    const cycles = '9'.repeat(200), s = state([active(1)], { state: machine({ cycles }) })
    expect(s.cycles).toBe(String(BigInt(cycles) + 8n))
    expect(state([active(0)], { state: machine({ cycles: '9'.repeat(256) }) }).cycles).toHaveLength(256)
    expect(raw(canonical(inputFor([], { state: machine({ cycles: '9'.repeat(257) }) })))).toMatchObject({ result: 'fault' })
  })

  // @spec ECO-NUM-004
  test('a result above 256 digits is a fault and changes nothing', () => {
    const s = machine({ cycles: '9'.repeat(256) }), before = canonical(s)
    expect(evaluate([active(1)], { state: s })).toEqual({ result: 'fault', cause: 'numericLimit' })
    expect(canonical(s)).toBe(before)
  })
  // @spec ECO-NUM-003, ECO-NUM-004
  test('the largest 256-digit amount is allowed and one more is a fault', () => {
    const second = BigInt(state([active(1)], { state: machine({ cycles: '0' }) }).cycles), top = 10n ** 256n - 1n
    expect(state([active(1)], { state: machine({ cycles: String(top - second) }) }).cycles).toBe('9'.repeat(256))
    expect(evaluate([active(1)], { state: machine({ cycles: String(top - second + 1n) }) })).toEqual({ result: 'fault', cause: 'numericLimit' })
  })
})

describe.skipIf(beyondOracle)('the host around the engine', () => {
  const fake = (evaluateWith: () => Uint8Array): Engine => ({ describe: () => bytes({}), quote: () => bytes({}), evaluate: evaluateWith })
  // @spec ECO-CON-012
  test('an instance that traps is thrown away and gives no output', async () => {
    let made = 0
    const host = new EngineHost(() => { const id = ++made; return fake(() => { if (id === 1) throw new WebAssembly.RuntimeError('unreachable'); return bytes({ id }) }) })
    await expect(host.use(e => e.evaluate(bytes({})))).rejects.toThrow('unreachable')
    expect(parse(await host.use(e => e.evaluate(bytes({}))))).toEqual({ id: 2 })
  })

  // @spec ECO-CON-019
  test('overlapping evaluations never share an instance', async () => {
    const host = new EngineHost(() => fake(() => bytes({}))), inUse = new Set<Engine>()
    await Promise.all(Array.from({ length: 8 }, () => host.use(async e => {
      expect(inUse.has(e)).toBe(false)
      inUse.add(e)
      await new Promise(done => setTimeout(done, 2))
      inUse.delete(e)
    })))
  })
})

describe('random histories against the independent calculator', () => {
  /** Builds a legal random history by asking the engine for prices as it goes. */
  function history(seed: number) {
    const pick = random(seed), start = pick(2) ? researcher({ cycles: String(pick(5000)) }) : machine()
    const events: Event[] = []
    let s = start
    for (let i = 0; i < 25; i++) {
      const gap = pick(3) ? pick(200) : pick(4000), activity = pick(2) ? 'active' as const : 'away' as const
      const settled = state([event(gap, { kind: 'wait' }, activity)], { state: s })
      const choices: Event['action'][] = [{ kind: 'wait' }, { kind: 'overclock' }, { kind: 'repeatOff' }]
      for (const item of ['core', 'memory'] as const) { const q = quote(settled, { kind: 'buy', item }); if ('allowed' in q && q.allowed) choices.push({ kind: 'buy', item, quotedCost: q.price }) }
      const q = quote(settled, { kind: 'startResearch', item: 'parallelism' })
      if ('allowed' in q && q.allowed) choices.push({ kind: 'startResearch', item: 'parallelism', quotedCost: q.price }, { kind: 'repeatOn', ceiling: String(pick(3000)) })
      let action = choices[pick(choices.length)]!
      if (action.kind === 'overclock' && settled.tick < settled.cooldownUntil) action = { kind: 'wait' }
      const e = event(gap, action, activity, `s${seed}.${i}`)
      events.push(e); s = state([e], { state: s })
    }
    return { start, events }
  }
  // @spec ECO-CON-017
  test('the engine and the calculator agree byte for byte on 60 histories', async () => {
    const { referenceEngine } = await import('./reference')
    for (let seed = 1; seed <= 60; seed++) {
      const { start, events } = history(seed)
      const mine = run(events, { state: start }), theirs = run(events, { state: start, engine: referenceEngine })
      expect(canonical(mine.state), `seed ${seed}`).toBe(canonical(theirs.state))
      expect(mine.effects, `seed ${seed}`).toEqual(theirs.effects)
    }
  }, 60_000)

  // @spec ECO-NUM-008, ECO-MILE-006
  test('splitting a history at random seconds changes no balance, remainder or unlock', () => {
    for (let seed = 100; seed <= 140; seed++) {
      const { start, events } = history(seed), pick = random(seed)
      const split = events.flatMap(e => { const at = pick(e.deltaSeconds + 1); return [event(at, { kind: 'wait' }, e.activity), { ...e, deltaSeconds: e.deltaSeconds - at }] })
      expect(canonical(state(split, { state: start })), `seed ${seed}`).toBe(canonical(state(events, { state: start })))
      let step = start
      for (const e of split) step = state([e], { state: step })
      expect(canonical(step), `seed ${seed}, one call each`).toBe(canonical(state(events, { state: start })))
    }
  }, 60_000)

  // @spec ECO-RES-011
  test('turning repeat off twice is accepted and changes no balance or level', () => {
    const once = state([repeatOff(5)], { state: researcher() }), twice = state([repeatOff(5), repeatOff()], { state: researcher() })
    expect(canonical(twice)).toBe(canonical(once))
    expect(once).toMatchObject({ cycles: '100040', operations: '1040', researchLevel: 0 })
  })
})
