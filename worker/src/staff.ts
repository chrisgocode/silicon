import { job, limit, recorded, record, type Call } from './access'
import { checkPolicy, policyChange } from './content'
import { digest, newId } from './crypto'
import type { Env } from './env'
import { Problem, accepted, canonical, ok, type Reply } from './http'
import { verifyJwt } from './jwt'
import { checkCatalog } from './rules'
import { attempt, audit, playerObject } from './work'

const DAY = 86_400_000
export interface Operator { id: string; roles: string[] }
/** Verifies the Cloudflare Access sign-in, its audience and its second factor. */
// @spec OPS-STAFF-001
export async function operator(env: Env, token: string): Promise<Operator> {
  const issuer = `https://${env.ACCESS_TEAM}`, c = await verifyJwt(token, { issuer, audience: env.ACCESS_AUDIENCE, keys: `${issuer}/cdn-cgi/access/certs` })
  if (!c || typeof c.sub !== 'string') throw new Problem('unauthorized')
  if (![c.custom?.amr].flat().includes('mfa')) throw new Problem('forbidden')
  return { id: c.sub, roles: [c.custom?.roles ?? []].flat() }
}
type StaffCall = Omit<Call, 'principal'> & { operator: Operator }
interface Kind { role: string; target(body: any): string; check(env: Env, body: any): Promise<unknown>; apply(env: Env, body: any, p: Proposal, requestId: string): Promise<{ job?: string; statements: D1PreparedStatement[]; before?: unknown; after?: unknown }> }
interface Proposal { id: string; kind: string; target: string; payload: string; digest: string; operator: string; approvals: number; created: number; expires: number; status: string; job: string | null }

const knownPlayer = async (env: Env, id: string) => {
  const p = await env.DB.prepare(`select generation, revision, checkpoint, savedAt from player where id = ? and state = 'active'`).bind(id).first<{ generation: number; revision: number; checkpoint: string | null; savedAt: number | null }>()
  if (!p) throw new Problem('notFound')
  return p
}
const work = (env: Env, id: string, type: string, player: string | null, payload: object) =>
  env.DB.prepare('insert into work(id, type, player, payload, due, created) values (?1, ?2, ?3, ?4, ?5, ?5)').bind(id, type, player, JSON.stringify(payload), Date.now())

/** What the operator can propose. Each kind is checked when proposed and checked again when confirmed. */
const KINDS: Record<string, Kind> = {
  stage: {
    // Its shape was already compared with the contract.
    // @spec CAT-PUB-034, CAT-PUB-039
    role: 'release', target: b => b.catalog.catalogId, check: (env, b) => checkCatalog(env, b.catalog, b.digest),
    apply: async (env, b) => ({ after: b.digest, statements: [env.DB.prepare(`insert or ignore into catalog(id, digest, body, state) values (?, ?, ?, 'staged')`).bind(b.catalog.catalogId, b.digest, canonical(b.catalog))] })
  },
  publish: {
    role: 'release', target: b => b.catalogId, check: checkPolicy,
    async apply(env, b) {
      const now = await checkPolicy(env, b), statements = await policyChange(env, now, b), before = { revision: now.revision, active: now.active }, after = { revision: now.revision + 1, operation: b.operation, catalogId: b.catalogId }
      if (b.operation === 'activate' || b.operation === 'rollback') return { statements, before, after }
      const id = newId('w')
      return { job: id, statements: [...statements, work(env, id, 'policy', null, { catalog: b.catalogId, after: '', waiting: [] })], before, after }
    }
  },
  // @spec OPS-STAFF-013
  correct: {
    role: 'support', target: b => b.playerRef, check: (env, b) => knownPlayer(env, b.playerRef),
    async apply(env, b) {
      const have = await env.DB.prepare('select id from benefit where player = ? and item = ? and caseId = ?').bind(b.playerRef, b.badgeId, b.caseId).first<{ id: string }>()
      if (have) return { statements: [], after: { benefit: have.id, granted: false } }
      const benefit = { id: newId('g'), kind: 'badge', item: b.badgeId, version: 1, status: 'active' }, id = newId('w')
      return { job: id, after: { benefit: benefit.id, badge: b.badgeId }, statements: [
        env.DB.prepare('insert into benefit(id, player, kind, item, caseId, version, status) values (?, ?, ?, ?, ?, ?, ?)').bind(benefit.id, b.playerRef, benefit.kind, benefit.item, b.caseId, 1, 'active'), work(env, id, 'grant', b.playerRef, { benefit })
      ] }
    }
  },
  recover: {
    role: 'recovery', target: b => b.playerRef,
    async check(env, b) {
      const p = await knownPlayer(env, b.playerRef)
      if (p.generation !== b.expected.generation || p.revision !== b.expected.revision || p.checkpoint !== b.expected.checkpointId) throw new Problem('stalePosition')
      if (!await env.DB.prepare(`select 1 from backup where key = ? and player = ? and kind = 'save'`).bind(manifest(b), b.playerRef).first()) throw new Problem('notFound')
    },
    async apply(env, b, p, requestId) {
      await this.check(env, b)
      const id = newId('w'), file = await env.DB.prepare('select digest from backup where key = ?').bind(manifest(b)).first<{ digest: string }>()
      return { job: id, before: b.expected, after: { manifest: b.manifestId }, statements: [work(env, id, 'restore', b.playerRef, { manifest: manifest(b), digest: file!.digest, expected: b.expected, requestId, proposal: p.id })] }
    }
  }
}
/** Object paths contain slashes, which an ID may not. */
const manifest = (b: { manifestId: string }) => b.manifestId.replace(/^save\./, 'save/').replace(/^(save\/[0-9a-f]{32})\./, '$1/')

