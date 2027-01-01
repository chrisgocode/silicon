//! Rule version 4, skills: steps pay Insights, skills cost them, two projects can run at once, the machine acts by itself
//! while the player is away, and a goal that rises moves the machine with it. Everything else is as under rule 3.

use num_bigint::BigUint;

use crate::Fault;
use crate::designs::{self, MOST_UPGRADES, Ratio, name, small};
use crate::history::{Books, Counted, Machine, check_time, play, presence, split, tick, until};
use crate::model::*;

pub type EvaluateSkills<S> = EvaluateInput<SkillsCatalog, S, SkillsMove, SkillsState>;

const ONE: u64 = 10_000;
const MOST_RESERVE: u64 = 9000;
const FIRST_RESERVE: u64 = 5000;
/// The most levels of upgrades that one automatic order buys.
const MOST_ORDERED: usize = 100;

/// Something that Cycles can buy, by its place in the catalog.
#[derive(Clone, Copy, PartialEq)]
enum Item {
    Part(usize),
    Upgrade(usize),
    Design(usize),
}
/// What a player asked for, with every field already checked. Projects and skills are named by their place in the catalog.
enum Action {
    Buy { item: Item, levels: u64, quoted: Option<BigUint> },
    Overclock,
    StartResearch { project: usize, quoted: Option<BigUint> },
    PlanOn { order: Vec<usize>, ceiling: BigUint },
    PlanOff,
    Learn { skill: usize, quoted: Option<u64> },
    Rebuild { skills: Vec<usize>, quoted: Option<u64> },
    SetOrders(Orders),
}
/// `quoted` is true for journal events, which must state the price the player saw. `None` only lets time pass.
// @spec ECO-REB-012, ECO-AUTO-023
fn parse(asked: &SkillsMove, rules: &Rules, quoted: bool) -> Result<Option<Action>, Fault> {
    // What an action uses is taken out, and nothing may be left.
    let mut rest = asked.clone();
    fn all<T: PartialEq>(names: Vec<String>, find: impl Fn(&str) -> Option<T>) -> Result<Vec<T>, Fault> {
        names.iter().try_fold(vec![], |mut found, name| {
            let one = find(name).filter(|x| !found.contains(x)).ok_or(Fault::Malformed)?;
            found.push(one);
            Ok(found)
        })
    }
    let insights = |stated: Option<u64>| if stated.is_some() == quoted && stated.is_none_or(|n| n <= MAX_INTEGER) { Ok(stated) } else { Err(Fault::Malformed) };
    let action = match rest.kind.as_str() {
        "buy" => {
            let item = rest.item.take().and_then(|id| rules.item(&id)).ok_or(Fault::Malformed)?;
            let levels = rest.levels.take().filter(|n| (1..=MAX_INTEGER).contains(n)).ok_or(Fault::Malformed)?;
            Some(Action::Buy { item, levels, quoted: quoted_price(&rest.quoted_cost.take(), quoted)? })
        }
        "startResearch" => {
            let project = rest.item.take().and_then(|id| rules.project(&id)).ok_or(Fault::Malformed)?;
            Some(Action::StartResearch { project, quoted: quoted_price(&rest.quoted_cost.take(), quoted)? })
        }
        "overclock" => Some(Action::Overclock),
        "learn" => {
            let skill = rest.item.take().and_then(|id| rules.skill(&id)).ok_or(Fault::Malformed)?;
            Some(Action::Learn { skill, quoted: insights(rest.quoted_insights.take())? })
        }
        "rebuild" => {
            let skills = all(rest.skills.take().ok_or(Fault::Malformed)?, |id| rules.skill(id))?;
            Some(Action::Rebuild { skills, quoted: insights(rest.quoted_insights.take())? })
        }
        "wait" if quoted => None,
        "planOff" if quoted => Some(Action::PlanOff),
        "planOn" if quoted => {
            let order = all(rest.order.take().filter(|o| !o.is_empty()).ok_or(Fault::Malformed)?, |id| rules.project(id))?;
            Some(Action::PlanOn { order, ceiling: amount(&rest.ceiling.take().ok_or(Fault::Malformed)?)? })
        }
        "setOrders" if quoted => Some(Action::SetOrders(rest.orders.take().filter(|o| o.reserve_bps <= MOST_RESERVE).ok_or(Fault::Malformed)?)),
        _ => return Err(Fault::Malformed),
    };
    let SkillsMove { ceiling: None, item: None, kind: _, levels: None, order: None, orders: None, quoted_cost: None, quoted_insights: None, skills: None } = rest else {
        return Err(Fault::Malformed);
    };
    Ok(action)
}

