import type { Known, Principal } from './access'
import { DAY, iso, type Core, type Row, type State } from './core'
import { digest, newId, provenProfile, type Position } from './crypto'
import { Problem, accepted, alert, canonical, ok, type Reply } from './http'
import type { Branch, Replays, Upload } from './replay'
import { benefitsOf, readBackup, type Benefit, type Save } from './work'

/** Kept while the cloud save is damaged. `due` is when to try again. `floor` is the highest position known to have been confirmed. */
interface Hold { known: Known; due: number | null; since: number; floor?: { generation: number; revision: number }; backup?: Save; alerted?: number; failures: number }
interface Status { status: 'none' | 'rebuilding' | 'choice' | 'published'; candidate?: { candidateId: string; savedAt: string; position: Position; state: unknown; catalog: Save['catalog'] }; updatedAt: string }
type Proof = Omit<Save, 'savedAt'> & { proof: string }

const above = (a: { generation: number; revision: number }, b: { generation: number; revision: number }) => a.generation - b.generation || a.revision - b.revision

/** Brings a damaged save back, only as far as it can be proven or the owner accepts it. */
export class Recovery {
  constructor(readonly core: Core, readonly replays: Replays) { replays.verified = (u, state, anchor) => this.verified(u, state, anchor) }
  get hold() { return this.core.get<Hold>('hold') }
  private change(changes: Partial<Hold>) { const h = this.hold; if (h) this.core.set('hold', { ...h, ...changes }) }
  private show(status: Status['status'], candidate?: Status['candidate']) { this.core.set('recovery', { status, ...(candidate ? { candidate } : {}), updatedAt: iso(Date.now()) } satisfies Status) }

  /** D1 has seen progress that this object no longer has. */
  // @spec OPS-DR-001
  begin(known: Known) { this.core.atomic(() => { this.core.set('hold', { known, due: Date.now(), since: Date.now(), failures: 0 } satisfies Hold); this.show('rebuilding') }) }

  // @spec OPS-DR-009
  status(): Reply { return ok(this.core.get<Status>('recovery') ?? { status: 'none', updatedAt: iso(this.core.started ? this.core.head().at : Date.now()) }) }

  /** Checks that a save really came from this server and belongs to this player. */
  // @spec MCH-PROOF-002, MCH-PROOF-003
  private async proven(c: Proof): Promise<Save> {
    if (provenProfile(this.core.env, c) !== this.core.player) throw new Problem('illegalAction', { reason: 'invalidProof' })
    if ((await this.core.catalog(c.catalog.catalogId)).digest !== c.catalog.digest) throw new Problem('illegalAction', { reason: 'invalidProof' })
    return { position: c.position, catalog: c.catalog, state: c.state, ...(c.anchor ? { anchor: c.anchor } : {}), savedAt: c.anchor ?? iso(Date.now()) }
  }
  // @spec MCH-PROOF-002, MCH-PROOF-010, OPS-DR-013
  async evidence(p: Principal, checkpoint: Proof): Promise<Reply> {
    const { core } = this, save = await this.proven(checkpoint), id = newId('e'), job = newId('j'), now = Date.now()
    await core.env.DB.prepare('insert into recoveryEvidence(id, player, generation, revision, checkpoint, received) values (?, ?, ?, ?, ?, ?)').bind(id, core.player, save.position.generation, save.position.revision, save.position.checkpointId, now).run()
    core.atomic(() => {
      core.run('insert into evidence(id, device, checkpoint, at) values (?, ?, ?, ?)', id, p.device, save.position.checkpointId, now)
      if (!core.row(save.position.checkpointId)) core.run(`insert into checkpoint(id, generation, revision, kind, catalog, state, anchor, at, deviceName) values (?, ?, ?, 'known', ?, ?, ?, ?, ?)`,
        save.position.checkpointId, save.position.generation, save.position.revision, save.catalog.catalogId, canonical(save.state), save.anchor ? Date.parse(save.anchor) : null, now, p.deviceName)
      if (this.hold) {
        for (const u of core.all<Upload>(`select * from upload where status = 'held' and accepted is not null and not exists (select 1 from task where task.upload = upload.id)`)) if (core.resolve(JSON.parse(u.base))) this.replays.enqueue(u.id, null)
        this.change({ due: now })
      } else {
        const last = core.get<{ from: Position }>('recovered')
        if (last && save.position.generation < core.head().generation && above(save.position, last.from) > 0) this.offer(save)
        this.replays.requeue(u => u.reason === 'unknownBase' && core.resolve(JSON.parse(u.base)) !== undefined)
      }
      core.finishJob(job)
    })
    return accepted({ jobId: job, status: 'succeeded' })
  }

