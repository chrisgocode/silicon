import { Player as RealPlayer } from '../../src/player'
import worker, { type Env } from '../../src/index'
import { scan } from '../../src/work'
import { answer, download, identityToken, outside, staffToken } from '../support/signers'

/** The real Worker for tests of the real app. Only the outside world is replaced: Apple, the time and the host name. Never deployed. */
const system = Date, realNow = Date.now.bind(Date)
let offset = 0
globalThis.Date = class extends system {
  constructor(...a: any[]) { if (a.length) super(...a as [number]); else super(realNow() + offset) }
  static override now() { return realNow() + offset }
} as DateConstructor
globalThis.fetch = answer as typeof fetch

/** The players of the test that is running now. */
let players: string[] = []
/** Alarms ring in real time, so they are moved to match the app's clock. */
export class Player extends RealPlayer {
  private due: number | null = null
  constructor(ctx: DurableObjectState, env: Env) {
    super(ctx, env)
    const s = ctx.storage, set = s.setAlarm.bind(s), remove = s.deleteAlarm.bind(s)
    s.setAlarm = async t => { this.due = Number(t); await set(Math.max(realNow(), this.due - offset)) }
    s.getAlarm = async () => this.due
    s.deleteAlarm = async () => { this.due = null; await remove() }
  }
  override async alarm() { this.due = null; await super.alarm() }
  /** Loses everything, as a failure of the platform would. */
  async wipe() { await this.ctx.storage.deleteAlarm(); await this.ctx.storage.deleteAll() }
  async ring() { if (this.due !== null && this.due <= Date.now()) { await this.ctx.storage.deleteAlarm(); await this.alarm() } }
}

export default {
  ...worker,
  async fetch(request: Request, env: Env, ctx: ExecutionContext) {
    const url = new URL(request.url), time = Number(request.headers.get('X-Test-Time'))
    // Real time also passes between two requests. Such a small step back is not the app's clock moving.
    if (time && !(time < Date.now() && time > Date.now() - 10_000)) offset = time - realNow()
    if (url.pathname.startsWith('/test/')) {
      const q = url.searchParams, text = (name: string) => q.get(name) ?? ''
      switch (url.pathname) {
        case '/test/evidence': return Response.json(await download({ downloaded: text('downloaded'), device: text('device') }))
        case '/test/apple': { const code = crypto.randomUUID(); outside.codes.set(code, text('person')); return Response.json({ identityToken: await identityToken(text('person'), text('nonce')), authorizationCode: code }) }
        case '/test/wipe': await (env.PLAYER.get(env.PLAYER.idFromName(players.at(-1)!)) as unknown as Player).wipe(); return Response.json({})
        case '/test/work': for (const p of players) await (env.PLAYER.get(env.PLAYER.idFromName(p)) as unknown as Player).ring(); if (url.searchParams.has('scan')) await scan(env); return Response.json({})
      }
      return new Response(null, { status: 404 })
    }
    const staff = url.pathname.startsWith('/ops/'), headers = new Headers(request.headers)
    headers.set('CF-Connecting-IP', request.headers.get('X-Test-Phone') ?? 'test')
    if (staff) headers.set('Cf-Access-Jwt-Assertion', await staffToken())
    const reply = await worker.fetch(new Request(`https://${staff ? env.STAFF_HOST : env.PLAYER_HOST}${url.pathname}${url.search}`, { method: request.method, headers, body: request.body }), env, ctx)
    const id = await reply.clone().json<any>().then(b => b?.profileId, () => undefined)
    if (id && !players.includes(id)) players = [...players, id].slice(-3)
    return reply
  }
} satisfies ExportedHandler<Env>