/// A skill and where it stands in the tree.
struct Place<'a> {
    branch: usize,
    depth: usize,
    rule: &'a SkillRule,
}
/// One step of the list that runs through all stages. A stage is the first of its own steps.
struct Rung<'a> {
    stage: &'a str,
    number: u64,
    goal: BigUint,
    insights: u64,
}
/// The points of an upgrade after so many further levels, or nothing if they pass the largest whole number. A level that
/// compounds multiplies the present factor and drops the fraction of a point, so it always adds at least its own points.
// @spec ECO-COMP-001, ECO-COMP-002, ECO-COMP-003, ECO-COMP-004
pub fn points(bonus: u64, compounds: bool, from: u64, levels: u64) -> Option<u64> {
    if !compounds {
        return bonus.checked_mul(levels)?.checked_add(from).filter(|&n| n <= MAX_INTEGER);
    }
    (0..levels).try_fold(from, |points, _| {
        // Nearly always this fits into 64 bits, where dividing by a constant takes a fraction of the time.
        let factor = match (10_000 + points).checked_mul(10_000 + bonus) {
            Some(product) => product / 10_000,
            None => u64::try_from((10_000 + u128::from(points)) * (10_000 + u128::from(bonus)) / 10_000).ok()?,
        };
        Some(factor - 10_000).filter(|&n| n <= MAX_INTEGER)
    })
}
/// Rules with their amounts parsed once.
struct Rules<'a> {
    catalog: &'a SkillsCatalog,
    /// Base prices in the order of the catalog.
    parts: Vec<BigUint>,
    upgrades: Vec<BigUint>,
    designs: Vec<BigUint>,
    projects: Vec<BigUint>,
    /// Every step with its threshold in milli-Operations.
    ladder: Vec<Rung<'a>>,
    skills: Vec<Place<'a>>,
    /// The first stage that brings a rebuild, which is the one that opens power.
    rebuilds: usize,
}
impl<'a> Rules<'a> {
    fn new(c: &'a SkillsCatalog) -> Result<Self, Fault> {
        if c.rule_version != 4 || c.state_version != 4 {
            return Err(Fault::VersionMismatch);
        }
        let mut skills = vec![];
        for (branch, b) in c.tree.iter().enumerate() {
            for (depth, place) in b.places.iter().enumerate() {
                skills.extend(place.iter().map(|rule| Place { branch, depth, rule }));
            }
        }
        let effects = || skills.iter().flat_map(|k| &k.rule.effects);
        let positive = [c.boost.duration].into_iter()
            .chain(c.milestones.iter().copied())
            .chain(c.parts.iter().flat_map(|p| [p.rate, p.limit]))
            .chain(c.upgrades.iter().flat_map(|u| [u.bonus, u.limit, u.growth.into()]))
            .chain(c.designs.iter().flat_map(|d| [d.bonus, d.grows.as_ref().map_or(1, |g| g.every), d.grows.as_ref().and_then(|g| g.most).unwrap_or(1)]))
            .chain(c.designs.iter().flat_map(|d| d.needs.iter().map(|n| n.count)))
            .chain(c.research.iter().flat_map(|p| [p.bonus_bps, p.limit, p.seconds, p.cost_power.into()]))
            .chain(c.stages.iter().flat_map(|s| [s.speed, s.prices]))
            .chain(skills.iter().map(|k| k.rule.cost))
            .chain(effects().flat_map(|e| [e.bonus, e.grows.as_ref().map_or(1, |g| g.every), e.grows.as_ref().and_then(|g| g.most).unwrap_or(1)]));
        let paid = c.stages.iter().flat_map(|s| [s.insights].into_iter().chain(s.steps.iter().map(|x| x.insights)));
        let others = [c.away_seconds, c.minimum_build, c.boost.cooldown, c.boost.cycles_factor, c.boost.ops_factor].into_iter().chain(paid);
        let steep = c.upgrades.iter().any(|u| u.limit > MOST_UPGRADES || u.growth > 100) || c.research.iter().any(|p| p.cost_power > 3);
        // @spec ECO-COMP-005
        // Seconds and points off cannot multiply each other. An upgrade that adds up leaves the field out.
        let odd = c.upgrades.iter().any(|u| u.compounds == Some(false) || u.compounds.is_some() && matches!(u.raises, Effects::AwaySeconds | Effects::OverclockSeconds | Effects::PartPrices | Effects::ResearchTime));
        let complete = c.parts.len() == 3 && [Part::Core, Part::Memory, Part::Supply].iter().all(|&item| c.parts.iter().any(|p| p.item == item)) && !c.stages.is_empty();
        if positive.into_iter().any(|n| n == 0 || n > MAX_INTEGER) || others.into_iter().any(|n| n > MAX_INTEGER) || steep || odd || !complete || c.plan_skill.as_ref().is_some_and(|id| !skills.iter().any(|k| k.rule.item == *id)) {
            return Err(Fault::Malformed);
        }
        let prices = |all: Vec<&String>| all.into_iter().map(|t| amount(t)).collect::<Result<Vec<_>, _>>();
        amount(&c.start_cycles)?;
        for g in &c.earlier_goals {
            amount(&g.operations)?;
        }
        let mut ladder = vec![];
        for s in &c.stages {
            for (index, (operations, insights)) in [(&s.operations, s.insights)].into_iter().chain(s.steps.iter().map(|x| (&x.operations, x.insights))).enumerate() {
                ladder.push(Rung { stage: &s.feature, number: index as u64 + 1, goal: amount(operations)? * 1000u32, insights });
            }
        }
        let power = c.parts.iter().find(|p| p.item == Part::Supply).and_then(|p| p.from.as_ref());
        Ok(Rules {
            catalog: c,
            parts: prices(c.parts.iter().map(|p| &p.base_cost).collect())?,
            upgrades: prices(c.upgrades.iter().map(|u| &u.base_cost).collect())?,
            designs: prices(c.designs.iter().map(|d| &d.base_cost).collect())?,
            projects: prices(c.research.iter().map(|p| &p.base_cost).collect())?,
            ladder, skills,
            rebuilds: power.and_then(|f| c.stages.iter().position(|s| s.feature == *f)).unwrap_or(0),
        })
    }
    fn item(&self, id: &str) -> Option<Item> {
        let c = self.catalog;
        c.parts.iter().position(|p| name(p.item) == id).map(Item::Part)
            .or_else(|| self.upgrade(id).map(Item::Upgrade))
            .or_else(|| self.design(id).map(Item::Design))
    }
    fn id(&self, item: Item) -> &'a str {
        match item {
            Item::Part(i) => name(self.catalog.parts[i].item),
            Item::Upgrade(i) => &self.catalog.upgrades[i].item,
            Item::Design(i) => &self.catalog.designs[i].item,
        }
    }
    fn upgrade(&self, id: &str) -> Option<usize> {
        self.catalog.upgrades.iter().position(|u| u.item == id)
    }
    fn design(&self, id: &str) -> Option<usize> {
        self.catalog.designs.iter().position(|d| d.item == id)
    }
    fn project(&self, id: &str) -> Option<usize> {
        self.catalog.research.iter().position(|p| p.feature == id)
    }
    fn skill(&self, id: &str) -> Option<usize> {
        self.skills.iter().position(|k| k.rule.item == id)
    }
    /// The next stage that a machine without some of them is heading for, or the last one.
    fn heading(&self, reached: impl Fn(&str) -> bool) -> Milestone {
        let stages = &self.catalog.stages;
        let next = stages.iter().find(|s| !reached(&s.feature)).unwrap_or(&stages[stages.len() - 1]);
        Milestone { feature: next.feature.clone(), operations: next.operations.clone() }
    }
    // @spec ECO-VER-017
    fn genesis(&self) -> SkillsState {
        SkillsState {
            away: None, boost: None, cooldown_until: 0, cores: 1, cycles: self.catalog.start_cycles.clone(), cycles_remainder: 0, designs: vec![], goal: self.heading(|_| false), insights: 0,
            jobs: vec![], memory: 1, operations: "0".into(), ops_remainder: 0, orders: first_orders(), plan: None, price_level: "1".into(), rebuild: false, research: vec![], skills: vec![],
            speed: "1".into(), state_version: 4, steps: 0, supplies: 0, tick: 0, unlocks: vec![], upgrades: vec![],
        }
    }
}
pub fn first_orders() -> Orders {
    Orders { designs: true, parts: true, reserve_bps: FIRST_RESERVE, upgrades: true }
}
/// The stages that rule 3 had, with its goals. A stage that came later is not listed.
// @spec ECO-MOVE-016, ECO-MOVE-027
fn earlier_stages(c: &SkillsCatalog) -> Vec<Stage> {
    let known = c.stages.iter().filter_map(|s| c.earlier_goals.iter().find(|g| g.feature == s.feature).map(|g| (s, g)));
    known.map(|(s, g)| Stage { feature: s.feature.clone(), operations: g.operations.clone(), prices: s.prices, speed: s.speed }).collect()
}
/// A save of rule 3 in the shape of rule 4, before it moves with its goal.
// @spec ECO-MOVE-013, ECO-MOVE-014, ECO-MOVE-015, ECO-MOVE-016, ECO-MOVE-027
fn convert(old: DesignsState, c: &SkillsCatalog) -> Result<SkillsState, Fault> {
    if old.state_version != 3 {
        return Err(Fault::VersionMismatch);
    }
    old.plan.map(|p| amount(&p.ceiling)).transpose()?;
    let known = earlier_stages(c);
    let next = known.iter().find(|s| !old.unlocks.iter().any(|u| u.feature == s.feature)).or(known.last()).ok_or(Fault::Malformed)?;
    Ok(SkillsState {
        goal: Milestone { feature: next.feature.clone(), operations: next.operations.clone() },
        away: old.away, boost: old.boost, cooldown_until: old.cooldown_until, cores: old.cores, cycles: old.cycles, cycles_remainder: old.cycles_remainder, designs: old.designs, insights: 0,
        jobs: old.job.into_iter().collect(), memory: old.memory, operations: old.operations, ops_remainder: old.ops_remainder, orders: first_orders(), plan: None, price_level: old.price_level,
        rebuild: true, research: old.research, skills: vec![], speed: old.speed, state_version: 4, steps: 0, supplies: old.supplies, tick: old.tick, unlocks: old.unlocks, upgrades: old.upgrades,
    })
}

/// A machine while it is being evaluated.
struct Skills<'a> {
    rules: &'a Rules<'a>,
    s: SkillsState,
    books: Books,
    speed: BigUint,
    price_level: BigUint,
    /// The highest price of the plan in force.
    ceiling: Option<BigUint>,
}
/// The first level of a project that is neither finished nor running, and its price.
struct Next {
    project: usize,
    level: u64,
    price: BigUint,
}

