import { beforeEach, describe, expect, test } from 'vitest'
import type { DesignsCatalog, DesignsState } from '../../engine/src/contract'
import { Device, active, api, buy, canonical, clock, designs, edited, get, got, machines, migrate, moved, overclock, pair, planOn, quick, repeatOn, research, staff, story, study, uid, wait, worth3, type Event } from './support/world'

const live = async () => got(await api('GET', '/v1/bootstrap?build=1'), 200).active.catalogId
const offer = async (catalog: object) => staff.call('POST', '/ops/v1/catalogs', undefined, { raw: JSON.stringify({ catalog, digest: await staff.digest(catalog), reason: 'Published in a test' }) })
type Edit = (c: DesignsCatalog) => void
const next = (edit: Edit = () => {}, catalogId = 'machines.3') => edited(c => { c.catalogId = catalogId; edit(c) })
const upgrade = (c: DesignsCatalog, item: string) => c.upgrades.find(u => u.item === item)!
const design = (c: DesignsCatalog, item: string) => c.designs.find(d => d.item === item)!
const project = (c: DesignsCatalog, feature: string) => c.research.find(p => p.feature === feature)!
const stage = (c: DesignsCatalog, feature: string) => c.stages.find(s => s.feature === feature)!
const part = (c: DesignsCatalog, item: string) => c.parts.find(p => p.item === item)!
const without = <T extends { item?: string; feature?: string }>(list: T[], id: string) => list.filter(x => x.item !== id && x.feature !== id)
/** Entries that no released catalog has, so nothing is known about their meaning. */
const turbine = (changes: object = {}) => ({ ...designs.upgrades[0]!, item: 'turbine', name: 'Turbine', ...changes })
const lattice = (changes: object = {}) => ({ ...designs.designs[0]!, item: 'lattice', name: 'Lattice', ...changes })
const optics = (changes: object = {}) => ({ ...designs.research[0]!, feature: 'optics', name: 'Optics', ...changes })

