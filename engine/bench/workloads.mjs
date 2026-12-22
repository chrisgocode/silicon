// The feasibility workloads from docs/intent/economy/decisions/portable-engine.md, as canonical inputs.
import { readFileSync } from 'node:fs'
const corpus = JSON.parse(readFileSync(new URL('../corpus/foundation-1.json', import.meta.url), 'utf8'))
const foundation = JSON.parse(corpus[0].input).catalog
const canonical = value => JSON.stringify(value, (_, v) => v && typeof v === 'object' && !Array.isArray(v) ? Object.fromEntries(Object.entries(v).sort(([a], [b]) => a < b ? -1 : 1)) : v)

const rich = { cooldownUntil: 0, cores: 1, cycles: '9'.repeat(250), cyclesRemainder: 0, memory: 1, operations: '5000', opsRemainder: 0, researchBonusBps: 0, researchLevel: 0, stateVersion: 1, tick: 0,
  unlocks: ['parallelism', 'logicGate'].map(feature => ({ catalogId: foundation.catalogId, feature, source: feature, tick: 0 })) }
const cost = (base, level) => String(BigInt(base) * BigInt(level) ** 2n)
/** Alternating purchases, one every `delta` seconds, at the prices the player would see. */
function buys(count, delta, catalog = foundation) {
  let cores = 1, memory = 1
  return Array.from({ length: count }, (_, i) => {
    const core = i % 2 === 0, action = { item: core ? 'core' : 'memory', kind: 'buy', quotedCost: core ? cost(catalog.coreBase, cores++) : cost(catalog.memoryBase, memory++) }
    return { action, activity: 'active', deltaSeconds: delta, eventId: `event-${String(i).padStart(26, '0')}` }
  })
}
const input = (events, { state = rich, catalog = foundation, allowance = 1_000_000 } = {}) => canonical({ catalog, context: { eventAllowance: allowance, initialTick: state.tick, mode: 'solo', targetTick: events.reduce((t, e) => t + e.deltaSeconds, state.tick) }, events, state })
const wait = (deltaSeconds, activity = 'active', eventId = 'wait') => ({ action: { kind: 'wait' }, activity, deltaSeconds, eventId })

const large = { ...foundation, maxLevel: 1_000_000, coreBase: '1' + '0'.repeat(200), memoryBase: '1' + '0'.repeat(200), research: { ...foundation.research, limit: 1_000_000, baseCost: '1' + '0'.repeat(200) } }
const day = [...buys(500, 118), wait(7200 * 2, 'away', 'night'), wait(10, 'active', 'back'), wait(9000, 'away', 'nap')]
day.splice(20, 0, { action: { item: 'parallelism', kind: 'startResearch', quotedCost: '200' }, activity: 'active', deltaSeconds: 1, eventId: 'research' }, { action: { kind: 'overclock' }, activity: 'active', deltaSeconds: 1, eventId: 'boost' })
const heavy = { ...rich, cycles: '8' + '9'.repeat(255), repeatCeiling: '9'.repeat(255) }
const slow = delta => input([wait(delta)], { state: { ...rich, unlocks: [...rich.unlocks, { catalogId: foundation.catalogId, feature: 'register', source: 'register', tick: 0 }] } })

/** name → { call, input }. The heavy replay is split into 128-decision requests, as the server does. */
export const workloads = {
  quote: { call: 'quote', input: canonical({ action: { item: 'core', kind: 'buy' }, catalog: foundation, state: rich }) },
  purchase: { call: 'evaluate', input: input(buys(1, 5)) },
  minute: { call: 'evaluate', input: slow(60) },
  year: { call: 'evaluate', input: slow(365 * 86400) },
  '128 decisions': { call: 'evaluate', input: input(buys(128, 5)) },
  '128 decisions, 256 digits': { call: 'evaluate', input: input(buys(128, 2, large), { state: heavy, catalog: large }) },
  'one day, 500 decisions': { call: 'evaluate', input: input(day) },
}
export const heavyReplay = Array.from({ length: 79 }, (_, chunk) => chunk).reduce((parts, chunk) => {
  parts.push(buys(10_000, 259, large).slice(chunk * 128, chunk * 128 + 128)); return parts }, [])
export const replayInput = (events, state) => input(events, { state: state ?? heavy, catalog: large })
export const percentiles = samples => { const s = [...samples].sort((a, b) => a - b), at = p => s[Math.min(s.length - 1, Math.ceil(p * s.length) - 1)]; return { n: s.length, p50: at(.5), p95: at(.95), p99: at(.99) } }
