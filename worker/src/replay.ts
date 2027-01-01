import { DAY, iso, type Core, type Evaluated, type Row, type State } from './core'
import { digest, newId, type Position } from './crypto'
import { Problem, alert, accepted, canonical, ok, problemBody, type Extra, type Reply } from './http'
import type { Principal } from './access'
import { isNetworks, keepsPlan } from './rules'
import { clamp, combine, firstDifference, keepsAll, spare, toEvents, trace, type Body, type Item, type Trace } from './timeline'
import { readBackup } from './work'

/** What one slice may cost at most: 128 decisions and 512 scheduled boundaries. An evaluation stops after ALLOWANCE of them. */
const DECISIONS = 128, UNITS = 512, ALLOWANCE = 256, PAGE = 128
/** Above every price of a project. */
const NO_LIMIT = '1' + '0'.repeat(1000)

export interface Upload {
  number: number; id: string; device: string; deviceName: string; session: string; base: string; catalog: string
  status: 'receiving' | 'replaying' | 'held' | 'review' | 'committed' | 'rejected' | 'expired' | 'archived'
  reason: string | null; generation: number; first: number; count: number; next: number; started: number | null; downloaded: number | null
  accepted: number | null; rollback: number; updated: number; conflict: string | null; checkpoint: string | null; trimmed: number; problem: string | null
}
export interface Task { id: number; upload: string | null; conflict: string | null; job: string | null; created: number; at: number; failures: number; plan: string | null }
export interface Branch { branchId: string; deviceName: string; state: State; catalog: { catalogId: string; digest: string }; purchaseCount: number; eligible: boolean; reason?: string }
interface Comparison { comparisonId: string; comparedAt: string; expected: Position; common: Position; cloud: Branch; proposed: Branch; bounded?: Branch; choices: string[]; claimedSeconds: number; availableSeconds?: number; firstAffectedEvent?: string; lastSyncAt: string; reason: string }
/** What a choice would make current, worked out when the comparison was made. */
interface Results { proposed: { anchor: number; trimmed: number }; bounded?: { anchor: number; trimmed: number }; readyAt?: number; again?: string[] }
export interface Conflict { id: string; device: string; base: string; uploads: string; status: 'open' | 'closed'; comparison: string | null; results: string | null; withdrawn: number; due: number | null }

type Moved = { claimed?: State; bounded?: State; cloud?: State }
type PassName = 'claimed' | 'bounded' | 'cloud' | 'union'
interface Outcome { state: State; refused?: { item: number; reason: string } }
/** Everything a replay needs to continue in another slice, or after the object was restarted. */
interface Plan {
  goal: 'commit' | 'verify'; head: string | null; common: string; base: string; uploads: string[]; conflict?: string; why?: 'generation' | 'migration'; over?: boolean
  anchor: number; available: number; claimed: number; pages: Partial<Record<PassName, number>>; pass: PassName; page: number; at: { state: State; tick: number; continuation?: unknown }; done: Partial<Record<PassName, Outcome>>
}
interface Chunk { uploadId: string; base: Position; catalogId: string; chunkIndex: number; final: boolean; startedAt?: string; events: (Body & { eventId: string; sequence: number })[] }

const content = (e: Body) => canonical({ action: e.action, activity: e.activity, deltaSeconds: e.deltaSeconds })
const marks = (n: number) => Array.from({ length: n }, () => '?').join(',')

/** Turns uploaded history into confirmed saves, or into a question for the player. */
export class Replays {
  /** Told when a held upload was replayed from a signed checkpoint. Set by recovery. */
  verified: (u: Upload, state: State, anchor: number) => Promise<void> = async () => {}
  constructor(readonly core: Core) {}

  upload = (id: string) => this.core.one<Upload>('select * from upload where id = ?', id)
  conflict = (id: string) => this.core.one<Conflict>('select * from conflict where id = ?', id)
  get recovering() { return this.core.get('hold') !== undefined }

  // ---- Receiving -------------------------------------------------------------------------------------------------

