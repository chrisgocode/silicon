import { readFileSync, readdirSync } from 'node:fs'
import { URL } from 'node:url'
import { journey, players, simulate, type Journey, type Reached, type Setup } from '../balance/simulator'
import { createEngine } from '../src/index'
import { designs } from './designs-support'
import { skills } from './skills-support'

export const published = (catalogId = 'machines.1') => new Uint8Array(readFileSync(new URL(`../catalogs/${catalogId}.json`, import.meta.url)))
/** The regular player on machines.1, with every choice or without one. */
export const play = (days: number, without?: string): Reached => simulate({ engine: createEngine(), catalog: published(), player: players.regular, days, ...(without ? { without } : {}) })
/** The regular player on machines.2. */
export const play2 = (without?: string, more: Partial<Setup> = {}): Journey => journey({ engine: createEngine(), catalog: published('machines.2'), player: players.regular, days: 30, ...(without ? { without } : {}), ...more })
/** The regular player on machines.3. */
export const play3 = (more: Partial<Setup> = {}): Journey => journey({ engine: createEngine(), catalog: published('machines.3'), player: players.regular, days: 30, ...more })
/** Every game is the same each time, so the one with every choice is played once per file, by the test that asks first. */
const once = <T>(work: () => T) => { let value: T | undefined; return () => value ??= work() }
export const best = once(() => play(30)), best2 = once(() => play2()), best3 = once(() => play3())

/** Everything a player of machines.2 can leave out. Each game takes seconds, so several files share the list and use several cores. */
const choices = [...designs.upgrades.map(u => u.item), ...designs.designs.map(d => d.item), ...designs.research.map(p => p.feature), 'plan']
const files = readdirSync(new URL('.', import.meta.url)).filter(f => /^pace-choices-\d+\.test\.ts$/.test(f)).length
export const choicesOf = (file: number) => choices.filter((_, i) => i % files === file - 1)
/** The same for machines.3, whose skills have files of their own. */
export const choices3Of = (file: number) => [...skills.upgrades.map(u => u.item), ...skills.designs.map(d => d.item), ...skills.research.map(p => p.feature), 'plan'].filter((_, i) => i % files === file - 1)
