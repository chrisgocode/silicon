import { Hono } from 'hono'
import * as access from './access'
import type { Call } from './access'
import { bootstrap, getCatalog } from './content'
import { checkBody, isId, routes, type Route } from './contract'
import { digest, newId } from './crypto'
import type { Env } from './env'
import { Problem, canonical, failure, problemBody, readBody, type Reply } from './http'
import { ranking, rankingEntry, rankingTop } from './ranking'
import * as staff from './staff'
import { playerObject, queue, scan } from './work'

export type { Env } from './env'
export { Player } from './player'

const KIB = 1024, PLAYER_LIMIT = new Set(['link', 'revoke', 'deleteAccount', 'restore', 'recoverSave'])
const BODY: Record<string, number> = { submit: 256 * KIB, stage: 256 * KIB, notification: 512 * KIB, registerGuest: 16 * KIB, challenge: 16 * KIB, signIn: 16 * KIB, link: 16 * KIB, reauthenticate: 16 * KIB, refresh: 16 * KIB, deleteAccount: 16 * KIB }
/** Operations answered from D1. Every other player operation belongs to the player object. */
const ACCOUNT: Record<string, (c: Call) => Promise<Reply>> = {
  bootstrap, getCatalog, registerGuest: access.registerGuest, challenge: access.challenge, signIn: access.signIn, link: access.link, reauthenticate: access.reauthenticate, refresh: access.refresh,
  sessions: access.sessions, revoke: access.revoke, deleteAccount: access.deleteAccount, deletionStatus: access.deletionStatus, ranking, rankingTop, rankingEntry
}
const STAFF: Record<string, (c: any) => Promise<Reply>> = {
  stage: c => staff.propose('stage', c), publish: c => staff.propose('publish', c), correct: c => staff.propose('correct', c), recover: c => staff.propose('recover', c),
  investigate: staff.investigate, proposal: staff.proposal, approve: staff.decide, staffJob: staff.staffJob
}
/** Seasons and the store are not open yet. */
// @spec COM-OFF-001
const CLOSED = new Set(['seasons', 'enter', 'run', 'move', 'standings', 'purchase', 'schedule'])

// @spec ACC-HTTP-001, ACC-HTTP-010, ACC-IDEM-003, ACC-IDEM-004, ACC-RATE-002, ACC-RATE-004
async function answer(route: Route, request: Request, env: Env, params: Record<string, string>, requestId: string): Promise<Reply> {
  const ip = request.headers.get('CF-Connecting-IP') ?? 'unknown', token = request.headers.get('Authorization')?.match(/^Bearer (\S{1,512})$/)?.[1] ?? '', key = request.headers.get('Idempotency-Key') ?? ''
  const call = { env, params, query: Object.fromEntries(new URL(request.url).searchParams), body: undefined as any, bodyDigest: '', key, requestId, ip, token } as Call

  let operator: staff.Operator | undefined, stranger: unknown
  if (route.access === 'staff') operator = await staff.operator(env, request.headers.get('Cf-Access-Jwt-Assertion') ?? '')
  else if (route.access === 'player' || (route.access === 'optional' && token)) {
    // A device whose sign-in just changed may still be repeating the request that changed it.
    try { call.principal = await access.authenticate(env, token, requestId) } catch (error) { if (!(error instanceof Problem) || error.code !== 'unauthorized' || !['link', 'deleteAccount'].includes(route.id)) throw error; stranger = error }
  }
  if (route.keyed && !/^[\x21-\x7e]{8,128}$/.test(key)) throw new Problem('badInput', { detail: 'Idempotency-Key is missing' })
  if (call.principal) {
    if (ACCOUNT[route.id]) {
      // A player object that cannot be reached must not stop someone from signing out a lost phone.
      const admitted: Reply | undefined = await Promise.resolve().then(() => playerObject(env, call.principal.player).call('admit', call.principal, { params: {}, query: {}, body: undefined, key: '', bodyDigest: '' }) as Promise<Reply>).catch(() => undefined)
      if (admitted?.problem) return admitted
    }
    if (PLAYER_LIMIT.has(route.id)) await access.limit(env, `sensitive ${call.principal.player}`, 20, 3600)
  }
  const size = call.query.limit
  if (Object.keys(call.query).some(q => !route.query.includes(q)) || Object.values(params).some(v => !isId(v)) || (size !== undefined && !/^([1-9]\d?|100)$/.test(size)) || (call.query.build !== undefined && !/^\d{1,9}$/.test(call.query.build))) throw new Problem('badInput')
  if (route.body) {
    const body = await readBody(request, BODY[route.id] ?? 64 * KIB)
    call.body = checkBody(route.body, body)
    call.bodyDigest = digest(canonical(body))
  }

  if (CLOSED.has(route.id)) throw new Problem('disabled')
  if (route.id === 'notification') throw new Problem('unavailable', {}, 3600)
  if (operator) { const { principal: _, ...rest } = call, r = await STAFF[route.id]!({ ...rest, operator }); return route.id === 'staffJob' ? { ...r, status: 200 } : r }
  if (stranger) {
    const repeat = route.id === 'link' ? await access.repeatedLink(call) : await access.repeatedDeletion(call)
    if (repeat) return repeat
    throw stranger
  }
  if (route.id === 'deleteAccount' && !call.principal) return access.repeatedDeletion(call)
  if (route.id === 'getCatalog') call.query['If-None-Match'] = request.headers.get('If-None-Match') ?? ''
  if (ACCOUNT[route.id]) return ACCOUNT[route.id]!(call)
  if (route.id === 'job' && params.jobId!.startsWith('w-')) return { ...await access.job(env, call.principal.player, params.jobId!), status: 200 }

  const named = route.id === 'sync' ? request.headers.get('Silicon-Build') : null
  if (named !== null && !/^[1-9]\d{0,11}$/.test(named)) throw new Problem('badInput')
  const { principal, body } = call, proven = body?.appTransaction ? await access.downloadLimit(env, principal.created, body.appTransaction, body.deviceVerificationId ?? '') : undefined
  // @spec MCH-TIME-014
  const downloaded = proven ?? (body?.limitToRegistration ? principal.created : undefined)
  if (body) { delete body.appTransaction; delete body.deviceVerificationId; delete body.limitToRegistration }
  return playerObject(env, principal.player).call(route.id, principal, { params, query: call.query, body, key, bodyDigest: call.bodyDigest, ...(downloaded === undefined ? {} : { downloaded }), ...(named === null ? {} : { build: Number(named) }) }) as Promise<Reply>
}

