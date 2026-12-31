import { limit, record, recorded, type Call } from './access'
import { digest } from './crypto'
import type { Env } from './env'
import { ok, type Reply } from './http'

/** One list of all players by the Operations that the server confirmed. It changes no save, and no request carries a score. */

const HOUR = 3_600_000, FREE = 72 * HOUR, PASS = 5 * 60_000, MARKS = 1000, SMALL = 300
/** A save that went on in another profile. Its old entry waits for the next time that profile confirms something. */
export const MOVED = Number.MAX_SAFE_INTEGER
export const FIRST = ['Amber', 'Azure', 'Bold', 'Brave', 'Bright', 'Bronze', 'Calm', 'Clear', 'Clever', 'Copper', 'Coral', 'Cosmic', 'Crystal', 'Eager', 'Early', 'Electric', 'Gentle', 'Golden', 'Happy', 'Humble', 'Indigo', 'Iron', 'Jolly', 'Kind', 'Lucky', 'Lunar', 'Mellow', 'Mighty', 'Misty', 'Neon', 'Nimble', 'Quiet', 'Rapid', 'Silver', 'Solar', 'Steady', 'Sunny', 'Swift', 'Velvet', 'Vivid']
export const SECOND = ['Antenna', 'Array', 'Beacon', 'Byte', 'Cable', 'Cache', 'Circuit', 'Clock', 'Comet', 'Core', 'Cursor', 'Diode', 'Disk', 'Echo', 'Fuse', 'Gate', 'Lantern', 'Laser', 'Magnet', 'Matrix', 'Meteor', 'Modem', 'Node', 'Orbit', 'Packet', 'Photon', 'Pixel', 'Pulse', 'Radar', 'Relay', 'Rocket', 'Router', 'Sensor', 'Signal', 'Socket', 'Spark', 'Switch', 'Tensor', 'Vector', 'Widget']

/** Text that sorts like the number. */
// @spec RANK-PLACE-001
export const scoreOf = (operations: string) => String(operations.length).padStart(5, '0') + operations.slice(0, 15)
// @spec RANK-NAME-001
const nameFrom = (seed: string) => { const n = parseInt(digest(seed).slice(0, 12), 16); return `${FIRST[n % 40]} ${SECOND[Math.floor(n / 40) % 40]} ${Math.floor(n / 1600) % 99 + 1}` }

interface Stage { feature: string; steps?: readonly unknown[] }
/** Only the first rules name their stages under `milestones`. */
interface Rules { milestones?: readonly unknown[]; stages?: readonly Stage[] }
/** The newest stage of a machine and the step within it. Rules before rule 4 have no steps. */
export function stageOf(rules: Rules, state: { steps?: number; unlocks?: string[] }): { stage: string; step: number } {
  const stages = rules.stages ?? rules.milestones as Stage[] ?? [], last = stages.at(-1)
  if (state.steps === undefined) return { stage: stages.findLast(s => state.unlocks?.includes(s.feature))?.feature ?? 'transistor', step: 1 }
  let left = state.steps
  for (const s of stages) { const all = 1 + (s.steps?.length ?? 0); if (left > 0 && left <= all) return { stage: s.feature, step: left }; left -= all }
  return left > 0 && last ? { stage: last.feature, step: 1 + (last.steps?.length ?? 0) } : { stage: 'transistor', step: 1 }
}

