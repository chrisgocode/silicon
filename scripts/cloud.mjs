// Starts Xcode Cloud builds and reads their results through Apple's App Store Connect API.
// Usage: node scripts/cloud.mjs                          lists the workflows and their latest builds
//        node scripts/cloud.mjs start <workflow> <branch>  starts a build, waits for it and prints the result. An archive also goes to the TestFlight testers
//        node scripts/cloud.mjs show <build number>        prints the result of a build, and waits if it still runs
//        node scripts/cloud.mjs files <build number> <dir> saves logs and test results of a build
// The key comes from ASC_KEY_ID, ASC_ISSUER_ID and ASC_KEY_FILE (a .p8 file), or from ASC_KEY_JSON (a file with keyId, issuerId and privateKey).
import { sign } from 'node:crypto'
import { mkdirSync, readFileSync, writeFileSync } from 'node:fs'
import { basename, join } from 'node:path'
import { setTimeout as sleep } from 'node:timers/promises'

const stop = message => { console.error(message); process.exit(1) }
const { ASC_KEY_JSON, ASC_KEY_ID, ASC_ISSUER_ID, ASC_KEY_FILE, POLL_SECONDS = '15', WAIT_MINUTES = '60' } = process.env
if (!ASC_KEY_JSON && !(ASC_KEY_ID && ASC_ISSUER_ID && ASC_KEY_FILE)) stop('Set ASC_KEY_JSON, or ASC_KEY_ID, ASC_ISSUER_ID and ASC_KEY_FILE.')
const key = ASC_KEY_JSON ? JSON.parse(readFileSync(ASC_KEY_JSON, 'utf8')) : { keyId: ASC_KEY_ID, issuerId: ASC_ISSUER_ID, privateKey: readFileSync(ASC_KEY_FILE, 'utf8') }
const api = process.env.ASC_API ?? 'https://api.appstoreconnect.apple.com' // Only a test with invented answers changes this.

let token = '', until = 0
function authorization() { // Apple accepts a token for at most 20 minutes, and a build can take longer.
  const now = Math.floor(Date.now() / 1000), part = o => Buffer.from(JSON.stringify(o)).toString('base64url')
  if (now > until - 60) {
    until = now + 900
    const text = `${part({ alg: 'ES256', kid: key.keyId, typ: 'JWT' })}.${part({ iss: key.issuerId, iat: now, exp: until, aud: 'appstoreconnect-v1' })}`
    token = `${text}.${sign('sha256', Buffer.from(text), { key: key.privateKey, dsaEncoding: 'ieee-p1363' }).toString('base64url')}`
  }
  return `Bearer ${token}`
}
async function call(path, body) {
  for (let attempt = 1; ; attempt++) {
    const r = await fetch(api + path, { method: body ? 'POST' : 'GET', headers: { authorization: authorization(), 'content-type': 'application/json' }, body: body && JSON.stringify(body) }).catch(e => ({ status: 0, text: () => e.cause?.code ?? e.message }))
    if (r.ok) return r.status === 204 ? undefined : r.json()
    if (!body && attempt < 5 && (r.status === 0 || r.status === 429 || r.status >= 500)) { await sleep(attempt * 2000); continue } // Never repeat a start: it could run twice.
    const text = await r.text(); let errors
    try { errors = JSON.parse(text).errors?.map(e => e.detail ?? e.title).join(' ') } catch {}
    stop(`${path.split('?')[0]} answered ${r.status || 'nothing'}: ${errors ?? text.slice(0, 300)}`)
  }
}
async function list(path) {
  const all = []
  for (let next = path + (path.includes('?') ? '&' : '?') + 'limit=200'; next;) {
    const page = await call(next), link = page.links?.next
    all.push(...page.data); next = link?.startsWith(api) ? link.slice(api.length) : null
  }
  return all
}

