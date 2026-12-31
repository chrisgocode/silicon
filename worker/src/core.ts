import { EngineHost } from '../../engine/src/index'
import { readPolicy, type Known, type Policy, type Principal } from './access'
import type { Catalog } from './rules'
import { digest, newId, prove, type Position } from './crypto'
import type { Env } from './env'
import { Problem, alert, canonical, type Reply } from './http'
import { entry, stageOf } from './ranking'
import type { Body, EngineEvent, Item } from './timeline'
import type { Save } from './work'

export const DAY = 86_400_000
export const iso = (ms: number) => new Date(ms).toISOString()

/** Decisions that a combined history left out. Player objects made before rule 5 get this table when they are next used. */
// @spec OPS-ENV-003
const LEFT_OUT = 'create table leftOut (id text primary key, reason text not null) strict, without rowid;'
/**
 * Every index is a billed row, so a table has no hidden row number unless it counts up or is read in the order it was filled.
 * Player objects made on staging before 22 December 2026 keep hidden row numbers in every table. All statements work with both.
 */
// @spec OPS-PERF-004, OPS-ENV-006
export const SCHEMA = `
create table meta (key text primary key, value text not null) strict, without rowid;
create table catalog (id text primary key, digest text not null, body text not null) strict, without rowid;
create table checkpoint (id text primary key, generation integer not null, revision integer not null, parent text, kind text not null, catalog text not null, state text not null, anchor integer, at integer not null, deviceName text not null, purchases integer not null default 0, alias text, origin text) strict, without rowid;
create index checkpoint_position on checkpoint(generation, revision);
create table edge (checkpoint text not null, page integer not null, body text not null, primary key (checkpoint, page)) strict, without rowid;
${LEFT_OUT}
create table stream (generation integer not null, device text not null, next integer not null, primary key (generation, device)) strict, without rowid;
create table upload (
  number integer primary key autoincrement, id text not null unique, device text not null, deviceName text not null, session text not null, base text not null, catalog text not null, status text not null, reason text,
  generation integer not null, first integer not null, count integer not null default 0, next integer not null default 0, started integer, downloaded integer, accepted integer, rollback integer not null default 0,
  updated integer not null, conflict text, checkpoint text, trimmed integer not null default 0, problem text
) strict;
create index upload_status on upload(status);
create table chunk (upload text not null, ordinal integer not null, digest text not null, ids text not null, primary key (upload, ordinal)) strict, without rowid;
create table event (id text primary key, upload text not null, body text not null) strict, without rowid;
create index event_upload on event(upload);
create table packed (id text primary key, upload integer not null, segment integer not null) strict, without rowid;
create table segment (number integer primary key autoincrement, key text not null, digest text not null) strict;
create table task (id integer primary key autoincrement, upload text, conflict text, job text, created integer not null, at integer not null, failures integer not null default 0, plan text) strict;
create table page (task integer not null, pass text not null, ordinal integer not null, events text not null, effects text not null default '[]', primary key (task, pass, ordinal)) strict, without rowid;
create table conflict (id text primary key, device text not null, base text not null, uploads text not null, status text not null, comparison text, results text, withdrawn integer not null default 0, due integer) strict;
create table archive (number integer primary key autoincrement, id text not null unique, expires integer not null, branch text) strict;
create table benefit (id text primary key, kind text not null, item text not null, version integer not null, status text not null) strict;
create table outbox (id text primary key, type text not null, body text not null, created integer not null, due integer not null, attempt integer not null default 0) strict, without rowid;
create table receipt (key text primary key, digest text not null, reply text not null, at integer not null) strict, without rowid;
create table fence (session text primary key, at integer not null) strict, without rowid;
create table job (id text primary key, body text not null, at integer not null) strict, without rowid;
create table evidence (id text primary key, device text not null, checkpoint text not null, at integer not null) strict, without rowid;
create index evidence_device on evidence(device);
`
export interface Row { id: string; generation: number; revision: number; parent: string | null; kind: 'genesis' | 'replay' | 'migration' | 'choice' | 'import' | 'recovery' | 'known'; catalog: string; state: string; anchor: number | null; at: number; deviceName: string; purchases: number; alias: string | null; origin: string | null }
export type State = { tick: number; [other: string]: unknown }
export type Evaluated = { incomeIntervals: number; state: State; effects: any[]; result: 'complete' } | { continuation: any; effects: any[]; result: 'yield' } | { index: number; reason: string; result: 'reject' } | { cause: string; result: 'fault' }

const engines = new EngineHost(), encode = new TextEncoder(), decode = new TextDecoder()

/** One player's records and the few operations that every part of the player object shares. */
export class Core {
  readonly sql: SqlStorage
  player = ''
  constructor(readonly ctx: DurableObjectState, readonly env: Env) { this.sql = ctx.storage.sql }

