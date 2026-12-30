// Real decisions of a machine at Neural Network, for the load test (ECO-PERF-009).
// The rules are networks.1 with a richer start, so a new player gets there in one upload. Everything after that is as large as in the real game.
import { randomUUID } from 'node:crypto'
import { readFileSync } from 'node:fs'

/** The published engine module, called as in engine/src/index.ts. */
function createEngine() {
  const wasm = new WebAssembly.Instance(new WebAssembly.Module(readFileSync('engine/dist/silicon-engine.wasm')), {}).exports
  const call = work => input => {
    const pointer = wasm.silicon_reserve(input.length); new Uint8Array(wasm.memory.buffer, pointer, input.length).set(input)
    const answer = work(pointer, input.length), length = new DataView(wasm.memory.buffer).getUint32(answer, true), copy = new Uint8Array(wasm.memory.buffer, answer + 4, length).slice()
    wasm.silicon_release_answer(answer); wasm.silicon_release(pointer, input.length)
    return copy
  }
  return { evaluate: call(wasm.silicon_evaluate), quote: call(wasm.silicon_quote) }
}

const sort = v => Array.isArray(v) ? v.map(sort) : v && typeof v === 'object' ? Object.fromEntries(Object.keys(v).sort().map(k => [k, sort(v[k])])) : v
export const canonical = v => JSON.stringify(sort(v)), bytes = v => new TextEncoder().encode(canonical(v)), read = b => JSON.parse(new TextDecoder().decode(b))
export const catalog = { ...JSON.parse(readFileSync('engine/catalogs/networks.1.json', 'utf8')), minimumBuild: 1, startCycles: '1' + '0'.repeat(98) }

export class LateMachine {
  engine = createEngine(); state; next = 1; turn = 0; tick = 0
  constructor() { this.state = this.run([]) }
  run(events) {
    let o = { state: this.state }
    o = read(this.engine.evaluate(bytes({ catalog, context: { eventAllowance: 10_000, initialTick: this.tick, mode: 'solo', targetTick: this.tick + events.reduce((n, e) => n + e.deltaSeconds, 0) }, events, ...(this.state ? { state: this.state } : {}) })))
    if (o.result !== 'complete') throw new Error(JSON.stringify(o).slice(0, 300))
    this.tick = o.state.tick
    return o.state
  }
  quote(action) { return read(this.engine.quote(bytes({ catalog, state: this.state, action }))) }
  /** One decision after some seconds, or nothing if it is not on offer then. */
  decide(proposal, seconds, share = 1) {
    if (seconds) { this.state = this.run([{ eventId: 'w', deltaSeconds: seconds, activity: 'active', action: { kind: 'wait' } }]); this.waited = (this.waited ?? 0) + seconds }
    let action = proposal
    if (proposal.kind === 'buy') {
      const one = this.quote({ ...proposal, levels: '1' })
      if (!one.allowed) return
      const n = share && one.most ? BigInt(one.most) / BigInt(share) : 1n, levels = String(n > 0n ? n : 1n), q = this.quote({ ...proposal, levels })
      if (!q.allowed) return
      action = { ...proposal, levels, quotedCost: q.price }
    } else if (['startResearch', 'startTask', 'learn', 'chooseBreakthrough'].includes(proposal.kind)) {
      const q = this.quote(proposal)
      if (!q.allowed) return
      if (proposal.kind === 'startResearch') action = { ...proposal, quotedCost: q.price }
      if (proposal.kind === 'learn') action = { ...proposal, quotedInsights: q.insights }
    }
    const e = { eventId: randomUUID(), sequence: this.next, deltaSeconds: 0, activity: 'active', action }
    try { const { sequence, ...plain } = e; this.state = this.run([plain]) } catch { return }
    e.deltaSeconds = this.waited ?? 0; this.waited = 0; this.next++
    return e
  }
  /** Buys everything that is on offer until the machine is at Neural Network. */
  *arrive() {
    const items = [...catalog.parts, ...catalog.upgrades].map(x => x.item), skills = catalog.tree.flatMap(b => b.places.flat())
    for (let round = 0; !this.state.unlocks.some(u => u.feature === 'neuralNetwork'); round++) {
      if (round > 300) throw new Error('Neural Network is out of reach')
      let first = 60
      for (const item of items) { const e = this.decide({ kind: 'buy', item }, first, 4); if (e) { first = 0; yield e } }
      for (const d of catalog.designs) if (!this.state.designs.some(x => x.item === d.item)) { const e = this.decide({ kind: 'buy', item: d.item }, 0, 0); if (e) yield e }
      for (const s of skills) if (!this.state.skills.some(x => x.item === s.item)) { const e = this.decide({ kind: 'learn', item: s.item }, 0); if (e) yield e }
      for (const b of catalog.breakthroughs) { const e = this.decide({ kind: 'chooseBreakthrough', item: b.item }, 0); if (e) yield e }
    }
  }
  /** What a player does in a visit: parts, upgrades, research, jobs and Overclock, some seconds apart. */
  *play() {
    const turns = [...catalog.parts, ...catalog.upgrades].map(x => ({ kind: 'buy', item: x.item })).flatMap((x, i) => i % 5 ? [x] : [x, { kind: 'overclock' }, ...catalog.research.map(r => ({ kind: 'startResearch', item: r.feature })), ...catalog.tasks.kinds.map(k => ({ kind: 'startTask', item: k.item }))])
    for (;;) { const e = this.decide(turns[this.turn++ % turns.length], 5, 1000); if (e) yield e }
  }
}
