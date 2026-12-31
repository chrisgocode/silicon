import { X509Certificate } from 'node:crypto'
import { Buffer } from 'node:buffer'
import { cursor, digest, newId, newSecret, seal, unseal } from './crypto'
import type { Env } from './env'
import { Problem, accepted, ok, type Reply } from './http'
import { decode, verifyJwt } from './jwt'
import { withdraw } from './ranking'
import { attempt } from './work'

const MINUTE = 60_000, DAY = 86_400_000, RETRY = 10 * MINUTE
const iso = (ms: number) => new Date(ms).toISOString()

/** The verified caller. `known` is the last position that D1 saw, which shows whether a player object lost its data. */
export interface Principal {
  player: string; session: string; device: string; deviceName: string; linked: boolean; created: number; catalog: string
  known: Known; policy: Policy; requestId: string
}
export interface Known { generation: number; revision: number; checkpoint: string | null; digest: string | null }
export interface Policy { revision: number; active: string; digest: string; stopped: string[] }
export interface Call { env: Env; principal: Principal; params: Record<string, string>; query: Record<string, string>; body: any; bodyDigest: string; key: string; requestId: string; ip: string; token: string }

export const readPolicy = async (env: Env) => toPolicy(await env.DB.prepare(POLICY).first<PolicyRow>())
const POLICY = 'select p.revision, p.active, p.stopped, c.digest from policy p join catalog c on c.id = p.active order by p.revision desc limit 1'
type PolicyRow = { revision: number; active: string; stopped: string; digest: string }
const toPolicy = (r: PolicyRow | null): Policy => { if (!r) throw new Problem('unavailable'); return { ...r, stopped: JSON.parse(r.stopped) } }

/** Finds the player behind an access token. The request cannot name another one. */
// @spec ACC-SESS-006, ACC-SESS-009, ACC-GUEST-004, ACC-GUEST-005
export async function authenticate(env: Env, token: string, requestId: string): Promise<Principal> {
  const now = Date.now()
  const [who, policy] = await env.DB.batch<any>([
    env.DB.prepare(`select s.id, s.player, s.device, s.deviceName, s.lastSeen, p.created, p.catalog, p.unregistered, p.generation, p.revision, p.checkpoint, p.digest,
      exists (select 1 from identity i where i.player = p.id) as linked
      from session s join player p on p.id = s.player where s.access = ? and s.accessExpires > ? and s.revoked is null and p.state = 'active'`).bind(digest(token), now),
    env.DB.prepare(POLICY)
  ])
  const r = who!.results[0]
  if (!r) throw new Problem('unauthorized')
  if (r.unregistered || now - r.lastSeen >= MINUTE) await env.DB.batch([
    env.DB.prepare('update session set lastSeen = ? where id = ?').bind(now, r.id),
    env.DB.prepare('update player set activeAt = ?, unregistered = 0 where id = ?').bind(now, r.player),
    ...(r.unregistered ? [env.DB.prepare('update registration set used = 1 where player = ?').bind(r.player)] : [])
  ])
  return {
    player: r.player, session: r.id, device: r.device, deviceName: r.deviceName, linked: Boolean(r.linked), created: r.created, catalog: r.catalog,
    known: { generation: r.generation, revision: r.revision, checkpoint: r.checkpoint, digest: r.digest }, policy: toPolicy(policy!.results[0] as PolicyRow), requestId
  }
}

/** Counts one use against a fixed window kept in D1. For rare, sensitive requests only. */
// @spec ACC-RATE-001, ACC-RATE-004, OPS-STAFF-014
export async function limit(env: Env, name: string, most: number, seconds: number) {
  const now = Date.now(), key = digest(`rate ${name}`)
  const r = await env.DB.prepare(`insert into rate(key, count, ends) values (?1, 1, ?2) on conflict(key) do update set
    count = case when ends <= ?3 then 1 else count + 1 end, ends = case when ends <= ?3 then ?2 else ends end returning count, ends`).bind(key, now + seconds * 1000, now).first<{ count: number; ends: number }>()
  if (r!.count > most) throw new Problem('throttled', {}, Math.max(1, Math.ceil((r!.ends - now) / 1000)))
}