impl<'a> Skills<'a> {
    fn new(rules: &'a Rules<'a>, s: SkillsState, counted: Counted) -> Result<Self, Fault> {
        if s.state_version != 4 {
            return Err(Fault::VersionMismatch);
        }
        let books = Books::new((&s.cycles, s.cycles_remainder), (&s.operations, s.ops_remainder), counted)?;
        let (speed, price_level) = (amount(&s.speed)?, amount(&s.price_level)?);
        let ceiling = s.plan.as_ref().map(|p| amount(&p.ceiling)).transpose()?;
        for j in &s.jobs {
            amount(&j.paid)?;
        }
        let boost = s.boost.as_ref().map_or([0; 3], |b| [b.end_tick, b.cycles_bps, b.ops_bps]);
        let away = s.away.as_ref().map_or([0; 2], |a| [a.used, a.allowance]);
        let numbers = [s.tick, s.cooldown_until, s.cores, s.memory, s.supplies, s.steps, s.insights];
        // Every effect of a learned skill has its bonus. An interval of zero would never end.
        let whole = s.skills.iter().all(|k| k.cost <= MAX_INTEGER && k.bonuses.iter().all(|&b| b > 0 && b <= MAX_INTEGER) && rules.skill(&k.item).is_none_or(|i| rules.skills[i].rule.effects.len() == k.bonuses.len()));
        let sound = s.cycles_remainder <= 999 && s.ops_remainder <= 999 && s.cores >= 1 && s.memory >= 1 && away[0] <= away[1] && s.orders.reserve_bps <= MOST_RESERVE
            && speed != BigUint::ZERO && price_level != BigUint::ZERO && whole
            && numbers.iter().chain(&boost).chain(&away).chain(s.unlocks.iter().map(|u| &u.tick)).chain(s.designs.iter().map(|d| &d.bonus))
                .chain(s.jobs.iter().flat_map(|j| [&j.level, &j.due_tick, &j.bonus_bps])).chain(s.research.iter().flat_map(|r| [&r.level, &r.bonus_bps]))
                .chain(s.upgrades.iter().flat_map(|u| [&u.level, &u.bonus])).all(|&n| n <= MAX_INTEGER);
        if !sound {
            return Err(Fault::InvalidState);
        }
        Ok(Skills { rules, s, books, speed, price_level, ceiling })
    }
    /// If the goal a machine is heading for has risen, the machine grows by the same factor, and the factor is returned.
    // @spec ECO-GOAL-002, ECO-GOAL-003, ECO-GOAL-004, ECO-GOAL-005, ECO-GOAL-007
    fn follow(&mut self) -> Result<Option<u64>, Fault> {
        let stage = self.rules.catalog.stages.iter().find(|s| s.feature == self.s.goal.feature).ok_or(Fault::InvalidState)?;
        let (next, kept) = (amount(&stage.operations)?, amount(&self.s.goal.operations)?);
        if kept == BigUint::ZERO {
            return Err(Fault::InvalidState);
        }
        self.s.goal.operations = stage.operations.clone();
        if next <= kept {
            return Ok(None);
        }
        let by = Ratio(next, kept).ceil();
        for milli in [&mut self.books.operations, &mut self.books.cycles] {
            *milli *= &by;
        }
        self.speed *= &by;
        self.price_level *= &by;
        self.raise_ceiling(&by);
        self.books.check()?;
        small(by).map(Some)
    }
    fn raise_ceiling(&mut self, by: &BigUint) {
        if let (Some(plan), Some(ceiling)) = (&mut self.s.plan, &mut self.ceiling) {
            *ceiling *= by;
            plan.ceiling = ceiling.to_string();
        }
    }
    /// Whatever the catalog in force makes better is improved, and nothing is made worse. A running Overclock and the time
    /// left of a project stay as they are.
    // @spec ECO-MOVE-021, ECO-MOVE-022, ECO-MOVE-023, ECO-MOVE-024
    fn raise(&mut self) {
        let (c, rules) = (self.rules.catalog, self.rules);
        for own in &mut self.s.upgrades {
            if let Some(u) = c.upgrades.iter().find(|u| u.item == own.item) {
                let mut worth = points(u.bonus, u.compounds.is_some(), 0, own.level.min(u.limit)).unwrap_or(MAX_INTEGER);
                // A save that has more than its levels are worth now gets the levels that are worth it.
                while u.compounds.is_some() && own.level < u.limit && worth < own.bonus {
                    worth = points(u.bonus, true, worth, 1).unwrap_or(MAX_INTEGER);
                    own.level += 1;
                }
                own.bonus = own.bonus.max(worth);
            }
        }
        for own in &mut self.s.designs {
            if let Some(d) = c.designs.iter().find(|d| d.item == own.item) {
                own.bonus = own.bonus.max(d.bonus);
            }
        }
        for own in &mut self.s.research {
            if let Some(p) = c.research.iter().find(|p| p.feature == own.feature) {
                own.bonus_bps = own.bonus_bps.max(own.level.min(p.limit).saturating_mul(p.bonus_bps).min(MAX_INTEGER));
            }
        }
        for job in &mut self.s.jobs {
            if let Some(p) = c.research.iter().find(|p| p.feature == job.feature && job.level <= p.limit) {
                job.bonus_bps = job.bonus_bps.max(p.bonus_bps);
            }
        }
        for own in &mut self.s.skills {
            if let Some(i) = rules.skill(&own.item) {
                let rule = rules.skills[i].rule;
                own.cost = own.cost.min(rule.cost);
                for (bonus, effect) in own.bonuses.iter_mut().zip(&rule.effects) {
                    let interval = matches!(effect.raises, SkillRaises::Orders | SkillRaises::AutoOverclock);
                    *bonus = if interval { effect.bonus.min(*bonus) } else { effect.bonus.max(*bonus) };
                }
            }
        }
        let paid = rules.ladder.iter().take(self.s.steps as usize).map(|r| r.insights).sum::<u64>();
        self.s.insights = self.s.insights.max(paid.min(MAX_INTEGER));
        self.sort();
    }
    fn sort(&mut self) {
        let rules = self.rules;
        self.s.upgrades.sort_by_key(|u| rules.upgrade(&u.item));
        self.s.designs.sort_by_key(|d| rules.design(&d.item));
        self.s.research.sort_by_key(|r| rules.project(&r.feature));
        self.s.skills.sort_by_key(|k| rules.skill(&k.item));
    }
    fn emit(&mut self, source: &str, kind: &str, target: &str, cost: Option<&BigUint>, level: u64) -> &mut Effect {
        self.books.emit(self.s.tick, source, kind, target, cost, level);
        let last = self.books.effects.len() - 1;
        &mut self.books.effects[last]
    }
    fn reached(&self, stage: &str) -> bool {
        self.s.unlocks.iter().any(|u| u.feature == stage)
    }
    fn count(&self, part: Part) -> u64 {
        match part {
            Part::Core => self.s.cores,
            Part::Memory => self.s.memory,
            Part::Supply => self.s.supplies,
        }
    }

    // MARK: Bonuses

    /// The points of something that gives `bonus` for every full `every` that the machine has.
    fn scaled(have: u64, every: u64, most: Option<u64>, bonus: u64) -> BigUint {
        let all = BigUint::from(have / every) * bonus;
        most.map_or(all.clone(), |most| all.min(most.into()))
    }
    /// The research levels finished, counted one ahead so that something helps from the start.
    fn studied(&self) -> u64 {
        self.s.research.iter().map(|r| r.level).sum::<u64>() + 1
    }
    fn grown_design(&self, design: &DesignRule, bonus: u64) -> BigUint {
        let Some(g) = &design.grows else { return bonus.into() };
        let have = match g.with {
            Grower::Core => self.s.cores,
            Grower::Memory => self.s.memory,
            Grower::Supply => self.s.supplies,
            Grower::Research => self.studied(),
        };
        Self::scaled(have, g.every, g.most, bonus)
    }
    /// The bonus of one effect of a skill as things stand. One that is not learned yet counts itself.
    // @spec ECO-SKILL-008, ECO-SKILL-009, ECO-SKILL-010
    fn grown_skill(&self, rule: &SkillRule, effect: &SkillEffect, bonus: u64) -> BigUint {
        let Some(g) = &effect.grows else { return bonus.into() };
        let have = match g.with {
            SkillGrower::Core => self.s.cores,
            SkillGrower::Memory => self.s.memory,
            SkillGrower::Supply => self.s.supplies,
            SkillGrower::Research => self.studied(),
            SkillGrower::Designs => self.s.designs.len() as u64 + 1,
            SkillGrower::Skills => self.s.skills.len() as u64 + u64::from(self.learned(&rule.item).is_none()),
        };
        Self::scaled(have, g.every, g.most, bonus)
    }
    fn learned(&self, item: &str) -> Option<&Learned> {
        self.s.skills.iter().find(|k| k.item == item)
    }
    /// What the learned skills give to one kind of bonus, one entry for each effect.
    // @spec ECO-SKILL-007
    fn taught(&self, raises: SkillRaises) -> Vec<BigUint> {
        let mut all = vec![];
        for own in &self.s.skills {
            let Some(i) = self.rules.skill(&own.item) else { continue };
            let rule = self.rules.skills[i].rule;
            let effects = rule.effects.iter().zip(&own.bonuses).filter(|(e, _)| e.raises == raises);
            all.extend(effects.map(|(e, &bonus)| self.grown_skill(rule, e, bonus)));
        }
        all
    }
    /// The bonuses of every owned entry that raises something: from upgrades, from projects and from the rest.
    fn owned(&self, raises: SkillRaises) -> [Vec<BigUint>; 3] {
        let c = self.rules.catalog;
        let upgrades = c.upgrades.iter().filter(|u| raises == u.raises.into()).filter_map(|u| self.s.upgrades.iter().find(|o| o.item == u.item)).map(|o| o.bonus.into());
        let projects = c.research.iter().filter(|p| raises == p.raises.into()).filter_map(|p| self.s.research.iter().find(|o| o.feature == p.feature)).map(|o| o.bonus_bps.into());
        let designs = c.designs.iter().filter(|d| raises == d.raises.into()).filter_map(|d| self.s.designs.iter().find(|o| o.item == d.item).map(|o| self.grown_design(d, o.bonus)));
        [upgrades.collect(), projects.collect(), designs.chain(self.taught(raises)).collect()]
    }
    /// Each entry is a factor of its own, and nothing is rounded.
    // @spec ECO-SKILL-012, ECO-SKILL-013
    fn factor(&self, raises: SkillRaises) -> Ratio {
        let [upgrades, projects, others] = self.owned(raises);
        let mut all = Ratio::whole(1u32);
        if matches!(raises, SkillRaises::PartPrices | SkillRaises::ResearchTime) {
            // The release service keeps every discount far from the whole price. One point always stays, so nothing divides by zero.
            for points in upgrades.into_iter().chain(projects).chain(others) {
                all = all.times(&Ratio(ONE - points.min((ONE - 1).into()), ONE.into()));
            }
            return all;
        }
        for (entries, strengthened) in [(upgrades, SkillRaises::Levels), (projects, SkillRaises::Projects)] {
            if entries.is_empty() {
                continue;
            }
            let by = if raises == strengthened { Ratio::whole(1u32) } else { self.factor(strengthened) };
            for points in entries {
                all = all.times(&Ratio(&by.1 * ONE + &by.0 * points, &by.1 * ONE));
            }
        }
        others.into_iter().fold(all, |all, points| all.times(&Ratio(points + ONE, ONE.into())))
    }
    fn seconds(&self, raises: SkillRaises) -> BigUint {
        self.owned(raises).into_iter().flatten().sum()
    }
    /// How many projects can run at once.
    // @spec ECO-SLOT-001
    fn slots(&self) -> Result<u64, Fault> {
        small(self.taught(SkillRaises::Labs).into_iter().sum::<BigUint>() + 1u32)
    }
    /// The seconds away between two automatic starts or orders. The shortest counts.
    // @spec ECO-AUTO-016
    fn interval(&self, raises: SkillRaises) -> Result<Option<u64>, Fault> {
        self.taught(raises).into_iter().min().map(small).transpose().map(|i| i.filter(|&i| i > 0))
    }

