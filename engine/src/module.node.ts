import { readFileSync } from 'node:fs'
import { URL, fileURLToPath } from 'node:url'

// The Workers types say a module cannot be compiled at run time. Node can.
const Module = WebAssembly.Module as unknown as new (bytes: Uint8Array) => WebAssembly.Module

/** The compiled engine for tools and tests that run in Node. */
export default new Module(readFileSync(fileURLToPath(new URL('../dist/silicon-engine.wasm', import.meta.url))))