/** Recorded outcomes of repeated requests. Answers with credentials are encrypted and kept for ten minutes. */
// @spec ACC-IDEM-001, ACC-IDEM-002, ACC-SESS-002
export async function recorded(env: Env, scope: string, key: string, bodyDigest: string): Promise<Reply | undefined> {
  const r = await env.DB.prepare('select digest, status, outcome, sealed from request where scope = ? and key = ? and expires > ?').bind(scope, digest(key), Date.now()).first<{ digest: string; status: number; outcome: string | null; sealed: string | null }>()
  if (!r) return undefined
  if (r.digest !== bodyDigest) throw new Problem('keyReuse')
  return ok(JSON.parse(r.sealed ? await unseal(env, r.sealed) : r.outcome!), r.status)
}
export async function record(env: Env, scope: string, key: string, bodyDigest: string, reply: Reply, o: { player?: string; secret?: number } = {}) {
  const text = JSON.stringify(reply.body)
  return env.DB.prepare('insert or replace into request(scope, key, player, digest, status, outcome, sealed, expires) values (?, ?, ?, ?, ?, ?, ?, ?)')
    .bind(scope, digest(key), o.player ?? null, bodyDigest, reply.status, o.secret ? null : text, o.secret ? await seal(env, text) : null, Date.now() + (o.secret ?? 30 * DAY))
}

interface SessionInfo { player: string; session: string; device: string; linked: boolean }
/** New tokens and the statements that store their digests. */
// @spec ACC-SESS-001, ACC-SESS-002
function tokens(env: Env, s: SessionInfo) {
  const now = Date.now(), accessToken = newSecret(), refreshToken = newSecret(), accessExpires = now + 15 * MINUTE, refreshExpires = now + 30 * DAY
  return {
    body: { profileId: s.player, deviceId: s.device, sessionId: s.session, linked: s.linked, accessToken, accessExpiresAt: iso(accessExpires), refreshToken, refreshExpiresAt: iso(refreshExpires) },
    access: digest(accessToken), accessExpires, refreshExpires,
    refresh: env.DB.prepare('insert into refresh(digest, session, expires) values (?, ?, ?)').bind(digest(refreshToken), s.session, refreshExpires)
  }
}
const rotate = (env: Env, session: string, t: ReturnType<typeof tokens>) => [
  env.DB.prepare('update refresh set replaced = ? where session = ? and replaced is null').bind(Date.now(), session),
  env.DB.prepare('update session set access = ?, accessExpires = ?, refreshExpires = ? where id = ? and revoked is null').bind(t.access, t.accessExpires, t.refreshExpires, session), t.refresh
]
const open = (env: Env, s: SessionInfo, name: string, installation: string | null, t: ReturnType<typeof tokens>) => [
  env.DB.prepare('insert into session(id, player, device, deviceName, installation, access, accessExpires, refreshExpires, lastSeen) values (?, ?, ?, ?, ?, ?, ?, ?, ?)')
    .bind(s.session, s.player, s.device, name, installation, t.access, t.accessExpires, t.refreshExpires, Date.now()), t.refresh
]
const createPlayer = (env: Env, player: string, catalog: string, guest: boolean) =>
  env.DB.prepare('insert into player(id, created, activeAt, catalog, unregistered) values (?1, ?2, ?2, ?3, ?4)').bind(player, Date.now(), catalog, guest ? 1 : 0)

