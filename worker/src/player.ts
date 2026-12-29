import { DurableObject } from 'cloudflare:workers'
import type { Known, Policy, Principal } from './access'
import { Core, DAY, iso, type State } from './core'
import { cursor, newId, provenProfile, type Position } from './crypto'
import type { Env } from './env'
import { Problem, canonical, failure, ok, type Reply } from './http'
import { Recovery } from './recovery'
import { Replays, type Task, type Upload } from './replay'
import { samePrices } from './rules'
import { audit, backoff, readBackup, writeFile, type Benefit, type Save } from './work'

export interface Input { params: Record<string, string>; query: Record<string, string>; body: any; key: string; bodyDigest: string; downloaded?: number }
type Operation = (p: Principal, i: Input) => Reply | Promise<Reply>
const MINUTE = 60_000

/** One player. Everything that changes a confirmed save happens here, one piece of work at a time. */
// @spec MCH-POS-001
export class Player extends DurableObject<Env> {
  private readonly core: Core
  private readonly replays: Replays
  private readonly recovery: Recovery
  private last: Promise<unknown> = Promise.resolve()
  private windows = { requests: { from: 0, used: 0 }, decisions: { from: 0, used: 0 } }

  constructor(ctx: DurableObjectState, env: Env) {
    super(ctx, env)
    this.core = new Core(ctx, env)
    this.replays = new Replays(this.core)
    this.recovery = new Recovery(this.core, this.replays)
  }
  /** Runs one piece of work at a time, because evaluating a history has to wait for the engine. */
  private lock<T>(work: () => Promise<T>): Promise<T> {
    const run = this.last.then(async () => {
      this.core.prepare()
      this.core.player ||= this.core.get<string>('player') ?? this.ctx.id.name ?? ''
      return work()
    })
    this.last = run.catch(() => undefined)
    return run
  }
  /** Counts against a minute kept in memory. */
  // @spec ACC-RATE-002, ACC-RATE-003
  private spend(what: 'requests' | 'decisions', n: number, most: number) {
    const w = this.windows[what], now = Date.now()
    if (now - w.from >= MINUTE || now < w.from) { w.from = now; w.used = 0 }
    if (w.used + n > most) throw new Problem('throttled', {}, Math.max(1, Math.ceil((w.from + MINUTE - now) / 1000)))
    w.used += n
  }

  // ---- Player operations -----------------------------------------------------------------------------------------

  /** Answers one request of the signed-in player. */
  async call(name: string, p: Principal, input: Input): Promise<Reply> {
    try {
      this.spend('requests', 1, 120)
      if (name === 'admit') return ok({})
      return await this.lock(async () => {
        const { core } = this
        if (core.get('closed') || core.one('select 1 from fence where session = ?', p.session)) throw new Problem('unauthorized')
        if (core.player !== p.player) core.set('player', core.player = p.player)
        this.learn(p.policy)
        const before = core.started ? core.head().id : undefined
        try {
          await this.open(p)
          if (this.recovery.hold && !['submit', 'replay', 'recovery', 'recoveryEvidence', 'recoverSave', 'job'].includes(name)) throw new Problem('recoveryHold')
          return await this.operations[name]!(p, input)
        } finally {
          if (core.started && core.head().kind !== 'genesis' && core.head().id !== before) this.ctx.waitUntil(core.announce().catch(() => undefined))
          await this.schedule()
        }
      })
    } catch (error) {
      if (!(error instanceof Problem)) this.log(name, error, p.requestId)
      return failure(error)
    }
  }
  /** The error's text can contain player data, so only its kind and place are logged. */
  // @spec OPS-PRIV-001
  private log(during: string, error: unknown, requestId = '') { const e = error as Error; console.error(JSON.stringify({ failed: during, error: e?.name, at: e?.stack?.match(/\w+\.ts:\d+/)?.[0] ?? '', requestId })) }