  // @spec MCH-UP-001, MCH-UP-003, MCH-UP-002, MCH-UP-006, MCH-RUN-011, MCH-TIME-008, MCH-TIME-013, MCH-UP-004, MCH-UP-005, MCH-UP-007, MCH-UP-010, MCH-UP-011, MCH-UP-018, MCH-RUN-009, MCH-PROOF-004, MCH-PROOF-005, OPS-BAK-005
  async submit(p: Principal, c: Chunk, downloaded: number | undefined, spend: (decisions: number) => void): Promise<Reply> {
    const { core } = this, now = Date.now()
    if (this.recovering && !core.one('select 1 from evidence where device = ?', p.device)) throw new Problem('recoveryHold')
    const print = digest(canonical({ base: c.base, catalog: c.catalogId, events: c.events.map(e => [e.eventId, content(e)]), final: c.final }))
    let u = this.upload(c.uploadId)
    if (u) {
      if (u.device !== p.device) throw new Problem('ownershipMismatch')
      const stored = core.one<{ digest: string }>('select digest from chunk where upload = ? and ordinal = ?', u.id, c.chunkIndex)
      if (stored && stored.digest !== print) throw new Problem('keyReuse')
      if (stored || u.status === 'expired') return this.status(u, p, true)
      if (u.base !== canonical(c.base) || u.catalog !== c.catalogId) throw new Problem('keyReuse')
    }
    const base = this.baseOf(p.device, c.base), first = !u && !this.recovering && base !== undefined && base.anchor === null && !this.joined(p.device, base.id)
    if (!u) {
      const open = core.one<{ id: string }>(`select id from upload where device = ? and status in ('receiving', 'replaying')`, p.device)
      if (open) throw new Problem('busy', { uploadId: open.id })
      if (core.checkStorage() >= 0.9) throw new Problem('unavailable', {}, 300)
      if (base && base.catalog !== c.catalogId) throw new Problem('unsupportedVersion', { catalogId: base.catalog })
    }
    const expected = u ? u.first + u.count : this.recovering ? c.events[0]!.sequence : core.next(core.head().generation, p.device)
    if ((u?.status ?? 'receiving') !== 'receiving' || c.chunkIndex !== (u?.next ?? 0) || c.events.some((e, i) => e.sequence !== expected + i)) throw new Problem('gap', { nextChunk: u?.next ?? 0, expectedSequence: expected })
    if (first && c.startedAt === undefined) throw new Problem('badInput', { detail: 'startedAt is missing' })
    if (first && downloaded === undefined) throw new Problem('downloadProofRequired', { registeredAt: iso(p.created) })
    const known = await this.stored(c.events.map(e => e.eventId))
    if (new Set(c.events.map(e => e.eventId)).size < c.events.length) throw new Problem('keyReuse')
    for (const e of c.events) { const k = known.get(e.eventId); if (k && (k.upload === c.uploadId || k.body !== content(e))) throw new Problem('keyReuse') }
    spend(c.events.length)

    core.atomic(() => {
      if (!u) core.run(`insert into upload(id, device, deviceName, session, base, catalog, status, generation, first, started, downloaded, updated) values (?, ?, ?, ?, ?, ?, 'receiving', ?, ?, ?, ?, ?)`,
        c.uploadId, p.device, p.deviceName, p.session, canonical(c.base), c.catalogId, this.recovering ? 0 : core.head().generation, expected, first ? Date.parse(c.startedAt!) : null, first ? downloaded! : null, now)
      core.run('insert into chunk(upload, ordinal, digest, ids) values (?, ?, ?, ?)', c.uploadId, c.chunkIndex, print, JSON.stringify(c.events.map(e => e.eventId)))
      for (const e of c.events) {
        const k = known.get(e.eventId)
        if (!k) core.run('insert into event(id, upload, body) values (?, ?, ?)', e.eventId, c.uploadId, content(e))
        else if (k.status === 'archived') core.run('update event set upload = ? where id = ?', c.uploadId, e.eventId)
      }
      core.run('update upload set count = count + ?, next = next + 1, session = ?, deviceName = ?, updated = ? where id = ?', c.events.length, p.session, p.deviceName, now, c.uploadId)
      if (c.final) this.seal(c.uploadId, base)
    })
    u = this.upload(c.uploadId)!
    if (u.status === 'replaying' && !this.recovering) await this.advance(core.one<Task>('select * from task where upload = ?', u.id)!)
    return this.status(this.upload(u.id)!, p, true)
  }
  /** Fixes the trusted time and decides whether the upload can be replayed now. */
  // @spec MCH-RUN-001, MCH-TIME-010, MCH-UP-013, MCH-UP-016, CAT-ACT-008, CAT-MIG-009
  private seal(id: string, base: Row | undefined) {
    const { core } = this, now = Date.now(), latest = core.get<number>('clock') ?? 0, u = this.upload(id)!
    if (now < latest) alert('clockRollback', { player: core.player, seconds: Math.ceil((latest - now) / 1000) })
    core.set('clock', Math.max(now, latest))
    core.run('update upload set accepted = ?, rollback = ? where id = ?', now, now < latest ? 1 : 0, id)
    const earlier = core.one<{ reason: string }>(`select reason from upload where device = ? and base = ? and status = 'held' and id <> ?`, u.device, u.base, id)
    const reason = this.recovering ? 'recoveryHold' : !base ? 'unknownBase' : this.stopped(u.catalog) ? 'catalogDisabled' : earlier?.reason
    if (reason) this.hold(this.upload(id)!, reason)
    if (!reason || (this.recovering && base)) this.enqueue(id, null)
    if (this.recovering) core.set('hold', { ...core.get<object>('hold'), due: now })
  }
  private stopped = (catalog: string) => this.core.get<{ stopped: string[] }>('policy')?.stopped.includes(catalog) ?? false
  private hold(u: Upload, reason: string) {
    this.core.run(`update upload set status = 'held', reason = ? where id = ?`, reason, u.id)
    this.moveStream(u)
  }
  private moveStream(u: Upload) { if (u.generation) this.core.run('insert into stream(generation, device, next) values (?, ?, ?) on conflict do update set next = max(next, excluded.next)', u.generation, u.device, u.first + u.count) }
  enqueue(upload: string | null, conflict: string | null, job: string | null = null) {
    if (upload) this.core.run(`update upload set status = 'replaying' where id = ? and status <> 'held'`, upload)
    this.core.run('insert into task(upload, conflict, job, created, at) values (?, ?, ?, ?, ?)', upload, conflict, job, Date.now(), Date.now())
  }
  private drop(where: 'upload' | 'conflict' | 'id', value: string | number) {
    this.core.run(`delete from page where task in (select id from task where ${where} = ?)`, value)
    this.core.run(`delete from task where ${where} = ?`, value)
  }
  /** The save an upload continues from. If this device's held version of it was chosen, later play continues from that choice. */
  // @spec MCH-UP-015
  private baseOf(device: string, base: Position): Row | undefined {
    const chosen = this.core.one<{ id: string }>(`select c.id from upload u join checkpoint c on c.id = u.checkpoint where u.device = ? and u.base = ? and u.status = 'committed' and c.kind = 'choice' order by u.number desc limit 1`, device, canonical(base))
    return chosen ? this.core.row(chosen.id) : this.core.resolve(base)
  }
  /** An open conflict that later play of this device from the same save belongs to. */
  private joined = (device: string, base: string) => this.core.one<Conflict>(`select * from conflict where device = ? and base = ? and status = 'open'`, device, base)

  /** Removes the stored history of an upload that will not be confirmed, so its events can be sent again. */
  // @spec MCH-UP-009, MCH-UP-010
  private release(id: string, status: 'expired' | 'rejected', problem?: object) {
    this.drop('upload', id)
    this.core.run('delete from event where upload = ?', id)
    if (status === 'expired') this.core.run('delete from chunk where upload = ?', id)
    this.core.run('update upload set status = ?, reason = null, problem = ?, updated = ? where id = ?', status, problem ? JSON.stringify(problem) : null, Date.now(), id)
  }
  /** Ends every open upload of a sign-in that was closed. */
  // @spec MCH-POS-007, ACC-SESS-007
  close(session: string) { for (const u of this.core.all<Upload>(`select * from upload where session = ? and status in ('receiving', 'replaying')`, session)) this.release(u.id, 'expired') }
  expireIdle() { for (const u of this.core.all<Upload>(`select * from upload where status = 'receiving' and updated <= ?`, Date.now() - 7 * DAY)) this.release(u.id, 'expired') }
  expireHeld(except: string[]) { for (const u of this.core.all<Upload>(`select * from upload where status = 'held' and reason = 'recoveryHold'`)) if (!except.includes(u.id)) this.release(u.id, 'expired') }
  /** Replays held uploads whose obstacle is gone, oldest first. */
  requeue(test: (u: Upload) => boolean) {
    for (const u of this.core.all<Upload>(`select * from upload where status = 'held' and reason <> 'recoveryHold' order by number`)) if (test(u)) {
      this.core.run(`update upload set status = 'replaying', reason = null where id = ?`, u.id)
      this.enqueue(u.id, null)
    }
  }

