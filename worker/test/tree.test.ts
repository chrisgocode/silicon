import { describe, expect, test } from 'vitest'
import type { NetworkSkill, NetworksCatalog, NetworksState } from '../../engine/src/contract'
import { shipped } from '../../engine/test/fixed-support'
import { activate, live, offer } from './support/catalog-checks'
import { problems } from './support/contract'
import { Device, api, begins, canonical, clock, get, got, know, migrate, pair, quick10, quick9, staff, story, wide, worth5, type Step } from './support/world'

type Edit = (c: NetworksCatalog) => void
const near = (edit: Edit = () => {}, catalogId = 'tree.1', from = quick10) => { const c = { ...structuredClone(from), catalogId }; edit(c); return c }
const branch = (c: NetworksCatalog, id: string) => c.tree.find(b => b.branch === id)!, skill = (c: NetworksCatalog, id: string) => c.tree.flatMap(b => b.places.flat()).find(s => s.item === id)!
const spare = (item: string, more: Partial<NetworkSkill> = {}): NetworkSkill => ({ item, name: 'Spare', cost: 1, effects: [{ raises: 'production', bonus: 100 }], ...more })
const extra = (c: NetworksCatalog, count: number) => { c.tree.push(...Array.from({ length: Math.ceil(count / 16) }, (_, i) => ({ branch: `row${i}`, name: 'Row', needs: Array.from({ length: Math.min(16, count - 16 * i) }, (_, k) => k ? [k] : []), places: Array.from({ length: Math.min(16, count - 16 * i) }, (_, k) => [spare(`spare${16 * i + k}`)]) }))) }