  /** Creates the starting machine for a new profile, or notices that a save is missing. */
  // @spec OPS-DR-001, MCH-POS-006
  private async open(p: { known: Known; catalog: string; deviceName: string }) {
    const { core } = this
    if (core.started || this.recovery.hold) return
    if (p.known.revision > 0 || p.known.generation > 1) return this.recovery.begin(p.known)
    const { body } = await core.catalog(p.catalog), fresh = await core.evaluate({ catalog: body, events: [], start: 0 })
    if (fresh.result !== 'complete') throw new Error('The catalog has no starting machine')
    core.atomic(() => core.publish({ kind: 'genesis', id: `g-${core.player}`, catalog: p.catalog, state: fresh.state, anchor: null, deviceName: p.deviceName, generation: 1, revision: 0 }))
  }

  private readonly operations: Record<string, Operation> = {
    sync: p => this.sync(p),
    submit: (p, i) => this.core.once('submit', i, () => this.replays.submit(p, i.body, i.downloaded, n => this.spend('decisions', n, 2048))),
    replay: (p, i) => this.replays.status(this.find(i.params.uploadId!), p),
    receipts: (p, i) => { const u = this.find(i.params.uploadId!); return this.page(p, i, `receipts ${u.id}`, (after, size) => this.replays.receipts(u, after, size)) },
    decision: (_p, i) => this.replays.decision(i.params.eventId!),
    migrate: (p, i) => this.core.once('migrate', i, () => this.migrate(p, i.body)),
    compare: (_p, i) => this.replays.shown(i.params.conflictId!),
    resolve: (_p, i) => this.core.once(`resolve ${i.params.conflictId}`, i, async () => this.replays.resolve(i.params.conflictId!, i.body)),
    importSave: (p, i) => this.core.once('importSave', i, () => this.importSave(p, i.body.checkpoint)),
    archives: (p, i) => this.page(p, i, 'archives', async (after, size) => this.replays.archives(after, size)),
    restore: (_p, i) => this.core.once(`restore ${i.params.archiveId}`, i, () => this.replays.restore(i.params.archiveId!, i.body.expected)),
    recoveryEvidence: (p, i) => this.core.once('recoveryEvidence', i, () => this.recovery.evidence(p, i.body.checkpoint)),
    recovery: () => this.recovery.status(),
    recoverSave: (_p, i) => this.core.once('recoverSave', i, () => this.recovery.accept(i.body.candidateId)),
    job: (_p, i) => { const j = this.core.one<{ body: string }>('select body from job where id = ?', i.params.jobId!); if (!j) throw new Problem('notFound'); return ok(JSON.parse(j.body)) },
    benefits: (p, i) => this.page(p, i, 'benefits', async (after, size) => {
      const rows = this.core.all<{ n: number; id: string; kind: string; item: string; version: number; status: string }>('select rowid as n, * from benefit where rowid > ? order by rowid limit ?', after, size + 1)
      return { items: rows.slice(0, size).map(grant), next: rows.length > size ? rows[size - 1]!.n : undefined }
    })
  }
  private find(id: string): Upload { const u = this.replays.upload(id); if (!u) throw new Problem('notFound'); return u }
  // @spec ACC-HTTP-009, ACC-HTTP-012
  private async page(p: Principal, i: Input, route: string, read: (after: number, size: number) => Promise<{ items: unknown[]; next: number | undefined }>): Promise<Reply> {
    const scope = `${p.player} ${route}`, r = await read(Number(cursor.read(this.env, scope, i.query.cursor) ?? 0), Number(i.query.limit ?? 25))
    return ok({ items: r.items, ...(r.next === undefined ? {} : { nextCursor: cursor.make(this.env, scope, r.next) }) })
  }
  // @spec MCH-POS-004, MCH-POS-005, MCH-TIME-003, MCH-PROOF-009
  private sync(p: Principal): Reply {
    const { core } = this, head = core.head(), last = core.get<{ generation: number; from: Position }>('recovered'), ids = (query: string) => core.all<{ id: string }>(query).map(r => r.id)
    return ok({
      head: core.view(head, p.device), ...(last?.generation === head.generation ? { recoveredFrom: last.from } : {}), serverTime: iso(Date.now()),
      benefits: core.all<Parameters<typeof grant>[0]>('select * from benefit order by rowid').map(grant),
      conflicts: ids(`select id from conflict where status = 'open' order by rowid`), uploads: ids(`select id from upload where status in ('receiving', 'replaying', 'held') order by number`)
    })
  }
  // @spec MCH-MIG-001, MCH-MIG-002, MCH-MIG-003, MCH-MIG-004, CAT-MIG-001, CAT-MIG-003, CAT-MIG-004, CAT-MIG-005, CAT-MIG-006, CAT-MIG-012, CAT-MIG-017, CAT-MIG-024
  private async migrate(p: Principal, body: { expected: Position; target: { catalogId: string; digest: string } }): Promise<Reply> {
    const { core } = this, head = core.head(), policy = core.get<Policy>('policy')!
    if (canonical(body.expected) !== canonical(core.position(head))) throw new Problem('stalePosition', { position: core.position(head) })
    if (body.target.catalogId !== policy.active || body.target.digest !== policy.digest) throw new Problem('unsupportedVersion', { catalogId: policy.active })
    if (head.catalog === policy.active) return ok(core.view(head, p.device))
    if (!await this.env.DB.prepare('select 1 from transition where source = ? and target = ?').bind(head.catalog, policy.active).first()) throw new Problem('unsupportedVersion', { catalogId: policy.active })
    // New prices need the player's consent, so automatic spending stops here unless research costs the same.
    const { repeatCeiling: _, plan, ...rest } = JSON.parse(head.state) as State & { plan?: unknown }, catalog = (await core.catalog(policy.active)).body
    const state = (plan && samePrices((await core.catalog(head.catalog)).body, catalog) ? { ...rest, plan } : rest) as State, moved = await core.evaluate({ catalog, events: [], state, start: state.tick })
    if (moved.result !== 'complete') throw new Problem('unsupportedVersion', { catalogId: policy.active })
    const next = core.atomic(() => {
      const row = core.publish({ kind: 'migration', catalog: policy.active, state: moved.state, anchor: head.anchor, deviceName: head.deviceName, parent: head.id, generation: head.generation, revision: head.revision + 1 })
      this.replays.moved()
      return row
    })
    return ok(core.view(next, p.device))
  }
  // @spec MCH-SEED-001, MCH-SEED-002, MCH-SEED-003, MCH-SEED-004, MCH-SEED-005, MCH-SEED-006, MCH-SEED-007, MCH-SEED-008, OPS-PRIV-007
  private async importSave(p: Principal, checkpoint: Omit<Save, 'savedAt'> & { proof: string }): Promise<Reply> {
    const { core } = this, head = core.head(), from = provenProfile(this.env, checkpoint), used = () => core.one(`select 1 from upload where status in ('receiving', 'replaying', 'held', 'review')`)
    if (!from) throw new Problem('illegalAction', { reason: 'invalidProof' })
    const owner = await this.env.DB.prepare('select state, exists (select 1 from identity i where i.player = p.id) as linked from player p where id = ? and not exists (select 1 from tombstone t where t.player = p.id)').bind(from).first<{ state: string; linked: number }>()
    if (owner?.state !== 'active') throw new Problem('forbidden')
    if (owner.linked) throw new Problem('accountExists')
    if (from === p.player || head.generation > 1 || head.revision > 0 || used()) throw new Problem('conflict', { reason: 'progressExists' })
    if ((await core.catalog(checkpoint.catalog.catalogId)).digest !== checkpoint.catalog.digest) throw new Problem('illegalAction', { reason: 'invalidProof' })
    return ok(core.view(core.atomic(() => core.publish({ kind: 'import', catalog: checkpoint.catalog.catalogId, state: checkpoint.state, anchor: checkpoint.anchor ? Date.parse(checkpoint.anchor) : null, deviceName: p.deviceName, generation: 1, revision: 1 })), p.device))
  }