  // ---- Reading ---------------------------------------------------------------------------------------------------

  // @spec MCH-UP-008, MCH-UP-017, MCH-RUN-004, MCH-RUN-007, MCH-RUN-009, MCH-RUN-012
  status(u: Upload, p: Principal, sending = false): Reply {
    const common = { uploadId: u.id, nextChunk: u.next }, { core } = this
    if (u.status === 'replaying' && !core.one('select 1 from task where upload = ?', u.id)) this.enqueue(u.id, null)
    switch (u.status) {
      case 'receiving': case 'replaying': case 'held': return (sending ? accepted : ok)({ ...common, status: u.status, ...(u.reason ? { retryReason: u.reason } : {}) })
      case 'committed': return ok({ ...common, status: u.status, head: core.view(core.row(u.checkpoint!)!, p.device), trimmedSeconds: u.trimmed })
      case 'review': return ok({ ...common, status: u.status, conflictId: u.conflict })
      case 'rejected': {
        const { extra } = JSON.parse(u.problem!) as { extra: Extra }
        if (sending) throw new Problem('illegalAction', extra)
        return ok({ ...common, status: u.status, problem: problemBody('illegalAction', p.requestId, extra) })
      }
      default: return ok({ ...common, status: u.status })
    }
  }
  /** What became of one event. */
  // @spec MCH-RUN-010, OPS-BAK-006
  private receipt(id: string, u: Upload, body: string | undefined) {
    const left = u.status === 'committed' ? this.core.one<{ reason: string }>('select reason from leftOut where id = ?', id)?.reason : undefined, at = u.status === 'committed' && !left ? this.core.row(u.checkpoint!)! : undefined, action = body && JSON.parse(body).action
    const status = left ? 'leftOut' : at ? 'accepted' : u.status === 'rejected' || u.status === 'archived' ? u.status : 'pending', problem = u.problem ? (JSON.parse(u.problem) as { extra: Extra; event?: string }) : undefined
    return { eventId: id, uploadId: u.id, status, catalogId: u.catalog, ...(at && action?.quotedCost ? { price: action.quotedCost } : {}), ...(at ? { position: this.core.position(at) } : {}), ...(left ? { reason: left } : {}), ...(problem?.event === id && problem.extra.reason ? { reason: problem.extra.reason } : {}) }
  }
  async decision(id: string): Promise<Reply> {
    const known = (await this.stored([id])).get(id)
    if (known) return ok(this.receipt(id, this.upload(known.upload)!, known.body))
    // After a recovery some decisions cannot be explained. Saying so is better than saying they never happened.
    const from = this.core.get<{ from: Position }>('recovered')?.from
    if (from) return ok({ eventId: id, uploadId: 'unavailable', status: 'unavailable', catalogId: this.core.head().catalog, position: from })
    throw new Problem('notFound')
  }
  // @spec MCH-UP-014
  async receipts(u: Upload, after: number, size: number) {
    const ids = this.ids(u.id), page = ids.slice(after, after + size), known = await this.stored(page)
    return { items: page.map(id => this.receipt(id, u, known.get(id)?.body)), next: after + size < ids.length ? after + size : undefined }
  }
  private ids = (upload: string) => this.core.all<{ ids: string }>('select ids from chunk where upload = ? order by ordinal', upload).flatMap(c => JSON.parse(c.ids) as string[])

  /** Finds events by ID, in this object or in packed history. */
  private async stored(ids: string[]): Promise<Map<string, { upload: string; status: Upload['status']; body: string }>> {
    const { core } = this, out = new Map<string, { upload: string; status: Upload['status']; body: string }>(), files = new Map<number, string[]>()
    for (let i = 0; i < ids.length; i += 64) {
      const some = ids.slice(i, i + 64)
      for (const e of core.all<{ id: string; upload: string; status: Upload['status']; body: string }>(`select e.id, e.upload, e.body, u.status from event e join upload u on u.id = e.upload where e.id in (${marks(some.length)})`, ...some)) out.set(e.id, e)
      for (const e of core.all<{ id: string; segment: number }>(`select id, segment from packed where id in (${marks(some.length)})`, ...some)) files.set(e.segment, [...(files.get(e.segment) ?? []), e.id])
    }
    for (const [segment, wanted] of files) {
      const bodies = await this.segment(segment)
      for (const id of wanted) { const u = core.one<Upload>('select u.* from packed p join upload u on u.number = p.upload where p.id = ?', id)!; out.set(id, { upload: u.id, status: u.status, body: bodies[id]! }) }
    }
    return out
  }
  private async segment(number: number): Promise<Record<string, string>> {
    const s = this.core.one<{ key: string; digest: string }>('select key, digest from segment where number = ?', number)!, file = await readBackup(this.core.env, s.key, s.digest) as unknown as { events: Record<string, string> } | undefined
    if (!file) throw new Problem('unavailable')
    return file.events
  }

  // ---- Planning --------------------------------------------------------------------------------------------------