describe('checking a rule 3 catalog', () => {
  // @spec CAT-PUB-016, CAT-PUB-018, CAT-PUB-028
  test('machines.2 is accepted and served byte for byte', async () => {
    await staff.stage(designs)
    expect(canonical(got(await api('GET', '/v1/catalogs/machines.2'), 200))).toBe(canonical(designs))
  })
  // @spec CAT-PUB-016
  test('a catalog with entries that no earlier one had is accepted', async () => {
    got(await offer(next(c => { c.upgrades.push(turbine()); c.designs.push(lattice()); c.research.push(optics()) })), 201)
  })
  /** The first edit is still allowed, the second is just past the line. */
  type Pair = [string, Edit, Edit, number?]
  async function check(_name: string, allowed: Edit, refused: Edit, code = 422) {
    got(await offer(next(allowed, 'machines.4')), 201)
    got(await offer(next(refused)), code, code === 400 ? 'badInput' : 'illegalAction')
    got(await api('GET', '/v1/catalogs/machines.3'), 404)
  }
  const nothing: Edit = () => {}
  // @spec CAT-PUB-007
  test.each<Pair>([
    ['a design called core', c => c.designs.push(lattice()), c => c.designs.push(lattice({ item: 'core' }))],
    ['a design called clock', c => { c.upgrades.push(turbine()); c.upgrades.shift(); c.designs.push(lattice()) }, c => { c.upgrades.push(turbine()); c.upgrades.shift(); c.designs.push(lattice({ item: 'clock' })) }],
    ['an upgrade called copper', c => { c.designs.shift(); c.upgrades.push(turbine()) }, c => { c.designs.shift(); c.upgrades.push(turbine({ item: 'copper' })) }],
    ['a design called parallelism', c => { c.research.shift(); c.designs.push(lattice()) }, c => { c.research.shift(); c.designs.push(lattice({ item: 'parallelism' })) }],
    ['a project called fabric', c => { c.designs.pop(); c.research.push(optics()) }, c => { c.designs.pop(); c.research.push(optics({ feature: 'fabric' })) }],
    ['a design called supercomputer', c => { c.stages.pop(); c.designs.push(lattice()) }, c => { c.stages.pop(); c.designs.push(lattice({ item: 'supercomputer' })) }],
    ['a design called overclock', c => c.designs.push(lattice()), c => c.designs.push(lattice({ item: 'overclock' }))],
    ['copper wiring that raises memory', c => { design(c, 'copper').bonus = 1 * 30_000 }, c => { design(c, 'copper').raises = 'memory' }],
    ['a clock that raises memory', c => { upgrade(c, 'clock').bonus = 2000 }, c => { upgrade(c, 'clock').raises = 'memory' }],
    ['coolers that strengthen Overclock', c => { upgrade(c, 'cooler').bonus = 1000 }, c => { upgrade(c, 'cooler').raises = 'overclock' }],
    ['capacitors that strengthen Overclock', c => { upgrade(c, 'capacitor').bonus = 60 }, c => { upgrade(c, 'capacitor').raises = 'overclock' }],
    ['a low-power design that raises production', c => { project(c, 'lowPower').bonusBps = 3000 }, c => { project(c, 'lowPower').raises = 'production' }]
  ])('a known ID keeps its meaning: %s is refused', check)
  // @spec CAT-PUB-007
  test.each(['upgrades', 'designs', 'research'] as const)('no known ID among the %s may change its effect', async list => {
    for (let i = 0; i < designs[list].length; i++)
      got(await offer(next(c => { const x = c[list][i]!; x.raises = x.raises === 'core' ? 'memory' : 'core' })), 422, 'illegalAction')
    got(await offer(next()), 201)
  })
  // @spec CAT-PUB-007
  test('the ID of a design cannot return as something else under rule 2', async () => {
    const named = (item: string) => ({ ...machines, catalogId: 'machines.9', upgrades: [...machines.upgrades, { ...machines.upgrades[0]!, item }] })
    got(await offer(named('copper')), 422, 'illegalAction')
    got(await offer(named('turbine')), 201)
  })
  // Pins: every rule that keeps a stage or a purchase from being worthless holds for designs too (content, Catalog lifecycle).
  // @spec CAT-PUB-016
  test.each<Pair>([
    ['a part of an unknown stage', c => { part(c, 'supply').from = 'adder' }, c => { part(c, 'supply').from = 'atlantis' }],
    ['a core of an unknown stage', nothing, c => { part(c, 'core').from = 'atlantis' }],
    ['an upgrade of an unknown stage', c => { upgrade(c, 'clock').from = 'adder' }, c => { upgrade(c, 'clock').from = 'atlantis' }],
    ['a design of an unknown stage', c => { design(c, 'copper').from = 'adder' }, c => { design(c, 'copper').from = 'atlantis' }],
    ['a design behind a project', c => { design(c, 'copper').from = 'logicGate' }, c => { design(c, 'copper').from = 'parallelism' }],
    ['a project of an unknown stage', c => { project(c, 'cooling').from = 'adder' }, c => { project(c, 'cooling').from = 'atlantis' }],
    ['plans of an unknown stage', c => { c.planFrom = 'adder' }, c => { c.planFrom = 'atlantis' }],
    ['a stage that slows the player down', c => { stage(c, 'processor').prices = 100 }, c => { stage(c, 'processor').prices = 101 }],
    ['one part twice', nothing, c => { c.parts[1]!.item = 'core' }],
    ['a stage without speed', c => { stage(c, 'processor').speed = 80 }, c => { stage(c, 'processor').speed = 0 }, 400],
    ['a stage with half a price', c => { stage(c, 'processor').prices = 2 }, c => { stage(c, 'processor').prices = 1.5 }, 400],
    ['power from the start', nothing, c => { delete part(c, 'supply').from }],
    ['an upgrade for power before power', c => { upgrade(c, 'regulator').from = 'adder' }, c => { upgrade(c, 'regulator').from = 'register' }],
    ['a project for power before power', c => { project(c, 'lowPower').from = 'adder' }, c => { project(c, 'lowPower').from = 'register' }],
    ['a design for power before power', c => c.designs.push(lattice({ raises: 'supply', from: 'adder' })), c => c.designs.push(lattice({ raises: 'supply', from: 'register' }))],
    ['a design for power from the start', c => c.designs.push(lattice({ raises: 'supply', from: 'adder' })), c => c.designs.push(lattice({ raises: 'supply' }))],
    ['an upgrade too small to see', c => { upgrade(c, 'clock').bonus = 2 }, c => { upgrade(c, 'clock').bonus = 1 }],
    ['a design too small to see', c => { design(c, 'copper').bonus = 2 }, c => { design(c, 'copper').bonus = 1 }],
    ['a project too small to see', c => { project(c, 'lowPower').bonusBps = 2 }, c => { project(c, 'lowPower').bonusBps = 1 }],
    ['a longer Overclock without one more second', c => { design(c, 'trench').bonus = 1000 }, c => { design(c, 'trench').bonus = 999 }]
  ])('%s is refused', check)
  // @spec CAT-PUB-017
  test.each<Pair>([
    ['two upgrades', c => c.upgrades.push(turbine()), c => c.upgrades.push(turbine(), turbine())],
    ['two designs', c => c.designs.push(lattice()), c => c.designs.push(lattice(), lattice())],
    ['two projects', c => c.research.push(optics()), c => c.research.push(optics(), optics())],
    ['an upgrade and a design', c => { c.upgrades.push(turbine()); c.designs.push(lattice()) }, c => { c.upgrades.push(turbine()); c.designs.push(lattice({ item: 'turbine' })) }],
    ['a design and a project', c => { c.designs.push(lattice()); c.research.push(optics()) }, c => { c.designs.push(lattice()); c.research.push(optics({ feature: 'lattice' })) }],
    ['an upgrade and a project', c => { c.upgrades.push(turbine()); c.research.push(optics()) }, c => { c.upgrades.push(turbine()); c.research.push(optics({ feature: 'turbine' })) }],
    ['a design and a stage', c => c.stages.push({ feature: 'dataCenter', operations: `1${'0'.repeat(50)}`, speed: 2, prices: 2 }), c => { c.stages.push({ feature: 'lattice', operations: `1${'0'.repeat(50)}`, speed: 2, prices: 2 }); c.designs.push(lattice()) }]
  ])('one ID for %s is refused', check)
  // @spec CAT-PUB-018
  test.each<Pair>([
    ['a price that does not grow', c => { upgrade(c, 'clock').growth = 11 }, c => { upgrade(c, 'clock').growth = 10 }, 400],
    ['an upgrade with too many levels', c => { upgrade(c, 'clock').limit = 1000 }, c => { upgrade(c, 'clock').limit = 1001 }],
    ['an upgrade without a name', c => { upgrade(c, 'clock').name = 'C' }, c => { upgrade(c, 'clock').name = '' }, 400],
    ['a design with a long name', c => { design(c, 'copper').name = 'C'.repeat(40) }, c => { design(c, 'copper').name = 'C'.repeat(41) }, 400],
    ['a project with a long name', c => { project(c, 'cooling').name = 'C'.repeat(40) }, c => { project(c, 'cooling').name = 'C'.repeat(41) }, 400],
    ['an upgrade name on two lines', c => { upgrade(c, 'clock').name = 'Überspannung (3×), 50 %' }, c => { upgrade(c, 'clock').name = 'Clock\nspeed' }],
    ['a design name with a hidden character', c => { design(c, 'copper').name = 'Copper-wiring' }, c => { design(c, 'copper').name = 'Copper\u0000wiring' }],
    ['a project name that turns the text around', nothing, c => { project(c, 'cooling').name = 'Cooling \u202Etheory' }],
    ['the same milestone twice', c => c.milestones.splice(0, 1, 26), c => c.milestones.splice(1, 1, 25)],
    ['milestones out of order', c => c.milestones.splice(0, 1, 99), c => c.milestones.splice(0, 1, 101)]
  ])('%s is refused', check)
  // @spec CAT-PUB-028
  test.each<Pair>(designs.parts.map(({ item }): Pair => [item, c => { part(c, item).limit = 10 ** 9; c.milestones.push(10 ** 9) }, c => { part(c, item).limit = 10 ** 9; c.milestones.push(10 ** 9 + 1) }]))('a milestone that %s can never reach is refused', check)
  // @spec CAT-PUB-019
  test.each<Pair>([
    ['power before there is power', c => { design(c, 'carry').needs = [{ item: 'supply', count: 5 }] }, c => { design(c, 'trench').needs = [{ item: 'supply', count: 5 }] }],
    ['power from the start', c => { design(c, 'copper').needs = [{ item: 'memory', count: 5 }] }, c => { design(c, 'copper').needs.push({ item: 'supply', count: 1 }) }],
    ['more than anyone can own', c => { design(c, 'copper').needs[0]!.count = 10 ** 12 }, c => { design(c, 'copper').needs[0]!.count = 10 ** 12 + 1 }],
    ['more of one part than its lower limit', c => { part(c, 'memory').limit = 100_000_000 }, c => { part(c, 'memory').limit = 99_999_999 }]
  ])('a design that needs %s is refused', check)
  // @spec CAT-PUB-020
  test.each<Pair>([
    ['fewer than one step', c => { design(c, 'grid').grows!.every = 100_000 }, c => { design(c, 'grid').grows!.every = 100_001 }],
    ['a part that it does not need', c => { design(c, 'bus').needs = [{ item: 'memory', count: 2 }]; design(c, 'bus').grows!.every = 2 }, c => { design(c, 'bus').needs = [{ item: 'core', count: 20 }]; design(c, 'bus').grows!.every = 2 }],
    ['two finished projects', nothing, c => { design(c, 'knowledge').grows!.every = 2 }]
  ])('a growing design that starts with %s is refused', check)
  // @spec CAT-PUB-021
  test.each<Pair>([
    ['a project for prices', c => { project(c, 'lithography').bonusBps = 899 }, c => { project(c, 'lithography').bonusBps = 900 }],
    ['a project for research time', c => c.research.push(optics({ raises: 'researchTime', bonusBps: 899, limit: 10 })), c => c.research.push(optics({ raises: 'researchTime', bonusBps: 500, limit: 18 }))],
    ['an upgrade for prices', c => c.upgrades.push(turbine({ raises: 'partPrices', bonus: 60, limit: 149 })), c => c.upgrades.push(turbine({ raises: 'partPrices', bonus: 60, limit: 150 }))],
    ['an upgrade for research time', c => c.upgrades.push(turbine({ raises: 'researchTime', bonus: 8999, limit: 1 })), c => c.upgrades.push(turbine({ raises: 'researchTime', bonus: 9000, limit: 1 }))],
    ['a design for prices', c => { design(c, 'batch').bonus = 8999 }, c => { design(c, 'batch').bonus = 9000 }],
    ['a design for research time', c => { design(c, 'scheduler').bonus = 8999 }, c => { design(c, 'scheduler').bonus = 9000 }],
    ['a growing design for prices', c => c.designs.push(lattice({ raises: 'partPrices', bonus: 100, grows: { with: 'core', every: 1, most: 8999 } })), c => c.designs.push(lattice({ raises: 'partPrices', bonus: 100, grows: { with: 'core', every: 1, most: 9000 } }))],
    ['a growing design without a highest value', c => c.designs.push(lattice({ raises: 'production', bonus: 100, grows: { with: 'core', every: 1 } })), c => c.designs.push(lattice({ raises: 'partPrices', bonus: 100, grows: { with: 'core', every: 1 } }))]
  ])('%s that could take off nine tenths is refused', check)
  // @spec CAT-PUB-022
  test.each<Pair>([
    ['an upgrade', c => c.designs.push(lattice({ raises: 'levels', bonus: 500 })), c => c.upgrades.push(turbine({ raises: 'levels' })), 400],
    ['a project', nothing, c => c.research.push(optics({ raises: 'levels' })), 400]
  ])('%s that raises levels is refused', check)
})