    // MARK: Production

    /// The milestones that a part has reached.
    fn doubled(&self, part: Part) -> u32 {
        let count = self.count(part);
        self.rules.catalog.milestones.iter().filter(|&&m| count >= m).count() as u32
    }
    /// What every part that counts contributes, in the order of the catalog.
    // @spec ECO-SKILL-011, ECO-SKILL-016
    fn contributions(&self) -> Vec<(Part, Ratio)> {
        let c = self.rules.catalog;
        let stronger = self.factor(SkillRaises::Doublings);
        c.parts.iter().filter(|p| p.from.as_ref().is_none_or(|f| self.reached(f))).map(|p| {
            let raises = match p.item {
                Part::Core => SkillRaises::Core,
                Part::Memory => SkillRaises::Memory,
                Part::Supply => SkillRaises::Supply,
            };
            let doubled = self.doubled(p.item);
            let whole = (BigUint::from(self.count(p.item)) * p.rate * stronger.0.pow(doubled)) << doubled;
            (p.item, Ratio(whole, stronger.1.pow(doubled)).times(&self.factor(raises)))
        }).collect()
    }
    /// Production per second in milli-units (Operations, Cycles), rounded down once.
    fn rates(&self, away: bool, boosted: bool) -> (BigUint, BigUint) {
        let base = self.contributions().iter().fold(Ratio::whole(0u32), |sum, part| sum.plus(&part.1));
        let (ops, cycles) = match &self.s.boost {
            Some(b) if boosted && self.s.tick < b.end_tick => (b.ops_bps, b.cycles_bps),
            _ => (ONE, ONE),
        };
        let mut shared = base.times(&Ratio::whole(&self.speed * 1000u32)).times(&self.factor(SkillRaises::Production));
        if away {
            shared = shared.times(&self.factor(SkillRaises::Away));
        }
        let rate = |raises, bps: u64| shared.clone().times(&self.factor(raises)).times(&Ratio(bps.into(), ONE.into())).floor();
        (rate(SkillRaises::Operations, ops), rate(SkillRaises::Cycles, cycles))
    }
    fn allowance(&self) -> Result<u64, Fault> {
        small(self.seconds(SkillRaises::AwaySeconds) + self.rules.catalog.away_seconds)
    }
    /// What an Overclock would be if it started now.
    fn overclock(&self) -> Result<Strength, Fault> {
        let (b, strength) = (&self.rules.catalog.boost, self.factor(SkillRaises::Overclock));
        let bps = |factor: u64| small(Ratio::whole(BigUint::from(factor) * ONE).times(&strength).floor());
        let length = Ratio::whole(self.seconds(SkillRaises::OverclockSeconds) + b.duration).times(&self.factor(SkillRaises::OverclockLength));
        Ok(Strength { cycles_bps: bps(b.cycles_factor)?, ops_bps: bps(b.ops_factor)?, seconds: small(length.floor())? })
    }
    // @spec ECO-CON-025, ECO-CON-026
    fn output(&self) -> Result<SkillsOutput, Fault> {
        let all = self.contributions();
        let base = all.iter().fold(Ratio::whole(0u32), |sum, part| sum.plus(&part.1));
        // Every machine has a core, so the sum is never zero.
        let shares = all.into_iter().map(|(item, part)| Ok(Share { bps: small(part.times(&Ratio::whole(ONE)).over(&base).floor())?, item })).collect::<Result<_, _>>()?;
        let rates = |(operations, cycles): (BigUint, BigUint)| Rates { cycles_milli: cycles.to_string(), operations_milli: operations.to_string() };
        let millionths = |raises| small(self.factor(raises).times(&Ratio::whole(1_000_000u32)).floor());
        let growing = self.rules.catalog.designs.iter().filter(|d| d.grows.is_some()).map(|d| {
            let bonus = self.s.designs.iter().find(|o| o.item == d.item).map_or(d.bonus, |o| o.bonus);
            Ok(Built { bonus: small(self.grown_design(d, bonus))?, item: d.item.clone() })
        });
        let growing_skills = self.rules.skills.iter().map(|k| k.rule).filter(|k| k.effects.iter().any(|e| e.grows.is_some())).map(|k| {
            let own = self.learned(&k.item);
            let bonuses = k.effects.iter().enumerate().map(|(i, e)| small(self.grown_skill(k, e, own.map_or(e.bonus, |o| o.bonuses[i]))));
            Ok(Grown { bonuses: bonuses.collect::<Result<_, _>>()?, item: k.item.clone() })
        });
        Ok(SkillsOutput {
            away: AwayOutput { rates: rates(self.rates(true, false)), seconds: self.allowance()? },
            growing: growing.collect::<Result<_, _>>()?,
            growing_skills: growing_skills.collect::<Result<_, _>>()?,
            labs: self.slots()?,
            overclock: self.overclock()?,
            part_prices: millionths(SkillRaises::PartPrices)?,
            rates: rates(self.rates(false, true)),
            research_time: millionths(SkillRaises::ResearchTime)?,
            shares,
        })
    }

    // MARK: Prices