  /** A checkpoint and everything it was built on in the same generation, newest first. */
  private chain(r: Row): Row[] { const out = [r]; while (r.parent) out.push(r = this.core.row(r.parent)!); return out }
  private async history(rows: Row[]): Promise<Item[]> {
    const items: Omit<Item, 'action'>[] = []
    for (const r of rows) {
      let tick = (JSON.parse(this.core.row(r.parent ?? r.id)!.state) as State).tick
      for (const { body } of this.core.all<{ body: string }>('select body from edge where checkpoint = ? order by page', r.id)) for (const [id, delta, active, left] of JSON.parse(body) as [string | null, number, number, string?][]) items.push({ id, tick: tick += delta, active: active === 1, ...(left ? { left } : {}) })
    }
    const known = await this.stored(items.flatMap(i => i.id ?? []))
    return items.map(i => ({ ...i, action: i.id === null ? { kind: 'wait' } : JSON.parse(known.get(i.id)!.body).action }))
  }
  /** Works out this device's whole branch, where it left the cloud save, and how much time it may claim. */
  // @spec MCH-UP-012, CAT-MIG-007, MCH-UP-015, MCH-UP-019, MCH-TIME-001, MCH-TIME-007, MCH-TIME-012, MCH-CONF-014, MCH-MERGE-005, MCH-UP-020, MCH-MERGE-029, MCH-MERGE-030
  private async plan(run: Run): Promise<'confirmed' | undefined> {
    const { core } = this, { task } = run, held = task.conflict ? this.conflict(task.conflict) : undefined, last = task.upload ? this.upload(task.upload)! : undefined
    const base = held ? core.row(core.row(held.base)?.alias ?? held.base)! : this.baseOf(last!.device, JSON.parse(last!.base))!, join = held ?? (this.recovering ? undefined : this.joined(last!.device, base.id))
    const uploads = [...new Set([...(join ? JSON.parse(join.uploads) as string[] : []), ...(last ? [last.id] : [])])].map(id => this.upload(id)!), device = uploads[0]!.device
    const goal = this.recovering ? 'verify' : 'commit', head = goal === 'verify' ? base : core.head()

    // The device's branch: its save, what it confirmed after that, what is held, then the new history.
    const before = this.chain(base), beforeIds = new Set(before.map(r => r.id)), tip = head.generation === base.generation ? head : core.one<Row>(`select * from checkpoint where generation = ? and alias is null and kind <> 'known' order by revision desc limit 1`, base.generation) ?? base
    const cloud = this.chain(tip), shared = cloud.find(r => beforeIds.has(r.id)), sent = uploads.flatMap(u => this.ids(u.id)), known = await this.stored(sent)
    // This side moved to other rules by itself, and the confirmed save took another way since. Its decisions only make sense under the rules it moved to.
    const pivot = shared && before.slice(0, before.findIndex(r => r.id === shared.id)).find(r => r.kind === 'migration')
    let common = pivot ?? shared ?? base
    const after = shared ? cloud.slice(0, cloud.indexOf(shared)).reverse() : [], ahead = pivot ? [] : await this.history(after), repeated = new Set(sent)
    const own = new Set((await this.owners(ahead)).filter(([, d]) => d === device).map(([id]) => id)), mine = (await this.history(before.slice(0, before.findIndex(r => r.id === common.id)).reverse()))
    const already = new Set([...mine.map(i => i.id)])
    let items = [...mine, ...ahead.filter(i => i.id !== null && own.has(i.id) && !repeated.has(i.id) && !already.has(i.id)).map(({ left: _, ...i }) => i as Item)], tick = items.at(-1)?.tick ?? (JSON.parse(base.state) as State).tick
    const later = new Set(ahead.map(i => i.id))
    for (const id of sent) {
      const k = known.get(id)!, b = JSON.parse(k.body) as Body
      // Confirmed before this save, so it is already part of it.
      if (k.status === 'committed' && !later.has(id) && !uploads.some(u => u.id === k.upload)) continue
      items.push({ id, tick: tick += b.deltaSeconds, active: b.activity === 'active', action: b.action })
    }
    // Whatever both sides share exactly is not a difference.
    for (const r of pivot ? [] : after) {
      const part = r.kind === 'replay' ? await this.history([r]) : undefined
      if (!part || part.some((i, n) => items[n]?.id !== i.id || items[n]!.tick !== i.tick || items[n]!.active !== i.active || items[n]!.left !== i.left)) break
      items = items.slice(part.length); common = r
    }
    if (!items.length) return 'confirmed'

    const start = JSON.parse(common.state) as State, source = uploads[0]!, now = last ? last.accepted! : Date.now()
    const anchor = common.anchor ?? Math.max(source.downloaded ?? source.accepted!, Math.min(source.started ?? source.accepted!, source.accepted!))
    const stalled = last ? last.rollback === 1 : now < (core.get<number>('clock') ?? 0)
    const why = goal === 'verify' ? undefined : head.generation !== base.generation || !shared ? 'generation' as const : pivot || cloud.slice(0, cloud.indexOf(common)).some(r => r.kind === 'migration') ? 'migration' as const : undefined
    const since = cloud.slice(0, cloud.indexOf(common)), over = why === 'migration' && !pivot && since.every(r => ['migration', 'replay'].includes(r.kind)) && (await this.history(since)).every(i => i.action.kind === 'wait')
    run.plan = {
      goal, head: goal === 'verify' ? null : head.id, common: common.id, base: base.id, uploads: uploads.map(u => u.id), ...(join ? { conflict: join.id } : {}), ...(why && !over ? { why } : {}), ...(over ? { over } : {}),
      anchor, available: stalled ? 0 : Math.max(0, Math.floor((now - anchor) / 1000)), claimed: items.at(-1)!.tick - start.tick, pages: {}, pass: 'claimed', page: 0, at: { state: start, tick: start.tick }, done: {}
    }
    run.write('claimed', items)
    return undefined
  }
  /** Which device made each event. */
  private async owners(items: Item[]): Promise<[string, string][]> {
    const out: [string, string][] = []
    for (const i of items) if (i.id !== null) {
      const o = this.core.one<{ device: string }>('select u.device from event e join upload u on u.id = e.upload where e.id = ? union all select u.device from packed p join upload u on u.number = p.upload where p.id = ?', i.id, i.id)
      if (o) out.push([i.id, o.device])
    }
    return out
  }

  // ---- Running ---------------------------------------------------------------------------------------------------

