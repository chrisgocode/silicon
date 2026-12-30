import { beforeEach, describe, expect, test } from 'vitest'
import type { NetworksCatalog } from '../../engine/src/contract'
import { activate, discounts, free, gone, lifted, live, meanings, missing, needs, offer, setBack, shapes, slower, starts, stronger, twice, weaker, worthless, type Edit } from './support/catalog-checks'
import { problems } from './support/contract'
import { api, canonical, designs, edited5, gentle, got, machines, networks, skillOf5, skills, staff, manned, steady, woken } from './support/world'

type Edit5 = (c: NetworksCatalog) => void
type Pair5 = [string, Edit5, Edit5]
type Design = NetworksCatalog['designs'][number]
const next = (edit: Edit5 = () => {}, catalogId = 'networks.1') => edited5(c => { c.catalogId = catalogId; edit(c) })
const none: Edit5 = () => {}
/** Offers the allowed edit and then the refused one. What already breaks the contract is a bad request. */
const check = async (_name: string, allowed: Edit5, refused: Edit5) => {
  got(await offer(next(allowed, 'networks.8')), 201)
  const wrong = next(refused, 'networks.9'), shape = problems('NetworksCatalog', wrong).length > 0
  got(await offer(wrong), shape ? 400 : 422, shape ? 'badInput' : 'illegalAction')
  got(await api('GET', '/v1/catalogs/networks.9'), 404)
  // The same holds with fixed prices, for everything that is still wrong then.
  if (/^a stage (that slows|with half a price)/.test(_name)) return
  got(await offer(steady(next(allowed), 'networks.18')), 201); got(await offer(steady(wrong, 'networks.19')), shape ? 400 : 422, shape ? 'badInput' : 'illegalAction')
  // And with companions, whose results make a short job shorter still.
  if (/seconds|taskWork|shorter/.test(_name)) return
  got(await offer(woken(steady(next(allowed)), 'awakening.8')), 201); got(await offer(woken(steady(wrong), 'awakening.9')), shape ? 400 : 422, shape ? 'badInput' : 'illegalAction')
  got(await offer(manned(woken(steady(next(allowed))), 'expansion.8')), 201); got(await offer(manned(woken(steady(wrong)), 'expansion.9')), shape ? 400 : 422, shape ? 'badInput' : 'illegalAction')
}
const same = ([name, allowed, refused]: [string, Edit, Edit, number?]): Pair5 => [name, lifted(allowed), lifted(refused)]
const part = (c: NetworksCatalog, item: string) => c.parts.find(p => p.item === item)!
const design = (c: NetworksCatalog, item: string) => c.designs.find(d => d.item === item)!
const stage = (c: NetworksCatalog, feature: string) => c.stages.find(s => s.feature === feature)!
const branch = (c: NetworksCatalog, id: string) => c.tree.find(b => b.branch === id)!
const length = (c: NetworksCatalog, id: string) => c.tasks.lengths.find(l => l.length === id)!
const kind = (c: NetworksCatalog, item: string) => c.tasks.kinds.find(k => k.item === item)!
const chip = (changes: Partial<Design> = {}): Design => ({ item: 'chip', name: 'Chip', from: 'dataCenter', needs: [{ item: 'core', count: '5' }], baseCost: '500', effects: [{ raises: 'core', bonus: 20_000 }], ...changes })
const prism = (changes: object = {}) => ({ item: 'prism', name: 'Prism', cost: 1, effects: [{ raises: 'core' as const, bonus: 20_000 }], ...changes })
const optical = (changes: object = {}) => ({ branch: 'optical', name: 'Optical', places: [[prism()]], ...changes })
const mesh = (changes: object = {}) => ({ item: 'meshwork', name: 'Meshwork', from: 'firstThought', effects: [{ raises: 'production' as const, bonus: 5000 }], ...changes })
const folding = (changes: object = {}) => ({ item: 'folding', name: 'Folding', length: 'short' as const, pays: 'cycles' as const, insights: 1, ...changes })
/** A further Challenge at the end, for which something is left to choose. */
const second = (c: NetworksCatalog, changes: object = {}) => { c.challenges.push({ item: 'secondThought', name: 'The Second Thought', from: 'neuralNetwork', operations: `1${'0'.repeat(80)}`, taskBps: 50, ...changes }); c.breakthroughs.push(mesh({ from: 'secondThought' })) }