  all<T>(query: string, ...values: SqlStorageValue[]): T[] { return this.sql.exec(query, ...values).toArray() as T[] }
  one<T>(query: string, ...values: SqlStorageValue[]): T | undefined { return this.all<T>(query, ...values)[0] }
  run(query: string, ...values: SqlStorageValue[]) { this.sql.exec(query, ...values) }
  /** All or nothing. Nothing inside may wait, so no network call can happen here. */
  // @spec MCH-POS-008
  atomic<T>(work: () => T): T { return this.ctx.storage.transactionSync(work) }
  /** Storage can vanish while the object is alive, so this looks every time. */
  prepare() {
    const tables = this.all<{ name: string }>(`select name from sqlite_master where name in ('meta', 'leftOut')`)
    if (tables.length < 2) this.atomic(() => this.run(tables.length ? LEFT_OUT : SCHEMA))
  }
  get<T>(key: string): T | undefined { const r = this.one<{ value: string }>('select value from meta where key = ?', key); return r && JSON.parse(r.value) }
  set(key: string, value: unknown) { if (value === undefined) this.run('delete from meta where key = ?', key); else this.run('insert or replace into meta(key, value) values (?, ?)', key, JSON.stringify(value)) }

  row = (id: string) => this.one<Row>('select * from checkpoint where id = ?', id)
  get started() { return this.one('select 1 from checkpoint where id = ?', this.get<string>('head') ?? '') !== undefined }
  head(): Row { return this.row(this.get<string>('head')!)! }
  position = (r: Row): Position => ({ generation: r.generation, revision: r.revision, checkpointId: r.id })
  /** Finds a checkpoint that a device names. A recovered save answers for the one it was copied from. */
  // @spec MCH-PROOF-006
  resolve(p: Position): Row | undefined {
    const r = this.row(p.checkpointId)
    return r && r.generation === p.generation && r.revision === p.revision ? (r.alias ? this.row(r.alias) : r) : undefined
  }

  /** Catalogs never change, so a copy here keeps old history explainable without D1. */
  async catalog(id: string): Promise<{ digest: string; body: Catalog }> {
    let c = this.one<{ digest: string; body: string }>('select digest, body from catalog where id = ?', id)
    if (!c) {
      c = await this.env.DB.prepare('select digest, body from catalog where id = ?').bind(id).first<{ digest: string; body: string }>() ?? undefined
      if (!c) throw new Problem('unsupportedVersion', { catalogId: id })
      this.run('insert or ignore into catalog(id, digest, body) values (?, ?, ?)', id, c.digest, c.body)
    }
    return { digest: c.digest, body: JSON.parse(c.body) }
  }
  private digestOf = (catalog: string) => this.one<{ digest: string }>('select digest from catalog where id = ?', catalog)!.digest
  /** The newest release policy this object has seen. An older one can never undo it. */
  // @spec CAT-ACT-005
  seen(p: Policy): Policy { const have = this.get<Policy>('policy'); if (have && have.revision >= p.revision) return have; this.set('policy', p); return p }
  policy = async () => this.seen(await readPolicy(this.env))

  // @spec MCH-RUN-002
  async evaluate(input: { catalog: Catalog; events: EngineEvent[]; state?: unknown; start: number; allowance?: number; continuation?: unknown }): Promise<Evaluated> {
    const target = input.events.reduce((t, e) => t + e.deltaSeconds, input.start)
    const text = canonical({ catalog: input.catalog, context: { eventAllowance: input.allowance ?? 512, initialTick: input.start, mode: 'solo', targetTick: target }, events: input.events, ...(input.state ? { state: input.state } : {}), ...(input.continuation ? { continuation: input.continuation } : {}) })
    return engines.use(e => JSON.parse(decode.decode(e.evaluate(encode.encode(text)))))
  }

  /** A checkpoint as a device sees it, with its proof. The device's place in the stream is not part of the proof. */
  // @spec MCH-PROOF-001, MCH-POS-006
  view(r: Row, device: string) {
    const save = this.save(r), generation = this.head().generation
    return { ...save, nextSequence: this.next(generation, device), streamId: `${generation}.${device}`, proof: prove(this.env, this.player, save) }
  }
  save(r: Row): { position: Position; catalog: { catalogId: string; digest: string }; state: State; anchor?: string } {
    return { position: this.position(r), catalog: { catalogId: r.catalog, digest: this.digestOf(r.catalog) }, state: JSON.parse(r.state), ...(r.anchor === null ? {} : { anchor: iso(r.anchor) }) }
  }
  next = (generation: number, device: string) => this.one<{ next: number }>('select next from stream where generation = ? and device = ?', generation, device)?.next ?? 1
  advance(device: string, next: number) { this.run('insert into stream(generation, device, next) values (?, ?, ?) on conflict do update set next = max(next, excluded.next)', this.head().generation, device, next) }