  /** Does one slice of a task. A task that is not finished keeps its place and runs again. */
  // @spec MCH-RUN-003, MCH-RUN-004, MCH-RUN-005, MCH-RUN-008, MCH-CONF-013
  async advance(task: Task) {
    const { core } = this, run = new Run(core, task)
    try {
      if (run.plan && run.plan.goal === 'commit' && run.plan.head !== core.head().id) { core.atomic(() => run.reset()) }
      if (!run.plan && await this.plan(run) === 'confirmed') return void core.atomic(() => this.repeatOnly(task))
      if (await this.slice(run)) await this.finish(run)
      else core.atomic(() => run.save(Date.now()))
    } catch (error) {
      core.run('update task set failures = failures + 1, at = ? where id = ?', Date.now() + Math.min(900, 5 * 2 ** task.failures) * 1000, task.id)
      throw error
    }
  }
  private async slice(run: Run): Promise<boolean> {
    let units = 0, decisions = 0
    const catalog = (await this.core.catalog(this.core.row(run.plan!.common)!.catalog)).body
    for (;;) {
      const plan = run.plan!, page = run.read(plan.pass, plan.page), fresh = plan.at.continuation === undefined
      if (units > 0 && (units + ALLOWANCE > UNITS || decisions + (fresh ? page.length : 0) > DECISIONS)) return false
      const r = await this.core.evaluate({ catalog, events: toEvents(page, plan.at.tick), state: plan.at.state, start: plan.at.tick, allowance: ALLOWANCE, continuation: plan.at.continuation })
      if (fresh) decisions += page.length
      if (r.result === 'yield') { units += ALLOWANCE; run.record(plan.pass, plan.page, r.effects.map(trace)); plan.at.continuation = r.continuation; continue }
      let end: Outcome | undefined
      if (r.result === 'complete') {
        units += Math.min(ALLOWANCE, r.incomeIntervals + page.length)
        run.record(plan.pass, plan.page, r.effects.map(trace))
        plan.at = { state: r.state, tick: page.at(-1)!.tick }
        if (++plan.page === plan.pages[plan.pass]) end = { state: r.state }
      } else end = { state: plan.at.state, refused: { item: plan.page * PAGE + (r.result === 'reject' ? r.index : 0), reason: r.result === 'reject' ? r.reason : r.cause } }
      if (end?.refused && plan.pass === 'union' && spare(run.all('union'), end.refused.item, end.refused.reason, id => isNetworks(catalog) ? catalog.companions?.pairs.find(p => p.results.some(r => r.item === id))?.item : undefined)) {
        const items = run.all('union'), i = items[end.refused.item]!, start = JSON.parse(this.core.row(plan.common)!.state) as State
        i.left = end.refused.reason
        run.write('union', items)
        Object.assign(plan, { page: 0, at: { state: start, tick: start.tick } })
        continue
      }
      if (end) {
        plan.done[plan.pass] = end
        const next = await this.next(run)
        if (!next) return true
        const start = JSON.parse(this.core.row(plan.common)!.state) as State
        Object.assign(plan, { pass: next, page: 0, at: { state: start, tick: start.tick } })
      }
    }
  }
  /** Which history to replay next. Nothing means that the outcome is known. */
  // @spec MCH-TIME-004, MCH-MERGE-001, MCH-TIME-006
  private async next(run: Run): Promise<PassName | undefined> {
    const p = run.plan!, last = p.pass
    if (last === 'claimed') {
      if (p.done.claimed!.refused || p.goal === 'verify') return undefined
      if (p.claimed > p.available) { run.write('bounded', clamp(run.all('claimed'), JSON.parse(this.core.row(p.common)!.state).tick + p.available)); return 'bounded' }
    }
    if (last === 'bounded' && this.disputed(run)) return undefined
    if (last === 'union') return undefined
    if (last !== 'cloud') {
      if (p.why || p.over || p.head === p.common) return undefined
      const cloud = this.chain(this.core.head())
      run.write('cloud', await this.history(cloud.slice(0, cloud.findIndex(r => r.id === p.common)).reverse()))
      return 'cloud'
    }
    run.write('union', combine(JSON.parse(this.core.row(p.common)!.state).tick, run.all('cloud'), run.all(p.done.bounded ? 'bounded' : 'claimed')))
    return 'union'
  }
  /** Whether removing time that has not passed would change what happened. */
  private disputed = (run: Run) => { const b = run.plan!.done.bounded; return b !== undefined && (b.refused !== undefined || firstDifference(run.traces('claimed'), run.traces('bounded')) !== undefined) }

  /** Which of two catalogs a save can move to from the other. */
  private async later(from: string, to: string): Promise<string | undefined> {
    if (from === to) return undefined
    const { results } = await this.core.env.DB.prepare('select target from transition where (source = ?1 and target = ?2) or (source = ?2 and target = ?1)').bind(from, to).all<{ target: string }>()
    return results.some(r => r.target === to) ? to : results[0]?.target
  }
  /** A state under other rules, without any time passing. New prices need the player's consent, so automatic spending stops unless research costs no more. The app shows no price limit, so a plan that stays has none under rule 9. */
  // @spec CAT-MIG-042
  async move(state: State, from: string, to: string): Promise<State> {
    const { repeatCeiling: _, plan, ...rest } = state as State & { plan?: { order: string[] } }, catalog = (await this.core.catalog(to)).body
    const moved = await this.core.evaluate({ catalog, events: [], state: (plan && keepsPlan((await this.core.catalog(from)).body, catalog, plan.order) ? { ...rest, plan } : rest) as State, start: state.tick })
    if (moved.result !== 'complete') throw new Problem('unsupportedVersion', { catalogId: to })
    const kept = (moved.state as { plan?: { ceiling: string } }).plan
    if (kept && catalog.ruleVersion > 8) kept.ceiling = NO_LIMIT
    return moved.state
  }

  // ---- Outcomes --------------------------------------------------------------------------------------------------