describe('replacing a catalog by one of rule 3', () => {
  /** Stages a catalog that is fine by itself and tries to activate it. */
  const activate = async (catalog: DesignsCatalog) => { await staff.stage(catalog); return staff.call('POST', '/ops/v1/policies', await staff.policy('activate', catalog.catalogId)) }
  async function setBack(before: string, catalog: DesignsCatalog) {
    const r = await activate(catalog)
    got(r, 409, 'conflict')
    expect(r.body.details?.reason ?? r.body.reason, JSON.stringify(r.body)).toBe('setsBack')
    expect(await live()).toBe(before)
  }
  /** What any catalog with parts and Overclock must keep. */
  const slower: [string, Edit][] = [
    ['a slower core', c => { part(c, 'core').rate = 4 }], ['slower memory', c => { part(c, 'memory').rate = 4 }], ['a weaker supply', c => { part(c, 'supply').rate = 4 }],
    ['less time away', c => { c.awaySeconds = 7199 }], ['a shorter Overclock', c => { c.boost.duration = 9 }], ['less from Overclock', c => { c.boost.opsFactor = 2 }], ['fewer Cycles from Overclock', c => { c.boost.cyclesFactor = 1 }]
  ]
  const missing: [string, Edit][] = [
    ['an upgrade', c => { c.upgrades = without(c.upgrades, 'clock') }], ['the coolers', c => { c.upgrades = without(c.upgrades, 'cooler') }],
    ['a project', c => { c.research = without(c.research, 'pipelining') }], ['a stage', c => { c.stages = without(c.stages, 'supercomputer') }]
  ]
  const weaker: [string, Edit][] = [
    ['one milestone fewer', c => { c.milestones.pop() }], ['the first milestone gone', c => { c.milestones.shift() }], ['a milestone at a higher number', c => { c.milestones[0] = 26 }], ['the last milestone at a higher number', c => { c.milestones[8] = 5_000_001 }],
    ['smaller steps', c => { design(c, 'bus').bonus = 99 }], ['a lower highest value', c => { design(c, 'bus').grows!.most = 19_999 }], ['steps further apart', c => { design(c, 'bus').grows!.every = 2 }],
    ['larger steps that come later', c => { Object.assign(design(c, 'grid'), { bonus: 300, grows: { with: 'core', every: 20_000, most: 20_000 } }) }],
    ['larger steps up to a lower value', c => { Object.assign(design(c, 'ground'), { bonus: 100, grows: { with: 'supply', every: 1, most: 15_000 } }) }],
    ['a first highest value', c => { design(c, 'knowledge').grows!.most = 1_000_000 }],
    ['a smaller discount for each level', c => { Object.assign(project(c, 'lithography'), { bonusBps: 499, limit: 18 }) }]
  ]
  const gone: [string, Edit][] = [['a design', c => { c.designs = without(c.designs, 'copper') }], ['a project of rule 3', c => { c.research = without(c.research, 'cooling') }], ['an upgrade of rule 3', c => { c.upgrades = without(c.upgrades, 'hotswap') }]]

  describe('from rule 2', () => {
    beforeEach(async () => { await staff.publish(machines) })
    // @spec CAT-PUB-023, CAT-PUB-026
    test('machines.2 can go live', async () => { await staff.publish(designs); expect(await live()).toBe('machines.2') })
    // @spec CAT-PUB-023
    test.each(slower)('%s would set machines back, so it cannot go live', async (_name, edit) => setBack('machines.1', next(edit, 'machines.2')))
    // @spec CAT-PUB-026
    test.each(missing)('%s that players may own cannot disappear', async (_name, edit) => setBack('machines.1', next(edit, 'machines.2')))
  })
  // Pins: the effects of rule 2 have other names in rule 3 (economy, Entering from earlier rules).
  // @spec CAT-PUB-029
  test('an upgrade or project of rule 2 keeps its effect under rule 3', async () => {
    await staff.publish({ ...machines, upgrades: [...machines.upgrades, { ...machines.upgrades[5]!, item: 'turbine' }], research: [...machines.research, { ...machines.research[1]!, feature: 'optics' }] })
    const c = (id: string, turbines: string, projects: string) => next(c => { c.upgrades.push(turbine({ raises: turbines, bonus: 60, limit: 60 })); c.research.push(optics({ raises: projects, from: 'computer' })) }, id)
    await setBack('machines.1', c('machines.2', 'overclock', 'supply')) // It was a longer Overclock, not a stronger one.
    await setBack('machines.1', c('machines.3', 'overclockSeconds', 'production'))
    got(await activate(c('machines.4', 'overclockSeconds', 'supply')), 201)
  })
  describe('from rule 3', () => {
    beforeEach(async () => { await staff.publish(designs) })
    // @spec CAT-PUB-023
    test.each(slower)('%s would set machines back, so it cannot go live', async (_name, edit) => setBack('machines.2', next(edit)))
    // @spec CAT-PUB-024, CAT-PUB-025, CAT-PUB-030
    test.each(weaker)('%s would set machines back, so it cannot go live', async (_name, edit) => setBack('machines.2', next(edit)))
    // @spec CAT-PUB-026
    test.each([...missing, ...gone])('%s that players may own cannot disappear', async (_name, edit) => setBack('machines.2', next(edit)))
    // Pins: a save keeps what it has, so these numbers may go either way (content, Catalog lifecycle).
    // @spec CAT-PUB-027
    test.each<[string, Edit]>([
      ['weaker upgrades, designs and projects', c => { upgrade(c, 'clock').bonus = 500; design(c, 'copper').bonus = 15_000; design(c, 'batch').bonus = 5000; project(c, 'parallelism').bonusBps = 400 }],
      ['stronger ones', c => { upgrade(c, 'clock').bonus = 1500; design(c, 'copper').bonus = 30_000; design(c, 'batch').bonus = 7000; project(c, 'parallelism').bonusBps = 600; project(c, 'lithography').bonusBps = 600 }],
      ['other prices and growths', c => { part(c, 'core').baseCost = '50'; upgrade(c, 'clock').baseCost = '900'; upgrade(c, 'cache').growth = 25; upgrade(c, 'voltage').growth = 12; design(c, 'copper').baseCost = '1500'; Object.assign(project(c, 'cooling'), { baseCost: '400000', costPower: 1 }) }],
      ['lower and higher limits', c => { upgrade(c, 'clock').limit = 100; upgrade(c, 'cooler').limit = 30; project(c, 'lithography').limit = 5; part(c, 'core').limit = 10 ** 9 }],
      ['other goals', c => { stage(c, 'adder').operations = '7000000'; stage(c, 'server').operations = `7${'0'.repeat(26)}` }],
      ['other names and needs', c => { upgrade(c, 'clock').name = 'Clock rate'; design(c, 'copper').needs = [{ item: 'core', count: 6 }]; design(c, 'refresh').needs = [{ item: 'memory', count: 3 }] }],
      ['new entries', c => { c.upgrades.push(turbine()); c.designs.unshift(lattice()); c.research.push(optics()); c.stages.push({ feature: 'dataCenter', operations: `1${'0'.repeat(50)}`, speed: 100, prices: 80 }) }]
    ])('%s can go live', async (_name, edit) => { await staff.publish(next(edit)); expect(await live()).toBe('machines.3') })
    // @spec CAT-PUB-023, CAT-PUB-024, CAT-PUB-025
    test('faster parts, earlier milestones and stronger growth can go live', async () => {
      await staff.publish(next(c => {
        part(c, 'core').rate = 6; c.awaySeconds = 7300; c.boost = { duration: 11, cooldown: 130, cyclesFactor: 3, opsFactor: 4 }
        c.milestones = [20, 100, 400, ...c.milestones.slice(3), 10 ** 7]
        design(c, 'bus').bonus = 101; delete design(c, 'ground').grows!.most; design(c, 'grid').grows!.every = 9999
      }))
      expect(await live()).toBe('machines.3')
    })
  })
  // @spec CAT-PUB-029, CAT-PUB-030
  test.each<[string, Edit, Edit]>([
    ['an upgrade with a smaller discount for each level', c => c.upgrades.push(turbine({ raises: 'partPrices', bonus: 200, limit: 10 })), c => c.upgrades.push(turbine({ raises: 'partPrices', bonus: 199, limit: 10 }))],
    ['a project that shortens research less', c => c.research.push(optics({ raises: 'researchTime', bonusBps: 200, limit: 10 })), c => c.research.push(optics({ raises: 'researchTime', bonusBps: 199, limit: 10 }))],
    ['an upgrade with another effect', c => c.upgrades.push(turbine()), c => c.upgrades.push(turbine({ raises: 'memory' }))],
    ['a design with another effect', c => c.designs.push(lattice()), c => c.designs.push(lattice({ raises: 'memory' }))],
    ['a project with another effect', c => c.research.push(optics()), c => c.research.push(optics({ raises: 'cycles' }))],
    ['a design that grows with something else', c => c.designs.push(lattice({ grows: { with: 'core', every: 1 } })), c => c.designs.push(lattice({ needs: [{ item: 'memory', count: 4 }], grows: { with: 'memory', every: 1 } }))],
    ['a design that starts to grow', c => c.designs.push(lattice()), c => c.designs.push(lattice({ grows: { with: 'core', every: 1 } }))],
    ['a design that stops growing', c => c.designs.push(lattice({ bonus: 100, grows: { with: 'core', every: 1 } })), c => c.designs.push(lattice({ bonus: 1_000_000 }))]
  ])('%s cannot go live', async (_name, before, after) => {
    await staff.publish(next(before, 'machines.2'))
    await setBack('machines.2', next(after))
    got(await activate(next(before, 'machines.4')), 201)
  })
  // Pins: after a rollback some saves are still on the catalog that was withdrawn (content, Catalog lifecycle).
  // @spec CAT-PUB-023, CAT-PUB-024, CAT-PUB-025, CAT-PUB-026, CAT-PUB-029, CAT-PUB-030
  test.each<[string, Edit]>([
    slower[0]!, slower[3]!, weaker[0]!, weaker[4]!, weaker.at(-1)!, gone[0]!, ['a turbine with another effect', c => { upgrade(c, 'turbine').raises = 'memory' }]
  ])('a withdrawn catalog still counts: %s cannot go live', async (_name, edit) => {
    // The withdrawn one is better than the active one in every way that matters here.
    const better: Edit = c => { c.parts[0]!.rate = 6; c.awaySeconds = 8000; c.upgrades.push(turbine()) }
    await staff.publish(machines)
    await staff.publish(next(better, 'machines.2'))
    await staff.apply('/ops/v1/policies', await staff.policy('rollback', 'machines.1'))
    expect(await live()).toBe('machines.1')
    await setBack('machines.1', next(c => { better(c); edit(c) }))
    got(await activate(next(better, 'machines.4')), 201)
  })
})