    fn level(&self, item: Item) -> u64 {
        let c = self.rules.catalog;
        match item {
            Item::Part(i) => self.count(c.parts[i].item),
            Item::Upgrade(i) => self.s.upgrades.iter().find(|u| u.item == c.upgrades[i].item).map_or(0, |u| u.level),
            Item::Design(i) => self.s.designs.iter().any(|d| d.item == c.designs[i].item).into(),
        }
    }
    fn limit(&self, item: Item) -> u64 {
        match item {
            Item::Part(i) => self.rules.catalog.parts[i].limit,
            Item::Upgrade(i) => self.rules.catalog.upgrades[i].limit,
            Item::Design(_) => 1,
        }
    }
    /// Whether the machine has what an item needs to be on sale. A design that is owned is never locked again.
    fn open(&self, item: Item) -> bool {
        let c = self.rules.catalog;
        let from = match item {
            Item::Part(i) => c.parts[i].from.as_ref(),
            Item::Upgrade(i) => Some(&c.upgrades[i].from),
            Item::Design(i) if self.level(item) > 0 || c.designs[i].needs.iter().any(|n| self.count(n.item) < n.count) => return self.level(item) > 0,
            Item::Design(i) => c.designs[i].from.as_ref(),
        };
        from.is_none_or(|f| self.reached(f))
    }
    fn on_sale(&self, item: Item) -> bool {
        self.open(item) && self.level(item) < self.limit(item)
    }
    /// The price of further levels, bought together.
    fn cost(&self, item: Item, levels: u64) -> BigUint {
        let own = self.level(item);
        match item {
            Item::Part(i) => {
                // The sum of (n - 1)^2 up to a level, in one step.
                let squares = |n: u64| if n == 0 { BigUint::ZERO } else { BigUint::from(n - 1) * n * (2 * n - 1) / 6u32 };
                Ratio::whole((squares(own + levels) - squares(own)) * &self.rules.parts[i] * &self.price_level).times(&self.factor(SkillRaises::PartPrices)).ceil()
            }
            Item::Upgrade(i) => self.steps(i).take(levels as usize).sum(),
            Item::Design(i) => &self.rules.designs[i] * &self.price_level,
        }
    }
    /// The price of each further level of an upgrade, from the next one on.
    fn steps(&self, upgrade: usize) -> impl Iterator<Item = BigUint> {
        let (base, growth) = (&self.rules.upgrades[upgrade], self.rules.catalog.upgrades[upgrade].growth);
        let own = self.level(Item::Upgrade(upgrade)) as u32;
        let mut grown = (base * BigUint::from(growth).pow(own), BigUint::from(10u32).pow(own));
        std::iter::repeat_with(move || {
            let price = &grown.0 / &grown.1 * &self.price_level;
            grown = (&grown.0 * growth, &grown.1 * 10u32);
            price
        })
    }
    /// The whole Cycles that the machine holds.
    fn balance(&self) -> BigUint {
        &self.books.cycles / 1000u32
    }
    /// How many further levels an amount pays for.
    fn most(&self, item: Item, money: &BigUint) -> u64 {
        let room = self.limit(item).saturating_sub(self.level(item));
        if let Item::Upgrade(i) = item {
            let mut total = BigUint::ZERO;
            return self.steps(i).take(room as usize).take_while(|price| { total += price; total <= *money }).count() as u64;
        }
        let (mut low, mut high) = (0, room);
        while low < high {
            let middle = low + (high - low).div_ceil(2);
            if self.cost(item, middle) <= *money { low = middle } else { high = middle - 1 }
        }
        low
    }
    // @spec ECO-SLOT-003
    fn next(&self, project: usize) -> Next {
        let rule = &self.rules.catalog.research[project];
        let running = self.s.jobs.iter().filter(|j| j.feature == rule.feature).count() as u64;
        let level = self.s.research.iter().find(|r| r.feature == rule.feature).map_or(0, |r| r.level) + running + 1;
        Next { project, level, price: &self.rules.projects[project] * BigUint::from(level).pow(rule.cost_power) * &self.price_level }
    }
    /// The seconds that a level of a project takes if it starts now. It never ends before a lower level of the same
    /// project, also when a later catalog has sped up research in between.
    // @spec ECO-SLOT-007
    fn length(&self, next: &Next) -> Result<u64, Fault> {
        let rule = &self.rules.catalog.research[next.project];
        let own = small(Ratio::whole(BigUint::from(rule.seconds) * next.level).times(&self.factor(SkillRaises::ResearchTime)).ceil())?;
        Ok(self.s.jobs.iter().filter(|j| j.feature == rule.feature).map(|j| j.due_tick.saturating_sub(self.s.tick)).fold(own, u64::max))
    }
    fn price(&self, action: &Action) -> BigUint {
        match action {
            Action::Buy { item, levels, .. } => self.cost(*item, *levels),
            Action::StartResearch { project, .. } => self.next(*project).price,
            _ => BigUint::ZERO,
        }
    }
    /// What a skill costs now: what is held for it, or what the catalog asks.
    // @spec ECO-REB-008
    fn worth(&self, skill: usize) -> u64 {
        let rule = self.rules.skills[skill].rule;
        self.learned(&rule.item).map_or(rule.cost, |k| k.cost)
    }
    /// The Insights that no learned skill holds.
    // @spec ECO-STEP-008
    fn spendable(&self) -> u64 {
        self.s.skills.iter().fold(self.s.insights, |left, k| left.saturating_sub(k.cost))
    }
    /// Whether the places allow a skill next to those named, and the machine has something for it to act on.
    // @spec ECO-SKILL-002, ECO-SKILL-003
    fn learnable(&self, skill: usize, named: impl Fn(usize) -> bool) -> bool {
        let (all, own) = (&self.rules.skills, &self.rules.skills[skill]);
        let near = |depth: usize| all.iter().enumerate().any(|(i, k)| k.branch == own.branch && k.depth == depth && i != skill && named(i));
        if self.s.insights == 0 || own.depth > 0 && !near(own.depth - 1) || near(own.depth) {
            return false;
        }
        let c = self.rules.catalog;
        own.rule.effects.iter().all(|e| match e.raises {
            SkillRaises::Doublings => c.parts.iter().any(|p| p.from.as_ref().is_none_or(|f| self.reached(f)) && self.doubled(p.item) > 0),
            SkillRaises::Projects => c.research.iter().any(|p| !matches!(p.raises, Effects::PartPrices | Effects::ResearchTime) && self.s.research.iter().any(|r| r.feature == p.feature && r.level > 0)),
            SkillRaises::Levels => c.upgrades.iter().any(|u| !matches!(u.raises, Effects::PartPrices | Effects::ResearchTime | Effects::AwaySeconds | Effects::OverclockSeconds) && self.s.upgrades.iter().any(|o| o.item == u.item && o.level > 0)),
            SkillRaises::Supply => c.parts.iter().filter(|p| p.item == Part::Supply).all(|p| p.from.as_ref().is_none_or(|f| self.reached(f))),
            _ => true,
        })
    }
    fn knows(&self, skill: usize) -> bool {
        self.learned(&self.rules.skills[skill].rule.item).is_some()
    }

    // MARK: Changes

