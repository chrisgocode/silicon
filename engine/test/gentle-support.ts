import type { SkillsCatalog } from '../src/index'
import { edited, skillOf } from './skills-support'

const e = (lead: number, zeros: number) => `${lead}${'0'.repeat(zeros)}`
/** The goals of machines.4 that differ from machines.3: each stage and then its further steps. */
const goals: Record<string, string[]> = {
  computer: [e(16, 16), e(35, 19), e(27, 20)], workstation: [e(27, 21), e(32, 25), e(14, 27)],
  server: [e(43, 28), e(68, 39), e(56, 41), e(58, 42), e(35, 43)], supercomputer: [e(12, 44), e(25, 46), e(93, 46), e(27, 47), e(12, 48)]
}
/** The catalog of the design, typed by hand like machines.3. A test compares it with the tables there and with the shipped file. */
export const gentle: SkillsCatalog = edited(c => {
  c.catalogId = 'machines.4'
  c.planSkill = 'labs'
  for (const p of c.parts) p.limit = 10 ** 15
  for (const s of c.stages) if (goals[s.feature]) [s.operations, ...s.steps.map(x => x.operations)].forEach((_, i) => { (i ? s.steps[i - 1]! : s).operations = goals[s.feature]![i]! })
  for (const u of c.upgrades) if (['core', 'memory', 'supply', 'operations', 'cycles'].includes(u.raises)) Object.assign(u, { bonus: ['operations', 'cycles'].includes(u.raises) ? 100 : 200, compounds: true, growth: 13, limit: 1000 })
  for (const [item, bonus] of [['wide', 22_500], ['planes', 27_500], ['masks', 5500], ['notes', 200]] as const) skillOf(item, c).effects[0]!.bonus = bonus
})