describe('checking a list with the big tree', () => {
  // @spec CAT-PUB-090, ACC-HTTP-003
  test('tree.1 is accepted, served byte for byte and follows infinite.3', async () => {
    const lists = [shipped('infinite.3'), wide].map(c => ({ ...c, minimumBuild: 1 }))
    for (const c of lists) await staff.publish(c)
    expect(await live()).toBe('tree.1'); expect(canonical(got(await api('GET', '/v1/catalogs/tree.1'), 200))).toBe(canonical(lists[1]))
  })
  // @spec CAT-PUB-100, CAT-PUB-005
  test('tree.2 follows tree.1 and needs no newer app', async () => {
    const lists = (['infinite.3', 'tree.1', 'tree.2'] as const).map(id => shipped(id)); expect(lists[2]!.minimumBuild).toBe(lists[1]!.minimumBuild)
    for (const c of lists) await staff.publish({ ...c, minimumBuild: 1 })
    expect(await live()).toBe('tree.2'); expect(canonical(got(await api('GET', '/v1/catalogs/tree.2'), 200))).toBe(canonical({ ...lists[2]!, minimumBuild: 1 }))
  })
  const refused = async (edit: Edit, reason?: string, allowed: Edit = () => {}) => {
    clock.advance(10_000)
    got(await offer(near(allowed, 'tree.8')), 201)
    const wrong = near(edit, 'tree.9'), shape = problems('NetworksCatalog', wrong).length > 0, answer = got(await offer(wrong), shape ? 400 : 422, shape ? 'badInput' : 'illegalAction')
    if (reason) expect(answer).toMatchObject({ reason })
  }
  // @spec CAT-PUB-090
  test('it meets the checks of universes, outposts and companions', async () => {
    await refused(c => { delete c.universes }, 'wrongShape'); await refused(c => { delete c.outposts }, 'wrongShape'); await refused(c => { c.designs[0]!.baseCost = '201' }, 'unorderedDesigns')
  })
  // @spec CAT-PUB-091
  test('nothing of rule 10 is missing, and nothing of it stands in an older list', async () => {
    await refused(c => { delete branch(c, 'outposts').needs }, 'wrongShape'); await refused(c => { delete c.universes!.insights }, 'wrongShape'); await refused(c => { delete c.earlierInsights }, 'wrongShape')
    const edits: Edit[] = [c => { c.earlierInsights = quick10.earlierInsights! }, c => { c.universes!.insights = { each: 1, full: 1 } }, c => { const b = c.tree[0]!; b.needs = b.places.map((_, i) => i ? [i] : []); delete b.after }, c => { skill(c, 'dense').from = 'computer.1' }, c => { c.tree[0]!.places.at(-1)!.splice(1); c.tree[0]!.places.at(-1)![0]!.levelBps = 12_500 },
      ...(['burn', 'laws', 'boosted', 'companions', 'freeParts'] as const).map((raises): Edit => c => { skill(c, 'dense').effects[0]!.raises = raises }), ...(['tasks', 'posts', 'running', 'coolers'] as const).map((grows): Edit => c => { skill(c, 'dense').effects[0]!.grows = { with: grows, every: 1 } })]
    for (const [i, edit] of edits.entries()) { clock.advance(10_000); got(await offer(near(edit, `infinite.${i + 20}`, quick9)), 422, 'illegalAction') }
  })
  // @spec CAT-PUB-092
  test('a tree has at most 90 skills, and every step has its earlier Insights', async () => {
    const count = quick10.tree.flatMap(b => b.places.flat()).length
    await refused(c => extra(c, 91 - count), 'manySkills', c => extra(c, 90 - count)); await refused(c => { c.earlierInsights!.pop() }, 'wrongShape'); await refused(c => { c.earlierInsights!.push(1) }, 'wrongShape')
  })
  // @spec CAT-PUB-093
  test('a place needs one or two that stand before it, and no skill opens before those', async () => {
    const needs = (place: number, list: number[]): Edit => c => { branch(c, 'companions').needs![place] = list }
    await refused(needs(0, [1]), 'wrongOpener'); await refused(needs(4, []), 'wrongOpener'); await refused(needs(4, [5]), 'wrongOpener'); await refused(needs(4, [2, 2])); await refused(needs(4, [1, 2, 3])); await refused(c => { branch(c, 'companions').needs!.pop() }, 'wrongOpener')
    await refused(c => { skill(c, 'family').from = 'edgeNetwork.6' }, 'unknownStep'); await refused(c => { skill(c, 'quickLearners').from = 'edgeNetwork.3' }, 'earlySkill', c => { skill(c, 'quickLearners').from = 'edgeNetwork.5' })
  })
  // @spec CAT-PUB-094
  test('a new skill never costs less than what it needs', async () => {
    await refused(c => { skill(c, 'duet').cost = 9 }, 'cheapSkill', c => { skill(c, 'family').cost = 9 })
  })
  // @spec CAT-PUB-095
  test('levels belong to the last place of a branch and to effects that can multiply', async () => {
    const wrong = 'wrongLevels'
    await refused(c => { skill(c, 'family').levelBps = 12_500 }, wrong); await refused(c => { branch(c, 'companions').places.at(-1)!.push(spare('other', { cost: 40, from: 'computeGrid.1' })) }, wrong); await refused(c => { skill(c, 'bestFriends').levelBps = 10_000 })
    await refused(c => { skill(c, 'bestFriends').effects[0]!.raises = 'labs' }); await refused(c => { skill(c, 'deepThought').effects[0]!.grows = { with: 'skills', every: 1, most: 5 } }, wrong)
  })
  // @spec CAT-PUB-096
  test('each new word stands once in the tree, never in a choice and only in skills', async () => {
    await refused(c => { skill(c, 'twin').effects[0]!.raises = 'burn' }); await refused(c => { skill(c, 'family').effects = [{ raises: 'dawn', bonus: 100 }]; skill(c, 'duet').effects = [{ raises: 'dawn', bonus: 100 }] })
    await refused(c => { c.designs[0]!.effects[0]!.raises = 'burn' }); await refused(c => { c.breakthroughs[0]!.effects[0]!.raises = 'dawn' }); await refused(c => { c.companions!.kinds[0]!.leads![0]!.raises = 'climbSpeed' })
  })
  // @spec CAT-PUB-097
  test('a new word always has something to act on', async () => {
    const bonus = (id: string, n: number): Edit => c => { skill(c, id).effects[0]!.bonus = n }
    await refused(bonus('duet', 2), 'badBonus'); await refused(bonus('quickLearners', 20), 'badBonus', bonus('quickLearners', 19)); await refused(bonus('fullCrates', 10_001), 'badBonus', bonus('fullCrates', 5000)); await refused(bonus('stampCard', 1), 'badBonus', bonus('stampCard', 2))
    await refused(c => { skill(c, 'family').effects = [{ raises: 'dawn', bonus: 10_000 }] }, undefined, c => { skill(c, 'family').item = 'dusk'; skill(c, 'dusk').effects = [{ raises: 'dawn', bonus: 9999 }] })
    await refused(c => { const [a] = branch(c, 'automation').places.flatMap(p => p.filter(s => s.item === 'smartSpending')); a!.item = 'plain'; a!.effects = [{ raises: 'production', bonus: 100 }]; branch(c, 'outposts').places[1]![0] = spare('wise', { cost: 2, from: 'edgeNetwork.4', effects: [{ raises: 'smartOrders', bonus: 1 }] }) }, 'wrongEffect')
  })
  // @spec CAT-PUB-098
  test('what grows with skills has a highest bonus', async () => { await refused(c => { delete skill(c, 'teamwork').effects[0]!.grows!.most }, 'unboundedGrowth') })
  // @spec CAT-PUB-099
  test('no step pays fewer Insights than it did', async () => {
    const first = quick10.stages.find(s => s.insights > 0)!.feature
    await refused(c => { const s = c.stages.find(s => s.feature === first)!; c.earlierInsights![c.stages.slice(0, c.stages.indexOf(s)).reduce((n, x) => n + 1 + x.steps.length, 0)] = s.insights + 1 }, 'fewerInsights')
    const big = (edit: Edit) => near(c => { c.minimumBuild = 1; edit(c) }, 'tree.7', wide)
    got(await offer(big(c => { c.stages.at(-1)!.steps.at(-1)!.insights = 99 })), 422, 'illegalAction')
  })
  // @spec CAT-PUB-024, CAT-PUB-097
  test('discounts stay below nine tenths with the levels that skills add', async () => {
    const off = (n: number): Edit => c => { const p = c.research.find(p => p.feature === 'lithography')!; p.bonusBps = Math.floor(n / (p.limit + 2)) }
    await refused(off(9000 + 12), 'largeDiscount', off(8900))
  })
})

