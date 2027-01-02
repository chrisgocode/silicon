import { describe, expect, test } from 'vitest'
import type { NetworkSkill, NetworksCatalog, NetworksState } from '../../engine/src/contract'
import { shipped } from '../../engine/test/fixed-support'
import { activate, live, offer } from './support/catalog-checks'
import { problems } from './support/contract'
import { Device, api, canonical, clock, get, got, know, migrate, pair, quick10, staff, story, type Step } from './support/world'

type Edit = (c: NetworksCatalog) => void
const published = shipped('perks.1')
/** The quick list with perks that open early. */
const perked = (edit: Edit = () => {}, catalogId = 'perks.1') => {
  const c = { ...structuredClone(quick10), catalogId }, late = c.stages.at(-1)!
  c.perks = { each: 2, free: `${late.feature}.1`, kinds: published.perks!.kinds.map((k): NetworkSkill => ({ ...structuredClone(k), from: 'computer.1' })) }; edit(c); return c
}
const perk = (c: NetworksCatalog, name: string) => c.perks!.kinds.find(k => k.name === name)!
const parts: Step[] = [[1500, get('core', 5)], [0, get('memory', 5)], [0, get('supply', 5)], [600]], buy = (item: string, quotedInsights: number) => ({ kind: 'learn' as const, item, quotedInsights })

describe('checking a list with perks', () => {
  // @spec CAT-PUB-101, CAT-PUB-103
  test('perks.1 follows tree.2 and is served byte for byte', async () => {
    const lists = (['infinite.3', 'tree.1', 'tree.2', 'perks.1'] as const).map(id => ({ ...shipped(id), minimumBuild: 1 })); for (const c of lists) await staff.publish(c)
    expect(await live()).toBe('perks.1'); expect(canonical(got(await api('GET', '/v1/catalogs/perks.1'), 200))).toBe(canonical(lists[3]))
  })
  // @spec CAT-PUB-103
  test('perks.2 follows perks.1 and needs no newer app', async () => {
    const lists = (['perks.1', 'perks.2'] as const).map(id => shipped(id)); expect(lists[1]!.minimumBuild).toBe(lists[0]!.minimumBuild)
    for (const c of lists) await staff.publish({ ...c, minimumBuild: 1 })
    expect(await live()).toBe('perks.2'); expect(canonical(got(await api('GET', '/v1/catalogs/perks.2'), 200))).toBe(canonical({ ...lists[1]!, minimumBuild: 1 }))
  })
  const refused = async (edit: Edit, reason?: string) => {
    clock.advance(10_000); const wrong = perked(edit, 'perks.9'), shape = problems('NetworksCatalog', wrong).length > 0, answer = got(await offer(wrong), shape ? 400 : 422, shape ? 'badInput' : 'illegalAction')
    if (reason) expect(answer).toMatchObject({ reason })
  }
  // @spec CAT-PUB-101
  test('perks belong to rule 10, are twelve at most, and no skill of the tree has a last level', async () => {
    const more = (n: number): Edit => c => { c.perks!.kinds.push(...Array.from({ length: n }, (_, i) => ({ ...perk(c, 'Cycles'), item: `more${i}`, name: `More ${i}` }))) }
    got(await offer(perked(more(2), 'perks.8')), 201); await refused(more(3)); await refused(c => { c.perks!.kinds = [] })
    await refused(c => { c.tree[0]!.places.at(-1)![0]!.most = 9 }, 'wrongLevels'); await refused(c => { delete c.perks; c.tree[0]!.places[0]![0]!.most = 1 }, 'wrongLevels')
    clock.advance(10_000); got(await offer({ ...shipped('infinite.3'), catalogId: 'infinite.9', minimumBuild: 1, perks: published.perks! } as NetworksCatalog), 422, 'illegalAction')
  })
  // @spec CAT-PUB-102
  test('a perk has a name and a step of its own, and levels that grow dearer and add up', async () => {
    const cycles = (edit: (k: NetworkSkill) => void): Edit => c => edit(perk(c, 'Cycles'))
    await refused(cycles(k => { k.item = 'dense' }), 'reusedId'); await refused(cycles(k => { k.item = 'perkJobs' }), 'reusedId'); await refused(c => { Object.assign(perk(c, 'Cycles'), { item: 'mine' }); Object.assign(perk(c, 'Jobs'), { item: 'mine' }) }, 'repeatedId')
    await refused(cycles(k => { k.name = 'Jobs' }), 'badName'); await refused(cycles(k => { k.name = quick10.tree[0]!.places[0]![0]!.name }), 'badName')
    await refused(cycles(k => { delete k.levelBps }), 'wrongLevels'); await refused(cycles(k => { k.levelBps = 10_000 })); await refused(cycles(k => { k.levelBps = 12_000 }), 'wrongLevels')
    await refused(cycles(k => { delete k.from }), 'unknownStep'); await refused(cycles(k => { k.from = 'computer.9' }), 'unknownStep'); await refused(c => { c.perks!.free = 'nowhere.1' }, 'unknownStep')
    await refused(cycles(k => { k.effects[0]!.grows = { with: 'research', every: 1 } }), 'wrongEffect'); await refused(cycles(k => { k.item = 'mine'; k.effects[0]!.raises = 'labs' }), 'wrongEffect')
  })
})