  /** Of these decisions, those that a combined history left out. */
  leftOut(ids: string[]): string[] {
    if (!this.one('select 1 from leftOut limit 1')) return []
    return ids.filter(id => this.one('select 1 from leftOut where id = ?', id))
  }
  /** Decisions that a later save holds after all. */
  // @spec MCH-MERGE-026
  regain(ids: string[]) { for (const id of this.leftOut(ids)) this.run('delete from leftOut where id = ?', id) }
  /** Makes a save current. Call inside a transaction, after every check. */
  // @spec MCH-POS-001, MCH-POS-002, MCH-POS-003, OPS-DEL-001, OPS-BAK-001, OPS-BAK-003
  publish(o: { kind: Row['kind']; catalog: string; state: unknown; anchor: number | null; deviceName: string; parent?: string; generation: number; revision: number; origin?: Position; items?: Item[]; start?: number; purchases?: number; id?: string }): Row {
    const id = o.id ?? newId('c'), now = Date.now()
    this.run('insert into checkpoint(id, generation, revision, parent, kind, catalog, state, anchor, at, deviceName, purchases, origin) values (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?)',
      id, o.generation, o.revision, o.parent ?? null, o.kind, o.catalog, canonical(o.state), o.anchor, now, o.deviceName, o.purchases ?? 0, o.origin ? JSON.stringify(o.origin) : null)
    let tick = o.start ?? 0
    const items = (o.items ?? []).map(i => { const d = i.tick - tick; tick = i.tick; return [i.id, d, i.active ? 1 : 0, ...(i.left ? [i.left] : [])] })
    this.regain((o.items ?? []).flatMap(i => i.left ? [] : i.id ?? []))
    for (const i of o.items ?? []) if (i.left) this.run('insert or replace into leftOut(id, reason) values (?, ?)', i.id, i.left)
    for (let i = 0; i < items.length; i += 1024) this.run('insert into edge(checkpoint, page, body) values (?, ?, ?)', id, i / 1024, JSON.stringify(items.slice(i, i + 1024)))
    this.set('head', id)
    if (o.kind !== 'genesis') {
      // A newer copy replaces one that was not sent yet, but keeps its place in time.
      const waiting = this.one<{ created: number }>(`select created from outbox where type = 'backup'`)
      this.run(`delete from outbox where type = 'backup'`)
      this.send('backup', { generation: o.generation, revision: o.revision, checkpointId: id }, waiting?.created ?? now, 30_000)
    }
    return this.row(id)!
  }
  send(type: string, body: object, created = Date.now(), wait = 0) { this.run('insert into outbox(id, type, body, created, due) values (?, ?, ?, ?, ?)', newId('m'), type, JSON.stringify(body), created, Math.max(Date.now(), created + wait)) }
  /** Tells D1 the newest position and the place in the ranking without making the player wait. The repair scan repeats it if this fails. */
  // @spec RANK-ENTRY-001, RANK-ENTRY-004
  async announce(r = this.head()) {
    const at = Date.now(), state = JSON.parse(r.state) as State & { operations: string; steps?: number; unlocks?: string[] }, from = this.get<string>('cameFrom')
    const place = { checkpoint: r.id, operations: state.operations, ...stageOf((await this.catalog(r.catalog)).body, state), began: (r.anchor ?? at) - state.tick * 1000, ...(from ? { from } : {}) }
    await this.env.DB.batch([this.env.DB.prepare(`update player set generation = ?1, revision = ?2, checkpoint = ?3, digest = ?4, catalog = ?5, savedAt = ?6, activeAt = max(activeAt, ?6)
      where id = ?7 and state = 'active' and (generation < ?1 or (generation = ?1 and revision < ?2))`).bind(r.generation, r.revision, r.id, digest(r.state), r.catalog, at, this.player), ...entry(this.env, this.player, place)])
    if (from) this.set('cameFrom', undefined)
  }

  finishJob(id: string, body: object = {}) { this.run('insert or replace into job(id, body, at) values (?, ?, ?)', id, JSON.stringify({ jobId: id, status: 'succeeded', ...body }), Date.now()) }
  /** Runs a change once per request key. Only a success is remembered. */
  // @spec ACC-IDEM-001, ACC-IDEM-002, ACC-IDEM-005
  async once(op: string, p: { key: string; bodyDigest: string }, run: () => Promise<Reply>): Promise<Reply> {
    const key = digest(`${op} ${p.key}`), old = this.one<{ digest: string; reply: string }>('select digest, reply from receipt where key = ? and at > ?', key, Date.now() - 30 * DAY)
    if (old && old.digest !== p.bodyDigest) throw new Problem('keyReuse')
    if (old && old.reply !== '') return JSON.parse(old.reply)
    const reply = await run()
    this.run('insert or replace into receipt(key, digest, reply, at) values (?, ?, ?, ?)', key, p.bodyDigest, op === 'submit' ? '' : JSON.stringify(reply), Date.now())
    return reply
  }

  /** Warns the operator once a day while storage is filling up. */
  // @spec OPS-BAK-004
  checkStorage(): number {
    const used = this.sql.databaseSize / Number(this.env.PLAYER_STORAGE_BYTES), last = this.get<number>('storageAlert') ?? 0
    if (used >= 0.7 && Date.now() - last > DAY) { alert('playerStorage', { player: this.player, percent: Math.floor(used * 100) }); this.set('storageAlert', Date.now()) }
    return used
  }
}
export type { Body, Known, Position, Principal, Save }