const seconds = (from, to) => from ? (new Date(to ?? Date.now()) - new Date(from)) / 1000 : 0
const time = s => `${Math.floor(Math.round(s) / 60)}:${String(Math.round(s) % 60).padStart(2, '0')}`
const status = a => a.completionStatus ?? a.executionProgress
const place = f => f?.path ? ` (${f.path}${f.lineNumber ? `:${f.lineNumber}` : ''})` : ''

/** Waits for the end of a build and prints every step. True means that the build succeeded. */
async function result(id) {
  const seen = {}, deadline = Date.now() + WAIT_MINUTES * 60000; let run, actions
  for (; ; await sleep(POLL_SECONDS * 1000)) {
    run = (await call(`/v1/ciBuildRuns/${id}`)).data.attributes
    actions = await list(`/v1/ciBuildRuns/${id}/actions`)
    for (const { id, attributes: a } of actions) if (seen[id] !== status(a)) console.log(`${a.name}: ${seen[id] = status(a)}`)
    if (run.executionProgress === 'COMPLETE') break
    if (Date.now() > deadline) stop(`Build ${run.number} still runs after ${WAIT_MINUTES} minutes. Look again with: node scripts/cloud.mjs show ${run.number}`)
  }
  console.log(`\nBuild ${run.number}: ${status(run)}${run.cancelReason ? ` (${run.cancelReason})` : ''}${run.sourceCommit?.commitSha ? `, commit ${run.sourceCommit.commitSha.slice(0, 7)}` : ''}`)
  console.log(`Waited ${time(seconds(run.createdDate, run.startedDate))} for a machine, then ran ${time(seconds(run.startedDate, run.finishedDate))}. Steps add up to ${time(actions.reduce((n, { attributes: a }) => n + seconds(a.startedDate, a.finishedDate ?? a.startedDate), 0))}.`)
  for (const { id, attributes: a } of actions) {
    console.log(`\n${a.name}: ${status(a)}, ${time(seconds(a.startedDate, a.finishedDate ?? a.startedDate))}`)
    for (const { attributes: i } of await list(`/v1/ciBuildActions/${id}/issues`)) if (i.issueType === 'ERROR') console.log(`  ${i.issueType}: ${i.message}${place(i.fileSource)}`)
    if (a.actionType !== 'TEST') continue
    const tests = (await list(`/v1/ciBuildActions/${id}/testResults`)).map(t => ({ ...t.attributes, seconds: Math.max(0, ...(t.attributes.destinationTestResults ?? []).map(d => d.duration ?? 0)) }))
    const count = s => tests.filter(t => s.includes(t.status)).length
    console.log(`  ${count(['SUCCESS', 'EXPECTED_FAILURE'])} passed, ${count(['FAILURE', 'MIXED'])} failed, ${count(['SKIPPED'])} skipped`)
    for (const t of tests) if (t.status === 'FAILURE' || t.status === 'MIXED') console.log(`  ${t.status}: ${t.className}.${t.name}: ${t.message ?? 'no message'}${place(t.fileSource)}`)
    for (const t of tests.sort((x, y) => y.seconds - x.seconds).slice(0, 5)) if (t.seconds) console.log(`  slowest: ${t.seconds.toFixed(1)} s ${t.className}.${t.name}`)
  }
  return run.completionStatus === 'SUCCEEDED' && (!actions.some(a => a.attributes.actionType === 'ARCHIVE') || await deliver(id))
}

/** Gives an archived build to the internal TestFlight groups. Apple did not do that by itself for the first one, although the group receives all builds. */
async function deliver(id) {
  for (const deadline = Date.now() + 30 * 60000; ; await sleep(POLL_SECONDS * 1000)) {
    const build = (await list(`/v1/ciBuildRuns/${id}/builds`))[0], state = build?.attributes.processingState
    if (state === 'VALID') {
      const beta = async () => (await call(`/v1/builds/${build.id}/buildBetaDetail`)).data.attributes.internalBuildState
      if (await beta() === 'READY_FOR_BETA_TESTING') for (const g of await list(`/v1/apps/${app.id}/betaGroups`)) if (g.attributes.isInternalGroup) await call(`/v1/betaGroups/${g.id}/relationships/builds`, { data: [{ type: 'builds', id: build.id }] })
      const now = await beta(); console.log(`\nTestFlight build ${build.attributes.version}: ${now}`); return now === 'IN_BETA_TESTING'
    }
    if (state === 'FAILED' || state === 'INVALID') { console.log(`\nApple refused the build: ${state}`); return false }
    if (Date.now() > deadline) { console.log('\nApple still processes the build. Look again later with show.'); return false }
  }
}

