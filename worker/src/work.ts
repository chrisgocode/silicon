import { readPolicy, revokeApple, type Known } from './access'
import { digest, newId, seal, unseal, type Position } from './crypto'
import type { Env } from './env'
import { alert } from './http'
import { pass } from './ranking'

const DAY = 86_400_000
export const playerObject = (env: Env, player: string) => env.PLAYER.get(env.PLAYER.idFromName(player))
/** A random wait that doubles with each failure and never passes 15 minutes. In seconds. */
// @spec OPS-DEL-005
export const backoff = (attempt: number) => { const most = Math.min(900, 10 * 2 ** Math.min(attempt, 10)); return Math.ceil(most / 2 + Math.random() * most / 2) }

export async function audit(env: Env, a: { operator: string; role: string; action: string; reason: string; subject: string; requestId: string; before?: unknown; after?: unknown; result: string; incident?: string; id?: string; at?: number }) {
  const text = (v: unknown) => v === undefined ? null : typeof v === 'string' ? v : JSON.stringify(v)
  return env.DB.prepare('insert or ignore into audit(id, operator, role, action, reason, subjectRef, requestId, before, after, result, incident, at) values (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?)')
    .bind(a.id ?? newId('a'), a.operator, a.role, a.action, a.reason, a.subject, a.requestId, text(a.before), text(a.after), a.result, a.incident ?? null, a.at ?? Date.now())
}

interface Work { id: string; type: string; player: string | null; payload: string; state: string; attempt: number }
/** Runs one piece of work that D1 recorded. A failure is kept and tried again by the repair scan. */
// @spec OPS-DEL-002, ACC-DEL-010
export async function attempt(env: Env, id: string) {
  const w = await env.DB.prepare(`select * from work where id = ? and state in ('queued', 'running')`).bind(id).first<Work>()
  if (!w) return
  const payload = JSON.parse(w.payload)
  let done = false, failed = false
  try { done = await ({ fence, erase, grant, restore, policy } as Record<string, (env: Env, w: Work, payload: any) => Promise<boolean>>)[w.type]!(env, w, payload) } catch (error) { failed = true; if ((error as any)?.final) return void await env.DB.prepare(`update work set state = 'failed', reason = ? where id = ?`).bind((error as any).final, id).run() }
  await env.DB.prepare('update work set state = ?, payload = ?, attempt = ?, due = ? where id = ?')
    .bind(done ? 'succeeded' : 'running', done ? '{}' : JSON.stringify(payload), failed ? w.attempt + 1 : w.attempt, Date.now() + (failed ? backoff(w.attempt) * 1000 : 0), id).run()
}
const fence = async (env: Env, w: Work, p: { session: string }) => { await playerObject(env, w.player!).fence(p.session); return true }
const grant = async (env: Env, w: Work, p: { benefit: Benefit }) => { await playerObject(env, w.player!).grant([p.benefit]); return true }
export interface Benefit { id: string; kind: string; item: string; version: number; status: string }
export const benefitsOf = async (env: Env, player: string) => (await env.DB.prepare('select id, kind, item, version, status from benefit where player = ?').bind(player).all<Benefit>()).results
async function restore(env: Env, w: Work, p: { manifest: string; digest: string; expected: Position; requestId: string }) {
  const save = await readBackup(env, p.manifest, p.digest)
  const r = save ? await playerObject(env, w.player!).restoreBackup(save, p.expected, p.requestId) : 'unreadableBackup'
  if (r !== 'done') throw Object.assign(new Error(r), { final: r })
  return true
}
/** Erases a deleted account step by step. A step that fails is repeated, and the rest does not wait for it. */
// @spec ACC-DEL-009, ACC-DEL-010, OPS-PRIV-003
async function erase(env: Env, w: Work, p: { deletion: string; credentials: string[]; fenced?: boolean; erased?: boolean; files?: boolean }) {
  const player = w.player!, step = async (run: () => Promise<unknown>) => { try { await run(); return true } catch { return false } }
  if (!p.fenced) {
    await playerObject(env, player).fence('*')
    p.fenced = true
    await env.DB.prepare(`update deletion set stage = 'purging', updated = ? where id = ?`).bind(Date.now(), p.deletion).run()
  }
  const waiting: string[] = []
  for (const c of p.credentials) if (!await step(() => revokeApple(env, c))) waiting.push(c)
  p.credentials = waiting
  p.erased ||= await step(() => playerObject(env, player).erase())
  p.files ||= await step(async () => {
    const keys = (await env.DB.prepare('select key from backup where player = ?').bind(player).all<{ key: string }>()).results.map(r => r.key)
    for (let i = 0; i < keys.length; i += 1000) await env.ARCHIVE.delete(keys.slice(i, i + 1000))
  })
  if (waiting.length || !p.erased || !p.files) { w.attempt++; await env.DB.prepare('update work set attempt = ? where id = ?').bind(w.attempt, w.id).run(); throw new Error('A cleanup step failed') }
  await env.DB.batch([
    env.DB.prepare('delete from refresh where session in (select id from session where player = ?)').bind(player),
    ...['session', 'challenge', 'request', 'recovery', 'backup', 'recoveryEvidence', 'benefit'].map(t => env.DB.prepare(`delete from ${t} where player = ?`).bind(player)),
    env.DB.prepare('delete from work where player = ? and id <> ?').bind(player, w.id),
    env.DB.prepare('update player set checkpoint = null, digest = null, savedAt = null where id = ?').bind(player),
    env.DB.prepare(`update deletion set stage = 'complete', updated = ?1, completed = ?1 where id = ?2`).bind(Date.now(), p.deletion)
  ])
  return true
}
/** Tells every player object about a stopped or returned catalog. Finished only when no accepted replay still uses it. */
// @spec CAT-ACT-007
async function policy(env: Env, _w: Work, p: { catalog: string; after: string; waiting: string[]; swept?: boolean }) {
  const now = await readPolicy(env), settled = async (player: string) => (await playerObject(env, player).policyChanged(now, p.catalog)).settled
  if (!p.swept) {
    const players = (await env.DB.prepare(`select id from player where state = 'active' and id > ? order by id limit 100`).bind(p.after).all<{ id: string }>()).results.map(r => r.id)
    for (const player of players) if (!await settled(player)) p.waiting.push(player)
    p.after = players.at(-1) ?? p.after
    p.swept = players.length < 100
  } else {
    const still: string[] = []
    for (const player of p.waiting) if (!await settled(player)) still.push(player)
    p.waiting = still
  }
  return p.swept && p.waiting.length === 0
}