describe('replacing a list with the big tree', () => {
  // @spec CAT-PUB-100
  test.each<[string, Edit]>([
    ['with a step that pays less', c => { c.stages.at(-1)!.insights-- }], ['with cheaper universes', c => { c.universes!.insights!.each-- }], ['with cheaper stars', c => { c.universes!.insights!.full-- }], ['with a skill that opens later', c => { skill(c, 'family').from = 'computeGrid.1' }],
    ['with a place that needs another', c => { branch(c, 'companions').needs![5] = [3, 4] }], ['with a crown without levels', c => { delete skill(c, 'bestFriends').levelBps }], ['with a dearer crown', c => { skill(c, 'bestFriends').cost++ }], ['with levels that rise faster', c => { skill(c, 'bestFriends').levelBps!++ }], ['with a weaker crown', c => { skill(c, 'bestFriends').effects[0]!.bonus-- }],
    ['with other earlier Insights', c => { c.earlierInsights![0]!++ }]
  ])('a list %s cannot go live', async (_name, edit) => { await staff.publish(quick10); const c = near(edit, 'tree.2'); got(await activate(c), 409, 'conflict'); expect(await live()).toBe('tree.1') })
  // @spec CAT-PUB-100
  test('a skill that had no levels never receives them', async () => { await staff.publish(near(c => { delete skill(c, 'bestFriends').levelBps })); got(await activate(near(() => {}, 'tree.2')), 409, 'conflict') })
  // @spec CAT-PUB-100
  test('more Insights, earlier skills, fewer needs and stronger or cheaper crowns can go live', async () => {
    await staff.publish(quick10)
    await staff.publish(near(c => { const last = c.stages.at(-1)!; for (const x of [last, ...last.steps]) x.insights++; c.universes!.insights = { each: 3, full: 6 }; for (const s of c.tree.flatMap(b => b.places.flat())) if (s.from === 'computeGrid.1') s.from = 'edgeNetwork.5'; branch(c, 'companions').needs![8] = [5]; Object.assign(skill(c, 'bestFriends'), { cost: 39, levelBps: 12_000 }); skill(c, 'bestFriends').effects[0]!.bonus++ }, 'tree.2'))
    expect(await live()).toBe('tree.2')
  })
})