  /** Tries to finish a recovery. Repeats with new evidence, and after a failure. */
  // @spec OPS-DR-002, OPS-DR-003, OPS-DR-005, OPS-DR-008, OPS-ENV-004, OPS-MON-001
  async settle() {
    const { core } = this, hold = this.hold!, now = Date.now()
    try {
      const [player, copies, newest] = await core.env.DB.batch<any>([
        core.env.DB.prepare(`select generation, revision, checkpoint, digest from player where id = ? and state = 'active' and not exists (select 1 from tombstone t where t.player = player.id)`).bind(core.player),
        core.env.DB.prepare(`select key, digest, generation, revision from backup where player = ? and kind = 'save' order by generation desc, revision desc, at desc limit 5`).bind(core.player),
        core.env.DB.prepare('select generation, revision from recovery where player = ?').bind(core.player)
      ])
      if (!player!.results[0]) return this.change({ due: null })
      const known = player!.results[0] as Known, floor = [known, newest!.results[0]].filter(Boolean).sort((a, b) => above(b, a))[0]!, proof = this.best()
      this.change({ known, floor })
      if (proof && above(proof.position, floor) >= 0) return await this.publish(proof, 'checkpoint proof')
      let backup = hold.backup, unread = 0
      if (!backup) for (const c of copies!.results as { key: string; digest: string }[]) { backup = await readBackup(core.env, c.key, c.digest); if (backup) break; unread++ }
      if (unread && now - (hold.alerted ?? 0) > DAY) { alert('unverifiedRecovery', { player: core.player, copies: unread }); this.change({ alerted: now }) }
      this.change({ ...(backup ? { backup } : {}), due: backup ? null : now + 15 * 60_000, failures: 0 })
      if (core.one('select 1 from task')) return // A held upload may still prove the newest save.
      const best = [backup, proof].filter(s => s !== undefined).sort((a, b) => above(b.position, a.position))[0]
      if (best) this.offer(best)
    } catch (error) {
      this.change({ due: now + Math.min(900, 5 * 2 ** hold.failures) * 1000, failures: hold.failures + 1 })
      throw error
    }
  }
  /** The highest save that a device has proven during this hold. */
  private best(): Save | undefined {
    return this.core.all<Row>(`select * from checkpoint where kind = 'known' and alias is null order by generation desc, revision desc limit 1`).map(r => ({ ...this.core.save(r), savedAt: iso(r.anchor ?? r.at) }))[0]
  }
  private offer(save: Save) {
    const now = this.core.get<Status>('recovery')?.candidate
    if (now && canonical(now.position) === canonical(save.position)) return
    this.show('choice', { candidateId: newId('k'), savedAt: save.savedAt, position: save.position, state: save.state, catalog: save.catalog })
    this.core.set('offered', save)
  }
  /** A held upload was replayed. If it leads to exactly the save that D1 recorded, only its reply was lost. */
  // @spec OPS-DR-004, MCH-PROOF-007
  private async verified(u: Upload, state: State, anchor: number) {
    const { known } = this.hold!, base = this.core.resolve(JSON.parse(u.base))!
    if (known.checkpoint && known.digest === digest(canonical(state)) && known.generation === base.generation && known.revision === base.revision + 1)
      await this.publish({ position: { generation: known.generation, revision: known.revision, checkpointId: known.checkpoint }, catalog: this.core.save(base).catalog, state, anchor: iso(anchor), savedAt: iso(anchor) }, 'checkpoint proof and the upload after it', [u.id])
    else this.change({ due: Date.now() })
  }
  // @spec OPS-DR-006, OPS-DR-007, OPS-DR-009
  async accept(candidateId: string): Promise<Reply> {
    const { core } = this, s = core.get<Status>('recovery')
    if (s?.status !== 'choice' || s.candidate!.candidateId !== candidateId) throw new Problem('conflict', { reason: 'notOffered' })
    const head = await this.publish(core.get<Save>('offered')!, 'checkpoint accepted by the player'), job = newId('j')
    core.finishJob(job, { position: core.position(head) })
    return ok({ jobId: job, status: 'succeeded', position: core.position(head) })
  }
  /** Publishes a recovered save as a new generation. It brings back solo progress only. */
  // @spec OPS-DR-003, OPS-DR-010, OPS-DR-011, OPS-DR-012, OPS-DR-014, OPS-DR-015, MCH-PROOF-006, MCH-PROOF-008, MCH-PROOF-009, MCH-POS-003
  async publish(save: Save, source: string, included: string[] = []): Promise<Row> {
    const { core } = this, { hold } = this, benefits = await benefitsOf(core.env, core.player)
    await core.catalog(save.catalog.catalogId)
    const before = core.started ? core.position(core.head()) : hold ? { generation: hold.known.generation, revision: hold.known.revision, checkpointId: hold.known.checkpoint } : null
    return core.atomic(() => {
      if (core.started) this.replays.archive(this.replays.current())
      const generation = Math.max(save.position.generation, before?.generation ?? 1, hold?.floor?.generation ?? 1) + 1, name = core.row(save.position.checkpointId)?.deviceName ?? 'Cloud backup'
      const anchor = save.anchor ? Date.parse(save.anchor) : null, head = core.publish({ kind: 'recovery', catalog: save.catalog.catalogId, state: save.state, anchor, deviceName: name, generation, revision: 0, origin: save.position })
      // The old name keeps working, so play that continued from this save is ordinary history.
      core.run(`insert into checkpoint(id, generation, revision, kind, catalog, state, anchor, at, deviceName, alias) values (?1, ?2, ?3, 'known', ?4, ?5, ?6, ?7, ?8, ?9) on conflict(id) do update set alias = ?9`,
        save.position.checkpointId, save.position.generation, save.position.revision, save.catalog.catalogId, canonical(save.state), anchor, Date.now(), head.deviceName, head.id)
      this.grant(benefits)
      if (hold) {
        for (const id of included) this.replays.settle(this.replays.upload(id)!, head)
        this.replays.expireHeld(included)
        core.run('delete from page'); core.run('delete from task')
        core.set('hold', undefined)
      }
      core.set('recovered', { generation, from: save.position })
      core.set('offered', undefined)
      this.show('published')
      core.send('audit', { operator: source.includes('player') ? 'player' : source.includes('staff') ? 'staff' : 'automatic', role: 'recovery', action: 'recovery.publish', reason: `Recovered from a ${source}`, before, after: { ...core.position(head), from: save.position }, at: Date.now() })
      this.replays.moved()
      return head
    })
  }
  // @spec OPS-DEL-004
  grant(benefits: Benefit[]) {
    for (const b of benefits) this.core.run('insert into benefit(id, kind, item, version, status) values (?, ?, ?, ?, ?) on conflict(id) do update set version = excluded.version, status = excluded.status where excluded.version > version', b.id, b.kind, b.item, b.version, b.status)
  }
}
export type { Branch }
