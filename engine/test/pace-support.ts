import { readFileSync, readdirSync } from 'node:fs'
import { URL } from 'node:url'
import { journey, players, simulate, type Journey, type Reached } from '../balance/simulator'
import { createEngine } from '../src/index'
import { designs } from './designs-support'

export const published = (catalogId = 'machines.1') => new Uint8Array(readFileSync(new URL(`../catalogs/${catalogId}.json`, import.meta.url)))
/** The regular player on machines.1, with every choice or without one. */
export const play = (days: number, without?: string): Reached => simulate({ engine: createEngine(), catalog: published(), player: players.regular, days, ...(without ? { without } : {}) })
/** The regular player on machines.2. */
export const play2 = (without?: string): Journey => journey({ engine: createEngine(), catalog: published('machines.2'), player: players.regular, days: 30, ...(without ? { without } : {}) })
/** Every game is the same each time, so the one with every choice is played once per file, by the test that asks first. */
const once = <T>(work: () => T) => { let value: T | undefined; return () => value ??= work() }
export const best = once(() => play(30)), best2 = once(() => play2())

/** Everything a player of machines.2 can leave out. Each game takes seconds, so several files share the list and use several cores. */
const choices = [...designs.upgrades.map(u => u.item), ...designs.designs.map(d => d.item), ...designs.research.map(p => p.feature), 'plan']
const files = readdirSync(new URL('.', import.meta.url)).filter(f => /^pace-choices-\d+\.test\.ts$/.test(f)).length
export const choicesOf = (file: number) => choices.filter((_, i) => i % files === file - 1)