    /// Whatever improves the machine acts at once on a running Overclock and on running projects, and nothing ever acts
    /// against them.
    // @spec ECO-SKILL-014, ECO-SLOT-006, ECO-REB-010
    fn change<T>(&mut self, apply: impl FnOnce(&mut Self) -> Result<T, Fault>) -> Result<T, Fault> {
        let at = self.s.tick;
        let boosted = self.s.boost.as_ref().is_some_and(|b| at < b.end_tick);
        let old = if boosted { Some(self.overclock()?) } else { None };
        let share = (!self.s.jobs.is_empty()).then(|| self.factor(SkillRaises::ResearchTime));
        let result = apply(self)?;
        if let Some(old) = old {
            let new = self.overclock()?;
            if let Some(b) = &mut self.s.boost {
                b.end_tick = tick(&[b.end_tick, new.seconds.saturating_sub(old.seconds)])?;
                if new.ops_bps > old.ops_bps {
                    b.ops_bps = b.ops_bps.max(new.ops_bps);
                }
                if new.cycles_bps > old.cycles_bps {
                    b.cycles_bps = b.cycles_bps.max(new.cycles_bps);
                }
            }
        }
        if let Some(share) = share {
            let now = self.factor(SkillRaises::ResearchTime);
            if &now.0 * &share.1 < &share.0 * &now.1 {
                for j in &mut self.s.jobs {
                    let left = Ratio::whole(j.due_tick.saturating_sub(at)).times(&now).over(&share).ceil();
                    j.due_tick = tick(&[at, small(left)?])?;
                }
            }
        }
        Ok(result)
    }
    /// Adds levels without charging for them, and returns the final level.
    fn install(&mut self, item: Item, levels: u64) -> Result<u64, Fault> {
        let (c, level) = (self.rules.catalog, tick(&[self.level(item), levels])?);
        match item {
            Item::Part(i) => *match c.parts[i].item {
                Part::Core => &mut self.s.cores,
                Part::Memory => &mut self.s.memory,
                Part::Supply => &mut self.s.supplies,
            } = level,
            Item::Upgrade(i) => {
                let rule = &c.upgrades[i];
                let after = |bonus| points(rule.bonus, rule.compounds.is_some(), bonus, levels).ok_or(Fault::NumericLimit);
                match self.s.upgrades.iter_mut().find(|u| u.item == rule.item) {
                    Some(u) => (u.level, u.bonus) = (level, after(u.bonus)?),
                    None => self.s.upgrades.push(Installed { bonus: after(0)?, item: rule.item.clone(), level }),
                }
            }
            Item::Design(i) => self.s.designs.push(Built { bonus: c.designs[i].bonus, item: c.designs[i].item.clone() }),
        }
        self.sort();
        Ok(level)
    }
    fn bank(&mut self, feature: &str, level: u64, bonus: u64) -> Result<(), Fault> {
        match self.s.research.iter_mut().find(|r| r.feature == feature) {
            Some(r) => (r.level, r.bonus_bps) = (level, tick(&[r.bonus_bps, bonus])?),
            None => self.s.research.push(Studied { bonus_bps: bonus, feature: feature.into(), level }),
        }
        self.sort();
        Ok(())
    }
    /// Makes these the learned skills. One that was learned before keeps its cost and bonuses.
    // @spec ECO-SKILL-001, ECO-REB-001, ECO-REB-008
    fn plant(&mut self, skills: &[usize]) -> Result<(), Fault> {
        self.s.skills = skills.iter().map(|&i| {
            let rule = self.rules.skills[i].rule;
            self.learned(&rule.item).cloned().unwrap_or_else(|| Learned { bonuses: rule.effects.iter().map(|e| e.bonus).collect(), cost: rule.cost, item: rule.item.clone(), level: None })
        }).collect();
        self.sort();
        Ok(())
    }
    /// The learned skills and one more, by their places.
    fn with(&self, skill: usize) -> Vec<usize> {
        self.s.skills.iter().filter_map(|k| self.rules.skill(&k.item)).chain([skill]).collect()
    }
    fn start(&mut self, next: Next, id: String) -> Result<(), Fault> {
        let rule = &self.rules.catalog.research[next.project];
        let due_tick = tick(&[self.s.tick, self.length(&next)?])?;
        self.books.pay(&next.price);
        self.emit(&id, "jobStarted", &rule.feature, Some(&next.price), next.level);
        self.s.jobs.push(Project { bonus_bps: rule.bonus_bps, due_tick, feature: rule.feature.clone(), level: next.level, paid: next.price.to_string(), start_id: id });
        Ok(())
    }
    /// The project the plan is waiting for or can start: the first that is open, not finished and within the ceiling.
    // @spec ECO-SLOT-005
    fn planned(&self) -> Result<Option<Next>, Fault> {
        let (Some(plan), Some(ceiling)) = (&self.s.plan, &self.ceiling) else { return Ok(None) };
        if self.s.jobs.len() as u64 >= self.slots()? {
            return Ok(None);
        }
        let mut order = plan.order.iter().filter_map(|id| self.rules.project(id));
        Ok(order.find_map(|project| {
            let rule = &self.rules.catalog.research[project];
            Some(self.next(project)).filter(|n| self.reached(&rule.from) && n.level <= rule.limit && n.price <= *ceiling)
        }))
    }
    /// Reaches every stage whose threshold is met, one after the other, and then records the steps. A machine that enters
    /// these rules is told of its steps in one effect.
    // @spec ECO-STEP-002, ECO-STEP-003, ECO-MOVE-017, ECO-GOAL-001, ECO-REB-002
    fn stages(&mut self, entering: bool) -> Result<(), Fault> {
        for (index, stage) in self.rules.catalog.stages.iter().enumerate() {
            let met = self.rules.ladder.iter().any(|r| r.number == 1 && r.stage == stage.feature && self.books.operations >= r.goal);
            if met && !self.reached(&stage.feature) {
                self.s.unlocks.push(Unlock { catalog_id: self.rules.catalog.catalog_id.clone(), feature: stage.feature.clone(), source: stage.feature.clone(), tick: self.s.tick });
                self.arrive(stage)?;
                self.s.rebuild |= index >= self.rules.rebuilds;
            }
        }
        self.s.goal = self.rules.heading(|stage| self.reached(stage));
        self.climb(entering)
    }
    fn arrive(&mut self, stage: &SteppedStage) -> Result<(), Fault> {
        self.emit(&stage.feature, "unlock", &stage.feature, None, 1);
        self.speed *= stage.speed;
        self.price_level *= stage.prices;
        self.books.cycles *= stage.prices;
        self.books.check()?;
        self.raise_ceiling(&stage.prices.into());
        let opens_power = self.rules.catalog.parts.iter().any(|p| p.item == Part::Supply && p.from.as_deref() == Some(&stage.feature));
        if opens_power && self.s.cores > self.s.supplies {
            self.s.supplies = self.s.cores;
            self.emit(&stage.feature, "grant", "supply", None, self.s.supplies);
        }
        Ok(())
    }
    /// Records every step that is met or lies before a stage that was reached.
    // @spec ECO-STEP-001, ECO-STEP-004, ECO-STEP-005, ECO-STEP-006, ECO-STEP-007, ECO-MOVE-018, ECO-MOVE-026
    fn climb(&mut self, entering: bool) -> Result<(), Fault> {
        let rules = self.rules;
        let to = rules.ladder.iter().rposition(|r| self.books.operations >= r.goal || r.number == 1 && self.reached(r.stage)).map_or(0, |i| i as u64 + 1);
        let from = self.s.steps;
        for rung in rules.ladder.iter().take(to as usize).skip(from as usize) {
            self.s.steps += 1;
            self.s.insights = tick(&[self.s.insights, rung.insights])?;
            if !entering {
                self.emit(&format!("{}.{}", rung.stage, rung.number), "step", rung.stage, None, rung.number).insights = Some(rung.insights);
            }
        }
        if entering && to > from {
            let (top, insights) = (&rules.ladder[to as usize - 1], self.s.insights);
            self.emit(&format!("{}.{}", top.stage, top.number), "steps", top.stage, None, to).insights = Some(insights);
        }
        Ok(())
    }
    /// Starts Overclock. The better values of one that still runs stay.
    fn boost(&mut self, fresh: Strength, id: &str) -> Result<(), Fault> {
        let old = self.s.boost.as_ref().map_or([0; 3], |b| [b.end_tick, b.cycles_bps, b.ops_bps]);
        let end_tick = tick(&[self.s.tick, fresh.seconds])?.max(old[0]);
        self.s.boost = Some(RunningOverclock { cycles_bps: fresh.cycles_bps.max(old[1]), end_tick, ops_bps: fresh.ops_bps.max(old[2]), since: None, start_id: id.into() });
        Ok(())
    }
    // @spec ECO-AUTO-004
    fn start_overclock(&mut self, id: &str) -> Result<(), Fault> {
        let fresh = self.overclock()?;
        self.boost(fresh, id)?;
        self.s.cooldown_until = tick(&[self.s.tick, self.rules.catalog.boost.cooldown])?;
        self.emit(id, "boostStarted", "overclock", None, 1);
        Ok(())
    }

    // MARK: Automation while away