// @spec ACC-GUEST-001, ACC-GUEST-002, ACC-GUEST-003, ACC-GUEST-004
export async function registerGuest({ env, body, bodyDigest, key, ip }: Call): Promise<Reply> {
  await limit(env, `public ${ip}`, 10, 60)
  const proof = digest(body.registrationSecret)
  const old = await env.DB.prepare('select r.used, s.id as session, s.player, s.device from registration r left join session s on s.player = r.player where r.digest = ?').bind(proof).first<{ used: number; session: string | null; player: string; device: string }>()
  if (old && (old.used || !old.session)) throw new Problem('unauthorized')
  const repeat = await recorded(env, 'guest', key, bodyDigest)
  if (repeat) return repeat
  if (old) {
    const s = { player: old.player, session: old.session!, device: old.device, linked: false }, t = tokens(env, s), reply = ok(t.body, 201)
    await env.DB.batch([...rotate(env, s.session, t), await record(env, 'guest', key, bodyDigest, reply, { player: s.player, secret: RETRY })])
    return reply
  }
  // @spec CAT-DIST-009
  if (!await env.DB.prepare(`select 1 from catalog where id = ? and state in ('active', 'replay')`).bind(body.catalogId).first()) throw new Problem('unsupportedVersion', { catalogId: (await readPolicy(env)).active })
  const s = { player: newId('p'), session: newId('s'), device: newId('d'), linked: false }, t = tokens(env, s), reply = ok(t.body, 201)
  await env.DB.batch([createPlayer(env, s.player, body.catalogId, true), env.DB.prepare('insert into registration(digest, player) values (?, ?)').bind(proof, s.player), ...open(env, s, body.deviceName, null, t), await record(env, 'guest', key, bodyDigest, reply, { player: s.player, secret: RETRY })])
  return reply
}

// @spec ACC-SESS-003, ACC-SESS-004, ACC-SESS-005
export async function refresh({ env, body, bodyDigest, key }: Call): Promise<Reply> {
  const used = digest(body.refreshToken)
  const s = await env.DB.prepare(`select s.id as session, s.player, s.device, s.revoked, r.replaced, r.expires, exists (select 1 from identity i where i.player = s.player) as linked
    from refresh r join session s on s.id = r.session where r.digest = ?`).bind(used).first<{ session: string; player: string; device: string; revoked: number | null; replaced: number | null; expires: number; linked: number }>()
  if (!s || s.revoked || s.expires <= Date.now()) throw new Problem('unauthorized')
  const repeat = await recorded(env, `refresh ${s.session}`, key, bodyDigest)
  if (repeat) return repeat
  if (!s.replaced) {
    const t = tokens(env, { ...s, linked: Boolean(s.linked) }), reply = ok(t.body)
    // A token can be replaced once. The loser of two simultaneous requests fails this insert, and with it the whole batch.
    const claim = env.DB.prepare(`insert into request(scope, key, player, digest, status, expires) values ('replaced', ?, ?, '', 0, ?)`).bind(used, s.player, Date.now() + 30 * DAY)
    try {
      await env.DB.batch([claim, ...rotate(env, s.session, t), await record(env, `refresh ${s.session}`, key, bodyDigest, reply, { player: s.player, secret: RETRY })])
      return reply
    } catch (error) { if (!/UNIQUE/.test(String(error))) throw error }
    const second = await recorded(env, `refresh ${s.session}`, key, bodyDigest)
    if (second) return second
  }
  await close(env, s.player, s.session)
  throw new Problem('unauthorized')
}
/** Ends a session in D1 at once. The returned job tells the player object. */
async function close(env: Env, player: string, session: string, extra: (job: string) => Promise<D1PreparedStatement[]> = async () => []) {
  const job = newId('w'), now = Date.now()
  await env.DB.batch([
    env.DB.prepare('update session set revoked = ? where id = ? and player = ? and revoked is null').bind(now, session, player),
    env.DB.prepare(`insert into work(id, type, player, payload, due, created) values (?, 'fence', ?, ?, ?, ?)`).bind(job, player, JSON.stringify({ session }), now, now), ...await extra(job)
  ])
  return job
}

