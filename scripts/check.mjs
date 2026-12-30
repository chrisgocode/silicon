// Every check that runs on this computer: requirements, types, server and engine tests, app logic tests.
// `npm run check`. A part that fails shows what it said, the other parts still run, and the end lists every part with its time.
import { spawn } from 'node:child_process'
import { existsSync } from 'node:fs'

process.chdir(new URL('..', import.meta.url).pathname)
const seconds = from => `${((performance.now() - from) / 1000).toFixed(1)} s`, begun = performance.now(), results = []
const run = (name, command) => new Promise(done => {
  const from = performance.now(), child = spawn(command, { shell: true, stdio: ['ignore', 'pipe', 'pipe'] })
  let said = ''
  for (const stream of [child.stdout, child.stderr]) stream.setEncoding('utf8').on('data', text => { said += text })
  child.on('close', code => {
    const result = { name, result: code === 0 ? 'passed' : 'FAILED', time: seconds(from) }
    results.push(result)
    console.log(`${result.result} ${name} in ${result.time}${code === 0 ? '' : `\n${said.trimEnd()}\n`}`)
    done()
  })
})
// The quick ones first, so a typing mistake shows within seconds.
await Promise.all([run('requirements', 'npm run --silent trace'), run('types', 'npm run --silent typecheck'), run('pictures', 'node scripts/sprites.mjs --check && node scripts/scenes.mjs --check')])
const long = [['server and engine tests', 'npx vitest run --silent=passed-only']], app = 'scripts/test-app.sh'
if (process.platform === 'linux' && existsSync(app)) long.push(['app logic tests', `bash ${app}`])
else results.push({ name: 'app logic tests', result: 'not run here', time: '' })
// Both use every core, and each needs up to 3 GB. With less memory the computer would swap and take longer.
if (process.availableMemory() > 8 * 2 ** 30) await Promise.all(long.map(part => run(...part)))
else for (const part of long) await run(...part)
console.log(`\n${results.map(r => `${r.name.padEnd(26)}${r.result.padEnd(14)}${r.time}`).join('\n')}\n${'everything'.padEnd(40)}${seconds(begun)}`)
process.exit(results.some(r => r.result === 'FAILED') ? 1 : 0)
