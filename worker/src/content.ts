import { createEngine } from '../../engine/src/index'
import { readPolicy, type Call, type Policy } from './access'
import { digest } from './crypto'
import type { Env } from './env'
import { Problem, canonical, ok, type Reply } from './http'

export interface Catalog { catalogId: string; ruleVersion: number; stateVersion: number; minimumBuild: number; maxLevel: number; boost: { duration: number; cooldown: number }; research: { feature: string; unlock: string }; milestones: { feature: string; operations: string }[]; [other: string]: unknown }
export interface StoredCatalog { id: string; digest: string; body: string; state: string; activated: number | null; replaced: number | null }
export const readCatalog = (env: Env, id: string) => env.DB.prepare('select * from catalog where id = ?').bind(id).first<StoredCatalog>()

// @spec CAT-DIST-001, CAT-DIST-002, CAT-DIST-006, CAT-DIST-008
export async function bootstrap({ env }: Call): Promise<Reply> {
  try {
    const policy = await readPolicy(env), [catalog, sources] = await env.DB.batch<any>([
      env.DB.prepare('select body from catalog where id = ?').bind(policy.active), env.DB.prepare('select source from transition where target = ? order by source').bind(policy.active)
    ])
    return ok({
      serverTime: new Date().toISOString(), active: { catalogId: policy.active, digest: policy.digest }, migratesFrom: sources!.results.map((r: any) => r.source),
      minimumBuild: (JSON.parse(catalog!.results[0].body) as Catalog).minimumBuild, policyRevision: policy.revision, ranked: false, commerce: false, syncSeconds: Number(env.SYNC_SECONDS)
    })
  } catch { throw new Problem('unavailable') }
}
// @spec CAT-DIST-003, CAT-DIST-004, CAT-ACT-003, ACC-HTTP-006
export async function getCatalog({ env, params, query }: Call): Promise<Reply> {
  const c = await readCatalog(env, params.catalogId!)
  if (!c) throw new Problem('notFound')
  const headers = { ETag: `"${c.digest}"`, 'Cache-Control': 'public, max-age=31536000, immutable' }
  const known = (query['If-None-Match'] ?? '').split(',').map(t => t.trim().replace(/^W\//, ''))
  return known.includes(headers.ETag) || known.includes('*') ? { status: 304, headers } : { status: 200, body: JSON.parse(c.body), headers }
}

/** IDs whose meaning never changes. */
const ITEMS = ['core', 'memory', 'overclock'], FEATURES = ['parallelism'], STAGES = ['logicGate', 'register']
/** Refuses a catalog that breaks a rule the shape alone cannot express. */
// @spec CAT-PUB-002, CAT-PUB-003, CAT-PUB-004, CAT-PUB-007, CAT-PUB-001
export async function checkCatalog(env: Env, catalog: Catalog, claimed: string) {
  const wrong = (reason: string) => new Problem('illegalAction', { reason }), stages = catalog.milestones.map(m => m.feature)
  if (digest(canonical(catalog)) !== claimed) throw wrong('digestMismatch')
  if (new Set([...stages, catalog.research.feature]).size !== stages.length + 1) throw wrong('repeatedId')
  if (catalog.milestones.some((m, i) => i > 0 && BigInt(m.operations) <= BigInt(catalog.milestones[i - 1]!.operations))) throw wrong('unorderedThresholds')
  if (catalog.boost.cooldown < catalog.boost.duration) throw wrong('shortCooldown')
  if (!FEATURES.includes(catalog.research.feature) || stages.some(s => [...ITEMS, ...FEATURES].includes(s)) || STAGES.some((s, i) => stages.includes(s) && stages[i] !== s)) throw wrong('reusedId')
  const stored = await readCatalog(env, catalog.catalogId)
  if (stored && stored.digest !== claimed) throw new Problem('conflict', { reason: 'catalogExists' })
}

const evaluate = (catalog: Catalog, state?: unknown, events: unknown[] = [], tick = 0, end = tick) =>
  JSON.parse(new TextDecoder().decode(createEngine().evaluate(new TextEncoder().encode(canonical({ catalog, context: { eventAllowance: 10_000, initialTick: tick, mode: 'solo', targetTick: end }, events, ...(state ? { state } : {}) })))))
/** Plays a short game on the old rules and continues it on the new ones. */
function canMigrate(from: Catalog, to: Catalog) {
  const wait = [{ action: { kind: 'wait' }, activity: 'active', deltaSeconds: 3600, eventId: 'check' }]
  const before = evaluate(from, undefined, wait, 0, 3600)
  return before.result === 'complete' && evaluate(to, before.state, wait, 3600, 7200).result === 'complete'
}
/** Checks a release change against the current policy. Runs when it is proposed and again when it is confirmed. */
// @spec CAT-PUB-005, CAT-PUB-006, CAT-ACT-002, CAT-ACT-009, CAT-MIG-008, OPS-STAFF-006
export async function checkPolicy(env: Env, p: { catalogId: string; expectedRevision: number; operation: string }): Promise<Policy> {
  const now = await readPolicy(env), c = await readCatalog(env, p.catalogId), refuse = (reason: string) => new Problem('conflict', { reason })
  if (now.revision !== p.expectedRevision) throw refuse('revisionMoved')
  if (!c) throw new Problem('notFound')
  if (p.operation === 'activate' || p.operation === 'rollback') {
    if (p.catalogId === now.active) throw refuse('alreadyActive')
    if (now.stopped.includes(p.catalogId)) throw refuse('stopped')
    if (p.operation === 'rollback' && c.activated === null) throw refuse('neverActive')
    const catalog = JSON.parse(c.body) as Catalog, engine = JSON.parse(new TextDecoder().decode(createEngine().describe())) as { ruleVersions: number[]; stateVersions: number[] }
    if (catalog.minimumBuild > Number(env.RELEASED_BUILD) || !engine.ruleVersions.includes(catalog.ruleVersion)) throw refuse('noCompatibleVersion')
    if (!engine.stateVersions.includes(catalog.stateVersion)) throw refuse('noTestedMigration')
    if (p.operation === 'activate') for (const { body } of (await earlier(env, p.catalogId)).results) if (!canMigrate(JSON.parse(body), catalog)) throw refuse('noTestedMigration')
  } else if (p.operation === 'reenable') { if (!now.stopped.includes(p.catalogId)) throw refuse('notStopped') } else {
    if (p.catalogId === now.active) throw refuse('active')
    if (now.stopped.includes(p.catalogId)) throw refuse('stopped')
    if (p.operation === 'retire') {
      if (c.replaced !== null && c.replaced > Date.now() - 180 * 86_400_000) throw refuse('replacedRecently')
      if (await env.DB.prepare(`select 1 from player where catalog = ? and state = 'active' limit 1`).bind(p.catalogId).first()) throw refuse('stillUsed')
    }
  }
  return now
}
/** Catalogs that were live before, unless saves can already move from the target to them. */
const earlier = (env: Env, target: string) => env.DB.prepare(`select id, body from catalog c where activated is not null and id <> ?1 and not exists (select 1 from transition where source = ?1 and target = c.id)`).bind(target).all<{ id: string; body: string }>()
/** The statements that make a checked change real, all at once. The revision is a primary key, so only one change can follow another. */
// @spec CAT-ACT-001, CAT-ACT-004, CAT-ACT-005
export async function policyChange(env: Env, now: Policy, p: { catalogId: string; operation: string }): Promise<D1PreparedStatement[]> {
  const at = Date.now(), moves = p.operation === 'activate' || p.operation === 'rollback'
  const stopped = p.operation === 'reenable' ? now.stopped.filter(c => c !== p.catalogId) : moves ? now.stopped : [...now.stopped, p.catalogId]
  return [
    env.DB.prepare('insert into policy(revision, active, stopped, at) values (?, ?, ?, ?)').bind(now.revision + 1, moves ? p.catalogId : now.active, JSON.stringify(stopped), at),
    ...(moves ? [
      env.DB.prepare(`update catalog set state = 'replay', replaced = ? where id = ?`).bind(at, now.active),
      env.DB.prepare(`update catalog set state = 'active', activated = coalesce(activated, ?), replaced = null where id = ?`).bind(at, p.catalogId)
    ] : [env.DB.prepare('update catalog set state = ? where id = ?').bind(p.operation === 'reenable' ? 'replay' : p.operation === 'retire' ? 'retired' : 'disabled', p.catalogId)]),
    ...(p.operation === 'activate' ? (await earlier(env, p.catalogId)).results.map(c => env.DB.prepare('insert or ignore into transition(source, target) values (?, ?)').bind(c.id, p.catalogId)) : [])
  ]
}