// @spec ACC-SESS-008
export async function sessions({ env, principal, query }: Call): Promise<Reply> {
  const size = Number(query.limit ?? 25), scope = `${principal.player} sessions`, after = cursor.read(env, scope, query.cursor) ?? ''
  const rows = (await env.DB.prepare('select id, device, deviceName, lastSeen from session where player = ? and revoked is null and refreshExpires > ? and id > ? order by id limit ?')
    .bind(principal.player, Date.now(), after, size + 1).all<{ id: string; device: string; deviceName: string; lastSeen: number }>()).results
  const items = rows.slice(0, size).map(r => ({ sessionId: r.id, deviceId: r.device, deviceName: r.deviceName, lastSeenAt: iso(r.lastSeen), current: r.id === principal.session }))
  return ok({ items, ...(rows.length > size ? { nextCursor: cursor.make(env, scope, items.at(-1)!.sessionId) } : {}) })
}
// @spec ACC-SESS-006, ACC-SESS-007
export async function revoke({ env, principal, params, key, bodyDigest }: Call): Promise<Reply> {
  const scope = `${principal.player} revoke`, repeat = await recorded(env, scope, key, bodyDigest)
  if (repeat) return job(env, principal.player, (repeat.body as any).jobId)
  if (!await env.DB.prepare('select 1 from session where id = ? and player = ?').bind(params.sessionId, principal.player).first()) throw new Problem('notFound')
  const id = await close(env, principal.player, params.sessionId!, async jobId => [await record(env, scope, key, bodyDigest, ok({ jobId, status: 'queued' }, 202), { player: principal.player })])
  await attempt(env, id)
  return job(env, principal.player, id)
}
/** Progress of work recorded in D1. */
export async function job(env: Env, player: string | null, id: string): Promise<Reply> {
  const r = await env.DB.prepare(`select id, state, reason from work where id = ? and ${player === null ? `type in ('policy', 'grant', 'restore')` : 'player = ?'}`).bind(...(player === null ? [id] : [id, player])).first<{ id: string; state: string; reason: string | null }>()
  if (!r) throw new Problem('notFound')
  const body = { jobId: r.id, status: r.state, ...(r.reason ? { reason: r.reason } : {}) }
  return ['queued', 'running'].includes(r.state) ? accepted(body, 5) : ok(body)
}

const PURPOSES = { signIn: 'signIn', link: 'link', delete: 'delete' } as const
// @spec ACC-APPLE-001, ACC-APPLE-002
export async function challenge({ env, principal, body, bodyDigest, key, ip }: Call): Promise<Reply> {
  if (body.purpose !== PURPOSES.signIn && !principal) throw new Problem('unauthorized')
  await limit(env, `public ${ip}`, 10, 60)
  const player = body.purpose === PURPOSES.signIn ? null : principal.player, scope = `challenge ${player ?? ip}`, repeat = await recorded(env, scope, key, bodyDigest)
  if (repeat) return repeat
  const id = newId('c'), nonce = newSecret(), expires = Date.now() + 5 * MINUTE, reply = ok({ challengeId: id, nonce, expiresAt: iso(expires) }, 201)
  await env.DB.batch([
    env.DB.prepare('insert into challenge(id, purpose, installation, player, nonce, expires) values (?, ?, ?, ?, ?, ?)').bind(id, body.purpose, digest(body.installationId), player, digest(nonce), expires),
    await record(env, scope, key, bodyDigest, reply, { ...(player ? { player } : {}), secret: 5 * MINUTE })
  ])
  return reply
}