  // ---- Work from the server itself -------------------------------------------------------------------------------

  /** Takes in a newer release policy. Uploads held for rules that are allowed again continue. */
  // @spec CAT-ACT-005, CAT-ACT-008
  private learn(policy: Policy) {
    const now = this.core.seen(policy)
    this.core.atomic(() => this.replays.requeue(u => u.reason === 'catalogDisabled' && !now.stopped.includes(u.catalog)))
  }
  /** Shuts out one sign-in, or everyone with '*'. Work it had not finished is not confirmed. */
  // @spec ACC-SESS-007, MCH-POS-007, ACC-DEL-003
  fence(session: string) {
    return this.lock(async () => {
      this.core.atomic(() => {
        if (session === '*') { this.core.set('closed', true); this.core.run('delete from page'); this.core.run('delete from task'); this.core.run('delete from outbox') } else {
          this.core.run('insert or ignore into fence(session, at) values (?, ?)', session, Date.now())
          this.replays.close(session)
        }
      })
      await this.schedule()
    })
  }
  /** Removes everything about the player. Only the fact that the object is closed stays. */
  // @spec ACC-DEL-009, OPS-PRIV-003
  erase() {
    return this.lock(async () => {
      await this.ctx.storage.deleteAlarm()
      await this.ctx.storage.deleteAll()
      this.core.prepare()
      this.core.set('closed', true)
    })
  }
  // @spec OPS-DEL-003, OPS-DEL-004
  grant(benefits: Benefit[]) { return this.lock(async () => { this.recovery.grant(benefits) }) }
  /** Publishes a backup that the operator chose. Says why when it cannot. */
  restoreBackup(save: Save, expected: Position, _requestId: string): Promise<string> {
    return this.lock(async () => {
      const { hold } = this.recovery, now = this.core.started ? this.core.position(this.core.head()) : hold ? { generation: hold.known.generation, revision: hold.known.revision, checkpointId: hold.known.checkpoint } : undefined
      if (!now || canonical(now) !== canonical(expected)) return 'stalePosition'
      await this.recovery.publish(save, 'backup checkpoint chosen by staff')
      this.ctx.waitUntil(this.core.announce().catch(() => undefined))
      await this.schedule()
      return 'done'
    })
  }
  // @spec CAT-ACT-007
  policyChanged(policy: Policy, catalog: string): Promise<{ settled: boolean }> {
    return this.lock(async () => {
      this.learn(policy)
      await this.schedule()
      return { settled: !this.core.one(`select 1 from upload where status = 'replaying' and catalog = ?`, catalog) }
    })
  }
  snapshot(checkpoint: string): Promise<Save | null> {
    return this.lock(async () => { const r = this.core.get('closed') ? undefined : this.core.row(checkpoint); return r ? { ...this.core.save(r), savedAt: iso(r.at) } : null })
  }
  /** What the operator may see. No device names, history or credentials. */
  // @spec OPS-STAFF-011
  report() {
    return this.lock(async () => {
      const { core } = this
      if (!core.started) return null
      const head = core.head(), { position, catalog } = core.save(head)
      return { position, catalog, lastSync: iso(head.at), holds: [...core.all<{ id: string }>(`select id from conflict where status = 'open'`), ...core.all<{ id: string }>(`select id from upload where status = 'held'`)].map(r => r.id) }
    })
  }
  /** Called by the scheduled scan. Finds damage and work whose wake-up was lost. Returns when the oldest waiting work began. */
  // @spec OPS-DEL-009, OPS-MON-002, OPS-DR-001
  async repair(known: Known): Promise<number | null> {
    const found = await this.lock(async () => {
      const { core } = this
      if (core.get('closed')) return false
      if (!core.started && !this.recovery.hold) { if (known.revision > 0 || known.generation > 1) this.recovery.begin(known); else return false }
      if (core.started && (known.generation !== core.head().generation || known.revision !== core.head().revision)) await core.announce().catch(() => undefined)
      this.tidy()
      return true
    })
    if (!found) return null
    await this.work()
    await this.pack().catch(error => this.log('pack', error))
    return this.lock(async () => this.core.one<{ at: number | null }>('select min(created) as at from (select created from task union all select created from outbox)')!.at)
  }