/** Late in the game with the quick catalog: every stage but the last, every part and enough Cycles for anything. */
const opening: Parameters<typeof story>[2][] = [[1500, get('core', 5)], [0, get('memory', 5)], [0, get('supply', 5)], [200]]

describe('playing rule 3 on the server', () => {
  // @spec CAT-DIST-009
  test('a new save starts on machines.2 once it is active', async () => {
    await staff.stage(designs)
    const start = () => api('POST', '/v1/guests', { ip: uid('ip'), body: { deviceName: 'Phone', registrationSecret: 'c'.repeat(43), catalogId: 'machines.2' } })
    got(await start(), 409, 'unsupportedVersion')
    await staff.apply('/ops/v1/policies', await staff.policy('activate', 'machines.2'))
    got(await start(), 201)
  })
  // @spec MCH-RUN-002, MCH-RUN-009
  test('the server confirms a history with every kind of decision, and refuses a design at a wrong price', async () => {
    await staff.publish(quick)
    const d = await Device.guest({ catalogId: 'machines.2' })
    const all = story<DesignsState>(quick, undefined, ...opening, [1, get('copper')], [1, get('bus')], [1, get('clock', 3)], [1, get('cooler', 2)], [1, study('cooling')], [1, { kind: 'overclock' }], [1, get('voltage', 2)], [1, get('scheduler')], [1, planOn(['parallelism'], '500').action], [50, { kind: 'planOff' }], [400])
    const wrong = all.events.map(e => 'item' in e.action && e.action.item === 'copper' ? { ...e, action: { ...e.action, quotedCost: '199' } } : e) as Event[]
    clock.advance(4000)
    got(await d.send(wrong), 422, 'illegalAction')
    const o = await d.upload(all.events)
    expect(o).toMatchObject({ status: 'committed', head: { catalog: { catalogId: 'machines.2' } } })
    expect(o.head.state).toEqual(all.state)
    expect(o.head.state).toMatchObject({ designs: [{ item: 'copper', bonus: 20_000 }, { item: 'bus', bonus: 100 }, { item: 'scheduler', bonus: 3000 }], research: [{ feature: 'parallelism' }, { feature: 'cooling' }].slice(1) })
    const design = all.events.find(e => 'item' in e.action && e.action.item === 'copper')!
    expect(got(await d.call('GET', `/v1/decisions/${design.eventId}`), 200)).toMatchObject({ status: 'accepted', price: '200' })
  })
})