const show = (p: Proposal) => ({ proposalId: p.id, targetId: p.target, approvalsRequired: p.approvals, digest: p.digest, expiresAt: new Date(p.expires).toISOString(), status: p.status === 'pending' && Date.now() >= p.expires ? 'expired' : p.status, ...(p.job ? { jobId: p.job } : {}) })
const need = (o: Operator, role: string) => { if (!o.roles.includes(role)) throw new Problem('forbidden') }
/** Runs a staff change and writes down how it ended, whatever the outcome. */
// @spec OPS-STAFF-009, OPS-STAFF-014
async function recordedAction(c: StaffCall, a: { role: string; action: string; subject: string; reason: string }, run: () => Promise<{ reply: Reply; before?: unknown; after?: unknown; incident?: string }>): Promise<Reply> {
  const entry = { operator: c.operator.id, ...a, requestId: c.requestId }
  try {
    need(c.operator, a.role)
    await limit(c.env, `staff ${c.operator.id}`, 30, 60)
    const { reply, ...rest } = await run()
    await (await audit(c.env, { ...entry, ...rest, result: 'succeeded' })).run()
    return reply
  } catch (error) {
    await (await audit(c.env, { ...entry, result: error instanceof Problem ? error.code : 'failed' })).run()
    throw error
  }
}
/** Notes when a deployment changed how many approvals are needed. */
// @spec OPS-STAFF-010
async function approvals(c: StaffCall) {
  const now = c.env.APPROVALS_REQUIRED === '2' ? '2' : '1', was = await c.env.DB.prepare(`select value from setting where name = 'approvalsRequired'`).first<{ value: string }>()
  if (was?.value !== now) await c.env.DB.batch([
    c.env.DB.prepare(`insert or replace into setting(name, value) values ('approvalsRequired', ?)`).bind(now),
    ...(was ? [await audit(c.env, { operator: 'deployment', role: 'deployment', action: 'approvalsRequired', reason: 'Changed by a deployment', subject: 'approvalsRequired', requestId: c.requestId, before: was.value, after: now, result: 'succeeded' })] : [])
  ])
  return Number(now)
}
// @spec OPS-STAFF-002, OPS-STAFF-012
export async function propose(kind: 'stage' | 'publish' | 'correct' | 'recover', c: StaffCall): Promise<Reply> {
  const k = KINDS[kind]!, { env, body } = c, target = k.target(body)
  return recordedAction(c, { role: k.role, action: kind, subject: target, reason: body.reason }, async () => {
    const scope = `${c.operator.id} ${kind}`, repeat = await recorded(env, scope, c.key, c.bodyDigest)
    if (repeat) return { reply: repeat }
    await k.check(env, body)
    const now = Date.now(), payload = canonical(body)
    const p: Proposal = { id: newId('r'), kind, target, payload, digest: digest(canonical({ kind, payload, target })), operator: c.operator.id, approvals: await approvals(c), created: now, expires: now + DAY, status: 'pending', job: null }
    const reply = ok(show(p), 201)
    await env.DB.batch([
      env.DB.prepare('insert into proposal(id, kind, target, payload, digest, operator, approvals, created, expires, status) values (?, ?, ?, ?, ?, ?, ?, ?, ?, ?)').bind(p.id, kind, target, payload, p.digest, p.operator, p.approvals, now, p.expires, p.status),
      await record(env, scope, c.key, c.bodyDigest, reply)
    ])
    return { reply, after: p.id, ...(body.caseId ? { incident: body.caseId } : {}) }
  })
}
const readProposal = async (env: Env, id: string) => { const p = await env.DB.prepare('select * from proposal where id = ?').bind(id).first<Proposal>(); if (!p) throw new Problem('notFound'); return p }
// @spec OPS-STAFF-007
export async function proposal({ env, params, operator: o }: StaffCall): Promise<Reply> {
  const p = await readProposal(env, params.proposalId!)
  if (!o.roles.includes('audit')) need(o, KINDS[p.kind]!.role)
  return ok(show(p))
}
// @spec OPS-STAFF-003, OPS-STAFF-004, OPS-STAFF-005, OPS-STAFF-006, OPS-STAFF-007
export async function decide(c: StaffCall): Promise<Reply> {
  const { env, body, requestId } = c, p = await readProposal(env, c.params.proposalId!), k = KINDS[p.kind]!
  return recordedAction(c, { role: k.role, action: `${p.kind}.${body.decision}`, subject: p.target, reason: body.reason }, async () => {
    if (body.digest !== p.digest || body.confirmTargetId !== p.target) throw new Problem('conflict', { reason: 'wrongTarget' })
    const wanted = body.decision === 'approve' ? 'approved' : 'rejected'
    if (p.status === wanted) return { reply: ok(show(p)), before: p.id }
    if (p.status !== 'pending') throw new Problem('conflict', { reason: 'alreadyDecided' })
    if (Date.now() >= p.expires) throw new Problem('expired')
    if (wanted === 'approved' && p.approvals > 1 && p.operator === c.operator.id) throw new Problem('forbidden', { reason: 'anotherOperator' })
    const effect = wanted === 'approved' ? await k.apply(env, JSON.parse(p.payload), p, requestId) : { statements: [] as D1PreparedStatement[] }
    // The marker is unique, so of two simultaneous confirmations only one can carry out the effect.
    const marker = env.DB.prepare(`insert into request(scope, key, digest, status, expires) values ('decided', ?, '', 0, ?)`).bind(p.id, Date.now() + 30 * DAY)
    try { await env.DB.batch([marker, env.DB.prepare('update proposal set status = ?, job = ? where id = ?').bind(wanted, effect.job ?? null, p.id), ...effect.statements]) } catch (error) {
      if (!/UNIQUE/.test(String(error))) throw error
      const now = await readProposal(env, p.id)
      if (now.status !== wanted) throw new Problem('conflict', { reason: 'revisionMoved' })
      return { reply: ok(show(now)), before: p.id }
    }
    const done = { ...p, status: wanted, job: effect.job ?? null }, log = { before: effect.before ?? p.id, after: effect.after ?? p.id }
    if (!effect.job) return { reply: ok(show(done)), ...log }
    // Stopping rules is reported as pending until every player object has answered. Other work is usually done at once.
    if (p.kind !== 'publish') { await attempt(env, effect.job); const r = await job(env, null, effect.job); return { reply: r.status === 200 ? ok(show(done)) : r, ...log } }
    return { reply: accepted({ jobId: effect.job, status: 'queued' }, 60), ...log }
  })
}
/** A redacted view of one player. It never contains credentials, Apple data, device names or history. */
// @spec OPS-STAFF-011
export async function investigate(c: StaffCall): Promise<Reply> {
  const { env, body } = c, id = newId('a'), entry = { id, operator: c.operator.id, role: 'support', action: 'investigate', reason: body.reason, subject: body.playerRef, requestId: c.requestId, incident: body.caseId }
  try {
    need(c.operator, 'support')
    await knownPlayer(env, body.playerRef)
    const [report, evidence] = await Promise.all([playerObject(env, body.playerRef).report(), env.DB.prepare('select id, generation, revision, checkpoint, received from recoveryEvidence where player = ? order by received desc limit 25').bind(body.playerRef).all<{ id: string; generation: number; revision: number; checkpoint: string; received: number }>()])
    if (!report) throw new Problem('notFound')
    await (await audit(env, { ...entry, result: 'succeeded' })).run()
    return ok({ ...report, evidence: evidence.results.map(e => ({ evidenceId: e.id, position: { generation: e.generation, revision: e.revision, checkpointId: e.checkpoint }, receivedAt: new Date(e.received).toISOString() })), auditRef: id })
  } catch (error) {
    await (await audit(env, { ...entry, id: newId('a'), result: error instanceof Problem ? error.code : 'failed' })).run()
    throw error
  }
}
export const staffJob = ({ env, params }: StaffCall) => job(env, null, params.jobId!)
