import { describe, expect, test } from 'vitest'
import type { SkillsState } from '../src/index'
import { gentle } from './gentle-support'
import { after, at, attempt, edited, goalOf, knows, learn, planOff, planOn, play, rebuild, rich, wait } from './skills-support'

/** The catalog of machines.3 with the skill for plans that machines.4 has. Without it every machine there can set a plan. */
const c = edited(c => { c.planSkill = 'labs' })
const locked = { result: 'reject', reason: 'locked' }
const s = (changes: Partial<SkillsState> = {}) => ({ ...at('server', { insights: 40, cycles: rich, cores: 500, memory: 500, supplies: 500 }), goal: goalOf('supercomputer', c), rebuild: true, ...changes }) as SkillsState
const plan = { order: ['parallelism'], ceiling: rich }, starts = (state: SkillsState, ...events: Parameters<typeof play>[0]) => play(events, { state, catalog: c }).effects.filter(e => e.kind === 'jobStarted' && e.sourceId.startsWith('repeat.')).map(e => e.targetId)

describe('research plans that need a skill', () => {
  // @spec ECO-PLAN-015
  test('are locked until the skill is learned', () => {
    for (const order of [['parallelism'], ['parallelism', 'cooling']]) {
      expect(attempt([planOn(order, rich)], { state: s(), catalog: c })).toMatchObject(locked)
      expect(attempt([planOn(order, rich)], { state: s({ skills: knows('dense', 'orders') }), catalog: c })).toMatchObject(locked)
      expect(after([learn('labs'), planOn(order, rich)], { state: s(), catalog: c }).plan!.order).toEqual(order)
      expect(attempt([planOn(order, rich)], { state: s() })).toMatchObject({ result: 'complete' })
    }
    // The stage still counts.
    expect(attempt([planOn(['parallelism', 'cooling'], rich)], { state: { ...at('processor', { insights: 40 }), skills: knows('labs') }, catalog: c })).toMatchObject(locked)
    expect(attempt([planOff()], { state: s(), catalog: c })).toMatchObject({ result: 'complete' })
  })
  // @spec ECO-PLAN-017
  test('go on without it if one was set before, and can be changed until they are turned off', () => {
    expect(starts(s({ plan }), wait(5))).not.toEqual([])
    expect(after([planOn(['cooling', 'parallelism'], '7')], { state: s({ plan }), catalog: c }).plan).toEqual({ order: ['cooling', 'parallelism'], ceiling: '7' })
    expect(attempt([planOff(), planOn(['parallelism'], rich)], { state: s({ plan }), catalog: c })).toMatchObject(locked)
  })
  // @spec ECO-PLAN-016, ECO-REB-009
  test('stop when a rebuild drops the skill, and only then', () => {
    const own = s({ plan, skills: knows('labs', 'dense') }), running = after([wait(2)], { state: own, catalog: c }), dropped = after([rebuild(['dense'])], { state: running, catalog: c })
    expect(running.jobs).toHaveLength(1)
    expect(dropped.plan).toBeUndefined()
    expect(dropped.jobs.map(j => j.startId)).toEqual(running.jobs.map(j => j.startId))
    expect(starts(dropped, wait(50_000))).toEqual([])
    expect(after([rebuild(['labs', 'notes'])], { state: running, catalog: c }).plan).toEqual(plan)
    // A plan from before the skill has nothing to lose.
    expect(after([rebuild(['orders'])], { state: s({ plan, skills: knows('dense') }), catalog: c }).plan).toEqual(plan)
  })
  // @spec ECO-PLAN-018
  test('need a skill that the tree has', () => {
    expect(attempt([wait(1)], { catalog: edited(c => { c.planSkill = 'magic' }) })).toEqual({ result: 'fault', cause: 'malformed' })
  })
  test('come with the first skill of Intelligence', () => {
    expect(gentle.planSkill).toBe(gentle.tree.find(b => b.branch === 'intelligence')!.places[0]![0]!.item)
  })
})