const APPLE = 'https://appleid.apple.com'
/** Apple accepts a signed client secret for at most six months. With the private key at hand, a fresh one is made each time. */
async function clientSecret(env: Env) {
  if (!env.APPLE_CLIENT_SECRET.startsWith('{')) return env.APPLE_CLIENT_SECRET
  const { teamId, keyId, privateKey } = JSON.parse(env.APPLE_CLIENT_SECRET), now = Math.floor(Date.now() / 1000), part = (v: object) => Buffer.from(JSON.stringify(v)).toString('base64url')
  const text = `${part({ alg: 'ES256', kid: keyId })}.${part({ iss: teamId, iat: now, exp: now + 300, aud: APPLE, sub: env.APPLE_BUNDLE_ID })}`
  const key = await crypto.subtle.importKey('pkcs8', Buffer.from(privateKey.replace(/-----[^-]+-----|\s/g, ''), 'base64'), { name: 'ECDSA', namedCurve: 'P-256' }, false, ['sign'])
  return `${text}.${Buffer.from(await crypto.subtle.sign({ name: 'ECDSA', hash: 'SHA-256' }, key, new TextEncoder().encode(text))).toString('base64url')}`
}
async function askApple(env: Env, path: string, fields: Record<string, string>) {
  return fetch(`${APPLE}/auth/${path}`, { method: 'POST', body: new URLSearchParams({ client_id: env.APPLE_BUNDLE_ID, client_secret: await clientSecret(env), ...fields }) })
}
/** Checks everything Apple says about a person, then uses up the challenge. */
// @spec ACC-APPLE-003, ACC-APPLE-004
async function verifyApple(env: Env, body: any, purpose: string, player: string | null) {
  const now = Date.now(), refuse = () => new Problem('unauthorized')
  const c = await env.DB.prepare('select nonce from challenge where id = ? and purpose = ? and installation = ? and player is ? and expires > ? and consumed is null').bind(body.challengeId, purpose, digest(body.installationId), player, now).first<{ nonce: string }>()
  if (!c) throw refuse()
  const expected = { issuer: APPLE, audience: env.APPLE_BUNDLE_ID, keys: `${APPLE}/auth/keys` }, token = await verifyJwt(body.identityToken, expected)
  if (!token || typeof token.sub !== 'string' || typeof token.nonce !== 'string' || digest(token.nonce) !== c.nonce) throw refuse()
  const exchange = await askApple(env, 'token', { grant_type: 'authorization_code', code: body.authorizationCode }).catch(() => undefined)
  if (!exchange || exchange.status >= 500) throw new Problem('unavailable')
  const answer = exchange.ok ? await exchange.json<{ id_token?: string; refresh_token?: string }>() : {}, confirmed = answer.id_token ? await verifyJwt(answer.id_token, expected) : undefined
  if (!confirmed || confirmed.sub !== token.sub) throw refuse()
  const won = await env.DB.prepare('update challenge set consumed = ? where id = ? and consumed is null returning id').bind(now, body.challengeId).first()
  if (!won) throw refuse()
  return { subject: digest(`apple ${token.sub}`), credential: answer.refresh_token ? await seal(env, answer.refresh_token) : null }
}
// @spec ACC-APPLE-005, ACC-APPLE-008, ACC-APPLE-009
export async function signIn({ env, body, bodyDigest, key }: Call): Promise<Reply> {
  const repeat = await recorded(env, 'signIn', key, bodyDigest)
  if (repeat) return repeat
  const apple = await verifyApple(env, body, 'signIn', null), installation = digest(body.installationId)
  const owner = await env.DB.prepare(`select player from identity where provider = 'apple' and subject = ?`).bind(apple.subject).first<{ player: string }>()
  const player = owner?.player ?? newId('p')
  const before = owner && await env.DB.prepare('select device from session where player = ? and installation = ? limit 1').bind(player, installation).first<{ device: string }>()
  const s = { player, session: newId('s'), device: before?.device ?? newId('d'), linked: true }, t = tokens(env, s), reply = ok(t.body)
  await env.DB.batch([
    ...(owner ? [env.DB.prepare(`update identity set credential = coalesce(?, credential) where provider = 'apple' and subject = ?`).bind(apple.credential, apple.subject)]
      : [createPlayer(env, player, (await readPolicy(env)).active, false), env.DB.prepare(`insert into identity(provider, subject, player, credential) values ('apple', ?, ?, ?)`).bind(apple.subject, player, apple.credential)]),
    ...open(env, s, body.deviceName, installation, t), await record(env, 'signIn', key, bodyDigest, reply, { player, secret: RETRY })
  ])
  return reply
}
/** Without a valid session, only an exact repeat of a successful link is answered. */
export const repeatedLink = ({ env, key, bodyDigest, token }: Call) => recorded(env, `link ${digest(token)}`, key, bodyDigest)
// @spec ACC-APPLE-006, ACC-APPLE-007, ACC-APPLE-009, ACC-APPLE-010
export async function link(call: Call): Promise<Reply> {
  const { env, principal, body, bodyDigest, key, token } = call, repeat = await repeatedLink(call)
  if (repeat) return repeat
  const apple = await verifyApple(env, body, 'link', principal.player)
  const [mine, owner] = await env.DB.batch<{ subject: string; player: string }>([
    env.DB.prepare(`select subject, player from identity where provider = 'apple' and player = ?`).bind(principal.player), env.DB.prepare(`select subject, player from identity where provider = 'apple' and subject = ?`).bind(apple.subject)
  ])
  const linked = mine!.results[0]
  if (linked && linked.subject !== apple.subject) throw new Problem('conflict')
  if (!linked && owner!.results[0]) throw new Problem('accountExists')
  const s = { player: principal.player, session: principal.session, device: principal.device, linked: true }, t = tokens(env, s), reply = ok(t.body)
  await env.DB.batch([
    linked ? env.DB.prepare('update identity set credential = coalesce(?, credential) where player = ?').bind(apple.credential, principal.player)
      : env.DB.prepare(`insert into identity(provider, subject, player, credential) values ('apple', ?, ?, ?)`).bind(apple.subject, principal.player, apple.credential),
    env.DB.prepare('update session set installation = ? where id = ?').bind(digest(body.installationId), principal.session), ...rotate(env, principal.session, t),
    await record(env, `link ${digest(token)}`, key, bodyDigest, reply, { player: principal.player, secret: RETRY })
  ])
  return reply
}
export async function reauthenticate({ env, principal, body, bodyDigest, key }: Call): Promise<Reply> {
  const scope = `stepup ${principal.session}`, repeat = await recorded(env, scope, key, bodyDigest)
  if (repeat) return repeat
  const apple = await verifyApple(env, body, 'delete', principal.player)
  if (!await env.DB.prepare(`select 1 from identity where provider = 'apple' and subject = ? and player = ?`).bind(apple.subject, principal.player).first()) throw new Problem('forbidden')
  const proof = newSecret(), expires = Date.now() + 5 * MINUTE, reply = ok({ deletionProof: proof, expiresAt: iso(expires) })
  await env.DB.batch([env.DB.prepare('insert into stepup(digest, player, session, expires) values (?, ?, ?, ?)').bind(digest(proof), principal.player, principal.session, expires), await record(env, scope, key, bodyDigest, reply, { player: principal.player, secret: 5 * MINUTE })])
  return reply
}
export const revokeApple = async (env: Env, sealed: string) => { const r = await askApple(env, 'revoke', { token: await unseal(env, sealed), token_type_hint: 'refresh_token' }); if (!r.ok && r.status !== 400) throw new Error('Apple did not accept the revocation') }