  // @spec ECO-CON-011, MCH-MERGE-015
  private async finish(run: Run) {
    const { core } = this, p = run.plan!, claimed = p.done.claimed!, lastUpload = run.task.upload ? this.upload(run.task.upload)! : undefined
    if (p.goal === 'verify') {
      core.atomic(() => this.drop('id', run.task.id))
      if (!claimed.refused) await this.verified(lastUpload!, claimed.state, p.anchor + p.claimed * 1000)
      return
    }
    const from = core.row(p.common)!.catalog, to = core.head().catalog, target = p.over || p.why ? await this.later(from, to) : undefined, carry = async (o?: Outcome) => o && !o.refused && target === to ? await this.move(o.state, from, to) : undefined
    const moved: Moved = { claimed: await carry(p.done.claimed), bounded: await carry(p.done.bounded), ...(target === from && from !== to ? { cloud: await this.move(JSON.parse(core.head().state), to, from) } : {}) }
    core.atomic(() => {
      // Nothing may have changed since the plan was made. The lock keeps it so, and these checks prove it.
      if (core.head().id !== p.head) return run.reset()
      if (lastUpload && core.one('select 1 from fence where session = ?', lastUpload.session)) return this.release(lastUpload.id, 'expired')
      if (claimed.refused && lastUpload) return this.refuse(run, lastUpload)
      if (this.stopped(core.row(p.common)!.catalog) && lastUpload) { this.drop('id', run.task.id); return this.hold(lastUpload, 'catalogDisabled') }
      const disputed = this.disputed(run), pass: PassName | undefined = claimed.refused || disputed || p.why ? undefined : p.head === p.common || p.over ? (p.done.bounded ? 'bounded' : 'claimed')
        : !p.done.union!.refused && keepsAll(run.traces('union'), (p.done.union!.state as { boost?: { startId: string } }).boost?.startId, new Set(run.all('union').filter(i => i.left).map(i => i.id)), new Set(run.all('union').filter(i => i.action.kind === 'placeOrder').map(i => i.id)), run.traces('cloud'), run.traces(p.done.bounded ? 'bounded' : 'claimed')) ? 'union' : undefined
      if (p.why === 'migration' && lastUpload && run.all('claimed').every(i => i.action.kind === 'wait')) return this.repeatOnly(run.task)
      if (pass && !this.stopped(core.row(p.common)!.catalog)) return this.commit(run, pass, moved)
      // Nobody has to choose between a decision and time alone, also when automatic orders of both cannot be combined.
      const quiet = (branch: PassName) => run.all(branch).every(i => i.action.kind === 'wait'), pending: PassName = p.done.bounded ? 'bounded' : 'claimed'
      if (lastUpload && p.done.union) {
        if (quiet(pending)) return this.repeatOnly(run.task)
        if (quiet('cloud')) return this.commit(run, pending, moved)
      }
      this.compare(run, disputed, moved)
    })
  }
  /** The uploaded history adds nothing: it was confirmed before, or holds nothing but time. */
  private repeatOnly(task: Task) {
    const { core } = this, head = core.head(), done = (u: Upload) => { core.run(`update upload set status = 'committed', reason = null, checkpoint = ? where id = ?`, head.id, u.id); this.moveStream(u) }
    if (task.upload) done(this.upload(task.upload)!)
    if (task.conflict) { for (const id of JSON.parse(this.conflict(task.conflict)!.uploads)) done(this.upload(id)!); this.end(task.conflict) }
    this.drop('id', task.id)
  }
  // @spec MCH-RUN-007
  private refuse(run: Run, u: Upload) {
    const { item, reason } = run.plan!.done.claimed!.refused!, id = run.all('claimed')[item]?.id ?? undefined, index = this.ids(u.id).indexOf(id ?? '')
    this.release(u.id, 'rejected', { extra: { reason, ...(index >= 0 ? { eventIndex: index } : {}) }, event: id })
  }
  /** Makes a replayed history the confirmed save. */
  // @spec MCH-RUN-006, MCH-TIME-002, MCH-TIME-009, MCH-MERGE-002, MCH-CONF-015
  private commit(run: Run, pass: PassName, moved: Moved) {
    const { core } = this, before = core.head(), p = run.plan!, items = run.all(pass), common = core.row(p.common)!, start = (JSON.parse(common.state) as State).tick, uploads = p.uploads.map(id => this.upload(id)!), last = uploads.at(-1)!
    if (common.anchor === null) core.run('update checkpoint set anchor = ? where anchor is null and alias is null', p.anchor)
    let head = core.publish({
      kind: 'replay', catalog: common.catalog, state: p.done[pass]!.state, anchor: p.anchor + (items.at(-1)!.tick - start) * 1000, deviceName: last.deviceName, parent: common.id, generation: common.generation, revision: core.head().revision + 1,
      items, start, purchases: purchases(run.traces(pass))
    })
    const after = p.over && moved[pass as 'claimed']
    if (after) head = core.publish({ kind: 'migration', catalog: before.catalog, state: after, anchor: head.anchor, deviceName: last.deviceName, parent: head.id, generation: head.generation, revision: head.revision + 1 })
    for (const u of uploads) this.settle(u, head, u === last ? Math.max(0, p.claimed - p.available) : 0)
    if (p.conflict) this.end(p.conflict)
    this.drop('id', run.task.id)
    if (run.task.job) core.finishJob(run.task.job, { position: core.position(head) })
    this.moved()
  }
  settle(u: Upload, head: Row, trimmed = 0) {
    this.core.run(`update upload set status = 'committed', reason = null, conflict = null, checkpoint = ?, trimmed = ? where id = ?`, head.id, trimmed, u.id)
    this.moveStream(u)
  }
  private end(conflict: string) {
    for (const t of this.core.all<Task>('select * from task where conflict = ? and job is not null', conflict)) this.core.finishJob(t.job!)
    this.drop('conflict', conflict)
    this.core.run(`update conflict set status = 'closed', comparison = null, results = null, due = null where id = ?`, conflict)
  }
  /** The save, a branch or the rules changed, so every open comparison is out of date. */
  // @spec MCH-CONF-010, MCH-CONF-013
  moved() {
    for (const c of this.core.all<Conflict>(`select * from conflict where status = 'open'`)) {
      const jobs = this.core.all<{ job: string }>('select job from task where conflict = ? and job is not null', c.id)
      this.drop('conflict', c.id)
      this.core.run('update conflict set withdrawn = 1, due = null where id = ?', c.id)
      this.enqueue(null, c.id, jobs[0]?.job ?? null)
    }
  }
  /** Keeps both histories and records exactly what the player can choose. */
  // @spec MCH-TIME-005, MCH-MERGE-004, MCH-MERGE-006, MCH-CONF-001, MCH-CONF-002, MCH-CONF-007, MCH-CONF-009, MCH-CONF-011, MCH-CONF-016, MCH-CONF-017, MCH-UP-017, MCH-CONF-018
  private compare(run: Run, disputed: boolean, moved: Moved) {
    const { core } = this, p = run.plan!, head = core.head(), common = core.row(p.common)!, uploads = p.uploads.map(id => this.upload(id)!), last = uploads.at(-1)!, catalog = core.save(common).catalog, stopped = this.stopped(catalog.catalogId)
    const claimed = p.done.claimed!, bounded = p.done.bounded, trimmed = Math.max(0, p.claimed - p.available), path = this.chain(head), ours = new Set(this.chain(common).map(r => r.id)), at = path.findIndex(r => ours.has(r.id))
    const branch = (o: Outcome, pass: PassName, reason?: string): Branch => ({ branchId: newId('b'), deviceName: last.deviceName, state: moved[pass as 'claimed'] ?? o.state, catalog: moved[pass as 'claimed'] ? core.save(head).catalog : catalog, purchaseCount: purchases(run.traces(pass)), eligible: !reason, ...(reason ? { reason } : {}) })
    const barred = stopped ? 'catalogDisabled' : claimed.refused?.reason, short = bounded && !disputed
    const proposed = short ? branch(bounded, 'bounded', barred) : branch(claimed, 'claimed', barred ?? (disputed ? 'insufficientTime' : undefined)), smaller = disputed && !bounded!.refused && !stopped ? branch(bounded!, 'bounded') : undefined
    const items = run.all('claimed'), clash = disputed ? (bounded!.refused ? items[bounded!.refused.item]?.id : firstDifference(run.traces('claimed'), run.traces('bounded'))) : p.done.union?.refused ? run.all('union')[p.done.union.refused.item]?.id : p.done.union ? firstDifference(run.traces('cloud'), run.traces('union')) : items[0]!.id
    const id = p.conflict ?? newId('f'), readyAt = disputed ? p.anchor + p.claimed * 1000 : undefined
    const comparison: Comparison = {
      comparisonId: newId('v'), comparedAt: iso(Date.now()), expected: core.position(head), common: core.position(common),
      cloud: { branchId: head.id, deviceName: head.deviceName, state: moved.cloud ?? JSON.parse(head.state), catalog: moved.cloud ? catalog : core.save(head).catalog, purchaseCount: (at < 0 ? path : path.slice(0, at)).reduce((n, r) => n + r.purchases, 0), eligible: true },
      proposed, ...(smaller ? { bounded: smaller } : {}), choices: ['cloud', ...(proposed.eligible ? ['proposed'] : []), ...(smaller ? ['bounded'] : []), 'recheck'],
      claimedSeconds: p.claimed, availableSeconds: p.available, ...(clash ? { firstAffectedEvent: clash } : {}), lastSyncAt: iso(head.at), reason: p.why ?? (disputed ? 'clock' : 'divergence')
    }
    const results: Results = { proposed: { anchor: p.anchor + (short ? p.available : p.claimed) * 1000, trimmed: short ? trimmed : 0 }, ...(smaller ? { bounded: { anchor: p.anchor + p.available * 1000, trimmed } } : {}), ...(readyAt ? { readyAt } : {}), again: core.leftOut(items.flatMap(i => i.id ?? [])) }
    core.run(`insert into conflict(id, device, base, uploads, status, comparison, results, withdrawn, due) values (?, ?, ?, ?, 'open', ?, ?, 0, ?)
      on conflict(id) do update set uploads = excluded.uploads, comparison = excluded.comparison, results = excluded.results, withdrawn = 0, due = excluded.due`,
      id, last.device, p.base, JSON.stringify(p.uploads), JSON.stringify(comparison), JSON.stringify(results), readyAt && !stopped ? readyAt : null)
    for (const u of uploads) if (u.status !== 'review') { core.run(`update upload set status = 'review', reason = null, conflict = ? where id = ?`, id, u.id); this.moveStream(u) }
    for (const t of core.all<Task>('select * from task where job is not null and (id = ? or conflict = ?)', run.task.id, id)) core.finishJob(t.job!, { conflictId: id })
    this.drop('id', run.task.id)
    this.drop('conflict', id)
  }