describe('checking a rule 5 catalog', () => {
  // @spec CAT-PUB-049
  test('networks.1 is accepted and served byte for byte', async () => {
    await staff.stage(networks)
    expect(canonical(got(await api('GET', '/v1/catalogs/networks.1'), 200))).toBe(canonical(networks))
  })
  // @spec CAT-PUB-049
  test('a catalog with a new kind, a second Challenge, a further Breakthrough and a branch from the start is accepted', async () => {
    got(await offer(next(c => { c.tasks.kinds.push(folding()); second(c); c.breakthroughs.push(mesh({ item: 'lens' })); c.tree.push(optical()); c.designs.push(chip()) })), 201)
  })
  // These build on numbers, a last stage or endless growth that rule 5 has not. Its own versions follow.
  const other = ['more than anyone can own', 'more of one part than its lower limit', 'a design called supercomputer', 'a growing design without a highest value', 'a clock that raises memory']
  // Pins: the checks of rules 3 and 4 hold for rule 5 as well (content, Catalog lifecycle).
  // @spec CAT-PUB-049, CAT-PUB-007
  test.each([...worthless, ...twice, ...shapes, ...needs, ...starts, ...discounts, ...meanings].filter(([name]) => !other.includes(name)).map(same))('as under earlier rules, %s is refused', check)
  // @spec CAT-PUB-049
  test.each<Pair5>([
    ['a milestone that links can never reach', c => { part(c, 'link').limit = `1${'0'.repeat(40)}`; c.milestones.push(`1${'0'.repeat(40)}`) }, c => { part(c, 'link').limit = `1${'0'.repeat(40)}`; c.milestones.push(`1${'0'.repeat(39)}1`) }],
    ['a need above the most that anyone can own', c => { c.designs.push(chip({ needs: [{ item: 'core', count: part(c, 'core').limit }] })) }, c => { c.designs.push(chip({ needs: [{ item: 'core', count: `${part(c, 'core').limit.slice(0, -1)}1` }] })); part(c, 'core').limit = `1${'0'.repeat(59)}` }],
    ['a clock that raises memory', c => { c.upgrades.find(u => u.item === 'clock')!.bonus -= 1 }, c => { c.upgrades.find(u => u.item === 'clock')!.raises = 'memory' }],
    ['backbone that raises cores', c => { design(c, 'backbone').effects[0]!.bonus = 5 }, c => { design(c, 'backbone').effects[0]!.raises = 'core' }],
    ['a kind of job that pays something else', c => { kind(c, 'weather').name = 'Storms' }, c => { kind(c, 'weather').pays = 'labTime' }],
    ['a kind of job of another length', none, c => { kind(c, 'weather').length = 'long' }],
    ['a Breakthrough that raises something else', none, c => { c.breakthroughs[0]!.effects[0]!.raises = 'memory' }],
    ['a stage of rule 5 as a design', none, c => { c.stages.pop(); c.designs = c.designs.filter(d => d.from !== 'neuralNetwork'); c.upgrades = c.upgrades.filter(u => u.from !== 'neuralNetwork'); c.designs.push(chip({ item: 'neuralNetwork' })) }],
    ['a design that needs links before there are links', c => { c.designs.push(chip({ needs: [{ item: 'link', count: '5' }] })) }, c => { c.designs.push(chip({ from: 'supercomputer', needs: [{ item: 'link', count: '5' }] })) }],
    ['a second effect too small to see', c => { c.designs.push(chip({ effects: [{ raises: 'core', bonus: 20_000 }, { raises: 'memory', bonus: 2 }] })) }, c => { c.designs.push(chip({ effects: [{ raises: 'core', bonus: 20_000 }, { raises: 'memory', bonus: 1 }] })) }],
    ['a second effect that takes nine tenths off prices', c => { c.designs.push(chip({ effects: [{ raises: 'core', bonus: 20_000 }, { raises: 'partPrices', bonus: 8999 }] })) }, c => { c.designs.push(chip({ effects: [{ raises: 'core', bonus: 20_000 }, { raises: 'partPrices', bonus: 9000 }] })) }],
    ['a second effect that grows, but not from the start', c => { c.designs.push(chip({ effects: [{ raises: 'core', bonus: 20_000 }, { raises: 'memory', bonus: 100, grows: { with: 'core', every: 5, most: 500 } }] })) }, c => { c.designs.push(chip({ effects: [{ raises: 'core', bonus: 20_000 }, { raises: 'memory', bonus: 100, grows: { with: 'core', every: 6, most: 500 } }] })) }],
    ['a skill with a hidden character', none, c => { skillOf5('lanes', c).name = 'More\u0000lanes' }],
    ['a step on another step', none, c => { const s = stage(c, 'dataCenter').steps; s[1]!.operations = s[0]!.operations }],
    ['a step on the next stage', none, c => { stage(c, 'dataCenter').steps[3]!.operations = stage(c, 'edgeNetwork').operations }],
    ['orders that come too often', c => { c.tree.push(optical({ places: [[prism({ effects: [{ raises: 'orders', bonus: 1800 }] })]] })) }, c => { c.tree.push(optical({ places: [[prism({ effects: [{ raises: 'orders', bonus: 1799 }] })]] })) }],
    ['a third slot for projects', none, c => { c.tree.push(optical({ places: [[prism({ effects: [{ raises: 'labs', bonus: 1 }] })]] })) }],
    ['Insights before power', none, c => { stage(c, 'register').insights = 1 }],
    ['a skill for plans that the tree does not have', none, c => { c.planSkill = 'magic' }],
    ['seconds away that compound', none, c => { Object.assign(c.upgrades.find(u => u.item === 'cooler')!, { compounds: true }) }],
    ['more points than a save can hold', none, c => { Object.assign(c.upgrades.find(u => u.item === 'fiber')!, { bonus: 9000 }) }],
    ['a skill that first grows with the second core', none, c => { c.tree.push(optical({ places: [[prism({ effects: [{ raises: 'production', bonus: 100, grows: { with: 'core', every: 2, most: 500 } }] })]] })) }]
  ])('%s is refused', check)
  // @spec CAT-PUB-049
  test.each<Pair5>([
    ['a name with a hidden character', c => { c.breakthroughs.push(mesh({ name: 'Überbau (3×)' })) }, c => { c.breakthroughs.push(mesh({ name: 'Mesh\u0000work' })) }],
    ['no effect', none, c => { c.breakthroughs.push(mesh({ effects: [] })) }],
    ['a bonus of nothing', c => { c.breakthroughs.push(mesh({ effects: [{ raises: 'production', bonus: 1 }] })) }, c => { c.breakthroughs.push(mesh({ effects: [{ raises: 'production', bonus: 0 }] })) }]
  ])('a Breakthrough with %s is refused', check)

  const kinds: [string, Edit5, string][] = [
    ['part', none, 'core'], ['upgrade', none, 'clock'], ['design', none, 'copper'], ['project', none, 'cooling'], ['branch', none, 'networking'], ['skill', none, 'lanes'], ['kind of job', none, 'weather'], ['Challenge', none, 'firstThought'], ['Breakthrough', none, 'photonic']
  ]
  const others: [string, (item: string) => Edit5][] = [
    ['design', item => c => { c.designs.push(chip({ item })) }], ['kind of job', item => c => { c.tasks.kinds.push(folding({ item })) }], ['Breakthrough', item => c => { c.breakthroughs.push(mesh({ item })) }],
    ['Challenge', item => c => { second(c, { item }); c.breakthroughs.at(-1)!.from = item }], ['skill', item => c => { c.tree.push(optical({ places: [[prism({ item })]] })) }]
  ]
  // @spec CAT-PUB-050
  test.each(kinds.flatMap(([kind, , id]) => others.map(([other, add]) => ({ kind, other, id, add }))))('the ID of a $kind cannot be used again for a $other', ({ id, add }) => check('', add('novelty'), add(id)))
  // @spec CAT-PUB-051
  test.each<Pair5>([
    ['without links', none, c => { c.parts.pop() }], ['with cores twice', none, c => { c.parts[3] = { ...c.parts[0]! } }], ['with links from the start', none, c => { delete part(c, 'link').from }],
    ['with an upgrade for links before links', c => { c.upgrades.find(u => u.item === 'fiber')!.from = 'dataCenter' }, c => { c.upgrades.find(u => u.item === 'fiber')!.from = 'supercomputer' }],
    ['with a design for links before links', c => { c.designs.push(chip({ effects: [{ raises: 'link', bonus: 5000 }] })) }, c => { c.designs.push(chip({ from: 'supercomputer', effects: [{ raises: 'link', bonus: 5000 }] })) }],
    ['with a skill for links before links', c => { c.tree.push(optical({ from: 'dataCenter.1', places: [[prism({ effects: [{ raises: 'link', bonus: 5000 }] })]] })) }, c => { c.tree.push(optical({ from: 'supercomputer.5', places: [[prism({ effects: [{ raises: 'link', bonus: 5000 }] })]] })) }]
  ])('a catalog %s is refused', check)
  // Pins: a design for memory and links may open before links, because memory is there (content, Catalog lifecycle).
  // @spec CAT-PUB-051
  test('a design for links and something else may come before links', async () => { got(await offer(next(c => { c.designs.push(chip({ from: 'supercomputer', effects: [{ raises: 'memory', bonus: 5000 }, { raises: 'link', bonus: 5000 }] })) })), 201) })
  // @spec CAT-PUB-052
  test.each<Pair5>([
    ['a design that grows with links without a highest value', c => { c.designs.push(chip({ needs: [{ item: 'link', count: '5' }], effects: [{ raises: 'core', bonus: 5, grows: { with: 'link', every: 1, most: 9 } }] })) }, c => { c.designs.push(chip({ needs: [{ item: 'link', count: '5' }], effects: [{ raises: 'core', bonus: 5, grows: { with: 'link', every: 1 } }] })) }],
    ['a skill that grows with cores without a highest value', none, c => { c.tree.push(optical({ places: [[prism({ effects: [{ raises: 'core', bonus: 5, grows: { with: 'core', every: 1 } }] })]] })) }],
    ['a Breakthrough that grows with memory without a highest value', none, c => { c.breakthroughs.push(mesh({ effects: [{ raises: 'core', bonus: 5, grows: { with: 'memory', every: 1 } }] })) }],
    ['a design that raises one thing twice', none, c => { c.designs.push(chip({ effects: [{ raises: 'core', bonus: 5000 }, { raises: 'core', bonus: 6000 }] })) }]
  ])('%s is refused', check)
  // @spec CAT-PUB-053
  test.each<Pair5>([
    ['in another order', none, c => { c.tasks.lengths.reverse() }], ['whose names have changed places', none, c => { const [a, b] = c.tasks.lengths; [a!.length, b!.length] = [b!.length, a!.length] }], ['of the same seconds', c => { length(c, 'medium').seconds = 3601 }, c => { length(c, 'medium').seconds = 3600 }], ['without a medium one', none, c => { c.tasks.lengths.splice(1, 1) }],
    ['with one kind for two slots', c => { c.tasks.kinds = c.tasks.kinds.filter(k => !['weather'].includes(k.item)) }, c => { c.tasks.kinds = c.tasks.kinds.filter(k => !['weather', 'traffic'].includes(k.item)) }],
    ['with two kinds for three slots', none, c => { c.tree.push(optical({ from: 'edgeNetwork.1', places: [[prism({ effects: [{ raises: 'taskSlots', bonus: 1 }] })]] })); c.tasks.kinds = c.tasks.kinds.filter(k => k.item !== 'weather') }]
  ])('lengths %s are refused', check)
  // Pins: an Overclock counts double, a skill and a Breakthrough make jobs twice as fast each, so 3,600 seconds become 450.
  // @spec CAT-PUB-054
  test.each<Pair5>([
    ['of 300 seconds', c => { length(c, 'short').seconds = 2400 }, c => { length(c, 'short').seconds = 2399 }],
    ['with a faster Overclock', c => { c.tasks.overclock = 3 }, c => { c.tasks.overclock = 4 }],
    ['with a faster skill', c => { skillOf5('priority', c).effects[0]!.bonus = 20_000 }, c => { skillOf5('priority', c).effects[0]!.bonus = 20_001 }],
    ['with a faster Breakthrough', c => { c.breakthroughs.find(b => b.item === 'errorFree')!.effects.find(e => e.raises === 'taskWork')!.bonus = 20_000 }, c => { c.breakthroughs.find(b => b.item === 'errorFree')!.effects.find(e => e.raises === 'taskWork')!.bonus = 20_001 }]
  ])('a job that could end within five minutes is refused, at the limit %s', check)
  // @spec CAT-PUB-055
  test.each<Pair5>([
    ['no whole Cycle', c => { slow(c); length(c, 'short').cyclesBps = 2 }, c => { slow(c); length(c, 'short').cyclesBps = 1 }],
    ['no whole second of lab time', c => { length(c, 'short').labBps = 3 }, c => { length(c, 'short').labBps = 2 }]
  ])('a job that pays %s is refused', check)
  /** Jobs from the first stage, where one core and one memory of rate 1 give two Cycles a second: 7,200 in an hour. */
  const slow: Edit5 = c => { c.tasks.from = 'logicGate'; part(c, 'core').rate = 1; part(c, 'memory').rate = 1; for (const x of [...c.upgrades, ...c.designs.flatMap(d => d.effects)]) if (!('grows' in x)) x.bonus = Math.max(x.bonus, 100); for (const p of c.research) p.bonusBps = Math.max(p.bonusBps, 10); stage(c, 'logicGate').speed = 1; stage(c, 'logicGate').prices = 1 }
  // The second lab needs such a project too (rule 4), so it makes room for another skill in both.
  // @spec CAT-PUB-056
  test('lab time without a project that never ends is refused', () => {
    const at = (limit: number): Edit5 => c => { for (const p of c.research) p.limit = Math.min(p.limit, limit); const b = c.tree.find(b => b.branch === 'intelligence')!; b.places = b.places.map(p => p[0]!.item === 'secondLab' ? [prism()] : p) }
    return check('', at(1000), at(999))
  })
  // @spec CAT-PUB-049, CAT-PUB-018
  test.each<[string, Edit5]>([
    ['kind of job', c => { c.tasks.kinds[0]!.name = 'Weather\u202E' }], ['Challenge', c => { c.challenges[0]!.name = 'The First\nThought' }], ['Breakthrough', c => { c.breakthroughs[0]!.name = 'Photonic\u0000links' }]
  ])('a %s whose name has a hidden character is refused', (_name, edit) => check('', none, edit))
  // @spec CAT-PUB-057
  test.each(['taskSlots', 'autoTasks', 'taskPay', 'taskWork'] as const)('only a skill raises %s, or a Breakthrough its pay and speed', async raises => {
    const many = raises === 'taskPay' || raises === 'taskWork', skill: Edit5 = c => { c.tree.push(optical({ from: 'edgeNetwork.1', places: [[prism({ effects: [{ raises, bonus: many ? 100 : 1 }] })]] })) }
    await check('', skill, c => { c.designs.push(chip({ from: 'neuralNetwork', effects: [{ raises, bonus: 100 }] })) })
    await check('', skill, c => { c.upgrades.push({ ...c.upgrades[0]!, item: 'turbine', name: 'Turbine', from: 'neuralNetwork', raises: raises as never }) })
    await check('', skill, c => { c.research.push({ ...c.research[0]!, feature: 'optics', name: 'Optics', from: 'neuralNetwork', raises: raises as never }) })
    const thought: Edit5 = c => { c.breakthroughs.push(mesh({ effects: [{ raises, bonus: 100 }] })) }
    if (many) got(await offer(next(thought)), 201); else await check('', skill, thought)
  })
  // @spec CAT-PUB-058
  test.each<Pair5>([
    ['a step that is not there', c => { branch(c, 'networking').from = 'dataCenter.5' }, c => { branch(c, 'networking').from = 'dataCenter.6' }], ['a stage that is not there', none, c => { branch(c, 'networking').from = 'atlantis.1' }],
    ['a step before its first skill has something to act on', c => { c.tree.push(optical({ from: 'edgeNetwork.1', places: [[prism({ effects: [{ raises: 'taskPay', bonus: 100 }] })]] })) }, c => { c.tree.push(optical({ from: 'dataCenter.5', places: [[prism({ effects: [{ raises: 'taskPay', bonus: 100 }] })]] })) }]
  ])('a branch that opens with %s is refused', check)
  const fork = (after: number[] | undefined, places = 4): Edit5 => c => { c.tree.push(optical({ ...(after ? { after } : {}), places: Array.from({ length: places }, (_, i) => i === 2 ? [prism({ item: 'p2' }), prism({ item: 'q2' })] : [prism({ item: `p${i}` })]) })) }
  // @spec CAT-PUB-059
  test.each<[string, number[]]>([['for only some places', [0, 1, 1]], ['for more places than there are', [0, 1, 1, 2, 2]], ['for the first place', [1, 1, 1, 2]], ['of nothing for a later place', [0, 0, 1, 2]], ['of a place by itself', [0, 2, 1, 2]], ['of a place by a later one', [0, 1, 4, 2]], ['of a place by one with two skills', [0, 1, 1, 3]]])('an opener %s is refused', (_name, after) => check('', fork([0, 1, 1, 2]), fork(after)))
  // @spec CAT-PUB-059
  test('without openers a place with two skills can only be the last one', () => check('', fork(undefined, 3), fork(undefined, 4)))
  // @spec CAT-PUB-060
  test.each<Pair5>([
    ['at the first Challenge', none, c => { c.breakthroughs.pop() }],
    ['at the second Challenge', c => second(c), c => { second(c); c.breakthroughs.pop() }],
    ['at the first Challenge, because one comes with the second', none, c => { second(c); c.breakthroughs[0]!.from = 'secondThought' }]
  ])('fewer than three Breakthroughs %s are refused', check)
  // @spec CAT-PUB-061
  test.each<Pair5>([
    ['jobs of an unknown stage', none, c => { c.tasks.from = 'atlantis' }], ['a Challenge of an unknown stage', none, c => { c.challenges[0]!.from = 'atlantis' }], ['a Breakthrough of an unknown Challenge', none, c => { c.breakthroughs[0]!.from = 'atlantis' }],
    ['a Breakthrough of a stage', none, c => { c.breakthroughs[0]!.from = 'quantumComputer' }]
  ])('%s are refused', check)
  // Pins: all steps together pay 158 Insights and the kinds of jobs nine more, and Networking costs 91.
  // @spec CAT-PUB-062
  test('only the Insights of steps count for the cost of a branch', () => check('', c => { skillOf5('lanes', c).cost += 158 - 91 }, c => { skillOf5('lanes', c).cost += 158 - 91 + 1 }))
})