    /// The seconds of paid time until the machine next acts by itself.
    // @spec ECO-AUTO-002, ECO-AUTO-005, ECO-AUTO-017
    fn until_automation(&self, used: u64) -> Result<Option<u64>, Fault> {
        let start = self.interval(SkillRaises::AutoOverclock)?.map(|every| {
            let half = every / 2;
            if used < half { half - used } else { every - (used - half) % every }
        });
        let order = self.interval(SkillRaises::Orders)?.map(|every| every - used % every);
        Ok(start.into_iter().chain(order).min())
    }
    /// What the machine does by itself on this tick of an absence that still paid.
    // @spec ECO-AUTO-001, ECO-AUTO-002, ECO-AUTO-003, ECO-AUTO-005, ECO-AUTO-006, ECO-AUTO-013
    fn automate(&mut self) -> Result<(), Fault> {
        let Some(Absence { allowance, used }) = self.s.away else { return Ok(()) };
        if let Some(every) = self.interval(SkillRaises::AutoOverclock)? {
            let half = every / 2;
            if used >= half && (used - half) % every == 0 && used < allowance && self.s.tick >= self.s.cooldown_until {
                self.start_overclock(&format!("auto.overclock.{}", self.s.tick))?;
            }
        }
        if self.interval(SkillRaises::Orders)?.is_some_and(|every| used % every == 0) {
            self.order()?;
        }
        Ok(())
    }
    /// Spends the balance less the reserve: on designs, then on cheap upgrades, then on parts in equal shares.
    // @spec ECO-AUTO-007, ECO-AUTO-008, ECO-AUTO-009, ECO-AUTO-010, ECO-AUTO-011, ECO-AUTO-012, ECO-AUTO-014, ECO-AUTO-019
    fn order(&mut self) -> Result<(), Fault> {
        let c = self.rules.catalog;
        let balance = self.balance();
        let mut rest = &balance - Ratio(&balance * self.s.orders.reserve_bps, ONE.into()).ceil();
        let (mut designs, mut upgrades, mut parts) = (vec![], vec![(0u64, BigUint::ZERO); c.upgrades.len()], vec![]);
        if self.s.orders.designs {
            for item in (0..c.designs.len()).map(Item::Design) {
                let price = self.cost(item, 1);
                if self.on_sale(item) && price <= rest {
                    self.purchase(item, 1, &price, &mut rest)?;
                    designs.push((item, 1, price));
                }
            }
        }
        if self.s.orders.upgrades {
            // Buying an upgrade changes the price of no other one.
            let price = |m: &Self, i: usize| if m.on_sale(Item::Upgrade(i)) { Some(m.cost(Item::Upgrade(i), 1)) } else { None };
            let mut sale: Vec<_> = (0..c.upgrades.len()).map(|i| price(self, i)).collect();
            for _ in 0..MOST_ORDERED {
                // Of several smallest ones the first is found.
                let Some((i, cheapest)) = sale.iter().enumerate().filter_map(|(i, p)| p.clone().map(|p| (i, p))).min_by(|a, b| a.1.cmp(&b.1)) else { break };
                if &cheapest * 3u32 > rest {
                    break;
                }
                self.purchase(Item::Upgrade(i), 1, &cheapest, &mut rest)?;
                upgrades[i].0 += 1;
                upgrades[i].1 += cheapest;
                sale[i] = price(self, i);
            }
        }
        if self.s.orders.parts {
            let sale: Vec<_> = (0..c.parts.len()).map(Item::Part).filter(|&p| self.on_sale(p)).collect();
            let share = &rest / sale.len().max(1);
            for item in sale {
                let levels = self.most(item, &share);
                if levels > 0 {
                    let price = self.cost(item, levels);
                    self.purchase(item, levels, &price, &mut rest)?;
                    parts.push((item, levels, price));
                }
            }
        }
        let upgrades = upgrades.into_iter().enumerate().filter(|(_, u)| u.0 > 0).map(|(i, (levels, paid))| (Item::Upgrade(i), levels, paid));
        let source = format!("auto.orders.{}", self.s.tick);
        for (item, levels, paid) in designs.into_iter().chain(upgrades).chain(parts) {
            let level = self.level(item);
            self.emit(&source, "purchase", self.rules.id(item), Some(&paid), level).levels = Some(levels);
        }
        Ok(())
    }
    fn purchase(&mut self, item: Item, levels: u64, price: &BigUint, rest: &mut BigUint) -> Result<(), Fault> {
        self.books.pay(price);
        *rest -= price;
        self.change(|m| m.install(item, levels)).map(|_| ())
    }
}

impl Machine for Skills<'_> {
    type State = SkillsState;
    type Action = Action;
    fn books(&self) -> &Books {
        &self.books
    }
    /// Reasons are checked in the order the contract gives.
    // @spec ECO-PLAN-015, ECO-PLAN-016, ECO-SKILL-004, ECO-SKILL-005, ECO-SKILL-006, ECO-REB-005, ECO-REB-006, ECO-REB-007, ECO-SLOT-002, ECO-AUTO-021, ECO-CON-024
    fn refusal(&self, action: &Action) -> Option<&'static str> {
        let c = self.rules.catalog;
        let insights = |quoted: &Option<u64>, cost: u64, have: u64| if quoted.is_some_and(|q| q != cost) { Some("priceChanged") } else if have < cost { Some("insufficientInsights") } else { None };
        let quoted = match action {
            Action::PlanOff => return None,
            Action::PlanOn { order, .. } => {
                let one_open = matches!(order[..], [p] if self.reached(&c.research[p].from));
                // A plan that runs may be changed, so a save from before the skill keeps what it has.
                let open = self.s.plan.is_some() || c.plan_skill.as_ref().is_none_or(|id| self.learned(id).is_some());
                return if open && (one_open || self.reached(&c.plan_from)) { None } else { Some("locked") };
            }
            Action::Overclock => return if self.s.tick < self.s.cooldown_until { Some("cooling") } else { None },
            Action::SetOrders(_) => return if self.taught(SkillRaises::Orders).is_empty() { Some("locked") } else { None },
            Action::Learn { skill, quoted } => {
                return if self.knows(*skill) {
                    Some("maxLevel")
                } else if !self.learnable(*skill, |i| self.knows(i)) {
                    Some("locked")
                } else {
                    insights(quoted, self.worth(*skill), self.spendable())
                };
            }
            Action::Rebuild { skills, quoted } => {
                if !self.s.rebuild || !skills.iter().all(|&k| self.learnable(k, |i| skills.contains(&i))) {
                    return Some("locked");
                }
                return insights(quoted, skills.iter().map(|&k| self.worth(k)).sum(), self.s.insights);
            }
            Action::Buy { item, levels, quoted } => {
                if !self.open(*item) {
                    return Some("locked");
                }
                if self.level(*item) + levels > self.limit(*item) {
                    return Some("maxLevel");
                }
                quoted
            }
            Action::StartResearch { project, quoted } => {
                let rule = &c.research[*project];
                if !self.reached(&rule.from) {
                    return Some("locked");
                }
                if self.next(*project).level > rule.limit {
                    return Some("maxLevel");
                }
                if self.slots().is_ok_and(|slots| self.s.jobs.len() as u64 >= slots) {
                    return Some("slotBusy");
                }
                quoted
            }
        };
        let price = self.price(action);
        if quoted.as_ref().is_some_and(|q| *q != price) {
            Some("priceChanged")
        } else if !self.books.affords(&price) {
            Some("insufficientCycles")
        } else {
            None
        }
    }
    // @spec ECO-AUTO-015, ECO-AUTO-018, ECO-AUTO-024, ECO-STEP-009
    fn advance(&mut self, left: u64, activity: Activity, mode: Mode) -> Result<u64, Fault> {
        let mut span = left;
        let mut stop = |seconds: u64| span = span.min(seconds.max(1));
        let allowance = self.allowance()?;
        let (paid, ends) = presence(&mut self.s.away, activity, mode, allowance);
        if let Some(seconds) = ends {
            stop(seconds);
        }
        let away = activity == Activity::Away && mode != Mode::Season;
        let (ops_rate, cycle_rate) = if paid { self.rates(away, true) } else { (BigUint::ZERO, BigUint::ZERO) };
        if let Some(a) = self.s.away.as_ref().filter(|_| away && paid) && let Some(seconds) = self.until_automation(a.used)? {
            stop(seconds);
        }
        if let Some(b) = &self.s.boost {
            stop(b.end_tick.saturating_sub(self.s.tick));
        }
        for j in &self.s.jobs {
            stop(j.due_tick.saturating_sub(self.s.tick));
        }
        let ahead = self.rules.ladder.iter().enumerate().filter(|(i, r)| self.books.operations < r.goal && (*i as u64 >= self.s.steps || r.number == 1 && !self.reached(r.stage)));
        if let Some(goal) = ahead.map(|(_, r)| &r.goal).min() && let Some(seconds) = until(goal, &self.books.operations, &ops_rate) {
            stop(seconds);
        }
        if let Some(next) = self.planned()? {
            if self.books.affords(&next.price) {
                stop(1);
            } else if let Some(seconds) = until(&(next.price * 1000u32), &self.books.cycles, &cycle_rate) {
                stop(seconds);
            }
        }

        self.books.count_interval();
        if paid {
            self.books.earn(&ops_rate, &cycle_rate, span)?;
            if mode != Mode::Season && let Some(away) = &mut self.s.away {
                away.used += span;
            }
        }
        self.s.tick += span;

        // What is due now, in the fixed order: boosts, projects, stages, steps, the plan, Overclock, orders.
        if let Some(b) = self.s.boost.take_if(|b| b.end_tick <= self.s.tick) {
            self.emit(&b.start_id, "boostEnded", "overclock", None, 0);
        }
        // @spec ECO-SLOT-004
        while let Some(i) = self.s.jobs.iter().position(|j| j.due_tick <= self.s.tick) {
            let j = self.s.jobs.remove(i);
            self.change(|m| m.bank(&j.feature, j.level, j.bonus_bps))?;
            self.emit(&j.start_id, "jobFinished", &j.feature, None, j.level);
        }
        self.stages(false)?;
        if let Some(next) = self.planned()?.filter(|n| self.books.affords(&n.price)) {
            let id = format!("repeat.{}.{}", self.rules.catalog.research[next.project].feature, next.level);
            self.start(next, id)?;
        }
        if away && paid {
            self.automate()?;
        }
        Ok(span)
    }
    // @spec ECO-REB-003, ECO-REB-004, ECO-REB-009, ECO-REB-011, ECO-AUTO-020, ECO-AUTO-022
    fn decide(&mut self, action: Action, id: &str) -> Result<(), Fault> {
        self.s.away = None;
        let c = self.rules.catalog;
        match action {
            Action::Buy { item, levels, .. } => {
                let price = self.cost(item, levels);
                self.books.pay(&price);
                let level = self.change(|m| m.install(item, levels))?;
                self.emit(id, "purchase", self.rules.id(item), Some(&price), level);
            }
            Action::Overclock => self.start_overclock(id)?,
            Action::StartResearch { project, .. } => self.start(self.next(project), id.into())?,
            Action::PlanOn { order, ceiling } => {
                self.s.plan = Some(Plan { ceiling: ceiling.to_string(), order: order.iter().map(|&p| c.research[p].feature.clone()).collect() });
                self.ceiling = Some(ceiling);
            }
            Action::PlanOff => (self.s.plan, self.ceiling) = (None, None),
            Action::Learn { skill, .. } => {
                let all = self.with(skill);
                self.change(|m| m.plant(&all))?;
                self.emit(id, "learned", &self.rules.skills[skill].rule.item, None, 1);
            }
            Action::Rebuild { skills, .. } => {
                let drops = self.s.skills.iter().any(|k| !skills.iter().any(|&i| self.rules.skills[i].rule.item == k.item));
                let planned = |m: &Self| c.plan_skill.as_ref().is_some_and(|id| m.learned(id).is_some());
                let had = planned(&self);
                self.change(|m| m.plant(&skills))?;
                if had && !planned(&self) {
                    (self.s.plan, self.ceiling) = (None, None);
                }
                self.s.rebuild &= !drops;
                self.emit(id, "rebuilt", "skills", None, skills.len() as u64);
            }
            Action::SetOrders(orders) => self.s.orders = orders,
        }
        Ok(())
    }
    fn finish(mut self) -> (SkillsState, Vec<Effect>) {
        (self.s.cycles, self.s.cycles_remainder) = split(&self.books.cycles);
        (self.s.operations, self.s.ops_remainder) = split(&self.books.operations);
        (self.s.speed, self.s.price_level) = (self.speed.to_string(), self.price_level.to_string());
        (self.s, self.books.effects)
    }
}