/** What the report of a position adds to its batch. `began` is when the machine started by its own account, and `from` the profile whose save it continues. */
// @spec RANK-ENTRY-001, RANK-ENTRY-002, RANK-ENTRY-003, RANK-ENTRY-006, RANK-ENTRY-007, RANK-ENTRY-008
export function entry(env: Env, player: string, o: { checkpoint: string; operations: string; stage: string; step: number; began: number; from?: string }) {
  const own = nameFrom(`name ${player}`)
  return [
    ...(o.from ? [
      env.DB.prepare(`insert or ignore into standing(player, name, portrait, hidden, since, held) select ?1, coalesce(s.name, ?2), coalesce(s.portrait, 0), coalesce(s.hidden, 0), coalesce(s.since, p.created), ?3
        from player p left join standing s on s.player = p.id where p.id = ?4 and exists (select 1 from player where id = ?1 and state = 'active')`).bind(player, own, MOVED, o.from),
      env.DB.prepare('update standing set held = ? where player = ?').bind(MOVED, o.from)
    ] : []),
    // A machine that claims up to three days from before its player was seen is listed at once. Another one waits as long as it claims.
    env.DB.prepare(`insert into standing(player, score, stage, step, name, since, held)
      select id, ?2, ?3, ?4, ?5, seen, case when seen - ?6 <= ?7 or ?8 >= 2 * seen - ?6 then 0 else 2 * seen - ?6 end
      from (select p.id, coalesce((select since from standing where player = p.id), p.created) as seen from player p where p.id = ?1 and p.state = 'active' and p.checkpoint = ?9) where true
      on conflict(player) do update set score = excluded.score, stage = excluded.stage, step = excluded.step, held = excluded.held`)
      .bind(player, scoreOf(o.operations), o.stage, o.step, own, o.began, FREE, Date.now(), o.checkpoint)
  ]
}
/** What the deletion of an account adds to its batch. */
// @spec RANK-ENTRY-008
export const withdraw = (env: Env, player: string) => env.DB.prepare('delete from standing where player = ?').bind(player)

interface Row { player: string; score: string; stage: string; step: number; name: string; portrait: number }
interface Own extends Row { hidden: number; held: number }
type Mark = [score: string, player: string, place: number]
const LISTED = 'hidden = 0 and held = 0', ROW = 'player, score, stage, step, name, portrait'

/** Reads the whole list once and notes the exact place of up to a thousand entries. */
// @spec RANK-PLACE-002
export async function pass(env: Env) {
  const now = Date.now(), last = await env.DB.prepare('select at from ladder').first<{ at: number }>()
  if (last && now - last.at < PASS) return
  const players = (await env.DB.prepare(`select count(*) as n from standing where ${LISTED}`).first<{ n: number }>())!.n, every = Math.ceil(players / MARKS)
  const marks = players <= SMALL ? [] : (await env.DB.prepare(`select score, player, place from (select score, player, row_number() over (order by score desc, player desc) as place from standing where ${LISTED}) where (place - 1) % ? = 0 order by place`).bind(every).all<{ score: string; player: string; place: number }>()).results.map((m): Mark => [m.score, m.player, m.place])
  await env.DB.prepare('insert or replace into ladder(id, at, players, marks) values (1, ?, ?, ?)').bind(now, players, JSON.stringify(marks)).run()
}

const FIRSTS = (env: Env, n: number) => env.DB.prepare(`select ${ROW} from standing where ${LISTED} order by score desc, player desc limit ?`).bind(n)
const show = (r: Row, place: number, player: string) => ({ place, name: r.name, portrait: r.portrait, stage: r.stage, step: r.step, digits: r.score.slice(5), length: Number(r.score.slice(0, 5)), own: r.player === player })
// @spec RANK-LOOK-004
const state = (o: Own | undefined, place?: number) => !o ? { status: 'none' as const } : {
  status: o.hidden ? 'hidden' as const : o.held ? 'waiting' as const : 'shown' as const, name: o.name, portrait: o.portrait, ...(place ? { place } : {}), ...(!o.hidden && o.held && o.held !== MOVED ? { from: new Date(o.held).toISOString() } : {})
}
const ahead = (m: Mark, o: Row) => m[0] > o.score || (m[0] === o.score && m[1] > o.player)

