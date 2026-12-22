// Builds the engine for the Worker and records exactly what was built. `--check` rebuilds and compares.
import { execFileSync } from 'node:child_process'
import { createHash } from 'node:crypto'
import { copyFileSync, readFileSync, writeFileSync } from 'node:fs'
import { homedir } from 'node:os'

const crate = 'engine/rust', target = 'wasm32-unknown-unknown', output = 'engine/dist/silicon-engine.wasm', record = 'engine/dist/manifest.json'
const env = { ...process.env, PATH: `${homedir()}/.cargo/bin:${process.env.PATH}` }
// Paths and names of this computer must not end up in the module, or two computers would build different bytes.
env.CARGO_ENCODED_RUSTFLAGS = [`--remap-path-prefix=${homedir()}/.cargo=/cargo`, `--remap-path-prefix=${process.cwd()}=/silicon`].join('\x1f')
const digest = file => createHash('sha256').update(readFileSync(file)).digest('hex')
execFileSync('cargo', ['build', '--release', '--locked', '--target', target], { cwd: crate, env, stdio: 'inherit' })
const built = `${crate}/target/${target}/release/silicon_engine.wasm`
const manifest = JSON.stringify({
  version: readFileSync(`${crate}/Cargo.toml`, 'utf8').match(/^version = "(.+)"/m)[1], target,
  compiler: execFileSync('rustc', ['--version'], { cwd: crate, env, encoding: 'utf8' }).trim(),
  profile: readFileSync(`${crate}/Cargo.toml`, 'utf8').split('[profile.release]\n')[1].trim().split('\n'),
  lock: digest(`${crate}/Cargo.lock`), sha256: digest(built)
}, null, 2) + '\n'
if (process.argv.includes('--check')) {
  if (digest(output) !== digest(built) || readFileSync(record, 'utf8') !== manifest) { console.error('The committed engine does not match its source. Run npm run build:engine.'); process.exit(1) }
  console.log('The committed engine matches its source.')
} else { copyFileSync(built, output); writeFileSync(record, manifest); console.log(manifest) }