/// A save from which a history starts: one of these rules, or an older one that moves here first.
pub trait Start: Sized {
    /// Whether the save comes from older rules.
    const ENTERS: bool = true;
    /// The save in the shape of rule 4, and what happened on the way.
    fn enter(self, catalog: &SkillsCatalog, initial_tick: u64) -> Result<(SkillsState, Vec<Effect>), Fault>;
}
impl Start for SkillsState {
    const ENTERS: bool = false;
    fn enter(self, _: &SkillsCatalog, _: u64) -> Result<(SkillsState, Vec<Effect>), Fault> {
        Ok((self, vec![]))
    }
}
impl Start for DesignsState {
    fn enter(self, catalog: &SkillsCatalog, _: u64) -> Result<(SkillsState, Vec<Effect>), Fault> {
        convert(self, catalog).map(|s| (s, vec![]))
    }
}
impl Start for MachinesState {
    fn enter(self, catalog: &SkillsCatalog, initial_tick: u64) -> Result<(SkillsState, Vec<Effect>), Fault> {
        through_designs(self, catalog, initial_tick)
    }
}
impl Start for State {
    fn enter(self, catalog: &SkillsCatalog, initial_tick: u64) -> Result<(SkillsState, Vec<Effect>), Fault> {
        through_designs(self, catalog, initial_tick)
    }
}
/// Older saves first enter rule 3, with everything of this catalog but the goals of that rule.
// @spec ECO-MOVE-019
fn through_designs<S: designs::Start>(state: S, c: &SkillsCatalog, initial_tick: u64) -> Result<(SkillsState, Vec<Effect>), Fault> {
    let old = DesignsCatalog {
        away_seconds: c.away_seconds, boost: c.boost.clone(), catalog_id: c.catalog_id.clone(), designs: c.designs.clone(), milestones: c.milestones.clone(), minimum_build: c.minimum_build,
        parts: c.parts.clone(), plan_from: c.plan_from.clone(), research: c.research.clone(), rule_version: 3, stages: earlier_stages(c), start_cycles: c.start_cycles.clone(), state_version: 3,
        upgrades: c.upgrades.iter().map(|u| LevelledRule { compounds: None, ..u.clone() }).collect(),
    };
    let (state, effects) = designs::arrive(&old, state, initial_tick)?;
    Ok((convert(state, c)?, effects))
}

// @spec ECO-VER-012, ECO-VER-014, ECO-VER-015, ECO-GOAL-006, CAT-MIG-019, CAT-MIG-020, CAT-MIG-021
pub fn evaluate<S: Start>(input: EvaluateSkills<S>, digest: String) -> Result<Evaluated<SkillsState>, Fault> {
    let EvaluateInput { catalog, context, continuation, events, state } = input;
    let rules = Rules::new(&catalog)?;
    let actions = events.iter().map(|e| parse(&e.action, &rules, true)).collect::<Result<Vec<_>, _>>()?;
    check_time(&events, &context)?;
    let (machine, from) = match continuation {
        Some(c) if c.digest != digest => return Err(Fault::Malformed),
        Some(c) => (Skills::new(&rules, c.state, Counted { ordinal: c.ordinal, intervals: c.income_intervals })?, (c.event_index as usize, c.elapsed)),
        None => {
            let entering = S::ENTERS && state.is_some();
            let (start, before) = state.map_or_else(|| Ok((rules.genesis(), vec![])), |s| s.enter(&catalog, context.initial_tick))?;
            let mut fresh = Skills::new(&rules, start, Counted { ordinal: before.len() as u64, intervals: 0 })?;
            if context.initial_tick != fresh.s.tick {
                return Err(Fault::InvalidState);
            }
            fresh.books.effects = before;
            if let Some(by) = fresh.follow()? {
                let stage = fresh.s.goal.feature.clone();
                fresh.emit(&stage, "goal", &stage, None, by);
            }
            fresh.raise();
            fresh.stages(entering)?;
            (fresh, (0, 0))
        }
    };
    play(machine, &events, actions, &context, from, digest)
}

/// Prices one action without changing anything, and says what the machine does before and after it.
// @spec ECO-CON-025, ECO-CON-026, ECO-CON-027
pub fn quote(input: QuoteInput<SkillsCatalog, SkillsState, SkillsMove>) -> Result<SkillsQuoted, Fault> {
    let rules = Rules::new(&input.catalog)?;
    let mut machine = Skills::new(&rules, input.state, Counted::default())?;
    machine.follow()?;
    machine.raise();
    let action = parse(&input.action, &rules, false)?.ok_or(Fault::Malformed)?;
    if let Some(reason) = machine.refusal(&action) {
        return Ok(SkillsQuoted::Refused { allowed: false, reason });
    }
    let (mut price, present) = (Some(machine.price(&action).to_string()), machine.output()?);
    let (mut most, mut seconds, mut insights) = (None, None, None);
    match action {
        Action::Buy { item, levels, .. } => {
            most = Some(machine.most(item, &machine.balance()));
            machine.change(|m| m.install(item, levels))?;
        }
        // As if this level alone had finished, whatever else runs.
        Action::StartResearch { project, .. } => {
            let (rule, next) = (&input.catalog.research[project], machine.next(project));
            let done = machine.s.research.iter().find(|r| r.feature == rule.feature).map_or(0, |r| r.level);
            seconds = Some(machine.length(&next)?);
            machine.change(|m| m.bank(&rule.feature, done + 1, rule.bonus_bps))?;
        }
        Action::Learn { skill, .. } => {
            (price, insights) = (None, Some(machine.worth(skill)));
            let all = machine.with(skill);
            machine.change(|m| m.plant(&all))?;
        }
        Action::Rebuild { skills, .. } => {
            (price, insights) = (None, Some(skills.iter().map(|&k| machine.worth(k)).sum()));
            machine.change(|m| m.plant(&skills))?;
        }
        _ => {
            let fresh = machine.overclock()?;
            machine.boost(fresh, "")?;
        }
    }
    let SkillsOutput { away, growing, growing_skills, labs, overclock, part_prices, rates, research_time, shares } = machine.output()?;
    Ok(SkillsQuoted::Allowed { allowed: true, away, growing, growing_skills, insights, labs, most, overclock, part_prices, present: Box::new(present), price, rates, research_time, seconds, shares })
}