  // ---- Choosing --------------------------------------------------------------------------------------------------

  // @spec MCH-CONF-001, MCH-CONF-006, MCH-CONF-010
  shown(id: string): Reply {
    const c = this.conflict(id)
    if (!c || c.status !== 'open' || !c.comparison) throw new Problem('notFound')
    const v = JSON.parse(c.comparison) as Comparison
    return ok({ conflictId: c.id, ...v, choices: c.withdrawn ? [] : v.choices, rechecking: this.core.one('select 1 from task where conflict = ?', c.id) !== undefined })
  }
  // @spec MCH-CONF-003, MCH-CONF-004, MCH-CONF-005, MCH-CONF-008, MCH-CONF-012, MCH-ARCH-001, MCH-POS-003
  resolve(id: string, body: { comparisonId: string; expected: Position; choice: 'cloud' | 'proposed' | 'bounded' | 'recheck' }): Reply {
    const { core } = this, c = this.conflict(id)
    if (!c) throw new Problem('notFound')
    const v = c.comparison ? JSON.parse(c.comparison) as Comparison : undefined, head = core.head()
    if (c.status !== 'open' || !v || c.withdrawn || v.comparisonId !== body.comparisonId) throw new Problem('staleComparison', { conflictId: c.id })
    if (canonical(body.expected) !== canonical(core.position(head))) throw new Problem('stalePosition', { position: core.position(head) })
    if (!v.choices.includes(body.choice)) throw new Problem('conflict', { reason: 'notEligible' })
    const job = newId('j')
    if (body.choice === 'recheck') {
      core.atomic(() => { this.drop('conflict', id); this.enqueue(null, id, job); core.run('insert into job(id, body, at) values (?, ?, ?)', job, JSON.stringify({ jobId: job, status: 'queued', conflictId: id }), Date.now()) })
      return accepted({ jobId: job, status: 'queued', conflictId: id })
    }
    const chosen = v[body.choice]!, results = JSON.parse(c.results!) as Results, won = body.choice === 'cloud' ? undefined : results[body.choice]!, uploads = (JSON.parse(c.uploads) as string[]).map(u => this.upload(u)!)
    if (won && this.stopped(chosen.catalog.catalogId)) throw new Problem('retired', { catalogId: chosen.catalog.catalogId })
    core.atomic(() => {
      const next = core.publish({ kind: 'choice', catalog: chosen.catalog.catalogId, state: chosen.state, anchor: won ? won.anchor : head.anchor, deviceName: chosen.deviceName, generation: head.generation + 1, revision: 0, purchases: chosen.purchaseCount })
      if (won) { core.regain(results.again ?? []); for (const u of uploads) this.settle(u, next, u === uploads.at(-1) ? won.trimmed : 0); this.archive(v.cloud) } else {
        core.run(`update upload set status = 'archived' where id in (${marks(uploads.length)})`, ...uploads.map(u => u.id))
        this.archive(v.bounded ?? v.proposed, v.bounded ? undefined : results.readyAt, uploads.map(u => u.id))
      }
      this.end(id)
      core.finishJob(job, { position: core.position(next) })
      this.moved()
    })
    return ok(JSON.parse(core.one<{ body: string }>('select body from job where id = ?', job)!.body))
  }

  // ---- Recoverable saves -----------------------------------------------------------------------------------------