export interface Save { position: { generation: number; revision: number; checkpointId: string }; catalog: { catalogId: string; digest: string }; state: unknown; anchor?: string; savedAt: string }
/** Reads a backup only if its contents still match the digest recorded when it was written. */
// @spec OPS-ENV-004
export async function readBackup(env: Env, key: string, expected: string): Promise<Save | undefined> {
  const o = await env.ARCHIVE.get(key)
  if (!o) return undefined
  try { const text = await unseal(env, await o.text()); return digest(text) === expected ? JSON.parse(text) : undefined } catch { return undefined }
}
export const folder = (player: string) => digest(`folder ${player}`).slice(0, 32)
/** Stores an encrypted file for a player. D1 lists it first, so a deletion always finds it. */
export async function writeFile(env: Env, player: string, kind: 'save' | 'history', name: string, text: string, p: { generation: number; revision: number }) {
  const key = `${kind}/${folder(player)}/${name}`, sum = digest(text)
  await env.DB.batch([env.DB.prepare(`insert or replace into backup(key, player, kind, generation, revision, digest, at) select ?, id, ?, ?, ?, ?, ? from player where id = ? and state = 'active'`).bind(key, kind, p.generation, p.revision, sum, Date.now(), player)])
  await env.ARCHIVE.put(key, await seal(env, text))
  return { key, digest: sum }
}

/** One message from a player object. Repeats and older versions change nothing. */
// @spec OPS-DEL-003, OPS-DEL-004, OPS-PRIV-006, ACC-DEL-011
async function deliver(env: Env, m: { id: string; type: string; player: string; generation: number; revision: number; checkpointId: string }) {
  const p = await env.DB.prepare('select p.state, r.generation, r.revision from player p left join recovery r on r.player = p.id where p.id = ?').bind(m.player).first<{ state: string; generation: number | null; revision: number | null }>()
  if (p?.state !== 'active' || m.type !== 'backup') return
  if (p.generation !== null && (p.generation > m.generation || (p.generation === m.generation && p.revision! >= m.revision))) return
  const save = await playerObject(env, m.player).snapshot(m.checkpointId)
  if (!save) return
  const file = await writeFile(env, m.player, 'save', `${m.generation}-${m.revision}-${newId('b')}`, JSON.stringify(save), m)
  await env.DB.batch([env.DB.prepare(`insert into recovery(player, generation, revision, digest, manifest, savedAt) values (?, ?, ?, ?, ?, ?) on conflict(player) do update set
    generation = excluded.generation, revision = excluded.revision, digest = excluded.digest, manifest = excluded.manifest, savedAt = excluded.savedAt
    where excluded.generation > generation or (excluded.generation = generation and excluded.revision > revision)`).bind(m.player, m.generation, m.revision, file.digest, file.key, Date.now())])
}
// @spec OPS-DEL-005, OPS-DEL-006
export async function queue(batch: MessageBatch<any>, env: Env) {
  const dead = batch.queue.endsWith('-dead')
  for (const m of batch.messages) try {
    if (dead) {
      await env.DB.batch([env.DB.prepare('insert or ignore into dead(id, body, due) values (?, ?, ?)').bind(m.body.id, JSON.stringify(m.body), Date.now() + DAY)])
      alert('deadLetter', { delivery: m.body.id, type: m.body.type })
    } else await deliver(env, m.body)
    m.ack()
  } catch { m.retry({ delaySeconds: backoff(m.attempts) }) }
}

