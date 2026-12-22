// Measures one or more compiled engines in Node. Usage: node engine/bench/run.mjs [module.wasm ...]
// Times are from this computer. They compare candidates and say nothing certain about Cloudflare or an iPhone.
import { readFileSync } from 'node:fs'
import { gzipSync } from 'node:zlib'
import { heavyReplay, percentiles, replayInput, workloads } from './workloads.mjs'
const files = process.argv.slice(2).length ? process.argv.slice(2) : ['engine/dist/silicon-engine.wasm']
const encode = new TextEncoder(), decode = new TextDecoder(), ms = v => v.toFixed(3)
function start(module) {
  const w = new WebAssembly.Instance(module, { wasi_snapshot_preview1: { random_get: () => 0 } }).exports
  w._initialize?.()
  const call = (name, bytes) => {
    const p = w.silicon_reserve(bytes.length); new Uint8Array(w.memory.buffer, p, bytes.length).set(bytes)
    const a = w[`silicon_${name}`](p, bytes.length), n = new DataView(w.memory.buffer).getUint32(a, true), out = new Uint8Array(w.memory.buffer, a + 4, n).slice()
    w.silicon_release_answer(a); w.silicon_release(p, bytes.length); return out
  }
  return { call, memory: () => w.memory.buffer.byteLength }
}
const answers = []
for (const file of files) {
  const bytes = readFileSync(file), t = performance.now(), module = new WebAssembly.Module(bytes)
  console.log(`\n${file}\n  ${bytes.length} bytes, gzip ${gzipSync(bytes).length}, compile ${ms(performance.now() - t)} ms, imports ${WebAssembly.Module.imports(module).length}`)
  const seen = []
  for (const [name, { call, input }] of Object.entries(workloads)) {
    const data = encode.encode(input), fresh = [], warm = []; let peak = 0
    for (let i = 0; i < 30; i++) { const a = performance.now(), e = start(module); e.call(call, data); fresh.push(performance.now() - a); peak = Math.max(peak, e.memory()) }
    const e = start(module); for (let i = 0; i < 200; i++) e.call(call, data)
    for (let i = 0; i < 200; i++) { const a = performance.now(); e.call(call, data); warm.push(performance.now() - a) }
    const out = decode.decode(e.call(call, data)), f = percentiles(fresh), w = percentiles(warm); seen.push(out)
    if (/"(fault|reject)"/.test(out)) console.log('  !!', name, out.slice(0, 200))
    console.log(`  ${name.padEnd(28)} fresh p50/p95 ${ms(f.p50)}/${ms(f.p95)}   warm p50/p95/p99 ${ms(w.p50)}/${ms(w.p95)}/${ms(w.p99)}   memory ${peak / 1024} KiB (then ${e.memory() / 1024})   in ${data.length} out ${out.length}`)
  }
  const e = start(module), times = []; let state
  for (const events of heavyReplay) {
    const data = encode.encode(replayInput(events, state)), a = performance.now(), out = e.call('evaluate', data); times.push(performance.now() - a)
    const text = decode.decode(out); state = JSON.parse(text).state; seen.push(text); if (!state) { console.log('  !! replay', text.slice(0, 200)); break }
  }
  const r = percentiles(times); console.log(`  heavy replay: 10,000 decisions in ${times.length} calls, p50/p95/p99 ${ms(r.p50)}/${ms(r.p95)}/${ms(r.p99)}, total ${ms(times.reduce((a, b) => a + b))} ms, memory ${e.memory() / 1024} KiB`)
  answers.push(seen)
}
if (answers.length > 1) console.log('\nanswers identical:', answers.every(a => JSON.stringify(a) === JSON.stringify(answers[0])))