describe('replacing a list with perks', () => {
  // @spec CAT-PUB-103
  test.each<[string, Edit]>([
    ['without perks', c => { delete c.perks }], ['without one of them', c => { c.perks!.kinds.pop() }], ['with a dearer perk', c => { perk(c, 'Jobs').cost++ }], ['with levels that rise faster', c => { perk(c, 'Jobs').levelBps!++ }], ['with a weaker perk', c => { perk(c, 'Jobs').effects[0]!.bonus-- }],
    ['with fewer levels', c => { perk(c, 'Jobs').most!-- }], ['with a last level where none was', c => { perk(c, 'Cycles').most = 99 }], ['with a perk that opens later', c => { perk(c, 'Jobs').from = 'workstation.1' }], ['with fewer levels for a stage', c => { c.perks!.each = 1 }]
  ])('a list %s cannot go live', async (_name, edit) => { await staff.publish(perked()); got(await activate(perked(edit, 'perks.2')), 409, 'conflict'); expect(await live()).toBe('perks.1') })
  // @spec CAT-PUB-103
  test('all levels may not open later, but perks can become cheaper, stronger, longer and more', async () => {
    const at = (c: NetworksCatalog, n: number) => `${c.stages.at(n)!.feature}.1`
    await staff.publish(perked(c => { c.perks!.free = at(c, -2) })); got(await activate(perked(c => { c.perks!.free = at(c, -1) }, 'perks.2')), 409, 'conflict')
    await staff.publish(perked(c => { c.perks!.free = at(c, -2); c.perks!.each = 3; const k = perk(c, 'Jobs'); Object.assign(k, { cost: 4, from: 'processor.1' }); delete k.most; k.effects[0]!.bonus++; c.perks!.kinds.push({ ...structuredClone(k), item: 'mine', name: 'Mine' }) }, 'perks.3')); expect(await live()).toBe('perks.3')
  })
})

describe('perks in a save', () => {
  // @spec CAT-MIG-048
  test('a save enters a list with perks unchanged and keeps them in the next one', async () => {
    await staff.publish(quick10)
    const d = await Device.guest({ catalogId: 'tree.1' }), s = (await d.play(...story<NetworksState>(quick10, undefined, ...parts, [1, know('labs')], [5]).events)).state as NetworksState
    await staff.publish(perked()); expect((await migrate(d, 'perks.1')).state).toEqual(s)
    const own = (await d.play(...story<NetworksState>(perked(), s, [5, buy('perkCycles', 4)], [5, buy('perkCycles', 5)], [3]).events)).state as NetworksState; expect(own.skills.at(-1)).toEqual({ item: 'perkCycles', cost: 9, level: 2, bonuses: [1000] })
    await staff.publish(perked(c => { c.perks!.each = 3; perk(c, 'Jobs').most = 20 }, 'perks.2')); expect((await migrate(d, 'perks.2')).state).toEqual(own)
  })
  const c = perked(), tell = (base: NetworksState | undefined, ...steps: Step[]) => story<NetworksState>(c, base, ...steps)
  const both = async (phone: Step[], ipad: Step[]) => {
    await staff.publish(c); const p = await pair({ catalogId: 'perks.1', play: tell(undefined, ...parts).events }), base: NetworksState = p.phone.head.state; clock.advance(20_000)
    expect((await p.phone.upload(tell(base, ...phone).events)).status).toBe('committed'); return p.ipad.upload(tell(base, ...ipad).events)
  }
  // @spec MCH-MERGE-042, ECO-PERK-002
  test('two perks from two devices are both kept', async () => {
    const outcome: any = await both([[5, buy('perkCycles', 4)], [20]], [[8, buy('perkOperations', 4)], [12]]); expect(outcome.status).toBe('committed')
    expect(outcome.head.state.skills.map((k: { item: string; level: number }) => [k.item, k.level]).sort()).toEqual([['perkCycles', 1], ['perkOperations', 1]])
  })
  // @spec MCH-MERGE-042, ECO-PERK-002
  test('the same level of a perk on both devices is a conflict', async () => { expect((await both([[5, buy('perkCycles', 4)], [20]], [[8, buy('perkCycles', 4)], [12]])).status).toBe('review') })
})