/** The first entries, the player's own place and who stands next to it. Two short round trips, and never a count of everybody in a long list. */
// @spec RANK-PLACE-003, RANK-PLACE-004, RANK-PLACE-005, RANK-LOOK-001, RANK-LOOK-003, RANK-LOOK-004
export async function page(env: Env, player: string) {
  const [mine, firsts, pass] = await env.DB.batch<any>([env.DB.prepare('select * from standing where player = ?').bind(player), FIRSTS(env, 7), env.DB.prepare('select players, marks from ladder')])
  const own = mine!.results[0] as Own | undefined, first = firsts!.results as Row[], ladder = pass!.results[0] as { players: number; marks: string } | undefined
  const small = !ladder || ladder.players <= SMALL, among = first.findIndex(r => r.player === player), seen = own && !own.hidden && !own.held
  const mark = small || !seen || among >= 0 ? undefined : (JSON.parse(ladder.marks) as Mark[]).findLast(m => ahead(m, own))
  const between = `${LISTED} and (score, player) > (?1, ?2)`
  const [all, count, up, down] = await env.DB.batch<any>([
    small ? env.DB.prepare(`select count(*) as n from standing where ${LISTED}`) : env.DB.prepare('select ? as n').bind(ladder.players),
    ...(seen && among < 0 ? [
      mark ? env.DB.prepare(`select count(*) as n from standing where ${between} and (score, player) < (?3, ?4)`).bind(own.score, own.player, mark[0], mark[1]) : env.DB.prepare(`select count(*) as n from standing where ${between}`).bind(own.score, own.player),
      env.DB.prepare(`select ${ROW} from standing where ${between} order by score, player limit 3`).bind(own.score, own.player),
      env.DB.prepare(`select ${ROW} from standing where ${LISTED} and (score, player) < (?1, ?2) order by score desc, player desc limit 1`).bind(own.score, own.player)
    ] : [])
  ])
  const place = !seen ? undefined : among >= 0 ? among + 1 : Math.max(8, count!.results[0].n + 1 + (mark ? mark[2] : 0)), players = Math.max(all!.results[0].n, place ?? 0, first.length)
  let entries = first.map((r, i) => show(r, i + 1, player))
  if (place && place > 6) {
    const above = among >= 0 ? first.slice(0, among).reverse() : up!.results as Row[], below = among >= 0 ? [] : down!.results as Row[]
    const next = among >= 0 && players > 7 ? (await env.DB.prepare(`select ${ROW} from standing where ${LISTED} and (score, player) < (?1, ?2) order by score desc, player desc limit 1`).bind(own!.score, own!.player).all<Row>()).results : below
    const near = above.slice(0, next.length ? 2 : 3)
    entries = [...entries.slice(0, 3), ...near.map((r, i) => show(r, place - 1 - i, player)).reverse(), show(own!, place, player), ...next.map(r => show(r, place + 1, player))]
  }
  return { players, entries, own: state(own, place) }
}

export const ranking = async ({ env, principal }: Call): Promise<Reply> => ok(await page(env, principal.player))
// @spec RANK-LOOK-002, RANK-LOOK-003
export const rankingTop = async ({ env, principal }: Call): Promise<Reply> => ok({ entries: (await FIRSTS(env, 100).all<Row>()).results.map((r, i) => show(r, i + 1, principal.player)) })
/** Another name, a portrait, or hiding. A request names the present name, so repeating it changes nothing more. */
// @spec RANK-NAME-001, RANK-NAME-002, RANK-NAME-003, RANK-NAME-004, RANK-NAME-005, RANK-NAME-006
export async function rankingEntry({ env, principal, body, bodyDigest, key }: Call): Promise<Reply> {
  const { player } = principal, scope = `${player} ranking`, repeat = await recorded(env, scope, key, bodyDigest)
  if (repeat) return repeat
  await limit(env, scope, 30, 3600)
  let another: string | null = null
  if (body.anotherThan) do another = nameFrom(crypto.randomUUID()); while (another === body.anotherThan)
  await env.DB.prepare(`update standing set name = case when ?2 is not null and name = ?3 then ?2 else name end, portrait = coalesce(?4, portrait), hidden = coalesce(?5, hidden) where player = ?1`)
    .bind(player, another, body.anotherThan ?? null, body.portrait ?? null, body.hidden === undefined ? null : body.hidden ? 1 : 0).run()
  const reply = ok((await page(env, player)).own)
  await env.DB.batch([await record(env, scope, key, bodyDigest, reply, { player })])
  return reply
}