describe('moving a save to the big tree', () => {
  const parts: Step[] = [[1500, get('core', 5)], [0, get('memory', 5)], [0, get('supply', 5)], [600]], busy: Step[] = [...parts, [1, know('labs')], [5]]
  // Pins: entering rule 10 pays the difference for the steps of this machine once (economy, Entering rule 10).
  // @spec CAT-MIG-045, CAT-MIG-001
  test('a save of rule 9 receives the difference for its steps and keeps everything', async () => {
    await staff.publish(quick9)
    const d = await Device.guest({ catalogId: 'infinite.1' }), s = (await d.play(...story<NetworksState>(quick9, undefined, ...busy).events)).state as NetworksState
    await staff.publish(quick10)
    const is = (await migrate(d, 'tree.1')).state as NetworksState, paid = (c: NetworksCatalog) => c.stages.flatMap(x => [x, ...x.steps]).slice(0, s.steps).reduce((n, x) => n + x.insights, 0), more = paid(quick10) - paid(quick9)
    expect(more).toBeGreaterThan(0); expect(is).toEqual({ ...s, stateVersion: 10, insights: s.insights + more, paidInsights: { steps: paid(quick10), universes: 0 } }); expect(is).toEqual(worth5([], s, quick10))
  })
  // @spec CAT-MIG-046
  test('between two lists with the big tree skills, levels and what they cost stay', async () => {
    await staff.publish(quick10)
    const d = await Device.guest({ catalogId: 'tree.1' }), s = (await d.play(...story<NetworksState>(quick10, undefined, ...busy, [1, { kind: 'learn', item: 'goodCompany', quotedInsights: 2 }], [3]).events)).state as NetworksState
    expect(s.skills.map(k => k.item)).toContain('goodCompany')
    await staff.publish(near(c => { skill(c, 'goodCompany').cost = 1; c.universes!.first.forEach(a => { a[1]++ }) }, 'tree.2'))
    // A skill that became cheaper gives the difference back.
    expect((await migrate(d, 'tree.2')).state).toEqual({ ...s, skills: s.skills.map(k => k.item === 'goodCompany' ? { ...k, cost: 1 } : k) })
  })
})

