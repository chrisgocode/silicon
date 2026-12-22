import compiled from '#engine-module'
import type { Engine } from './contract'
export * from './contract'

/** What the module exports. Pointers are offsets into its own memory. See engine/rust/src/ffi.rs. */
interface Exports {
  memory: WebAssembly.Memory
  silicon_abi(): number
  silicon_reserve(length: number): number
  silicon_release(input: number, length: number): void
  silicon_release_answer(answer: number): void
  silicon_describe(): number
  silicon_evaluate(input: number, length: number): number
  silicon_quote(input: number, length: number): number
}
const LIMIT = 1 << 20

/** A fresh engine with its own memory. It has no imports, so it cannot reach a clock, network or anything else. */
export function createEngine(module: WebAssembly.Module = compiled): Engine {
  const wasm = new WebAssembly.Instance(module, {}).exports as unknown as Exports
  if (wasm.silicon_abi() !== 1) throw new Error('The engine module has an unsupported ABI version')
  const answer = (pointer: number): Uint8Array => {
    // Memory may have grown and moved during the call, so views are made only now.
    const size = wasm.memory.buffer.byteLength
    if (pointer <= 0 || pointer + 4 > size) throw new WebAssembly.RuntimeError('The engine returned no answer')
    const length = new DataView(wasm.memory.buffer).getUint32(pointer, true)
    if (length > LIMIT || pointer + 4 + length > size) throw new WebAssembly.RuntimeError('The engine returned a broken answer')
    const copy = new Uint8Array(wasm.memory.buffer, pointer + 4, length).slice()
    wasm.silicon_release_answer(pointer)
    return copy
  }
  const call = (operation: (input: number, length: number) => number) => (input: Uint8Array) => {
    // One byte over the limit is enough for the engine to refuse it. Larger input is not copied.
    const length = Math.min(input.length, LIMIT + 1), pointer = wasm.silicon_reserve(length)
    new Uint8Array(wasm.memory.buffer, pointer, length).set(input.subarray(0, length))
    const result = answer(operation(pointer, length))
    wasm.silicon_release(pointer, length)
    return result
  }
  return { describe: () => answer(wasm.silicon_describe()), evaluate: call(wasm.silicon_evaluate), quote: call(wasm.silicon_quote) }
}

/** Lends each piece of work its own engine. An engine that fails is dropped, never reused. */
// @spec ECO-CON-012, ECO-CON-019
export class EngineHost {
  private readonly idle: Engine[] = []
  /** `keep` limits how many idle engines hold on to their memory. */
  constructor(readonly create: () => Engine = createEngine, readonly keep = 2) {}
  async use<T>(work: (engine: Engine) => T | Promise<T>): Promise<T> {
    const engine = this.idle.pop() ?? this.create()
    const result = await work(engine)
    if (this.idle.length < this.keep) this.idle.push(engine)
    return result
  }
}