/** Runs every minute. Each part is independent, so a failure in one does not stop the others. */
// @spec OPS-DEL-009, OPS-DEL-011, OPS-DEL-007, OPS-MON-002, OPS-PRIV-002, ACC-DEL-008
export async function scan(env: Env) {
  const now = Date.now(), part = async (run: () => Promise<unknown>) => { try { await run() } catch (error) { console.warn(JSON.stringify({ scan: 'failed', error: (error as Error).name })) } }
  let oldest = now
  await part(async () => {
    for (const w of (await env.DB.prepare(`select id from work where state in ('queued', 'running') and due <= ? order by due limit 50`).bind(now).all<{ id: string }>()).results) await part(() => attempt(env, w.id))
    oldest = Math.min(oldest, (await env.DB.prepare(`select min(created) as at from work where state in ('queued', 'running')`).first<{ at: number | null }>())?.at ?? now)
  })
  await part(async () => {
    const [recent, dormant] = await env.DB.batch<Known & { id: string; listed: number }>([
      env.DB.prepare(`select id, generation, revision, checkpoint, digest, exists (select 1 from standing s where s.player = player.id) as listed from player where state = 'active' and activeAt >= checkedAt order by checkedAt limit 50`),
      env.DB.prepare(`select id, generation, revision, checkpoint, digest, exists (select 1 from standing s where s.player = player.id) as listed from player where state = 'active' and activeAt < checkedAt order by checkedAt limit 10`)
    ])
    for (const { id, ...known } of [...recent!.results, ...dormant!.results]) await part(async () => {
      let pending: number | null = now
      try { pending = await playerObject(env, id).repair(known); if (pending !== null) oldest = Math.min(oldest, pending) } finally {
        await env.DB.prepare('update player set checkedAt = ?1, activeAt = case when ?2 then ?1 else activeAt end where id = ?3').bind(now + 1, pending === null ? 0 : 1, id).run()
      }
    })
  })
  await part(() => pass(env))
  if (now - oldest > 5 * 60_000) alert('workOverdue', { seconds: Math.floor((now - oldest) / 1000) })
  await part(async () => {
    for (const d of (await env.DB.prepare('select id, body from dead where due <= ? limit 50').bind(now).all<{ id: string; body: string }>()).results) {
      await env.WORK.send(JSON.parse(d.body))
      await env.DB.prepare('delete from dead where id = ?').bind(d.id).run()
    }
  })
  await part(async () => {
    const t = await env.DB.prepare('select sum(requests) as requests, sum(errors) as errors from traffic where minute >= ?').bind(Math.floor(now / 60_000) - 5).first<{ requests: number | null; errors: number | null }>()
    if (t?.requests && t.errors! / t.requests > 0.01) alert('serverErrors', { requests: t.requests, errors: t.errors! })
  })
  await part(async () => {
    // The newest copy stays for as long as the account does. Older ones are kept for 35 days.
    const old = (await env.DB.prepare(`select key from backup b where kind = 'save' and at < ? and not exists (select 1 from recovery r where r.player = b.player and r.manifest = b.key) limit 200`).bind(now - 35 * DAY).all<{ key: string }>()).results.map(r => r.key)
    if (old.length) { await env.ARCHIVE.delete(old); await env.DB.batch(old.map(k => env.DB.prepare('delete from backup where key = ?').bind(k))) }
  })
  await part(() => env.DB.batch([
    ...([['request', 'expires'], ['challenge', 'expires'], ['stepup', 'expires'], ['refresh', 'expires'], ['rate', 'ends']] as const).map(([t, c]) => env.DB.prepare(`delete from ${t} where ${c} <= ?`).bind(now)),
    env.DB.prepare('delete from audit where at <= ?').bind(now - 365 * DAY), env.DB.prepare('delete from deletion where completed <= ?').bind(now - 90 * DAY),
    env.DB.prepare(`delete from work where state in ('succeeded', 'failed') and created <= ?`).bind(now - 30 * DAY), env.DB.prepare('delete from traffic where minute < ?').bind(Math.floor(now / 60_000) - 60),
    env.DB.prepare('delete from session where refreshExpires <= ?').bind(now - 30 * DAY)
  ]))
}