// @spec ACC-DEL-001, ACC-DEL-002, ACC-DEL-003, ACC-DEL-004
export async function deleteAccount({ env, principal, body, bodyDigest, key }: Call): Promise<Reply> {
  const now = Date.now()
  const allowed = principal.linked
    ? body.deletionProof && await env.DB.prepare('select 1 from stepup where digest = ? and player = ? and expires > ?').bind(digest(body.deletionProof), principal.player, now).first()
    : body.refreshToken && await env.DB.prepare('select 1 from refresh where digest = ? and session = ? and replaced is null').bind(digest(body.refreshToken), principal.session).first()
  if (!allowed) throw new Problem('forbidden')
  const credentials = (await env.DB.prepare('select credential from identity where player = ? and credential is not null').bind(principal.player).all<{ credential: string }>()).results.map(r => r.credential)
  const id = newId('x')
  await env.DB.batch([
    env.DB.prepare(`insert into deletion(id, player, secret, key, body, stage, accepted, updated) values (?1, ?2, ?3, ?4, ?5, 'fencing', ?6, ?6)`).bind(id, principal.player, digest(body.statusSecret), digest(key), bodyDigest, now),
    env.DB.prepare(`update player set state = 'deleted' where id = ?`).bind(principal.player),
    env.DB.prepare('update session set revoked = ? where player = ? and revoked is null').bind(now, principal.player),
    env.DB.prepare('delete from identity where player = ?').bind(principal.player), withdraw(env, principal.player), env.DB.prepare('delete from registration where player = ?').bind(principal.player), env.DB.prepare('delete from stepup where player = ?').bind(principal.player),
    env.DB.prepare('insert into tombstone(player, at) values (?, ?)').bind(principal.player, now),
    env.DB.prepare(`insert into work(id, type, player, payload, due, created) values (?, 'erase', ?, ?, ?, ?)`).bind(newId('w'), principal.player, JSON.stringify({ deletion: id, credentials }), now, now)
  ])
  return accepted({ deletionId: id, acceptedAt: iso(now) }, 60)
}
/** Lets a device whose receipt was lost find its own deletion. It reveals nothing else and changes nothing. */
// @spec ACC-DEL-005, ACC-DEL-006
export async function repeatedDeletion({ env, bodyDigest, key, ip }: Call): Promise<Reply> {
  await limit(env, `deletion ${ip}`, 10, 60)
  const r = await env.DB.prepare('select id, accepted from deletion where key = ? and body = ? and (completed is null or completed > ?)').bind(digest(key), bodyDigest, Date.now() - 90 * DAY).first<{ id: string; accepted: number }>()
  if (!r) throw new Problem('unauthorized')
  return accepted({ deletionId: r.id, acceptedAt: iso(r.accepted) }, 60)
}
// @spec ACC-DEL-007, ACC-DEL-008
export async function deletionStatus({ env, params, token }: Call): Promise<Reply> {
  const r = await env.DB.prepare('select stage, updated from deletion where id = ? and secret = ? and (completed is null or completed > ?)').bind(params.deletionId, digest(token), Date.now() - 90 * DAY).first<{ stage: string; updated: number }>()
  if (!r) throw new Problem('unauthorized')
  return ok({ status: r.stage, updatedAt: iso(r.updated) })
}