const [command, first, second] = process.argv.slice(2)
const bundle = readFileSync(new URL('../ios/App/Silicon.xcodeproj/project.pbxproj', import.meta.url), 'utf8').match(/PRODUCT_BUNDLE_IDENTIFIER = ([\w.]+);/)[1]
const app = (await list(`/v1/apps?filter[bundleId]=${bundle}`)).find(a => a.attributes.bundleId === bundle) ?? stop(`App Store Connect has no app ${bundle} for this key.`)
const product = (await list(`/v1/ciProducts?filter[app]=${app.id}`))[0] ?? stop('This app does not use Xcode Cloud yet. See docs/xcode-cloud.md.')
const numbered = async n => (await list(`/v1/ciProducts/${product.id}/buildRuns?sort=-number`)).find(r => String(r.attributes.number) === n) ?? stop(`There is no build ${n}.`)

if (!command) {
  for (const w of await list(`/v1/ciProducts/${product.id}/workflows`)) {
    const last = (await call(`/v1/ciWorkflows/${w.id}/buildRuns?sort=-number&limit=1`)).data[0]?.attributes
    console.log(`${w.attributes.name}${w.attributes.isEnabled ? '' : ' (off)'}: ${last ? `build ${last.number} ${status(last)}, ${time(seconds(last.startedDate, last.finishedDate))}` : 'no builds'}`)
  }
} else if (command === 'start' && second) {
  const workflows = await list(`/v1/ciProducts/${product.id}/workflows`)
  const workflow = workflows.find(w => w.attributes.name === first) ?? stop(`There is no workflow ${first}. There are: ${workflows.map(w => w.attributes.name).join(', ')}`)
  const repository = (await call(`/v1/ciWorkflows/${workflow.id}/repository`)).data
  const branch = (await list(`/v1/scmRepositories/${repository.id}/gitReferences`)).find(g => g.attributes.canonicalName === `refs/heads/${second}` && !g.attributes.isDeleted) ?? stop(`Xcode Cloud does not know the branch ${second}. Was it pushed?`)
  const run = (await call('/v1/ciBuildRuns', { data: { type: 'ciBuildRuns', relationships: { workflow: { data: { type: 'ciWorkflows', id: workflow.id } }, sourceBranchOrTag: { data: { type: 'scmGitReferences', id: branch.id } } } } })).data
  console.log(`Started build ${run.attributes.number} of ${second} with ${first}.`)
  if (!await result(run.id)) process.exitCode = 1
} else if (command === 'show' && first) {
  if (!await result((await numbered(first)).id)) process.exitCode = 1
} else if (command === 'files' && second) {
  mkdirSync(second, { recursive: true })
  for (const action of await list(`/v1/ciBuildRuns/${(await numbered(first)).id}/actions`)) for (const { attributes: f } of await list(`/v1/ciBuildActions/${action.id}/artifacts`)) {
    if (!/^(LOG|RESULT)_BUNDLE$/.test(f.fileType)) continue
    const r = await fetch(f.downloadUrl), to = join(second, `${action.attributes.name} ${basename(f.fileName)}`.replaceAll(/[^\w.-]+/g, '-')) // The address is signed, so it needs no key and is not printed.
    if (!r.ok) stop(`${f.fileName} answered ${r.status}`)
    writeFileSync(to, Buffer.from(await r.arrayBuffer())); console.log(to)
  }
} else stop('Usage: node scripts/cloud.mjs [start <workflow> <branch> | show <build number> | files <build number> <dir>]')
