// Measures the server on Cloudflare with the scenario in docs/intent/operations/operations-design.md.
// It uses its own Worker, database, bucket and queues named "silicon-load", which trust the test certificates in this repository. Staging and production never do.
// Usage: node scripts/load-test.mjs create | run [players] [minutes] | late [machines] [rounds] | delete   (0 minutes only sends 128 decisions from eight players at once)
import { execFileSync } from 'node:child_process'
import { randomBytes, randomUUID, webcrypto } from 'node:crypto'
import { readFileSync, rmSync, writeFileSync, existsSync } from 'node:fs'

const NAME = 'silicon-load', CONFIG = 'worker/.load.wrangler.json', PLAYERS = '.load-players.json', certificates = JSON.parse(readFileSync('worker/test/fixtures/test-certificates.json', 'utf8'))
const wrangler = (args, input) => execFileSync('npx', ['wrangler', ...args], { encoding: 'utf8', input, stdio: ['pipe', 'pipe', 'inherit'], env: { ...process.env, CI: '1', WRANGLER_HIDE_BANNER: 'true' } })
const [command, ...options] = process.argv.slice(2)

if (command === 'create') {
  const account = JSON.parse(wrangler(['whoami', '--json'])).accounts[0].id, token = wrangler(['auth', 'token']).trim().split('\n').at(-1)
  const { result } = await (await fetch(`https://api.cloudflare.com/client/v4/accounts/${account}/workers/subdomain`, { headers: { Authorization: `Bearer ${token}` } })).json()
  const host = `${NAME}.${result.subdomain}.workers.dev`
  const id = wrangler(['d1', 'create', NAME, '--location', 'enam', '--update-config=false']).match(/"database_id": "([^"]+)"/)[1]
  wrangler(['r2', 'bucket', 'create', NAME, '--location', 'enam', '--update-config=false'])
  for (const q of ['dead', 'work']) wrangler(['queues', 'create', `${NAME}-${q}`])
  const staging = JSON.parse(readFileSync('worker/wrangler.jsonc', 'utf8').replace(/^\s*\/\/.*$/gm, '')), { env: _, ...top } = staging, e = staging.env.staging
  const config = JSON.parse(JSON.stringify({ ...top, ...e, routes: undefined }).replaceAll('silicon-staging', NAME).replace(e.d1_databases[0].database_id, id))
  Object.assign(config, { name: NAME, workers_dev: true }); Object.assign(config.vars, { PLAYER_HOST: host, STAFF_HOST: 'not-available.example', APPLE_BUNDLE_ID: 'example.silicon', APPLE_ROOT_CERTIFICATE: certificates.apple.x5c[2] })
  writeFileSync(CONFIG, JSON.stringify(config, null, 2))
  wrangler(['d1', 'migrations', 'apply', NAME, '--remote', '-c', CONFIG]); wrangler(['deploy', '-c', CONFIG])
  const key = () => randomBytes(32).toString('base64')
  wrangler(['secret', 'bulk', '-c', CONFIG], JSON.stringify({ SIGNING_KEYS: JSON.stringify({ active: 'l1', keys: { l1: key() }, retired: {} }), ENCRYPTION_KEY: key(), APPLE_CLIENT_SECRET: 'not-created' }))
  console.log(`Created https://${host}`)
} else if (command === 'delete') {
  // The bucket must be emptied first, for example in the dashboard. Only things named silicon-load are touched.
  for (const args of [['queues', 'consumer', 'remove', `${NAME}-work`, NAME], ['delete', '-c', CONFIG, '--force'], ['queues', 'delete', `${NAME}-work`], ['queues', 'delete', `${NAME}-dead`], ['d1', 'delete', NAME, '--skip-confirmation'], ['r2', 'bucket', 'delete', NAME]]) try { wrangler(args); console.log('Deleted', args.join(' ')); if (args[1] === 'consumer') await new Promise(r => setTimeout(r, 20_000)) } catch { console.log('Not deleted:', args.join(' ')) }
  rmSync(PLAYERS, { force: true })
} else if (command === 'run' || command === 'late') {
  const count = Number(options[0] ?? 100), minutes = Number(options[1] ?? 15), host = `https://${JSON.parse(readFileSync(CONFIG, 'utf8')).vars.PLAYER_HOST}`, sleep = ms => new Promise(r => setTimeout(r, ms))
  const times = {}, statuses = {}, note = (name, ms) => (times[name] ??= []).push(ms), b64 = v => Buffer.from(v).toString('base64url')
  const signer = await webcrypto.subtle.importKey('pkcs8', Buffer.from(certificates.apple.key, 'base64'), { name: 'ECDSA', namedCurve: 'P-256' }, false, ['sign'])
  async function evidence() {
    const device = randomUUID(), nonce = randomUUID(), proof = Buffer.from(await webcrypto.subtle.digest('SHA-384', Buffer.from(nonce + device))).toString('base64')
    const text = `${b64(JSON.stringify({ alg: 'ES256', x5c: certificates.apple.x5c }))}.${b64(JSON.stringify({ receiptType: 'Sandbox', bundleId: 'example.silicon', deviceVerification: proof, deviceVerificationNonce: nonce }))}`
    return { appTransaction: `${text}.${b64(await webcrypto.subtle.sign({ name: 'ECDSA', hash: 'SHA-256' }, signer, Buffer.from(text)))}`, deviceVerificationId: device }
  }
  async function send(p, method, path, body, key = randomUUID()) {
    for (let attempt = 0; ; attempt++) {
      let r, text
      try { r = await fetch(host + path, { method, headers: { 'Silicon-Build': '30000024', ...(p?.accessToken ? { Authorization: `Bearer ${p.accessToken}` } : {}), ...(body ? { 'Content-Type': 'application/json', 'Idempotency-Key': key } : {}) }, body: body && JSON.stringify(body) }); text = await r.text() } catch (e) { statuses[`network ${e.cause?.code}`] = (statuses[`network ${e.cause?.code}`] ?? 0) + 1; if (attempt > 5) throw e; await sleep(500); continue }
      statuses[r.status] = (statuses[r.status] ?? 0) + 1
      if (r.status === 401 && p?.accessToken && attempt < 2) { Object.assign(p, await send(undefined, 'POST', '/v1/sessions/refresh', { refreshToken: p.refreshToken })); if (players.includes(p)) save(); continue } // Each refresh token works once, so the new one is saved at once.
      if ((r.status === 429 || r.status >= 500) && attempt < 40) { await sleep(1000 * Number(r.headers.get('retry-after') ?? 1)); continue }
      if (r.status >= 400) throw new Error(`${method} ${path} ${r.status} ${text.slice(0, 300)}`)
      return JSON.parse(text)
    }
  }
  /** Buys cores and memory in turn at the prices of the rules: base × level². */
  const buys = (p, n, seconds) => Array.from({ length: n }, () => {
    const core = p.cores <= p.memory, quotedCost = String(core ? 40 * p.cores++ ** 2 : 30 * p.memory++ ** 2)
    return { eventId: randomUUID(), sequence: p.next++, deltaSeconds: seconds, activity: 'active', action: { kind: 'buy', item: core ? 'core' : 'memory', quotedCost } }
  })
  /** One history in requests of up to 128 decisions, and the time until the server has confirmed all of it. */
  async function play(p, name, events, first = {}) {
    const uploadId = randomUUID(), began = performance.now(); let o
    for (let i = 0; i * 128 < events.length; i++) o = await send(p, 'POST', '/v1/replays', { uploadId, base: p.position, catalogId: 'foundation.1', chunkIndex: i, final: (i + 1) * 128 >= events.length, events: events.slice(i * 128, i * 128 + 128), ...(i ? {} : first) })
    while (['receiving', 'replaying'].includes(o.status)) { await sleep(50); o = await send(p, 'GET', `/v1/replays/${uploadId}`) }
    note(name, performance.now() - began)
    if (o.status !== 'committed') throw new Error(JSON.stringify(o).slice(0, 400))
    if (o.head.state.cores !== p.cores || o.head.state.memory !== p.memory) throw new Error('A purchase is missing')
    p.position = o.head.position
  }
  const report = () => { for (const [name, all] of Object.entries(times)) { const s = all.sort((a, b) => a - b), at = q => Math.round(s[Math.min(s.length - 1, Math.ceil(q * s.length) - 1)]); console.log(`${name.padEnd(34)} n=${String(s.length).padEnd(6)} p50=${at(.5)} p95=${at(.95)} p99=${at(.99)} max=${at(1)} ms`) }; console.log('Answers', statuses) }
  if (command === 'late') {
    // Machines at Neural Network send 128 decisions at a time (ECO-PERF-009). The CPU of each call stands in the Worker's log: run `npx wrangler tail silicon-load --format json` beside it.
    const { LateMachine, canonical, catalog } = await import('./late-machine.mjs'), { createHash } = await import('node:crypto'), body = canonical(catalog), q = s => `'${String(s).replaceAll("'", "''")}'`
    writeFileSync('.load.sql', `insert or ignore into catalog(id, digest, body, state, activated, replaced) values ('networks.1', '${createHash('sha256').update(body).digest('hex')}', ${q(body)}, 'active', ${Date.now()}, null);\ninsert or ignore into policy(revision, active, stopped, at) values (2, 'networks.1', '[]', ${Date.now()});\nupdate catalog set state = 'replay', replaced = ${Date.now()} where id = 'foundation.1';`)
    wrangler(['d1', 'execute', NAME, '--remote', '-c', CONFIG, '--file', '.load.sql', '--yes']); rmSync('.load.sql')
    const all = await Promise.all(Array.from({ length: Number(options[0] ?? 8) }, async () => {
      const p = { ...await send(undefined, 'POST', '/v1/guests', { deviceName: 'Load', registrationSecret: randomBytes(32).toString('hex'), catalogId: 'networks.1' }) }, m = new LateMachine()
      return Object.assign(p, { m, position: (await send(p, 'GET', '/v1/sync')).head.position })
    }))
    const upload = async (p, name, events, first = {}) => {
      const uploadId = randomUUID(), began = performance.now(); let o
      for (let i = 0; i * 128 < events.length; i++) o = await send(p, 'POST', '/v1/replays', { uploadId, base: p.position, catalogId: 'networks.1', chunkIndex: i, final: (i + 1) * 128 >= events.length, events: events.slice(i * 128, i * 128 + 128), ...(i ? {} : first) })
      while (['receiving', 'replaying'].includes(o.status)) { await sleep(50); o = await send(p, 'GET', `/v1/replays/${uploadId}`) }
      note(name, performance.now() - began)
      if (o.status !== 'committed') throw new Error(JSON.stringify(o).slice(0, 400))
      if (o.head.state.cores !== p.m.state.cores || o.head.state.links !== p.m.state.links) throw new Error('A purchase is missing')
      p.position = o.head.position
    }
    await Promise.all(all.map(async p => upload(p, 'to Neural Network', [...p.m.arrive()], { ...await evidence(), startedAt: new Date(Date.now() - 29 * 86_400_000).toISOString() })))
    console.log('Machines at Neural Network', new Date().toISOString())
    for (let round = 0; round < Number(options[1] ?? 20); round++) {
      // Playing takes this computer longer than the server, so it happens before the clock starts.
      const played = all.map(p => { const turns = (p.turns ??= p.m.play()); return Array.from({ length: 128 }, () => turns.next().value) })
      await Promise.all(all.map((p, i) => upload(p, '128 decisions of a late machine', played[i])))
    }
    report(); process.exit()
  }

  const players = existsSync(PLAYERS) ? JSON.parse(readFileSync(PLAYERS, 'utf8')) : [], save = () => writeFileSync(PLAYERS, JSON.stringify(players))
  while (players.length < count) { // The server allows ten new guests a minute from one address.
    const p = { ...await send(undefined, 'POST', '/v1/guests', { deviceName: 'Load', registrationSecret: randomBytes(32).toString('hex'), catalogId: 'foundation.1' }), cores: 1, memory: 1, next: 1 }
    p.position = (await send(p, 'GET', '/v1/sync')).head.position
    await play(p, 'first upload, 12 decisions', buys(p, 12, 86_400), { ...await evidence(), startedAt: new Date(Date.now() - 29 * 86_400_000).toISOString() })
    players.push(p); save()
  }
  // An earlier run may have stopped halfway, so the server's save is the truth.
  for (const p of players) { const { head } = await send(p, 'GET', '/v1/sync'); Object.assign(p, { position: head.position, next: head.nextSequence, cores: head.state.cores, memory: head.state.memory }) }
  console.log(`${count} players are ready`, new Date().toISOString())
  const all = players.slice(0, count)
  const cold = async () => { await sleep(180_000); for (const p of all.slice(0, 30)) await play(p, 'one purchase after 3 idle minutes', buys(p, 1, 60)) }
  if (minutes) await cold()
  else { // The players of an earlier run are far along, so their purchases need more time between them.
    let i = 0; const last = players.slice(-count)
    await Promise.all(Array.from({ length: 8 }, async () => { while (i < last.length) { const p = last[i++]; await play(p, '128 decisions, eight at once', buys(p, 128, 5000)) } })); save(); report(); process.exit()
  }
  const end = Date.now() + minutes * 60_000
  await Promise.all(all.map(async (p, i) => {
    await sleep(i * 50)
    let warm = false
    while (Date.now() < end) {
      const began = performance.now(); await send(p, 'GET', '/v1/sync'); if (warm) note('sync', performance.now() - began)
      await play(p, warm ? 'one purchase' : 'one purchase, first in the run', buys(p, 1, 60)); warm = true
      await sleep(3000 + Math.random() * 4000)
    }
  }))
  save(); console.log('Load finished', new Date().toISOString()); report()
  let next = 0
  await Promise.all(Array.from({ length: 5 }, async () => { while (next < all.length) { const p = all[next++]; await play(p, '500 decisions in four requests', buys(p, 500, 1200)) } }))
  save(); report()
} else console.log('Usage: node scripts/load-test.mjs create | run [players] [minutes] | late [machines] [rounds] | delete')