describe('moving a save to rule 3', () => {
  // Pins: a version 2 state enters rule 3 in one step without elapsed time (economy, Entering from earlier rules).
  // @spec CAT-MIG-001, CAT-MIG-004, MCH-MIG-001, MCH-MIG-002
  test('a save of machines.1 keeps everything it has and takes no time', async () => {
    await staff.publish(machines)
    const d = await Device.guest({ catalogId: 'machines.1' }), far = 1_100_000
    const before = await d.play(...story(machines, undefined, [far, get('core', 3)], [5, get('clock', 2)], [5, get('cooler', 2)], [5, study('parallelism')], [5, { kind: 'overclock' }]).events, planOn(['parallelism'], '1', 1))
    const { plan, ...kept } = before.state
    expect(before.state).toMatchObject({ coolers: 2, boost: { opsFactor: 3 }, job: { feature: 'parallelism' }, plan: { order: ['parallelism'] } })
    await staff.publish(designs)
    const after = await migrate(d, 'machines.2')
    expect(after).toMatchObject({ catalog: { catalogId: 'machines.2' }, anchor: before.anchor, position: { generation: 1, revision: before.position.revision + 1 } })
    expect(after.state).toEqual(worth3([], kept))
    expect(after.state).toMatchObject({ stateVersion: 3, tick: before.state.tick, cycles: before.state.cycles, operations: before.state.operations, speed: before.state.speed, cores: 4, designs: [], boost: { opsBps: 30_000 }, job: before.state.job })
    expect(after.state.upgrades).toContainEqual({ item: 'cooler', level: 2, bonus: 1800 })
    expect(after.state).not.toHaveProperty('plan')
    expect((await d.play(wait(10))).state).toEqual(worth3([wait(10)], after.state))
  })
  // @spec CAT-MIG-001, CAT-MIG-006
  test('a save of foundation.1 moves straight to machines.2', async () => {
    const d = await Device.guest(), before = await d.play(active(126_000), buy('memory', '30'), research('200', 100), repeatOn('2000')), { repeatCeiling, ...kept } = before.state
    expect(repeatCeiling).toBe('2000')
    await staff.publish(machines)
    await staff.publish(designs)
    const after = await migrate(d, 'machines.2')
    expect(after.state).toEqual(worth3([], kept))
    expect(after.state).toMatchObject({ stateVersion: 3, memory: 2, job: { feature: 'parallelism', level: 1 } })
  })
  // @spec CAT-MIG-017, CAT-MIG-018, CAT-MIG-004
  test('the next rule 3 catalog keeps speed, prices and designs, and stops the plan', async () => {
    await staff.publish(designs)
    const d = await Device.guest({ catalogId: 'machines.2' })
    const before = await d.play(...story<DesignsState>(designs, undefined, [3000, get('core', 3)], [1, get('memory', 4)], [1, get('copper')], [1, get('clock')]).events, planOn(['parallelism'], '100000', 10)), { plan, ...kept } = before.state
    expect(plan).toEqual({ order: ['parallelism'], ceiling: '100000' })
    const catalog = next(c => { upgrade(c, 'clock').bonus = 500; design(c, 'copper').bonus = 25_000; Object.assign(stage(c, 'register'), { speed: 20, prices: 20 }); Object.assign(stage(c, 'adder'), { speed: 300, prices: 200, operations: '3000000' }) })
    await staff.publish(catalog)
    const after = await migrate(d, 'machines.3')
    expect(after.state).toEqual({ ...kept, designs: [{ item: 'copper', bonus: 25_000 }] }) // What became stronger is raised, what became weaker stays.
    expect(after.state).toMatchObject({ speed: '10', priceLevel: '8', upgrades: [{ item: 'clock', level: 1, bonus: 1000 }] })
    const later = await d.play(wait(13_000))
    expect(later.state).toMatchObject({ speed: '3000', priceLevel: '1600' })
    expect(later.state).toEqual(worth3([wait(13_000)], after.state, catalog))
  })
  // @spec CAT-MIG-012, CAT-ACT-004, CAT-PUB-005
  test('a save on rule 3 never goes back to rule 2', async () => {
    await staff.publish(machines)
    const d = await Device.guest({ catalogId: 'machines.1' })
    await d.play(wait(5))
    await staff.publish(designs)
    const head = await migrate(d, 'machines.2')
    await staff.apply('/ops/v1/policies', await staff.policy('rollback', 'machines.1'))
    got(await moved(d, 'machines.1'), 409, 'unsupportedVersion')
    expect((await d.sync()).head).toEqual(head)
    expect((await d.play(wait(5))).state).toEqual(worth3([wait(5)], head.state)) // It still plays and syncs.
  })
})