  // ---- Waking up -------------------------------------------------------------------------------------------------

  // @spec MCH-RUN-004, OPS-DEL-008
  override async alarm() { await this.work() }

  /** One slice of replay work, then deliveries. A failure stays recorded and is tried again later. */
  private async work() {
    await this.lock(async () => {
      const { core } = this, now = Date.now(), before = core.started ? core.head().id : undefined
      if (core.get('closed')) return
      core.atomic(() => this.replays.expireIdle())
      this.replays.wake()
      try {
        const task = core.one<Task>('select * from task where at <= ? order by id limit 1', now), due = this.recovery.hold?.due
        if (task) { await core.policy().then(p => this.learn(p), () => undefined); if (core.one('select 1 from task where id = ?', task.id)) await this.replays.advance(task) } else if (due !== undefined && due !== null && due <= now) await this.recovery.settle()
      } catch (error) { this.log('work', error) }
      if (core.started) { core.checkStorage(); if (core.head().id !== before) await core.announce().catch(() => undefined) }
    })
    await this.deliver()
    await this.lock(() => this.schedule())
  }
  /** Sends what other stores need to know. The lock is free meanwhile, so a slow queue never delays the player. */
  // @spec OPS-DEL-001, OPS-DEL-005
  private async deliver() {
    if (this.core.get('closed')) return
    for (const m of this.core.all<{ id: string; type: string; body: string; attempt: number }>('select * from outbox where due <= ? order by created', Date.now())) {
      try {
        const body = JSON.parse(m.body)
        if (m.type === 'audit') await (await audit(this.env, { ...body, id: m.id, subject: this.core.player, requestId: m.id, result: 'succeeded' })).run()
        else await this.env.WORK.send({ id: m.id, type: m.type, player: this.core.player, ...body })
        this.core.run('delete from outbox where id = ?', m.id)
      } catch (error) {
        this.log('deliver', error)
        this.core.run('update outbox set attempt = attempt + 1, due = ? where id = ?', Date.now() + backoff(m.attempt) * 1000, m.id)
      }
    }
  }
  /** Sets the alarm for the next piece of work, or none. */
  // @spec OPS-DEL-008, OPS-DEL-010
  private async schedule() {
    const { core } = this, next = core.get('closed') ? null : core.one<{ at: number | null }>(`select min(at) as at from (
      select min(at) as at from task union all select min(due) from outbox union all select min(due) from conflict where status = 'open'
      union all select min(updated) + ? from upload where status = 'receiving' union all select ?)`, 7 * DAY, this.recovery.hold?.due ?? null)!.at, now = await this.ctx.storage.getAlarm()
    if (next === null) { if (now !== null) await this.ctx.storage.deleteAlarm() } else if (now !== Math.max(next, Date.now())) await this.ctx.storage.setAlarm(Math.max(next, Date.now()))
  }