/** Requests and server errors by minute, kept in memory and added to D1 at most once a minute. */
const traffic = { minute: 0, requests: 0, errors: 0 }
// @spec OPS-MON-002
function count(env: Env, failed: boolean): Promise<unknown> | undefined {
  const minute = Math.floor(Date.now() / 60_000), done = traffic.minute !== minute && traffic.requests > 0 ? { ...traffic } : undefined
  if (traffic.minute !== minute) Object.assign(traffic, { minute, requests: 0, errors: 0 })
  traffic.requests++
  if (failed) traffic.errors++
  return done && Promise.resolve().then(() => env.DB.prepare('insert into traffic(minute, requests, errors) values (?1, ?2, ?3) on conflict(minute) do update set requests = requests + ?2, errors = errors + ?3').bind(done.minute, done.requests, done.errors).run()).catch(() => undefined)
}
// @spec ACC-HTTP-005, ACC-HTTP-006, ACC-HTTP-007, ACC-HTTP-016, OPS-PRIV-001
async function respond(name: string, request: Request, env: Env, ctx: { waitUntil(p: Promise<unknown>): void }, run: (requestId: string) => Promise<Reply>): Promise<Response> {
  const requestId = newId('q'), began = performance.now()
  let r: Reply
  try { r = await run(requestId) } catch (error) {
    r = failure(error)
    if (!(error instanceof Problem)) console.error(JSON.stringify({ failed: name, error: (error as Error)?.name, at: (error as Error)?.stack?.match(/\w+\.ts:\d+/)?.[0] ?? '', requestId }))
  }
  // The route's pattern is logged, never the address, because that can name an event or a device.
  console.log(JSON.stringify({ requestId, method: request.method, route: name, status: r.status, ...(r.problem ? { code: r.problem.code } : {}), ms: Math.round(performance.now() - began) }))
  const counted = count(env, r.status >= 500)
  if (counted) ctx.waitUntil(counted)
  const headers = new Headers({ 'Cache-Control': 'no-store', ...r.headers, 'X-Request-Id': requestId, 'X-Server-Time': new Date().toISOString(), 'X-Content-Type-Options': 'nosniff' })
  const body = r.problem ? problemBody(r.problem.code, requestId, r.problem.extra) : r.body
  if (body !== undefined) headers.set('Content-Type', r.problem ? 'application/problem+json' : 'application/json')
  return new Response(body === undefined ? null : JSON.stringify(body), { status: r.status, headers })
}

const app = new Hono<{ Bindings: Env }>()
// @spec ACC-HTTP-013, ACC-HTTP-015
for (const route of routes) app.on(route.method, route.path.replace(/\{(\w+)\}/g, ':$1'), c => respond(route.path, c.req.raw, c.env, c.executionCtx, requestId => {
  const url = new URL(c.req.url)
  if (url.protocol !== 'https:') throw new Problem('badInput', { detail: 'Use HTTPS' })
  if (url.hostname !== (route.access === 'staff' ? c.env.STAFF_HOST : c.env.PLAYER_HOST)) throw new Problem('notFound')
  return answer(route, c.req.raw, c.env, c.req.param() as Record<string, string>, requestId)
}))
app.notFound(c => respond('unknown', c.req.raw, c.env, c.executionCtx, async () => { throw new Problem(new URL(c.req.url).protocol === 'https:' ? 'notFound' : 'badInput') }))

export default { fetch: app.fetch, queue, scheduled: async (_event, env) => scan(env) } satisfies ExportedHandler<Env>
