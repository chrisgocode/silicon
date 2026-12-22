// Cloudflare compiles the module at deployment and hands it over ready to start.
// @ts-ignore The import is a WebAssembly.Module in the Worker.
import engine from '../dist/silicon-engine.wasm'

export default engine as WebAssembly.Module