describe('two devices with the big tree', () => {
  const tell = (base: NetworksState | undefined, ...steps: Step[]) => story<NetworksState>(quick10, base, ...steps), learn = (item: string, quotedInsights = skill(quick10, item).cost) => ({ kind: 'learn' as const, item, quotedInsights }), order = { kind: 'placeOrder' as const }
  const ready: Step[] = [[1500, get('core', 5)], [0, get('memory', 5)], [0, get('supply', 5)], [4000, get('clock')]], taught = (...items: string[]): Step[] => [...ready, ...items.map((i): Step => [1, learn(i)])], byHand = ['orders', 'tuning', 'teamwork', 'shoppingList']
  /** Both devices play from one save. The iPad's version arrives second. */
  async function diverge(phone: Step[], ipad: Step[], start: Step[]) {
    await staff.publish(quick10)
    const p = await pair({ catalogId: 'tree.1', play: tell(undefined, ...start).events }), base: NetworksState = p.phone.head.state
    clock.advance(20_000)
    const mine = tell(base, ...phone), theirs = tell(base, ...ipad), done = await p.phone.upload(mine.events); expect(done.status).toBe('committed')
    return { ...p, base, mine, theirs, outcome: await p.ipad.upload(theirs.events) }
  }
  const nameless = (s: unknown): unknown => JSON.parse(JSON.stringify(s, (k, v) => k === 'startId' && !/^(own|auto)\./.test(String(v)) ? '' : v))
  /** The combined save is worth the same as that history, whose decisions have other IDs. */
  const combined = (outcome: any, base: NetworksState, ...steps: Step[]) => { expect(outcome.status).toBe('committed'); expect(nameless(outcome.head.state)).toEqual(nameless(tell(base, ...steps).state)) }
  // @spec MCH-MERGE-040
  test('an Overclock that greeted the player on one device is not a conflict', async () => {
    const { outcome, base, mine, ipad } = await diverge([[300, undefined, 'away'], [5]], [[200, undefined, 'away'], [5, get('core', 3)]], taught('orders', 'autoclock', 'rhythm', 'warmWelcome'))
    expect(mine.state.boost?.startId).toMatch(/^auto\.return\./); combined(outcome, base, [200, undefined, 'away'], [5, get('core', 3)], [95, undefined, 'away'], [5]); expect((await ipad.sync()).conflicts).toEqual([])
  })
  // @spec MCH-MERGE-040
  test('gifts for doublings and the Insights of universes are not a conflict', async () => {
    const { outcome, base, mine, theirs, ipad } = await diverge([[5, get('core', 40)], [900]], [[5, get('memory', 40)], [880]], [...taught('dense', 'wide', 'planes', 'masks', 'twin', 'openingParty'), [1, begins(['lowGravity', 'twoSuns'], 1)]])
    expect(mine.state.paidInsights!.universes).toBeGreaterThan(0); expect(theirs.state.paidInsights!.universes).toBeGreaterThan(0)
    combined(outcome, base, [5, get('core', 40)], [0, get('memory', 40)], [900]); expect((await ipad.sync()).conflicts).toEqual([])
  })
  // @spec MCH-MERGE-041
  test('an order placed by hand buys what it finds in the combined history', async () => {
    const { outcome, base, ipad } = await diverge([[5, get('core', 2)], [20]], [[8, order], [12]], taught(...byHand))
    combined(outcome, base, [5, get('core', 2)], [3, order], [17]); expect((await ipad.sync()).conflicts).toEqual([])
  })
  // @spec MCH-MERGE-041, MCH-MERGE-026
  test('an order that finds nothing there is left out', async () => {
    const off = { kind: 'setOrders' as const, orders: { parts: false, upgrades: false, designs: false, reserveBps: 5000 } }, { outcome, base, ipad, theirs } = await diverge([[5, off], [20]], [[8, order]], taught(...byHand))
    combined(outcome, base, [5, off], [3], [17]); expect(got(await ipad.call('GET', `/v1/decisions/${theirs.events[0]!.eventId}`), 200)).toMatchObject({ status: 'leftOut', reason: 'insufficientCycles' })
  })
  // @spec MCH-MERGE-042
  test.each<[string, string[], string]>([['skill', ['dense'], 'wide'], ['level of a crown', ['labs', 'notes', 'refinement', 'secondLab', 'quick', 'greatAnswers', 'newPhysics', 'busyMinds', 'thirdLab', 'deepThought'], 'deepThought']])('the same %s on both devices is a conflict', async (_name, known, item) => {
    const start = taught(...known), cost = known.at(-1) === item ? 50 : skill(quick10, item).cost
    const { outcome } = await diverge([[5, learn(item, cost)], [20]], [[8, learn(item, cost)], [12]], start); expect(outcome.status).toBe('review')
  })
})