  /** `readyAt` is when a branch that claimed too much time becomes possible. */
  // @spec MCH-ARCH-001
  archive(branch: Branch, readyAt?: number, uploads: string[] = []) { this.core.run('insert into archive(id, expires, branch) values (?, ?, ?)', newId('r'), Date.now() + 90 * DAY, JSON.stringify({ branch, readyAt, uploads })) }
  /** The confirmed save as a branch, for when something else takes its place. */
  current(): Branch { const { core } = this, head = core.head(); return { branchId: head.id, deviceName: head.deviceName, state: JSON.parse(head.state), catalog: core.save(head).catalog, purchaseCount: this.chain(head).reduce((n, r) => n + r.purchases, 0), eligible: true } }
  private open(row: { id: string; expires: number; branch: string }) {
    const { branch, readyAt } = JSON.parse(row.branch) as { branch: Branch; readyAt?: number }
    if (readyAt !== undefined && readyAt <= Date.now() && branch.reason === 'insufficientTime') { branch.eligible = true; delete branch.reason }
    return { archiveId: row.id, branch, expiresAt: iso(row.expires) }
  }
  // @spec MCH-ARCH-002
  archives(after: number, size: number) {
    const rows = this.core.all<{ number: number; id: string; expires: number; branch: string }>('select * from archive where expires > ? and branch is not null and number > ? order by number limit ?', Date.now(), after, size + 1)
    return { items: rows.slice(0, size).map(r => this.open(r)), next: rows.length > size ? rows[size - 1]!.number : undefined }
  }
  // @spec MCH-ARCH-003, MCH-ARCH-004, MCH-ARCH-005, MCH-ARCH-006
  async restore(id: string, expected: Position): Promise<Reply> {
    const { core } = this, row = core.one<{ id: string; expires: number; branch: string | null }>('select * from archive where id = ?', id)
    if (!row) throw new Problem('notFound')
    if (!row.branch || row.expires <= Date.now()) throw new Problem('expired')
    const head = core.head(), { branch } = this.open({ ...row, branch: row.branch })
    if (canonical(expected) !== canonical(core.position(head))) throw new Problem('stalePosition', { position: core.position(head) })
    const check: Evaluated = await core.evaluate({ catalog: (await core.catalog(branch.catalog.catalogId)).body, events: [], state: branch.state, start: branch.state.tick })
    if (!branch.eligible || check.result !== 'complete') throw new Problem('conflict', { reason: branch.reason ?? 'notEligible' })
    const job = newId('j')
    core.atomic(() => {
      this.archive(this.current())
      const next = core.publish({ kind: 'choice', catalog: branch.catalog.catalogId, state: branch.state, anchor: Date.now(), deviceName: branch.deviceName, generation: head.generation + 1, revision: 0, purchases: branch.purchaseCount })
      core.run('update archive set branch = null where id = ?', id)
      core.finishJob(job, { position: core.position(next) })
      this.moved()
    })
    return ok(JSON.parse(core.one<{ body: string }>('select body from job where id = ?', job)!.body))
  }
  /** Empties expired archives and keeps a marker, so an old request is told that it expired. */
  // @spec MCH-ARCH-005
  expireArchives() {
    for (const a of this.core.all<{ id: string; branch: string }>('select id, branch from archive where expires <= ? and branch is not null', Date.now())) this.core.atomic(() => {
      for (const u of (JSON.parse(a.branch) as { uploads: string[] }).uploads) if (this.upload(u)?.status === 'archived') this.core.run('delete from event where upload = ?', u)
      this.core.run('update archive set branch = null where id = ?', a.id)
    })
  }
  /** Checks held comparisons whose time has now passed. */
  // @spec MCH-CONF-016
  wake() { for (const c of this.core.all<Conflict>(`select * from conflict where status = 'open' and due <= ?`, Date.now())) this.core.atomic(() => { this.core.run('update conflict set due = null where id = ?', c.id); if (!this.core.one('select 1 from task where conflict = ?', c.id)) this.enqueue(null, c.id) }) }
}
/** Only what the player bought. The machine's own orders do not make a save the busier one. */
// @spec MCH-MERGE-018, MCH-MERGE-025
const purchases = (all: Trace[]) => all.filter(t => (t.kind === 'purchase' && !t.source.startsWith('auto.')) || t.kind === 'jobStarted').length

/** The working memory of one task. Pages are written only when the task needs another slice. */
class Run {
  plan: Plan | undefined
  private items = new Map<string, Item[]>()
  private effects = new Map<string, Trace[]>()
  private dirty = new Set<string>()
  constructor(readonly core: Core, readonly task: Task) { this.plan = task.plan ? JSON.parse(task.plan) : undefined }
  write(pass: PassName, items: Item[]) {
    const pages = Math.ceil(items.length / PAGE)
    for (let n = 0; n < pages; n++) { const key = `${pass} ${n}`; this.items.set(key, items.slice(n * PAGE, (n + 1) * PAGE)); this.effects.set(key, []); this.dirty.add(key) }
    this.plan!.pages[pass] = pages
  }
  private load(key: string) {
    if (this.items.has(key)) return
    const [pass, n] = key.split(' ') as [string, string], r = this.core.one<{ events: string; effects: string }>('select events, effects from page where task = ? and pass = ? and ordinal = ?', this.task.id, pass, Number(n))!
    this.items.set(key, JSON.parse(r.events)); this.effects.set(key, JSON.parse(r.effects))
  }
  read(pass: PassName, n: number) { const key = `${pass} ${n}`; this.load(key); return this.items.get(key)! }
  record(pass: PassName, n: number, effects: Trace[]) { if (!effects.length) return; const key = `${pass} ${n}`; this.load(key); this.effects.get(key)!.push(...effects); this.dirty.add(key) }
  private each<T>(pass: PassName, read: (key: string) => T[]): T[] { return Array.from({ length: this.plan!.pages[pass] ?? 0 }, (_, n) => { const key = `${pass} ${n}`; this.load(key); return read(key) }).flat() }
  all(pass: PassName) { return this.each(pass, k => this.items.get(k)!) }
  traces(pass: PassName) { return this.each(pass, k => this.effects.get(k)!) }
  save(at: number) {
    for (const key of this.dirty) { const [pass, n] = key.split(' ') as [string, string]; this.core.run('insert or replace into page(task, pass, ordinal, events, effects) values (?, ?, ?, ?, ?)', this.task.id, pass, Number(n), JSON.stringify(this.items.get(key)), JSON.stringify(this.effects.get(key))) }
    this.dirty.clear()
    this.core.run('update task set plan = ?, at = ?, failures = 0 where id = ?', JSON.stringify(this.plan), at, this.task.id)
  }
  /** Starts over, because the save moved while this was running. */
  reset() { this.plan = undefined; this.items.clear(); this.effects.clear(); this.dirty.clear(); this.core.run('delete from page where task = ?', this.task.id); this.core.run('update task set plan = null, at = ? where id = ?', Date.now(), this.task.id) }
}