/**
 * The earliest moment a first upload may start, or undefined when the app transaction does not prove one.
 * Only this date leaves the function. It is a limit on time and identifies nobody.
 */
// @spec ACC-APP-001, ACC-APP-002, ACC-APP-003, ACC-APP-004, ACC-APP-005
export async function downloadLimit(env: Env, created: number, transaction: string, device: string): Promise<number | undefined> {
  try {
    const { header, claims, signed, signature } = decode(transaction), chain = (header.x5c as string[]).map(c => new X509Certificate(Buffer.from(c, 'base64'))), now = Date.now()
    const root = new X509Certificate(Buffer.from(env.APPLE_ROOT_CERTIFICATE, 'base64')), [leaf, intermediate, top] = chain
    if (header.alg !== 'ES256' || chain.length !== 3 || !leaf || !intermediate || !top || top.fingerprint256 !== root.fingerprint256) return undefined
    if (!intermediate.ca || !intermediate.verify(root.publicKey) || !leaf.verify(intermediate.publicKey) || !leaf.checkIssued(intermediate) || !intermediate.checkIssued(root)) return undefined
    if ([leaf, intermediate].some(c => Date.parse(c.validFrom) > now || Date.parse(c.validTo) < now)) return undefined
    const key = await crypto.subtle.importKey('jwk', leaf.publicKey.export({ format: 'jwk' }) as JsonWebKey, { name: 'ECDSA', namedCurve: 'P-256' }, false, ['verify'])
    if (!await crypto.subtle.verify({ name: 'ECDSA', hash: 'SHA-256' }, key, signature, new TextEncoder().encode(signed))) return undefined
    const binding = Buffer.from(await crypto.subtle.digest('SHA-384', new TextEncoder().encode(String(claims.deviceVerificationNonce).toLowerCase() + device.toLowerCase()))).toString('base64')
    if (claims.bundleId !== env.APPLE_BUNDLE_ID || claims.deviceVerification !== binding) return undefined
    const sandbox = claims.receiptType === 'Sandbox'
    if (env.ENVIRONMENT !== 'production') return sandbox || claims.receiptType === 'Production' ? created - 30 * DAY : undefined
    if (sandbox) return created - DAY
    return claims.receiptType === 'Production' && String(claims.appAppleId) === env.APPLE_APP_ID && Number.isSafeInteger(claims.originalPurchaseDate) ? claims.originalPurchaseDate : undefined
  } catch { return undefined }
}