describe('two devices under rule 3', () => {
  /** Both devices play from one save. The iPad's version arrives second. */
  async function diverge(phone: (s: DesignsState) => Event[], ipad: (s: DesignsState) => Event[], start: Parameters<typeof story>[2][] = opening) {
    await staff.publish(quick)
    const p = await pair({ catalogId: 'machines.2', play: story<DesignsState>(quick, undefined, ...start).events }), base: DesignsState = p.phone.head.state
    clock.advance(5000)
    expect((await p.phone.upload(phone(base))).status).toBe('committed')
    return { ...p, base, outcome: await p.ipad.upload(ipad(base)) }
  }
  type Steps = Parameters<typeof story>[2][]
  const on = (...steps: Steps) => (base: DesignsState) => story(quick, base, ...steps).events
  /** What both versions together are worth, told as one history. */
  const both = (base: DesignsState, ...steps: Steps) => story(quick, base, ...steps).state
  /** The combined save is worth the same as that history, whose decisions have other IDs. */
  const combined = (outcome: any, all: DesignsState) => {
    const nameless = ({ boost, job, ...s }: any) => ({ ...s, ...(boost ? { boost: { ...boost, startId: '' } } : {}), ...(job ? { job: { ...job, startId: '' } } : {}) })
    expect(outcome.status).toBe('committed')
    expect(nameless(outcome.head.state)).toEqual(nameless(all))
  }
  // @spec MCH-MERGE-001, MCH-MERGE-002
  test('different designs and levels from both devices are combined', async () => {
    const { outcome, base } = await diverge(on([5, get('copper')], [10, get('clock', 2)]), on([7, get('bus')], [9, get('refresh')], [4]))
    const all = both(base, [5, get('copper')], [2, get('bus')], [8, get('clock', 2)], [1, get('refresh')], [4])
    expect(all.designs.map(d => d.item)).toEqual(['copper', 'refresh', 'bus'])
    combined(outcome, all)
  })
  // Pins: a purchase acts at once on a running Overclock (economy, Overclock).
  // @spec MCH-MERGE-009
  test.each<[string, string]>([['stronger', 'heatsink'], ['stronger by levels', 'voltage'], ['longer', 'trench'], ['longer by seconds', 'capacitor']])('an Overclock that the other device made %s is not a conflict', async (_name, item) => {
    const { outcome, base } = await diverge(on([5, { kind: 'overclock' }], [6]), on([8, get(item)], [3]))
    const alone = both(base, [5, { kind: 'overclock' }], [6]).boost!, all = both(base, [5, { kind: 'overclock' }], [3, get(item)], [3])
    expect(all.boost).not.toEqual(alone)
    expect(all.boost!.endTick >= alone.endTick && all.boost!.opsBps >= alone.opsBps).toBe(true)
    combined(outcome, all)
  })
  // @spec MCH-MERGE-003, MCH-MERGE-009
  test('an Overclock that one device saw end can still run in the combined save', async () => {
    const { outcome, base } = await diverge(on([5, { kind: 'overclock' }], [15]), on([3, get('trench')], [17]))
    expect(both(base, [5, { kind: 'overclock' }], [15])).not.toHaveProperty('boost')
    const all = both(base, [3, get('trench')], [2, { kind: 'overclock' }], [15])
    expect(all.boost!.endTick).toBe(base.tick + 5 + 20)
    combined(outcome, all)
  })
  // Pins: a purchase acts at once on the running project (economy, Research).
  // @spec MCH-MERGE-009
  test.each([['still runs', 400], ['ends only in the combined save', 1150], ['ended on its own device', 1500]] as const)('a project that the other device made shorter is not a conflict: it %s', async (_name, time) => {
    const { outcome, base } = await diverge(on([5, study('pipelining')], [time]), on([105, get('scheduler')], [10]))
    const all = both(base, [5, study('pipelining')], [100, get('scheduler')], [time - 100])
    if (time === 400) expect(all.job!.dueTick).toBe(base.tick + 105 + 770) // 1,100 seconds were left, and 30% come off.
    else expect(all.research).toEqual([{ feature: 'pipelining', level: 1, bonusBps: 600 }])
    expect(both(base, [5, study('pipelining')], [time]).research).toHaveLength(time === 1500 ? 1 : 0)
    combined(outcome, all)
  })
  // @spec MCH-MERGE-010
  test('the same design bought on both devices is never combined, and either version can be kept', async () => {
    const { outcome, ipad, base } = await diverge(on([5, get('copper')], [5]), on([8, get('copper')], [40]))
    expect(outcome.status).toBe('review')
    const c = await ipad.conflict(outcome.conflictId)
    expect(await ipad.finish(await ipad.resolve(c, 'proposed'))).toMatchObject({ status: 'succeeded' })
    expect((await ipad.sync()).head.state).toEqual(both(base, [8, get('copper')], [40]))
  })
  // Pins: a discount changes the price of a later purchase, and no purchase is charged at another price (machine, Combining two versions).
  // @spec MCH-MERGE-002, MCH-MERGE-004
  test('a discount bought before the purchase of the other device asks the player', async () => {
    const { outcome } = await diverge(on([5, get('batch')]), on([9, get('core', 3)]))
    expect(outcome.status).toBe('review')
  })
  // @spec MCH-MERGE-002
  test('a discount bought after the purchase of the other device is not a conflict', async () => {
    const { outcome, base } = await diverge(on([9, get('batch')]), on([5, get('core', 3)], [6]))
    combined(outcome, both(base, [5, get('core', 3)], [4, get('batch')], [2]))
  })
  // @spec MCH-MERGE-002, MCH-MERGE-004
  test('a plan that would start another project in the combined save asks the player', async () => {
    const { outcome } = await diverge(on([5, planOn(['pipelining'], '10000').action], [3000]), on([3, get('scheduler')], [2]))
    expect(outcome.status).toBe('review') // Alone it was in the second project, together in the third.
  })
  // @spec MCH-MERGE-002, MCH-MERGE-009
  test('a plan that starts the same projects sooner is not a conflict', async () => {
    const plan = planOn(['pipelining'], '10000').action, { outcome, base } = await diverge(on([5, plan], [1300]), on([3, get('scheduler')], [2])), all = both(base, [3, get('scheduler')], [2, plan], [1300])
    expect(all.job).toMatchObject({ startId: 'repeat.pipelining.2', dueTick: base.tick + 6 + 840 + 1680 }) // A plan starts a project at the end of a second.
    combined(outcome, all)
  })
  // Pins: time away can earn more than time in the game, and shared time counts as active (machine, Combining two versions).
  // @spec MCH-MERGE-008, MCH-MERGE-004
  test('a purchase that only the time away could pay for asks the player', async () => {
    const start: Steps = [...opening, [0, get('sleep')], [0, get('core', 12)]], away = (s: DesignsState) => {
      const gone = { ...wait(1000), activity: 'away' as const }, then = worth3([gone], s, quick), rich = story(quick, then, [0, get('memory', 1)]).state
      let n = 1
      while (true) try { story(quick, then, [0, get('memory', n + 1)]); n++ } catch { break }
      expect(rich.memory).toBe(s.memory + 1)
      return [gone, ...story(quick, then, [0, get('memory', n)]).events]
    }
    const { outcome } = await diverge(on([1000]), away, start)
    expect(outcome.status).toBe('review')
  })
})