  // ---- Housekeeping ----------------------------------------------------------------------------------------------

  private tidy() {
    const { core } = this, old = Date.now() - 30 * DAY
    this.replays.expireArchives()
    core.run('delete from receipt where at <= ?', old)
    core.run('delete from job where at <= ?', old)
  }
  /** Moves the text of old confirmed events to a file. The object keeps an index, and checks the file before it forgets anything. */
  // @spec OPS-BAK-002, OPS-BAK-004, OPS-BAK-006
  private async pack() {
    const { core } = this
    if (!core.started || core.get('closed') || (core.get<number>('packAfter') ?? 0) > Date.now()) return
    core.set('packAfter', Date.now() + 60 * MINUTE) // A copy that cannot be verified is not attempted every minute.
    const many = core.one<{ n: number }>('select count(*) as n from event')!.n > 1024
    const rows = core.all<{ id: string; body: string; number: number }>(`select e.id, e.body, u.number from event e join upload u on u.id = e.upload where u.status = 'committed' and (u.accepted <= ? or ?) order by u.number limit 2048`, Date.now() - DAY, many ? 1 : 0)
    if (!rows.length) return
    const text = JSON.stringify({ events: Object.fromEntries(rows.map(r => [r.id, r.body])) }), file = await writeFile(this.env, core.player, 'history', newId('h'), text, core.head())
    if (JSON.stringify(await readBackup(this.env, file.key, file.digest)) !== text) return
    await this.lock(async () => core.atomic(() => {
      if (core.get('closed')) return
      const segment = core.one<{ number: number }>('insert into segment(key, digest) values (?, ?) returning number', file.key, file.digest)!.number
      for (const r of rows) { core.run('insert or ignore into packed(id, upload, segment) values (?, ?, ?)', r.id, r.number, segment); core.run('delete from event where id = ?', r.id) }
    }))
  }
}
const grant = (b: { id: string; kind: string; item: string; version: number; status: string }) => ({ grantId: b.id, kind: b.kind, itemId: b.item, version: b.version, status: b.status })