describe('replacing a catalog by one of rule 5', () => {
  // @spec CAT-PUB-049, CAT-PUB-067
  test('networks.1 can go live after every earlier catalog', async () => {
    for (const c of [machines, designs, skills, gentle, networks]) await staff.publish(c)
    expect(await live()).toBe('networks.1')
  })
  describe.each([['rule 3', designs], ['rule 4', gentle], ['rule 5', networks]] as const)('from %s', (_rule, before) => {
    const on = (edit: Edit) => next(lifted(edit), 'networks.2')
    beforeEach(async () => { await staff.publish(before) })
    // One of those lists changes the last of nine milestones, which is another one here.
    // @spec CAT-PUB-049, CAT-PUB-067
    test.each([...slower, ...weaker.filter(([name]) => name !== 'one milestone fewer' || before === networks), ...missing, ...gone])('%s would set machines back, so it cannot go live', async (_name, edit) => setBack(before.catalogId, on(edit)))
    // @spec CAT-PUB-049, CAT-PUB-067
    test.each(free.filter(([name]) => !['other goals', 'lower and higher limits', 'weaker upgrades, designs and projects', 'stronger ones'].includes(name)))('%s can go live', async (_name, edit) => { await staff.publish(on(edit)); expect(await live()).toBe('networks.2') })
  })

  // @spec CAT-PUB-049, CAT-PUB-067
  test.each<[string, number]>([['weaker', -1], ['stronger', 1]])('%s upgrades, designs, projects and skills can go live', async (_name, by) => {
    await staff.publish(networks)
    await staff.publish(next(c => { for (const u of c.upgrades) u.bonus += u.raises === 'partPrices' || u.raises === 'researchTime' ? 0 : by; for (const x of c.tree.flatMap(b => b.places.flat())) if (x.effects[0]!.bonus > 1 && !x.effects[0]!.grows) x.effects[0]!.bonus += by; for (const d of c.designs) if (!d.effects[0]!.grows) d.effects[0]!.bonus += by; for (const p of c.research) if (p.raises !== 'partPrices') p.bonusBps += by }, 'networks.2'))
    expect(await live()).toBe('networks.2')
  })

  const kept = async (edit: Edit5) => { await staff.publish(networks); await staff.publish(next(edit, 'networks.2')); expect(await live()).toBe('networks.2') }
  /** Entries that no released catalog has, so only the comparison of two catalogs can refuse to change them. */
  const novel: Edit5 = c => { c.tasks.kinds.push(folding()); c.breakthroughs.push(mesh()); c.designs.push(chip({ effects: [{ raises: 'core', bonus: 500 }, { raises: 'memory', bonus: 500 }] })) }
  const lost = async (edit: Edit5) => { await staff.publish(next(novel)); await setBack('networks.1', next(c => { novel(c); edit(c) }, 'networks.2')); got(await activate(next(novel, 'networks.3')), 201)
    // From rule 5 to rule 6 the same is lost.
    await staff.publish(next(novel, 'networks.4')); await setBack('networks.4', steady(next(c => { novel(c); edit(c) }), 'networks.12')) }
  // @spec CAT-PUB-063
  test.each<[string, Edit5]>([
    ['a kind of job gone', c => { c.tasks.kinds = c.tasks.kinds.filter(k => k.item !== 'weather') }], ['another length of a kind', c => { kind(c, 'folding').length = 'long' }], ['another pay of a kind', c => { kind(c, 'folding').pays = 'labTime' }],
    ['a Challenge gone', c => { c.challenges[0]!.item = 'otherThought'; for (const b of c.breakthroughs) b.from = 'otherThought' }], ['a Breakthrough gone', c => { c.breakthroughs[0]!.item = 'lens' }], ['a Breakthrough that raises something else', c => { c.breakthroughs.at(-1)!.effects[0]!.raises = 'memory' }],
    ['fewer seconds away with a stage', c => { stage(c, 'computeGrid').awaySeconds! -= 1 }], ['no seconds away with a stage', c => { delete stage(c, 'computeGrid').awaySeconds }]
  ])('with %s it cannot go live', (_name, edit) => lost(edit))
  // @spec CAT-PUB-063
  test('kinds, Challenges and Breakthroughs may change their names, numbers and order, and more may come', () => kept(c => {
    c.tasks.kinds.reverse(); c.tasks.kinds.push(folding()); Object.assign(kind(c, 'weather'), { name: 'Storms', insights: 0 }); Object.assign(length(c, 'long'), { seconds: 30_000, cyclesBps: 900, labBps: 9000 })
    Object.assign(c.challenges[0]!, { name: 'First Thought', taskBps: 70, operations: `9${'0'.repeat(90)}` }); second(c); c.breakthroughs[0]!.effects[0]!.bonus -= 5; stage(c, 'computeGrid').awaySeconds! += 1; stage(c, 'edgeNetwork').awaySeconds = 60
  }))
  // @spec CAT-PUB-064
  test.each<[string, Edit5]>([
    ['one effect less', c => { design(c, 'chip').effects.pop() }], ['effects in another order', c => { design(c, 'chip').effects.reverse() }], ['another second effect', c => { design(c, 'chip').effects[1]!.raises = 'link' }], ['another first effect', c => { design(c, 'chip').effects[0]!.raises = 'production' }]
  ])('a design with %s cannot go live', (_name, edit) => lost(edit))
  // @spec CAT-PUB-025, CAT-PUB-049
  test('the second effect of a design may not grow less', async () => {
    const twice = (every: number): Edit5 => c => { c.designs.push(chip({ effects: [{ raises: 'core', bonus: 500 }, { raises: 'memory', bonus: 50, grows: { with: 'core', every, most: 20_000 } }] })) }
    await staff.publish(next(twice(2)))
    await setBack('networks.1', next(twice(3), 'networks.2'))
    got(await activate(next(twice(1), 'networks.3')), 201)
  })
  // @spec CAT-PUB-064
  test('a design may get a second effect, also one of rule 4', async () => {
    await staff.publish(gentle)
    await staff.publish(next(c => { design(c, 'copper').effects.push({ raises: 'memory', bonus: 1000 }) }))
    await staff.publish(next(c => { design(c, 'copper').effects.push({ raises: 'memory', bonus: 900 }); design(c, 'backbone').effects.push({ raises: 'core', bonus: 1000 }) }, 'networks.2'))
    expect(await live()).toBe('networks.2')
  })
  // Pins: a save may hold any skill whose way it had, so a new opener has to be on that way (content, Catalog lifecycle).
  // @spec CAT-PUB-065
  test('a place may open earlier on its way, but not by a place beside it', async () => {
    await staff.publish(networks)
    // Automatic jobs hung from More lanes. Good reputation is beside it, and itself hung from Second job, which hung from More lanes.
    await setBack('networks.1', next(c => { branch(c, 'networking').after = [0, 1, 2, 3, 4] }, 'networks.2'))
    await staff.publish(next(c => { branch(c, 'networking').after = [0, 1, 1, 1, 4] }, 'networks.3'))
    expect(await live()).toBe('networks.3')
  })
  // Pins: two skills that hang from the same one change places, so only their places differ.
  // @spec CAT-PUB-043, CAT-PUB-049
  test('a skill may not move to another place, even if the same skill opens it', async () => {
    const fork = (...items: string[]): Edit5 => c => { c.tree.push(optical({ after: [0, 1, 1], places: items.map(item => [prism({ item })]) })) }
    await staff.publish(next(fork('p0', 'p1', 'p2')))
    await setBack('networks.1', next(fork('p0', 'p2', 'p1'), 'networks.2'))
    got(await activate(next(fork('p0', 'p1', 'p2'), 'networks.3')), 201)
  })
  // Pins: under rule 4 every place opened the next, so each earlier one was on the way.
  // @spec CAT-PUB-065
  test('the paths of networks.1 all lie on the ways of rule 4, and a first place after another does not', async () => {
    await staff.publish(gentle)
    await staff.publish(networks)
    expect(networks.tree.slice(0, 4).every(b => b.after!.some((n, i) => n !== i))).toBe(true)
  })
  // @spec CAT-PUB-066
  test.each<[string, Edit5]>([
    ['the last milestone gone', c => { c.milestones.pop() }], ['a milestone a little earlier', c => { c.milestones[2] = String(BigInt(c.milestones[2]!) - 1n) }], ['a milestone in the middle gone', c => { c.milestones.splice(4, 1) }]
  ])('with %s it cannot go live', (_name, edit) => lost(edit))
  // @spec CAT-PUB-066
  test('milestones may come below, between and above the others', () => kept(c => { c.milestones.unshift('5'); c.milestones.splice(3, 0, String(BigInt(c.milestones[2]!) + 1n)); c.milestones.push(`2${'0'.repeat(19)}`) }))
  // @spec CAT-PUB-067
  test.each<[string, Edit5]>([['a kind of job', c => { c.tasks.kinds.pop() }], ['a milestone', c => { c.milestones.pop() }], ['a second effect', c => { c.designs.at(-1)!.effects.pop() }]])('%s of a withdrawn catalog counts as well', async (_name, edit) => {
    const more: Edit5 = c => { c.tasks.kinds.push(folding()); c.milestones.push(`5${'0'.repeat(30)}`); c.designs.push(chip({ effects: [{ raises: 'core', bonus: 500 }, { raises: 'memory', bonus: 500 }] })) }
    await staff.publish(gentle)
    await staff.publish(next(more))
    await staff.apply('/ops/v1/policies', await staff.policy('rollback', 'machines.4'))
    await setBack('machines.4', next(c => { more(c); edit(c) }, 'networks.2'))
    got(await activate(next(more, 'networks.3')), 201)
  })
})
