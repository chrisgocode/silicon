//! Rule version 5, networks: numbers of parts without a practical limit, a fourth part, branches that split, tasks (jobs to
//! the player), a Grand Challenge and Breakthroughs. Everything else is as under rule 4.
//! Rule version 6, fixed prices: a stage multiplies production and nothing else. Its state has the fields of version 5, with a
//! price level that is always 1.

use std::cell::RefCell;

use num_bigint::BigUint;

use crate::Fault;
use crate::designs::{MOST_UPGRADES, Ratio, small};
use crate::history::{Books, Counted, Machine, check_time, play, presence, split, tick, until};
use crate::model::*;
use crate::skills::{self, first_orders, points};

pub type EvaluateNetworks<S> = EvaluateInput<NetworksCatalog, S, NetworksMove, NetworksState>;

const ONE: u64 = 10_000;
/// How many things an effect can raise.
const KINDS: usize = NetworkRaises::AutoTasks as usize + 1;
const MOST_RESERVE: u64 = 9000;
/// The most levels of upgrades that one automatic order buys.
const MOST_ORDERED: usize = 100;
/// What a machine that moves to fixed prices gets on top of the parts that make up for its speed, so that no later step comes
/// later than it would have.
const WELCOME: u32 = 20;
/// Every section, in the order in which a machine keeps their numbers.
const PARTS: [NetworkPart; 4] = [NetworkPart::Core, NetworkPart::Memory, NetworkPart::Supply, NetworkPart::Link];

fn name(part: NetworkPart) -> &'static str {
    match part {
        NetworkPart::Core => "core",
        NetworkPart::Memory => "memory",
        NetworkPart::Supply => "supply",
        NetworkPart::Link => "link",
    }
}
fn raised_by(part: NetworkPart) -> NetworkRaises {
    match part {
        NetworkPart::Core => NetworkRaises::Core,
        NetworkPart::Memory => NetworkRaises::Memory,
        NetworkPart::Supply => NetworkRaises::Supply,
        NetworkPart::Link => NetworkRaises::Link,
    }
}
fn is_task(raises: NetworkRaises) -> bool {
    matches!(raises, NetworkRaises::TaskPay | NetworkRaises::TaskWork | NetworkRaises::AutoTasks)
}
fn is_interval(raises: NetworkRaises) -> bool {
    matches!(raises, NetworkRaises::Orders | NetworkRaises::AutoOverclock)
}

/// Something that Cycles can buy, by its place in the catalog.
#[derive(Clone, Copy, PartialEq)]
enum Item {
    Part(usize),
    Upgrade(usize),
    Design(usize),
}
/// What a player asked for, with every field already checked. Everything is named by its place in the catalog.
enum Action {
    Buy { item: Item, levels: BigUint, quoted: Option<BigUint> },
    Overclock,
    StartResearch { project: usize, quoted: Option<BigUint> },
    PlanOn { order: Vec<usize>, ceiling: BigUint },
    PlanOff,
    Learn { skill: usize, quoted: Option<u64> },
    Rebuild { skills: Vec<usize>, quoted: Option<u64> },
    SetOrders(Orders),
    StartTask(usize),
    SetAutoTasks(bool),
    ChooseBreakthrough(usize),
}
/// `quoted` is true for journal events, which must state the price the player saw. `None` only lets time pass.
// @spec ECO-COUNT-003, ECO-NEXT-007, ECO-TASK-020, ECO-BREAK-006
fn parse(asked: &NetworksMove, rules: &Rules, quoted: bool) -> Result<Option<Action>, Fault> {
    // What an action uses is taken out, and nothing may be left.
    let mut rest = asked.clone();
    fn all(names: Vec<String>, find: impl Fn(&str) -> Option<usize>) -> Result<Vec<usize>, Fault> {
        names.iter().try_fold(vec![], |mut found, name| {
            let one = find(name).filter(|x| !found.contains(x)).ok_or(Fault::Malformed)?;
            found.push(one);
            Ok(found)
        })
    }
    let insights = |stated: Option<u64>| if stated.is_some() == quoted && stated.is_none_or(|n| n <= MAX_INTEGER) { Ok(stated) } else { Err(Fault::Malformed) };
    let mut item = |find: &dyn Fn(&str) -> Option<usize>| rest.item.take().and_then(|id| find(&id)).ok_or(Fault::Malformed);
    let action = match asked.kind.as_str() {
        "buy" => {
            let item = rest.item.take().and_then(|id| rules.item(&id)).ok_or(Fault::Malformed)?;
            let levels = amount(&rest.levels.take().ok_or(Fault::Malformed)?).ok().filter(|n| *n != BigUint::ZERO).ok_or(Fault::Malformed)?;
            Some(Action::Buy { item, levels, quoted: quoted_price(&rest.quoted_cost.take(), quoted)? })
        }
        "startResearch" => Some(Action::StartResearch { project: item(&|id| rules.project(id))?, quoted: quoted_price(&rest.quoted_cost.take(), quoted)? }),
        "overclock" => Some(Action::Overclock),
        "learn" => Some(Action::Learn { skill: item(&|id| rules.skill(id))?, quoted: insights(rest.quoted_insights.take())? }),
        "rebuild" => {
            let skills = all(rest.skills.take().ok_or(Fault::Malformed)?, |id| rules.skill(id))?;
            Some(Action::Rebuild { skills, quoted: insights(rest.quoted_insights.take())? })
        }
        "startTask" => Some(Action::StartTask(item(&|id| rules.kind(id))?)),
        "chooseBreakthrough" => Some(Action::ChooseBreakthrough(item(&|id| rules.breakthrough(id))?)),
        "wait" if quoted => None,
        "planOff" if quoted => Some(Action::PlanOff),
        "planOn" if quoted => {
            let order = all(rest.order.take().filter(|o| !o.is_empty()).ok_or(Fault::Malformed)?, |id| rules.project(id))?;
            Some(Action::PlanOn { order, ceiling: amount(&rest.ceiling.take().ok_or(Fault::Malformed)?)? })
        }
        "setOrders" if quoted => Some(Action::SetOrders(rest.orders.take().filter(|o| o.reserve_bps <= MOST_RESERVE).ok_or(Fault::Malformed)?)),
        "setAutoTasks" if quoted => Some(Action::SetAutoTasks(rest.on.take().ok_or(Fault::Malformed)?)),
        _ => return Err(Fault::Malformed),
    };
    let NetworksMove { ceiling: None, item: None, kind: _, levels: None, on: None, order: None, orders: None, quoted_cost: None, quoted_insights: None, skills: None } = rest else {
        return Err(Fault::Malformed);
    };
    Ok(action)
}

/// A skill and where it stands in the tree.
struct Place<'a> {
    branch: usize,
    depth: usize,
    /// The depth of the place that opens this one.
    opener: Option<usize>,
    rule: &'a NetworkSkill,
}
/// One step of the list that runs through all stages. A stage is the first of its own steps.
struct Rung<'a> {
    stage: &'a str,
    number: u64,
    goal: BigUint,
    insights: u64,
}
/// Rules with their amounts parsed once.
struct Rules<'a> {
    catalog: &'a NetworksCatalog,
    /// Base prices in the order of the catalog.
    parts: Vec<BigUint>,
    limits: Vec<BigUint>,
    upgrades: Vec<BigUint>,
    designs: Vec<BigUint>,
    needs: Vec<Vec<(NetworkPart, BigUint)>>,
    projects: Vec<BigUint>,
    milestones: Vec<BigUint>,
    /// The goal of each Challenge in milli-Operations.
    challenges: Vec<BigUint>,
    /// Every step with its threshold in milli-Operations.
    ladder: Vec<Rung<'a>>,
    skills: Vec<Place<'a>>,
    /// The first stage that brings a rebuild, which is the one that opens power.
    rebuilds: usize,
    /// Whether a factor can grow with a part, by what it raises.
    growing: [bool; KINDS],
    /// Whether prices stand still when a stage is reached, as from rule 6 on.
    fixed: bool,
}
impl<'a> Rules<'a> {
    // @spec ECO-PATH-002, ECO-VER-025, ECO-COST-006
    fn new(c: &'a NetworksCatalog) -> Result<Self, Fault> {
        if !matches!((c.rule_version, c.state_version), (5, 5) | (6, 6)) {
            return Err(Fault::VersionMismatch);
        }
        let fixed = c.rule_version > 5;
        let mut skills = vec![];
        for (branch, b) in c.tree.iter().enumerate() {
            // An opener stands before what it opens.
            if b.after.as_ref().is_some_and(|after| after.len() != b.places.len() || after.iter().enumerate().any(|(depth, &opener)| opener > depth)) {
                return Err(Fault::Malformed);
            }
            for (depth, place) in b.places.iter().enumerate() {
                let opener = b.after.as_ref().map_or(depth, |after| after[depth]).checked_sub(1);
                skills.extend(place.iter().map(|rule| Place { branch, depth, opener, rule }));
            }
        }
        let effects = || skills.iter().flat_map(|k| &k.rule.effects).chain(c.designs.iter().flat_map(|d| &d.effects)).chain(c.breakthroughs.iter().flat_map(|b| &b.effects));
        let positive = [c.boost.duration, c.tasks.overclock].into_iter()
            .chain(c.parts.iter().map(|p| p.rate))
            .chain(c.upgrades.iter().flat_map(|u| [u.bonus, u.limit, u.growth.into()]))
            .chain(c.research.iter().flat_map(|p| [p.bonus_bps, p.limit, p.seconds, p.cost_power.into()]))
            .chain(c.stages.iter().flat_map(|s| [s.speed, s.prices]))
            .chain(c.tasks.lengths.iter().map(|l| l.seconds))
            .chain(skills.iter().map(|k| k.rule.cost))
            .chain(effects().flat_map(|e| [e.bonus, e.grows.as_ref().map_or(1, |g| g.every), e.grows.as_ref().and_then(|g| g.most).unwrap_or(1)]));
        let paid = c.stages.iter().flat_map(|s| [s.insights, s.away_seconds.unwrap_or(0)].into_iter().chain(s.steps.iter().map(|x| x.insights)));
        let others = [c.away_seconds, c.minimum_build, c.boost.cooldown, c.boost.cycles_factor, c.boost.ops_factor].into_iter().chain(paid)
            .chain(c.tasks.lengths.iter().flat_map(|l| [l.cycles_bps, l.lab_bps])).chain(c.tasks.kinds.iter().map(|k| k.insights)).chain(c.challenges.iter().map(|x| x.task_bps));
        let steep = c.upgrades.iter().any(|u| u.limit > MOST_UPGRADES || u.growth > 100) || c.research.iter().any(|p| p.cost_power > 3);
        // Seconds and points off cannot multiply each other. An upgrade that adds up leaves the field out.
        let plain = [Effects::AwaySeconds, Effects::OverclockSeconds, Effects::PartPrices, Effects::ResearchTime];
        let odd = c.upgrades.iter().any(|u| u.compounds == Some(false) || u.compounds.is_some() && plain.iter().any(|&p| u.raises.is(p)) || u.raises.older().is_none() && u.raises != NetworkRaises::Link);
        let complete = c.parts.len() == PARTS.len() && PARTS.iter().all(|&item| c.parts.iter().any(|p| p.item == item)) && !c.stages.is_empty();
        let sized = c.tasks.kinds.iter().all(|k| c.tasks.lengths.iter().any(|l| l.length == k.length));
        if positive.into_iter().any(|n| n == 0 || n > MAX_INTEGER) || others.into_iter().any(|n| n > MAX_INTEGER) || steep || odd || fixed && c.stages.iter().any(|s| s.prices != 1) || !complete || !sized || c.plan_skill.as_ref().is_some_and(|id| !skills.iter().any(|k| k.rule.item == *id)) {
            return Err(Fault::Malformed);
        }
        let amounts = |all: Vec<&String>| all.into_iter().map(|t| amount(t)).collect::<Result<Vec<_>, _>>();
        let numbers = |all: Vec<&String>| amounts(all).and_then(|all| if all.contains(&BigUint::ZERO) { Err(Fault::Malformed) } else { Ok(all) });
        amounts(c.earlier_goals.iter().map(|g| &g.operations).chain([&c.start_cycles]).collect())?;
        let mut ladder = vec![];
        for s in &c.stages {
            for (index, (operations, insights)) in [(&s.operations, s.insights)].into_iter().chain(s.steps.iter().map(|x| (&x.operations, x.insights))).enumerate() {
                ladder.push(Rung { stage: &s.feature, number: index as u64 + 1, goal: amount(operations)? * 1000u32, insights });
            }
        }
        let mut growing = [false; KINDS];
        for e in effects().filter(|e| e.grows.as_ref().is_some_and(|g| matches!(g.with, NetworkGrower::Core | NetworkGrower::Memory | NetworkGrower::Supply | NetworkGrower::Link))) {
            growing[e.raises as usize] = true;
        }
        // These two are part of every other factor.
        if growing[NetworkRaises::Levels as usize] || growing[NetworkRaises::Projects as usize] {
            growing = [true; KINDS];
        }
        let power = c.parts.iter().find(|p| p.item == NetworkPart::Supply).and_then(|p| p.from.as_ref());
        Ok(Rules {
            catalog: c,
            parts: amounts(c.parts.iter().map(|p| &p.base_cost).collect())?,
            limits: numbers(c.parts.iter().map(|p| &p.limit).collect())?,
            upgrades: amounts(c.upgrades.iter().map(|u| &u.base_cost).collect())?,
            designs: amounts(c.designs.iter().map(|d| &d.base_cost).collect())?,
            needs: c.designs.iter().map(|d| Ok(d.needs.iter().map(|n| n.item).zip(numbers(d.needs.iter().map(|n| &n.count).collect())?).collect())).collect::<Result<_, _>>()?,
            projects: amounts(c.research.iter().map(|p| &p.base_cost).collect())?,
            milestones: numbers(c.milestones.iter().collect())?,
            challenges: numbers(c.challenges.iter().map(|x| &x.operations).collect())?.into_iter().map(|n| n * 1000u32).collect(),
            growing, ladder, skills, fixed,
            rebuilds: power.and_then(|f| c.stages.iter().position(|s| s.feature == *f)).unwrap_or(0),
        })
    }
    fn item(&self, id: &str) -> Option<Item> {
        self.catalog.parts.iter().position(|p| name(p.item) == id).map(Item::Part)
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
    fn kind(&self, id: &str) -> Option<usize> {
        self.catalog.tasks.kinds.iter().position(|k| k.item == id)
    }
    fn breakthrough(&self, id: &str) -> Option<usize> {
        self.catalog.breakthroughs.iter().position(|b| b.item == id)
    }
    /// The next stage that a machine without some of them is heading for, or the last one.
    fn heading(&self, reached: impl Fn(&str) -> bool) -> Milestone {
        let stages = &self.catalog.stages;
        let next = stages.iter().find(|s| !reached(&s.feature)).unwrap_or(&stages[stages.len() - 1]);
        Milestone { feature: next.feature.clone(), operations: next.operations.clone() }
    }
    // @spec ECO-VER-024, ECO-VER-026
    fn genesis(&self) -> NetworksState {
        NetworksState {
            away: None, boost: None, breakthroughs: vec![], challenge: None, challenges_done: vec![], cooldown_until: 0, cores: "1".into(), cycles: self.catalog.start_cycles.clone(), cycles_remainder: 0, designs: vec![],
            goal: self.heading(|_| false), insights: 0, jobs: vec![], links: "0".into(), memory: "1".into(), operations: "0".into(), ops_remainder: 0, orders: first_orders(), plan: None, price_level: "1".into(), rebuild: false,
            research: vec![], skills: vec![], speed: "1".into(), state_version: self.catalog.state_version, steps: 0, supplies: "0".into(), tasks: no_tasks(), tick: 0, unlocks: vec![], upgrades: vec![],
        }
    }
}
fn no_tasks() -> Tasks {
    Tasks { auto: true, finished: vec![], lab_seconds: 0, running: vec![] }
}
/// A save of rule 4 in the shape of rule 5, before it moves with its goal.
// @spec ECO-MOVE-028, ECO-MOVE-029, ECO-MOVE-030
fn convert(old: SkillsState) -> Result<NetworksState, Fault> {
    if old.state_version != 4 {
        return Err(Fault::VersionMismatch);
    }
    Ok(NetworksState {
        away: old.away, boost: old.boost, breakthroughs: vec![], challenge: None, challenges_done: vec![], cooldown_until: old.cooldown_until, cores: old.cores.to_string(), cycles: old.cycles, cycles_remainder: old.cycles_remainder,
        designs: old.designs.into_iter().map(|d| Banked { bonuses: vec![d.bonus], item: d.item }).collect(), goal: old.goal, insights: old.insights, jobs: old.jobs, links: "0".into(), memory: old.memory.to_string(),
        operations: old.operations, ops_remainder: old.ops_remainder, orders: old.orders, plan: old.plan, price_level: old.price_level, rebuild: old.rebuild, research: old.research, skills: old.skills, speed: old.speed,
        state_version: 5, steps: old.steps, supplies: old.supplies.to_string(), tasks: no_tasks(), tick: old.tick, unlocks: old.unlocks, upgrades: old.upgrades,
    })
}

/// A running task with its numbers parsed. `kind` is its place in the catalog.
struct Work {
    kind: usize,
    start_id: String,
    seconds: u64,
    size: BigUint,
    done: BigUint,
    pay: BigUint,
}
impl Work {
    /// The least that a paid second adds, so that a task never takes longer than its length.
    // @spec ECO-TASK-010, ECO-TASK-017, ECO-TASK-022
    fn least(&self) -> BigUint {
        (&self.size + self.seconds - 1u32) / self.seconds
    }
}
/// The Challenge that runs.
struct Trial {
    item: String,
    goal: BigUint,
    done: BigUint,
}
/// What one second is worth, in milli-units. It holds until something happens to the machine.
#[derive(Clone)]
struct Pace {
    away: bool,
    operations: BigUint,
    cycles: BigUint,
    /// What it adds to a task and to a Challenge.
    work: BigUint,
    trial: BigUint,
}
/// A machine while it is being evaluated. Parts, tasks and the Challenge leave the state and return at the end.
struct Networks<'a> {
    rules: &'a Rules<'a>,
    s: NetworksState,
    books: Books,
    speed: BigUint,
    price_level: BigUint,
    /// The highest price of the plan in force.
    ceiling: Option<BigUint>,
    /// In the order of `PARTS`.
    counts: [BigUint; 4],
    tasks: Vec<Work>,
    trial: Option<Trial>,
    pace: Option<Pace>,
    /// The place in the rules of every learned skill, in the order of the state.
    known: Vec<Option<usize>>,
    /// Every factor worked out since something that it depends on changed, by what it raises.
    factors: RefCell<[Option<Ratio>; KINDS]>,
    /// Whether everything owned is known to stand in the order of the catalog.
    sorted: bool,
}
/// The first level of a project that is neither finished nor running, and its price.
struct Next {
    project: usize,
    level: u64,
    price: BigUint,
}
/// A task as it would start now. Size and pay are in thousandths.
struct Offer {
    seconds: u64,
    size: BigUint,
    pay: BigUint,
}

impl<'a> Networks<'a> {
    fn new(rules: &'a Rules<'a>, mut s: NetworksState, counted: Counted) -> Result<Self, Fault> {
        if s.state_version != rules.catalog.state_version {
            return Err(Fault::VersionMismatch);
        }
        let books = Books::new((&s.cycles, s.cycles_remainder), (&s.operations, s.ops_remainder), counted)?;
        let (speed, price_level) = (amount(&s.speed)?, amount(&s.price_level)?);
        let ceiling = s.plan.as_ref().map(|p| amount(&p.ceiling)).transpose()?;
        for j in &s.jobs {
            amount(&j.paid)?;
        }
        // @spec ECO-COUNT-001
        let counts = [amount(&s.cores)?, amount(&s.memory)?, amount(&s.supplies)?, amount(&s.links)?];
        let tasks = std::mem::take(&mut s.tasks.running).into_iter().map(|t| {
            let kind = rules.kind(&t.item).ok_or(Fault::InvalidState)?;
            Ok(Work { kind, start_id: t.start_id, seconds: t.seconds, size: amount(&t.size)?, done: amount(&t.done)?, pay: amount(&t.pay)? })
        }).collect::<Result<Vec<_>, _>>()?;
        let trial = s.challenge.take().map(|x| Ok(Trial { goal: amount(&x.goal)?, done: amount(&x.done)?, item: x.item })).transpose()?;
        let boost = s.boost.as_ref().map_or([0; 3], |b| [b.end_tick, b.cycles_bps, b.ops_bps]);
        let away = s.away.as_ref().map_or([0; 2], |a| [a.used, a.allowance]);
        let numbers = [s.tick, s.cooldown_until, s.steps, s.insights, s.tasks.lab_seconds];
        // Every effect of a learned skill has its bonus. An interval of zero would never end.
        let whole = s.skills.iter().all(|k| k.cost <= MAX_INTEGER && k.bonuses.iter().all(|&b| b > 0) && rules.skill(&k.item).is_none_or(|i| rules.skills[i].rule.effects.len() == k.bonuses.len()));
        let sound = s.cycles_remainder <= 999 && s.ops_remainder <= 999 && counts[0] != BigUint::ZERO && counts[1] != BigUint::ZERO && away[0] <= away[1] && s.orders.reserve_bps <= MOST_RESERVE
            && speed != BigUint::ZERO && price_level != BigUint::ZERO && whole && tasks.iter().all(|t| t.seconds > 0 && t.seconds <= MAX_INTEGER)
            && numbers.iter().chain(&boost).chain(&away).chain(s.unlocks.iter().map(|u| &u.tick)).chain(s.designs.iter().chain(&s.breakthroughs).flat_map(|d| &d.bonuses)).chain(s.skills.iter().flat_map(|k| &k.bonuses))
                .chain(s.tasks.finished.iter().map(|f| &f.count)).chain(s.jobs.iter().flat_map(|j| [&j.level, &j.due_tick, &j.bonus_bps])).chain(s.research.iter().flat_map(|r| [&r.level, &r.bonus_bps]))
                .chain(s.upgrades.iter().flat_map(|u| [&u.level, &u.bonus])).all(|&n| n <= MAX_INTEGER);
        if !sound {
            return Err(Fault::InvalidState);
        }
        let known = s.skills.iter().map(|k| rules.skill(&k.item)).collect();
        Ok(Networks { rules, s, books, speed, price_level, ceiling, counts, tasks, trial, pace: None, known, factors: RefCell::default(), sorted: false })
    }
    /// If the goal a machine is heading for has risen, the machine grows by the same factor, and the factor is returned.
    // @spec ECO-TASK-016, ECO-CHAL-007, ECO-GOAL-008
    fn follow(&mut self) -> Result<Option<u64>, Fault> {
        self.still()?;
        let stage = self.rules.catalog.stages.iter().find(|s| s.feature == self.s.goal.feature).ok_or(Fault::InvalidState)?;
        let (next, kept) = (amount(&stage.operations)?, amount(&self.s.goal.operations)?);
        if kept == BigUint::ZERO {
            return Err(Fault::InvalidState);
        }
        self.s.goal.operations = stage.operations.clone();
        if next <= kept {
            return Ok(None);
        }
        // Under fixed prices only the share of the way stays. A later list has its own prices for what comes later.
        if self.rules.fixed {
            self.books.operations = Ratio(&self.books.operations * &next, kept).ceil();
            self.books.check()?;
            return Ok(None);
        }
        let by = Ratio(next, kept).ceil();
        for milli in [&mut self.books.operations, &mut self.books.cycles] {
            *milli *= &by;
        }
        self.speed *= &by;
        self.price_level *= &by;
        self.raise_ceiling(&by);
        self.swell(&by);
        if let Some(t) = &mut self.trial {
            t.goal *= &by;
            t.done *= &by;
        }
        self.books.check()?;
        small(by).map(Some)
    }
    /// A machine under fixed prices has no price level of its own.
    // @spec ECO-VER-025
    fn still(&self) -> Result<(), Fault> {
        if self.rules.fixed && self.price_level != BigUint::from(1u32) { Err(Fault::InvalidState) } else { Ok(()) }
    }
    /// Brings a machine whose prices rose with its stages to fixed prices. Speed becomes that of a new machine at this stage, and
    /// parts more than make up for the difference, so nothing it makes falls. The next step is reached at once.
    // @spec ECO-MOVE-037, ECO-MOVE-038, ECO-MOVE-039, ECO-MOVE-040
    fn stand_still(&mut self) -> Result<(), Fault> {
        let stages = &self.rules.catalog.stages;
        let next = stages.iter().find(|s| !self.reached(&s.feature)).unwrap_or(&stages[stages.len() - 1]);
        let (goal, kept) = (amount(&next.operations)?, amount(&self.s.goal.operations)?);
        if kept == BigUint::ZERO {
            return Err(Fault::InvalidState);
        }
        let anew = stages.iter().filter(|s| self.reached(&s.feature)).fold(BigUint::from(1u32), |speed, s| speed * s.speed);
        let speed = anew.max(Ratio(self.speed.clone(), self.price_level.clone()).ceil());
        let more = Ratio(self.speed.clone(), speed.clone()).ceil() * WELCOME;
        for part in PARTS {
            self.set(part, self.count(part) * &more);
        }
        (self.speed, self.price_level) = (speed, 1u32.into());
        // Whatever stands before a stage that was reached counts as reached.
        let ladder = &self.rules.ladder;
        let done = ladder.iter().rposition(|r| r.number == 1 && self.reached(r.stage)).map_or(0, |i| i + 1).max(self.s.steps as usize);
        let due = match ladder.get(done) {
            Some(rung) => rung.goal.clone(),
            None => Ratio(&self.books.operations * goal, kept).floor().max(ladder[ladder.len() - 1].goal.clone()),
        };
        let books = &mut self.books;
        books.operations = due.max(std::mem::take(&mut books.operations));
        books.cycles = books.operations.clone().max(std::mem::take(&mut books.cycles));
        let balance = split(&books.cycles).0;
        books.check()?;
        if let (Some(plan), Some(ceiling)) = (&mut self.s.plan, &mut self.ceiling) {
            let balance = amount(&balance)?;
            if *ceiling < balance {
                (*ceiling, plan.ceiling) = (balance.clone(), balance.to_string());
            }
        }
        self.s.goal.operations = next.operations.clone();
        self.s.goal.feature = next.feature.clone();
        Ok(())
    }
    fn raise_ceiling(&mut self, by: &BigUint) {
        if let (Some(plan), Some(ceiling)) = (&mut self.s.plan, &mut self.ceiling) {
            *ceiling *= by;
            plan.ceiling = ceiling.to_string();
        }
    }
    /// Running tasks grow with prices, so that nothing is lost. Lab time does not.
    // @spec ECO-TASK-015
    fn swell(&mut self, by: &BigUint) {
        for t in &mut self.tasks {
            t.size *= by;
            t.done *= by;
            if self.rules.catalog.tasks.kinds[t.kind].pays == Pays::Cycles {
                t.pay *= by;
            }
        }
    }
    /// Whatever the catalog in force makes better is improved, and nothing is made worse. A running Overclock and the time
    /// left of a project stay as they are, and so does the goal of a running Challenge.
    // @spec ECO-MOVE-034, ECO-MOVE-035, ECO-CHAL-006
    fn raise(&mut self) {
        let (c, rules) = (self.rules.catalog, self.rules);
        for own in &mut self.s.upgrades {
            if let Some(u) = c.upgrades.iter().find(|u| u.item == own.item) {
                let compounds = u.compounds.is_some();
                let mut worth = points(u.bonus, compounds, 0, own.level.min(u.limit)).unwrap_or(MAX_INTEGER);
                // A save that has more than its levels are worth now gets the levels that are worth it.
                while compounds && own.level < u.limit && worth < own.bonus {
                    worth = points(u.bonus, compounds, worth, 1).unwrap_or(MAX_INTEGER);
                    own.level += 1;
                }
                own.bonus = own.bonus.max(worth);
            }
        }
        // An effect that the catalog adds comes with what is owned.
        fn better(own: &mut Banked, effects: &[NetworkEffect]) {
            own.bonuses = effects.iter().enumerate().map(|(i, e)| own.bonuses.get(i).map_or(e.bonus, |&b| b.max(e.bonus))).collect();
        }
        for own in &mut self.s.designs {
            if let Some(i) = rules.design(&own.item) {
                better(own, &c.designs[i].effects);
            }
        }
        for own in &mut self.s.breakthroughs {
            if let Some(i) = rules.breakthrough(&own.item) {
                better(own, &c.breakthroughs[i].effects);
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
                    *bonus = if is_interval(effect.raises) { effect.bonus.min(*bonus) } else { effect.bonus.max(*bonus) };
                }
            }
        }
        let paid = rules.ladder.iter().take(self.s.steps as usize).map(|r| r.insights).sum::<u64>();
        self.s.insights = self.s.insights.max(paid.min(MAX_INTEGER));
        self.sort();
    }
    fn sort(&mut self) {
        let rules = self.rules;
        self.s.upgrades.sort_by_cached_key(|u| rules.upgrade(&u.item));
        self.s.designs.sort_by_cached_key(|d| rules.design(&d.item));
        self.s.research.sort_by_cached_key(|r| rules.project(&r.feature));
        self.s.skills.sort_by_cached_key(|k| rules.skill(&k.item));
        self.s.breakthroughs.sort_by_cached_key(|b| rules.breakthrough(&b.item));
        self.s.tasks.finished.sort_by_cached_key(|f| rules.kind(&f.item));
        // Whatever is owned changes only together with its order.
        self.known = self.s.skills.iter().map(|k| rules.skill(&k.item)).collect();
        *self.factors.get_mut() = Default::default();
        self.sorted = true;
    }
    /// An upgrade got stronger. Only what it raises is worked out again, unless that is part of every other factor.
    fn stronger(&mut self, raises: NetworkRaises) {
        let factors = self.factors.get_mut();
        if matches!(raises, NetworkRaises::Levels | NetworkRaises::Projects) {
            *factors = Default::default();
        } else {
            factors[raises as usize] = None;
        }
    }
    /// The only way to change a count. What grows with a part is worked out again.
    fn set(&mut self, part: NetworkPart, count: BigUint) {
        self.counts[part as usize] = count;
        for (factor, grows) in self.factors.get_mut().iter_mut().zip(self.rules.growing) {
            if grows {
                *factor = None;
            }
        }
    }
    /// Everything that changes a rate also has an effect, so the pace is worked out again only then.
    fn emit(&mut self, source: &str, kind: &str, target: &str, cost: Option<&BigUint>, level: u64) {
        self.pace = None;
        self.books.emit(self.s.tick, source, kind, target, cost, level);
    }
    fn note(&mut self, source: &str, kind: &str, target: &str) -> &mut Effect {
        self.pace = None;
        self.books.note(self.s.tick, source, kind, target)
    }
    fn reached(&self, stage: &str) -> bool {
        self.s.unlocks.iter().any(|u| u.feature == stage)
    }
    fn count(&self, part: NetworkPart) -> &BigUint {
        &self.counts[part as usize]
    }
    /// Whether a part counts, because its stage was reached.
    fn opened(&self, part: &NetworkPartRule) -> bool {
        part.from.as_ref().is_none_or(|f| self.reached(f))
    }

    // MARK: Bonuses

    /// The bonus of one effect as things stand. A skill that is not learned yet counts itself.
    // @spec ECO-COUNT-006
    fn grown(&self, effect: &NetworkEffect, bonus: u64, skill: Option<&str>) -> BigUint {
        let Some(g) = &effect.grows else { return bonus.into() };
        let part = |part| self.count(part) / g.every * bonus;
        let have = |n: u64| BigUint::from(n / g.every) * bonus;
        let all = match g.with {
            NetworkGrower::Core => part(NetworkPart::Core),
            NetworkGrower::Memory => part(NetworkPart::Memory),
            NetworkGrower::Supply => part(NetworkPart::Supply),
            NetworkGrower::Link => part(NetworkPart::Link),
            // Counted one ahead, so that something helps from the start.
            NetworkGrower::Research => have(self.s.research.iter().map(|r| r.level).sum::<u64>() + 1),
            NetworkGrower::Designs => have(self.s.designs.len() as u64 + 1),
            NetworkGrower::Skills => have(self.s.skills.len() as u64 + u64::from(skill.is_none_or(|id| self.learned(id).is_none()))),
        };
        g.most.map_or(all.clone(), |most| all.min(most.into()))
    }
    fn learned(&self, item: &str) -> Option<&Learned> {
        self.s.skills.iter().find(|k| k.item == item)
    }
    /// What the learned skills give to one kind of bonus, one entry for each effect.
    fn taught(&self, raises: NetworkRaises) -> Vec<BigUint> {
        let mut all = vec![];
        for (own, known) in self.s.skills.iter().zip(&self.known) {
            let &Some(i) = known else { continue };
            let effects = self.rules.skills[i].rule.effects.iter().zip(&own.bonuses).filter(|(e, _)| e.raises == raises);
            all.extend(effects.map(|(e, &bonus)| self.grown(e, bonus, Some(&own.item))));
        }
        all
    }
    /// The bonuses of every owned entry that raises something: from upgrades, from projects and from the rest.
    // @spec ECO-NET-003, ECO-NET-004, ECO-BREAK-004
    fn owned(&self, raises: NetworkRaises) -> [Vec<BigUint>; 3] {
        let c = self.rules.catalog;
        let upgrades = c.upgrades.iter().filter(|u| raises == u.raises).filter_map(|u| self.s.upgrades.iter().find(|o| o.item == u.item)).map(|o| o.bonus.into());
        let projects = c.research.iter().filter(|p| raises.is(p.raises)).filter_map(|p| self.s.research.iter().find(|o| o.feature == p.feature)).map(|o| o.bonus_bps.into());
        let mut others = self.taught(raises);
        let mut bank = |effects: &[NetworkEffect], own: &[Banked], item: &str| {
            if effects.iter().any(|e| e.raises == raises) && let Some(own) = own.iter().find(|o| o.item == item) {
                others.extend(effects.iter().zip(&own.bonuses).filter(|(e, _)| e.raises == raises).map(|(e, &bonus)| self.grown(e, bonus, None)));
            }
        };
        c.designs.iter().for_each(|d| bank(&d.effects, &self.s.designs, &d.item));
        c.breakthroughs.iter().for_each(|b| bank(&b.effects, &self.s.breakthroughs, &b.item));
        [upgrades.collect(), projects.collect(), others]
    }
    /// Each entry is a factor of its own, and nothing is rounded.
    fn factor(&self, raises: NetworkRaises) -> Ratio {
        if let Some(known) = &self.factors.borrow()[raises as usize] {
            return known.clone();
        }
        let fresh = self.multiplied(raises);
        self.factors.borrow_mut()[raises as usize] = Some(fresh.clone());
        fresh
    }
    fn multiplied(&self, raises: NetworkRaises) -> Ratio {
        let [upgrades, projects, others] = self.owned(raises);
        let mut all = Ratio::whole(1u32);
        if matches!(raises, NetworkRaises::PartPrices | NetworkRaises::ResearchTime) {
            // The release service keeps every discount far from the whole price. One point always stays, so nothing divides by zero.
            for points in upgrades.into_iter().chain(projects).chain(others) {
                all = all.times(&share(ONE - points.min((ONE - 1).into())));
            }
            return all;
        }
        for (entries, strengthened) in [(upgrades, NetworkRaises::Levels), (projects, NetworkRaises::Projects)] {
            if entries.is_empty() {
                continue;
            }
            let by = if raises == strengthened { Ratio::whole(1u32) } else { self.factor(strengthened) };
            for points in entries {
                all = all.times(&if by.1 == by.0 { share(points + ONE) } else { Ratio(&by.1 * ONE + &by.0 * points, &by.1 * ONE) });
            }
        }
        others.into_iter().fold(all, |all, points| all.times(&share(points + ONE)))
    }
    fn seconds(&self, raises: NetworkRaises) -> BigUint {
        self.owned(raises).into_iter().flatten().sum()
    }
    /// How many projects or tasks can run at once.
    fn slots(&self, raises: NetworkRaises) -> Result<u64, Fault> {
        small(self.taught(raises).into_iter().sum::<BigUint>() + 1u32)
    }
    /// The seconds away between two automatic starts or orders. The shortest counts.
    fn interval(&self, raises: NetworkRaises) -> Result<Option<u64>, Fault> {
        self.taught(raises).into_iter().min().map(small).transpose().map(|i| i.filter(|&i| i > 0))
    }

    // MARK: Production

    /// The milestones that a part has reached.
    fn doubled(&self, part: NetworkPart) -> u32 {
        self.rules.milestones.iter().filter(|&m| self.count(part) >= m).count() as u32
    }
    /// What every part that counts contributes, in the order of the catalog.
    // @spec ECO-LINK-001
    fn contributions(&self) -> Vec<(NetworkPart, Ratio)> {
        let stronger = self.factor(NetworkRaises::Doublings);
        self.rules.catalog.parts.iter().filter(|p| self.opened(p)).map(|p| {
            let doubled = self.doubled(p.item);
            let whole = (self.count(p.item) * p.rate * stronger.0.pow(doubled)) << doubled;
            (p.item, Ratio(whole, stronger.1.pow(doubled)).times(&self.factor(raised_by(p.item))))
        }).collect()
    }
    /// Production per second in milli-units before anything that concerns only Operations, Cycles, time away or Overclock.
    fn base(&self) -> Ratio {
        self.contributions().iter().fold(Ratio::whole(0u32), |sum, part| sum.plus(&part.1)).times(&Ratio::whole(&self.speed * 1000u32)).times(&self.factor(NetworkRaises::Production))
    }
    /// Milli-Operations or milli-Cycles per second, rounded down once.
    fn rate(&self, base: &Ratio, raises: NetworkRaises, bps: u64) -> BigUint {
        base.clone().times(&self.factor(raises)).times(&Ratio(bps.into(), ONE.into())).floor()
    }
    fn away_base(&self, base: &Ratio) -> Ratio {
        base.clone().times(&self.factor(NetworkRaises::Away))
    }
    /// Operations without Overclock and without what concerns time away. Tasks and Challenges are measured in it.
    fn normal(&self, base: &Ratio) -> BigUint {
        self.rate(base, NetworkRaises::Operations, ONE)
    }
    // @spec ECO-TASK-005, ECO-CHAL-002
    fn pace(&mut self, away: bool) -> Pace {
        if let Some(p) = self.pace.as_ref().filter(|p| p.away == away) {
            return p.clone();
        }
        let base = self.base();
        let on = self.s.boost.as_ref().filter(|b| self.s.tick < b.end_tick);
        let (ops, cycles) = on.map_or((ONE, ONE), |b| (b.ops_bps, b.cycles_bps));
        let shared = if away { self.away_base(&base) } else { base.clone() };
        let trial = self.normal(&base) * on.map_or(1, |_| self.rules.catalog.tasks.overclock);
        let work = Ratio::whole(trial.clone()).times(&self.factor(NetworkRaises::TaskWork)).floor();
        let pace = Pace { away, operations: self.rate(&shared, NetworkRaises::Operations, ops), cycles: self.rate(&shared, NetworkRaises::Cycles, cycles), work, trial };
        self.pace = Some(pace.clone());
        pace
    }
    /// The base, the coolers and what the stages add.
    // @spec ECO-NET-001, ECO-NET-002
    fn allowance(&self) -> Result<u64, Fault> {
        let stages = self.rules.catalog.stages.iter().filter_map(|s| s.away_seconds.filter(|_| self.reached(&s.feature)));
        small(self.seconds(NetworkRaises::AwaySeconds) + self.rules.catalog.away_seconds + stages.sum::<u64>())
    }
    /// What an Overclock would be if it started now.
    fn overclock(&self) -> Result<Strength, Fault> {
        let (b, strength) = (&self.rules.catalog.boost, self.factor(NetworkRaises::Overclock));
        let bps = |factor: u64| small(Ratio::whole(BigUint::from(factor) * ONE).times(&strength).floor());
        let length = Ratio::whole(self.seconds(NetworkRaises::OverclockSeconds) + b.duration).times(&self.factor(NetworkRaises::OverclockLength));
        Ok(Strength { cycles_bps: bps(b.cycles_factor)?, ops_bps: bps(b.ops_factor)?, seconds: small(length.floor())? })
    }
    // @spec ECO-CON-028
    fn output(&self) -> Result<NetworksOutput, Fault> {
        let all = self.contributions();
        let sum = all.iter().fold(Ratio::whole(0u32), |sum, part| sum.plus(&part.1));
        // Every machine has a core, so the sum is never zero.
        let shares = all.into_iter().map(|(item, part)| Ok(NetworkShare { bps: small(part.times(&Ratio::whole(ONE)).over(&sum).floor())?, item })).collect::<Result<_, _>>()?;
        let base = self.base();
        let on = self.s.boost.as_ref().filter(|b| self.s.tick < b.end_tick).map_or((ONE, ONE), |b| (b.ops_bps, b.cycles_bps));
        let rates = |base: &Ratio, bps: (u64, u64)| Rates { cycles_milli: self.rate(base, NetworkRaises::Cycles, bps.1).to_string(), operations_milli: self.rate(base, NetworkRaises::Operations, bps.0).to_string() };
        let millionths = |raises| small(self.factor(raises).times(&Ratio::whole(1_000_000u32)).floor());
        let growing = |item: &str, effects: &[NetworkEffect], own: Option<&[u64]>, skill: Option<&str>| {
            let bonuses = effects.iter().enumerate().map(|(i, e)| small(self.grown(e, own.map_or(e.bonus, |o| o[i]), skill)));
            Ok(Banked { bonuses: bonuses.collect::<Result<_, _>>()?, item: item.into() })
        };
        let grows = |effects: &[NetworkEffect]| effects.iter().any(|e| e.grows.is_some());
        let designs = self.rules.catalog.designs.iter().filter(|d| grows(&d.effects)).map(|d| growing(&d.item, &d.effects, self.s.designs.iter().find(|o| o.item == d.item).map(|o| &o.bonuses[..]), None));
        let skills = self.rules.skills.iter().map(|k| k.rule).filter(|k| grows(&k.effects)).map(|k| growing(&k.item, &k.effects, self.learned(&k.item).map(|o| &o.bonuses[..]), Some(&k.item)));
        Ok(NetworksOutput {
            away: AwayOutput { rates: rates(&self.away_base(&base), (ONE, ONE)), seconds: self.allowance()? },
            growing: designs.collect::<Result<_, _>>()?,
            growing_skills: skills.collect::<Result<_, _>>()?,
            labs: self.slots(NetworkRaises::Labs)?,
            overclock: self.overclock()?,
            part_prices: millionths(NetworkRaises::PartPrices)?,
            rates: rates(&base, on),
            research_time: millionths(NetworkRaises::ResearchTime)?,
            shares,
            tasks: TaskOutput { pay: millionths(NetworkRaises::TaskPay)?, slots: self.slots(NetworkRaises::TaskSlots)?, work: millionths(NetworkRaises::TaskWork)? },
        })
    }

    // MARK: Prices

    fn upgraded(&self, upgrade: usize) -> u64 {
        self.s.upgrades.iter().find(|u| u.item == self.rules.catalog.upgrades[upgrade].item).map_or(0, |u| u.level)
    }
    fn built(&self, design: usize) -> bool {
        self.s.designs.iter().any(|d| d.item == self.rules.catalog.designs[design].item)
    }
    fn level(&self, item: Item) -> BigUint {
        match item {
            Item::Part(i) => self.count(self.rules.catalog.parts[i].item).clone(),
            Item::Upgrade(i) => self.upgraded(i).into(),
            Item::Design(i) => u32::from(self.built(i)).into(),
        }
    }
    fn limit(&self, item: Item) -> BigUint {
        match item {
            Item::Part(i) => self.rules.limits[i].clone(),
            Item::Upgrade(i) => self.rules.catalog.upgrades[i].limit.into(),
            Item::Design(_) => 1u32.into(),
        }
    }
    /// Whether the machine has what an item needs to be on sale. A design that is owned is never locked again.
    // @spec ECO-LINK-003
    fn open(&self, item: Item) -> bool {
        let c = self.rules.catalog;
        let from = match item {
            Item::Part(i) => c.parts[i].from.as_ref(),
            Item::Upgrade(i) => Some(&c.upgrades[i].from),
            Item::Design(i) if self.built(i) => return true,
            Item::Design(i) if self.rules.needs[i].iter().any(|(part, count)| self.count(*part) < count) => return false,
            Item::Design(i) => c.designs[i].from.as_ref(),
        };
        from.is_none_or(|f| self.reached(f))
    }
    fn on_sale(&self, item: Item) -> bool {
        self.open(item) && self.level(item) < self.limit(item)
    }
    /// The price of further levels, bought together. `levels` is within the limit.
    // @spec ECO-COUNT-002
    fn cost(&self, item: Item, levels: &BigUint) -> BigUint {
        match item {
            Item::Part(i) => self.part_cost(i, levels, &self.factor(NetworkRaises::PartPrices)),
            Item::Upgrade(i) => self.steps(i).take(usize::try_from(levels).unwrap_or(0)).sum(),
            Item::Design(i) => &self.rules.designs[i] * &self.price_level,
        }
    }
    fn part_cost(&self, part: usize, levels: &BigUint, discount: &Ratio) -> BigUint {
        // The sum of (n - 1)^2 up to a level, in one step.
        let squares = |n: &BigUint| if *n == BigUint::ZERO { BigUint::ZERO } else { (n - 1u32) * n * (n * 2u32 - 1u32) / 6u32 };
        let own = self.count(self.rules.catalog.parts[part].item);
        Ratio((squares(&(own + levels)) - squares(own)) * &self.rules.parts[part] * &self.price_level * &discount.0, discount.1.clone()).ceil()
    }
    /// The price of each further level of an upgrade, from the next one on.
    fn steps(&self, upgrade: usize) -> impl Iterator<Item = BigUint> {
        let (base, growth) = (&self.rules.upgrades[upgrade], self.rules.catalog.upgrades[upgrade].growth);
        let own = self.upgraded(upgrade) as u32;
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
    /// How many further levels an amount pays for. For a part the range doubles first and is then halved.
    // @spec ECO-COUNT-004
    fn most(&self, item: Item, money: &BigUint) -> BigUint {
        let (own, limit) = (self.level(item), self.limit(item));
        let room = if own < limit { limit - own } else { BigUint::ZERO };
        let part = match item {
            Item::Upgrade(i) => {
                let mut total = BigUint::ZERO;
                return self.steps(i).take(usize::try_from(&room).unwrap_or(0)).take_while(|price| { total += price; total <= *money }).count().into();
            }
            Item::Design(_) => return if room != BigUint::ZERO && self.cost(item, &room) <= *money { room } else { BigUint::ZERO },
            Item::Part(i) => i,
        };
        let discount = self.factor(NetworkRaises::PartPrices);
        let pays = |levels: &BigUint| self.part_cost(part, levels, &discount) <= *money;
        let (mut low, mut high) = (BigUint::ZERO, BigUint::from(1u32));
        while high < room && pays(&high) {
            low = high.clone();
            high <<= 1;
        }
        high = high.min(room);
        while low < high {
            let middle = (&low + &high + 1u32) >> 1;
            if pays(&middle) { low = middle } else { high = middle - 1u32 }
        }
        low
    }
    fn next(&self, project: usize) -> Next {
        let rule = &self.rules.catalog.research[project];
        let running = self.s.jobs.iter().filter(|j| j.feature == rule.feature).count() as u64;
        let level = self.s.research.iter().find(|r| r.feature == rule.feature).map_or(0, |r| r.level) + running + 1;
        Next { project, level, price: &self.rules.projects[project] * BigUint::from(level).pow(rule.cost_power) * &self.price_level }
    }
    /// The seconds that a level of a project takes if it starts now. It never ends before a lower level of the same project.
    fn length(&self, next: &Next) -> Result<u64, Fault> {
        let rule = &self.rules.catalog.research[next.project];
        let own = small(Ratio::whole(BigUint::from(rule.seconds) * next.level).times(&self.factor(NetworkRaises::ResearchTime)).ceil())?;
        Ok(self.s.jobs.iter().filter(|j| j.feature == rule.feature).map(|j| j.due_tick.saturating_sub(self.s.tick)).fold(own, u64::max))
    }
    fn price(&self, action: &Action) -> BigUint {
        match action {
            Action::Buy { item, levels, .. } => self.cost(*item, levels),
            Action::StartResearch { project, .. } => self.next(*project).price,
            _ => BigUint::ZERO,
        }
    }
    /// What a skill costs now: what is held for it, or what the catalog asks.
    fn worth(&self, skill: usize) -> u64 {
        let rule = self.rules.skills[skill].rule;
        self.learned(&rule.item).map_or(rule.cost, |k| k.cost)
    }
    /// The Insights that no learned skill holds.
    fn spendable(&self) -> u64 {
        self.s.skills.iter().fold(self.s.insights, |left, k| left.saturating_sub(k.cost))
    }
    /// Whether the places allow a skill next to those named, and the machine has something for it to act on.
    // @spec ECO-PATH-001, ECO-PATH-003, ECO-PATH-004, ECO-PATH-005, ECO-PATH-006
    fn learnable(&self, skill: usize, named: impl Fn(usize) -> bool) -> bool {
        let (c, all, own) = (self.rules.catalog, &self.rules.skills, &self.rules.skills[skill]);
        let near = |depth: usize| all.iter().enumerate().any(|(i, k)| k.branch == own.branch && k.depth == depth && i != skill && named(i));
        let gate = |step: &String| self.rules.ladder.iter().take(self.s.steps as usize).any(|r| format!("{}.{}", r.stage, r.number) == *step);
        if self.s.insights == 0 || !c.tree[own.branch].from.as_ref().is_none_or(gate) || own.opener.is_some_and(|depth| !near(depth)) || near(own.depth) {
            return false;
        }
        own.rule.effects.iter().any(|e| match e.raises {
            NetworkRaises::Doublings => c.parts.iter().any(|p| self.opened(p) && self.doubled(p.item) > 0),
            NetworkRaises::Projects => c.research.iter().any(|p| !matches!(p.raises, Effects::PartPrices | Effects::ResearchTime) && self.s.research.iter().any(|r| r.feature == p.feature && r.level > 0)),
            NetworkRaises::Levels => c.upgrades.iter().any(|u| !matches!(u.raises, NetworkRaises::PartPrices | NetworkRaises::ResearchTime | NetworkRaises::AwaySeconds | NetworkRaises::OverclockSeconds) && self.s.upgrades.iter().any(|o| o.item == u.item && o.level > 0)),
            NetworkRaises::Supply | NetworkRaises::Link => c.parts.iter().any(|p| raised_by(p.item) == e.raises && self.opened(p)),
            raises if is_task(raises) => self.reached(&c.tasks.from),
            _ => true,
        })
    }
    fn knows(&self, skill: usize) -> bool {
        self.learned(&self.rules.skills[skill].rule.item).is_some()
    }

    // MARK: Tasks

    /// How often a kind was done.
    fn finished(&self, kind: usize) -> u64 {
        self.s.tasks.finished.iter().find(|f| f.item == self.rules.catalog.tasks.kinds[kind].item).map_or(0, |f| f.count)
    }
    /// One kind of each length: of those that do not run the one done least often, and the first on equal numbers.
    // @spec ECO-TASK-011
    fn offers(&self) -> Vec<usize> {
        let c = &self.rules.catalog.tasks;
        if !self.reached(&c.from) {
            return vec![];
        }
        c.lengths.iter().filter_map(|l| (0..c.kinds.len()).filter(|&k| c.kinds[k].length == l.length && !self.tasks.iter().any(|t| t.kind == k)).min_by_key(|&k| self.finished(k))).collect()
    }
    /// A task as it would start now.
    // @spec ECO-TASK-001, ECO-TASK-002, ECO-TASK-003, ECO-TASK-004
    fn offer(&self, kind: usize) -> Result<Offer, Fault> {
        let c = &self.rules.catalog.tasks;
        // The catalog has a length for every kind.
        let length = c.lengths.iter().find(|l| l.length == c.kinds[kind].length).ok_or(Fault::Malformed)?;
        let base = self.base();
        let size = self.normal(&base) * length.seconds;
        let pay = if c.kinds[kind].pays == Pays::LabTime {
            BigUint::from(length.seconds) * 1000u32 * length.lab_bps / ONE
        } else {
            let alone = Ratio::whole(self.rate(&self.away_base(&base), NetworkRaises::Cycles, ONE));
            // Without a skill that starts Overclock by itself nothing is added. An Overclock never covers more than its interval.
            let more = match self.interval(NetworkRaises::AutoOverclock)? {
                Some(every) => {
                    let on = self.overclock()?;
                    alone.clone().times(&Ratio(BigUint::from(on.cycles_bps.saturating_sub(ONE)) * on.seconds.min(every), BigUint::from(ONE) * every))
                }
                None => Ratio::whole(0u32),
            };
            alone.plus(&more).times(&Ratio(BigUint::from(length.seconds) * length.cycles_bps, ONE.into())).floor()
        };
        Ok(Offer { seconds: length.seconds, size, pay })
    }
    /// What a task pays with the bonuses of this moment, in thousandths. Lab time comes in whole seconds.
    // @spec ECO-TASK-008
    fn paid(&self, kind: usize, pay: &BigUint) -> BigUint {
        let all = Ratio::whole(pay.clone()).times(&self.factor(NetworkRaises::TaskPay));
        match self.rules.catalog.tasks.kinds[kind].pays {
            Pays::Cycles => all.floor(),
            Pays::LabTime => all.floor() / 1000u32 * 1000u32,
        }
    }
    fn start_task(&mut self, kind: usize, id: String) -> Result<(), Fault> {
        let Offer { seconds, size, pay } = self.offer(kind)?;
        self.note(&id, "taskStarted", &self.rules.catalog.tasks.kinds[kind].item);
        self.tasks.push(Work { kind, start_id: id, seconds, size, done: BigUint::ZERO, pay });
        Ok(())
    }
    /// Pays tasks whose work is done, first started first. True if a Challenge ended.
    // @spec ECO-TASK-007, ECO-TASK-009, ECO-TASK-014, ECO-CHAL-003, ECO-CHAL-004, ECO-CHAL-009
    fn settle(&mut self) -> Result<bool, Fault> {
        let c = self.rules.catalog;
        while let Some(i) = self.tasks.iter().position(|t| t.done >= t.size) {
            let t = self.tasks.remove(i);
            let (kind, pay) = (&c.tasks.kinds[t.kind], self.paid(t.kind, &t.pay));
            if kind.pays == Pays::Cycles {
                self.books.cycles += &pay;
                self.books.check()?;
                self.note(&t.start_id, "taskFinished", &kind.item).cycles_milli = Some(pay.to_string());
            } else {
                let seconds = small(pay / 1000u32)?;
                self.s.tasks.lab_seconds = tick(&[self.s.tasks.lab_seconds, seconds])?;
                self.note(&t.start_id, "taskFinished", &kind.item).lab_seconds = Some(seconds);
            }
            if let Some(f) = self.s.tasks.finished.iter_mut().find(|f| f.item == kind.item) {
                f.count += 1;
            } else {
                self.s.tasks.finished.push(Finished { count: 1, item: kind.item.clone() });
                self.sort();
                self.s.insights = tick(&[self.s.insights, kind.insights])?;
                if kind.insights > 0 {
                    self.note(&t.start_id, "insights", &kind.item).insights = Some(kind.insights);
                }
            }
            if let Some(trial) = &mut self.trial && let Some(rule) = c.challenges.iter().find(|x| x.item == trial.item) {
                trial.done += &trial.goal * rule.task_bps / ONE;
            }
        }
        let Some(t) = self.trial.take_if(|t| t.done >= t.goal) else { return Ok(false) };
        self.note(&t.item, "challengeFinished", &t.item);
        self.s.challenges_done.push(t.item);
        Ok(true)
    }
    /// The place in the catalog of the Challenge that starts next.
    fn waiting(&self) -> Option<usize> {
        if self.trial.is_some() {
            return None;
        }
        self.rules.catalog.challenges.iter().position(|x| self.reached(&x.from) && !self.s.challenges_done.contains(&x.item))
    }
    /// Lab time takes the project that ends first to its last second, then the next one.
    // @spec ECO-HOURS-001, ECO-HOURS-002, ECO-HOURS-003
    fn shorten(&mut self) {
        if self.s.tasks.lab_seconds == 0 {
            return;
        }
        let mut order: Vec<_> = (0..self.s.jobs.len()).collect();
        order.sort_by_key(|&i| self.s.jobs[i].due_tick);
        for i in order {
            let by = self.s.jobs[i].due_tick.saturating_sub(self.s.tick + 1).min(self.s.tasks.lab_seconds);
            self.s.jobs[i].due_tick -= by;
            self.s.tasks.lab_seconds -= by;
        }
    }
    /// Whether the machine takes tasks by itself while it is away, and has a slot and an offer for one.
    // @spec ECO-NEXT-003
    fn takes_tasks(&self) -> Result<bool, Fault> {
        Ok(self.s.tasks.auto && !self.taught(NetworkRaises::AutoTasks).is_empty() && (self.tasks.len() as u64) < self.slots(NetworkRaises::TaskSlots)? && !self.offers().is_empty())
    }

    // MARK: Changes

    /// Whatever improves the machine acts at once on a running Overclock and on running projects, and nothing ever acts
    /// against them.
    // @spec ECO-BREAK-005
    fn change<T>(&mut self, apply: impl FnOnce(&mut Self) -> Result<T, Fault>) -> Result<T, Fault> {
        let at = self.s.tick;
        let boosted = self.s.boost.as_ref().is_some_and(|b| at < b.end_tick);
        let old = if boosted { Some(self.overclock()?) } else { None };
        let share = (!self.s.jobs.is_empty()).then(|| self.factor(NetworkRaises::ResearchTime));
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
            let now = self.factor(NetworkRaises::ResearchTime);
            if &now.0 * &share.1 < &share.0 * &now.1 {
                for j in &mut self.s.jobs {
                    let left = Ratio::whole(j.due_tick.saturating_sub(at)).times(&now).over(&share).ceil();
                    j.due_tick = tick(&[at, small(left)?])?;
                }
            }
        }
        Ok(result)
    }
    /// Adds levels without charging for them.
    fn install(&mut self, item: Item, levels: &BigUint) -> Result<(), Fault> {
        let c = self.rules.catalog;
        match item {
            Item::Part(i) => self.set(c.parts[i].item, self.count(c.parts[i].item) + levels),
            Item::Upgrade(i) => {
                let (rule, levels) = (&c.upgrades[i], small(levels.clone())?);
                let after = |bonus| points(rule.bonus, rule.compounds.is_some(), bonus, levels).ok_or(Fault::NumericLimit);
                match self.s.upgrades.iter_mut().find(|u| u.item == rule.item) {
                    Some(u) if self.sorted => {
                        (u.level, u.bonus) = (u.level + levels, after(u.bonus)?);
                        self.stronger(rule.raises);
                        return Ok(());
                    }
                    Some(u) => (u.level, u.bonus) = (u.level + levels, after(u.bonus)?),
                    None => self.s.upgrades.push(Installed { bonus: after(0)?, item: rule.item.clone(), level: levels }),
                }
                self.sort();
            }
            Item::Design(i) => {
                self.s.designs.push(bank(&c.designs[i].item, &c.designs[i].effects));
                self.sort();
            }
        }
        Ok(())
    }
    fn study(&mut self, feature: &str, level: u64, bonus: u64) -> Result<(), Fault> {
        match self.s.research.iter_mut().find(|r| r.feature == feature) {
            Some(r) => (r.level, r.bonus_bps) = (level, tick(&[r.bonus_bps, bonus])?),
            None => self.s.research.push(Studied { bonus_bps: bonus, feature: feature.into(), level }),
        }
        self.sort();
        Ok(())
    }
    /// Makes these the learned skills. One that was learned before keeps its cost and bonuses.
    fn plant(&mut self, skills: &[usize]) -> Result<(), Fault> {
        self.s.skills = skills.iter().map(|&i| {
            let rule = self.rules.skills[i].rule;
            self.learned(&rule.item).cloned().unwrap_or_else(|| Learned { bonuses: rule.effects.iter().map(|e| e.bonus).collect(), cost: rule.cost, item: rule.item.clone() })
        }).collect();
        self.sort();
        Ok(())
    }
    fn choose(&mut self, breakthrough: usize) -> Result<(), Fault> {
        let rule = &self.rules.catalog.breakthroughs[breakthrough];
        self.s.breakthroughs.push(bank(&rule.item, &rule.effects));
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
    fn planned(&self) -> Result<Option<Next>, Fault> {
        let (Some(plan), Some(ceiling)) = (&self.s.plan, &self.ceiling) else { return Ok(None) };
        if self.s.jobs.len() as u64 >= self.slots(NetworkRaises::Labs)? {
            return Ok(None);
        }
        let mut order = plan.order.iter().filter_map(|id| self.rules.project(id));
        Ok(order.find_map(|project| {
            let rule = &self.rules.catalog.research[project];
            Some(self.next(project)).filter(|n| self.reached(&rule.from) && n.level <= rule.limit && n.price <= *ceiling)
        }))
    }
    /// Reaches every stage whose threshold is met, one after the other, starts a Challenge that waits, and then records the
    /// steps. A machine that enters these rules is told of its steps in one effect. `later` is true on every tick on which no
    /// Challenge ended.
    // @spec ECO-CHAL-001, ECO-CHAL-005, ECO-MOVE-031, ECO-MOVE-036
    fn stages(&mut self, entering: bool, later: bool) -> Result<(), Fault> {
        let mut fresh = false;
        for (index, stage) in self.rules.catalog.stages.iter().enumerate() {
            let met = self.rules.ladder.iter().any(|r| r.number == 1 && r.stage == stage.feature && self.books.operations >= r.goal);
            if met && !self.reached(&stage.feature) {
                self.s.unlocks.push(Unlock { catalog_id: self.rules.catalog.catalog_id.clone(), feature: stage.feature.clone(), source: stage.feature.clone(), tick: self.s.tick });
                self.arrive(stage)?;
                self.s.rebuild |= index >= self.rules.rebuilds;
                fresh = true;
            }
        }
        self.s.goal = self.rules.heading(|stage| self.reached(stage));
        if (fresh || later) && let Some(i) = self.waiting() {
            let rule = &self.rules.catalog.challenges[i];
            self.trial = Some(Trial { item: rule.item.clone(), goal: self.rules.challenges[i].clone(), done: BigUint::ZERO });
            self.note(&rule.from, "challengeStarted", &rule.item);
        }
        self.climb(entering)
    }
    // @spec ECO-LINK-002, ECO-CHAL-008, ECO-STAGE-014
    fn arrive(&mut self, stage: &NetworkStage) -> Result<(), Fault> {
        self.emit(&stage.feature, "unlock", &stage.feature, None, 1);
        self.speed *= stage.speed;
        self.price_level *= stage.prices;
        self.books.cycles *= stage.prices;
        self.books.check()?;
        self.raise_ceiling(&stage.prices.into());
        self.swell(&stage.prices.into());
        for part in self.rules.catalog.parts.iter().filter(|p| p.from.as_deref() == Some(&stage.feature)) {
            let cores = self.count(NetworkPart::Core).clone();
            if cores > *self.count(part.item) {
                self.note(&stage.feature, "grant", name(part.item)).owned = Some(cores.to_string());
                self.set(part.item, cores);
            }
        }
        Ok(())
    }
    /// Records every step that is met or lies before a stage that was reached.
    fn climb(&mut self, entering: bool) -> Result<(), Fault> {
        let rules = self.rules;
        let to = rules.ladder.iter().rposition(|r| self.books.operations >= r.goal || r.number == 1 && self.reached(r.stage)).map_or(0, |i| i as u64 + 1);
        let (from, before) = (self.s.steps, self.s.insights);
        for rung in rules.ladder.iter().take(to as usize).skip(from as usize) {
            self.s.steps += 1;
            self.s.insights = tick(&[self.s.insights, rung.insights])?;
            if !entering {
                let effect = self.note(&format!("{}.{}", rung.stage, rung.number), "step", rung.stage);
                (effect.level, effect.insights) = (Some(rung.number), Some(rung.insights));
            }
        }
        if entering && to > from {
            let (top, insights) = (&rules.ladder[to as usize - 1], self.s.insights - before);
            let effect = self.note(&format!("{}.{}", top.stage, top.number), "steps", top.stage);
            (effect.level, effect.insights) = (Some(to), Some(insights));
        }
        Ok(())
    }
    /// Starts Overclock. The better values of one that still runs stay.
    fn boost(&mut self, fresh: Strength, id: &str) -> Result<(), Fault> {
        let old = self.s.boost.as_ref().map_or([0; 3], |b| [b.end_tick, b.cycles_bps, b.ops_bps]);
        let end_tick = tick(&[self.s.tick, fresh.seconds])?.max(old[0]);
        self.s.boost = Some(RunningOverclock { cycles_bps: fresh.cycles_bps.max(old[1]), end_tick, ops_bps: fresh.ops_bps.max(old[2]), start_id: id.into() });
        Ok(())
    }
    fn start_overclock(&mut self, id: &str) -> Result<(), Fault> {
        let fresh = self.overclock()?;
        self.boost(fresh, id)?;
        self.s.cooldown_until = tick(&[self.s.tick, self.rules.catalog.boost.cooldown])?;
        self.emit(id, "boostStarted", "overclock", None, 1);
        Ok(())
    }

    // MARK: Automation while away

    /// The seconds of paid time until the machine next acts by itself.
    fn until_automation(&self, used: u64) -> Result<Option<u64>, Fault> {
        let start = self.interval(NetworkRaises::AutoOverclock)?.map(|every| {
            let half = every / 2;
            if used < half { half - used } else { every - (used - half) % every }
        });
        let order = self.interval(NetworkRaises::Orders)?.map(|every| every - used % every);
        // A free slot is filled at the end of the next second.
        let task = self.takes_tasks()?.then_some(1);
        Ok(start.into_iter().chain(order).chain(task).min())
    }
    /// Starts the kind on offer that was done least often, if paid time is left.
    // @spec ECO-NEXT-001, ECO-NEXT-002, ECO-NEXT-004, ECO-NEXT-009
    fn take_task(&mut self) -> Result<(), Fault> {
        if self.s.away.as_ref().is_some_and(|a| a.used < a.allowance) && self.takes_tasks()? {
            let least = self.offers().into_iter().min_by_key(|&k| (self.finished(k), k));
            if let Some(kind) = least {
                self.start_task(kind, format!("auto.task.{}", self.s.tick))?;
            }
        }
        Ok(())
    }
    /// What the machine does last on this tick of an absence that still paid.
    fn automate(&mut self) -> Result<(), Fault> {
        let Some(Absence { allowance, used }) = self.s.away else { return Ok(()) };
        if let Some(every) = self.interval(NetworkRaises::AutoOverclock)? {
            let half = every / 2;
            if used >= half && (used - half) % every == 0 && used < allowance && self.s.tick >= self.s.cooldown_until {
                self.start_overclock(&format!("auto.overclock.{}", self.s.tick))?;
            }
        }
        if self.interval(NetworkRaises::Orders)?.is_some_and(|every| used % every == 0) {
            self.order()?;
        }
        Ok(())
    }
    /// Spends the balance less the reserve: on designs, then on cheap upgrades, then on parts in equal shares.
    fn order(&mut self) -> Result<(), Fault> {
        let (c, one) = (self.rules.catalog, BigUint::from(1u32));
        let balance = self.balance();
        let mut rest = &balance - Ratio(&balance * self.s.orders.reserve_bps, ONE.into()).ceil();
        let (mut designs, mut upgrades, mut parts) = (vec![], vec![(0u64, BigUint::ZERO); c.upgrades.len()], vec![]);
        if self.s.orders.designs {
            for item in (0..c.designs.len()).map(Item::Design) {
                let price = self.cost(item, &one);
                if self.on_sale(item) && price <= rest {
                    self.purchase(item, &one, &price, &mut rest)?;
                    designs.push((item, one.clone(), price));
                }
            }
        }
        if self.s.orders.upgrades {
            // Buying an upgrade changes the price of no other one.
            let price = |m: &Self, i: usize| if m.on_sale(Item::Upgrade(i)) { m.steps(i).next() } else { None };
            let mut sale: Vec<_> = (0..c.upgrades.len()).map(|i| price(self, i)).collect();
            for _ in 0..MOST_ORDERED {
                // Of several smallest ones the first is found.
                let Some((i, cheapest)) = sale.iter().enumerate().filter_map(|(i, p)| p.as_ref().map(|p| (i, p))).min_by(|a, b| a.1.cmp(b.1)) else { break };
                if cheapest * 3u32 > rest {
                    break;
                }
                let cheapest = cheapest.clone();
                self.purchase(Item::Upgrade(i), &one, &cheapest, &mut rest)?;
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
                if levels != BigUint::ZERO {
                    let price = self.cost(item, &levels);
                    self.purchase(item, &levels, &price, &mut rest)?;
                    parts.push((item, levels, price));
                }
            }
        }
        let upgrades = upgrades.into_iter().enumerate().filter(|(_, u)| u.0 > 0).map(|(i, (levels, paid))| (Item::Upgrade(i), levels.into(), paid));
        let source = format!("auto.orders.{}", self.s.tick);
        for (item, levels, paid) in designs.into_iter().chain(upgrades).chain(parts) {
            self.bought(&source, item, &paid).bought = Some(levels.to_string());
        }
        Ok(())
    }
    /// Tells of a purchase that was made.
    fn bought(&mut self, source: &str, item: Item, paid: &BigUint) -> &mut Effect {
        let owned = self.level(item).to_string();
        let effect = self.note(source, "purchase", self.rules.id(item));
        (effect.cycles_delta, effect.owned) = (Some(format!("-{paid}")), Some(owned));
        effect
    }
    fn purchase(&mut self, item: Item, levels: &BigUint, price: &BigUint, rest: &mut BigUint) -> Result<(), Fault> {
        self.books.pay(price);
        *rest -= price;
        self.change(|m| m.install(item, levels))
    }
}
/// So many of the 10,000 points of a whole, in lowest terms. The value is the same, and what is multiplied with it stays short.
fn share(points: BigUint) -> Ratio {
    let Ok(n) = u64::try_from(&points) else { return Ratio(points, ONE.into()) };
    let (mut a, mut b) = (n, ONE);
    while b != 0 {
        (a, b) = (b, a % b);
    }
    Ratio((n / a).into(), (ONE / a).into())
}
/// Something owned, with the bonuses that the catalog gives it now.
fn bank(item: &str, effects: &[NetworkEffect]) -> Banked {
    Banked { bonuses: effects.iter().map(|e| e.bonus).collect(), item: item.into() }
}

impl Machine for Networks<'_> {
    /// Amounts make effects longer than under earlier rules.
    const MOST_EFFECTS: usize = 1500;
    type State = NetworksState;
    type Action = Action;
    fn books(&self) -> &Books {
        &self.books
    }
    /// Reasons are checked in the order the contract gives.
    // @spec ECO-PATH-008, ECO-TASK-012, ECO-TASK-013, ECO-TASK-018, ECO-NEXT-006, ECO-BREAK-001, ECO-BREAK-002, ECO-BREAK-003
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
            Action::SetOrders(_) => return if self.taught(NetworkRaises::Orders).is_empty() { Some("locked") } else { None },
            Action::SetAutoTasks(_) => return if self.taught(NetworkRaises::AutoTasks).is_empty() { Some("locked") } else { None },
            Action::StartTask(kind) => {
                return if !self.offers().contains(kind) {
                    Some("locked")
                } else if self.slots(NetworkRaises::TaskSlots).is_ok_and(|slots| self.tasks.len() as u64 >= slots) {
                    Some("slotBusy")
                } else {
                    None
                };
            }
            Action::ChooseBreakthrough(i) => {
                let rule = &c.breakthroughs[*i];
                return if self.s.breakthroughs.iter().any(|b| b.item == rule.item) {
                    Some("maxLevel")
                } else if self.s.challenges_done.len() > self.s.breakthroughs.len() && self.s.challenges_done.contains(&rule.from) {
                    None
                } else {
                    Some("locked")
                };
            }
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
                if self.slots(NetworkRaises::Labs).is_ok_and(|slots| self.s.jobs.len() as u64 >= slots) {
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
    // @spec ECO-TASK-006, ECO-TASK-019, ECO-ORDER-001, ECO-ORDER-002
    fn advance(&mut self, left: u64, activity: Activity, mode: Mode) -> Result<u64, Fault> {
        let mut span = left;
        let mut stop = |seconds: u64| span = span.min(seconds.max(1));
        let allowance = if self.s.away.is_none() { self.allowance()? } else { 0 };
        let (paid, ends) = presence(&mut self.s.away, activity, mode, allowance);
        if let Some(seconds) = ends {
            stop(seconds);
        }
        let away = activity == Activity::Away && mode != Mode::Season;
        let pace = if paid { Some(self.pace(away)) } else { None };
        if let Some(a) = self.s.away.as_ref().filter(|_| away && paid) && let Some(seconds) = self.until_automation(a.used)? {
            stop(seconds);
        }
        if let Some(b) = &self.s.boost {
            stop(b.end_tick.saturating_sub(self.s.tick));
        }
        for j in &self.s.jobs {
            let due = j.due_tick.saturating_sub(self.s.tick);
            // Lab time that is left over shortens a project at the end of the next second.
            stop(if self.s.tasks.lab_seconds > 0 && due > 2 { 1 } else { due });
        }
        // A Challenge that waits for the one before it starts on the next tick.
        if self.waiting().is_some() {
            stop(1);
        }
        if let Some(pace) = &pace {
            for t in &self.tasks {
                let rate = t.least().max(pace.work.clone());
                if let Some(seconds) = if t.done < t.size { until(&t.size, &t.done, &rate) } else { Some(1) } {
                    stop(seconds);
                }
            }
            if let Some(t) = &self.trial && let Some(seconds) = if t.done < t.goal { until(&t.goal, &t.done, &pace.trial) } else { Some(1) } {
                stop(seconds);
            }
            let ahead = self.rules.ladder.iter().enumerate().filter(|(i, r)| self.books.operations < r.goal && (*i as u64 >= self.s.steps || r.number == 1 && !self.reached(r.stage)));
            if let Some(goal) = ahead.map(|(_, r)| &r.goal).min() && let Some(seconds) = until(goal, &self.books.operations, &pace.operations) {
                stop(seconds);
            }
        }
        if let Some(next) = self.planned()? {
            if self.books.affords(&next.price) {
                stop(1);
            } else if let Some(pace) = &pace && let Some(seconds) = until(&(next.price * 1000u32), &self.books.cycles, &pace.cycles) {
                stop(seconds);
            }
        }

        self.books.count_interval();
        if let Some(pace) = pace {
            self.books.earn(&pace.operations, &pace.cycles, span)?;
            for t in &mut self.tasks {
                t.done += t.least().max(pace.work.clone()) * span;
            }
            if let Some(t) = &mut self.trial {
                t.done += pace.trial * span;
            }
            if mode != Mode::Season && let Some(away) = &mut self.s.away {
                away.used += span;
            }
        }
        self.s.tick += span;

        // What is due now, in the fixed order.
        if let Some(b) = self.s.boost.take_if(|b| b.end_tick <= self.s.tick) {
            self.emit(&b.start_id, "boostEnded", "overclock", None, 0);
        }
        while let Some(i) = self.s.jobs.iter().position(|j| j.due_tick <= self.s.tick) {
            let j = self.s.jobs.remove(i);
            self.change(|m| m.study(&j.feature, j.level, j.bonus_bps))?;
            self.emit(&j.start_id, "jobFinished", &j.feature, None, j.level);
        }
        let ended = self.settle()?;
        self.stages(false, !ended)?;
        self.shorten();
        if away && paid {
            self.take_task()?;
        }
        if let Some(next) = self.planned()?.filter(|n| self.books.affords(&n.price)) {
            let id = format!("repeat.{}.{}", self.rules.catalog.research[next.project].feature, next.level);
            self.start(next, id)?;
        }
        if away && paid {
            self.automate()?;
        }
        Ok(span)
    }
    // @spec ECO-NEXT-005, ECO-NEXT-008
    fn decide(&mut self, action: Action, id: &str) -> Result<(), Fault> {
        self.s.away = None;
        let c = self.rules.catalog;
        match action {
            Action::Buy { item, levels, .. } => {
                let price = self.cost(item, &levels);
                self.books.pay(&price);
                self.change(|m| m.install(item, &levels))?;
                self.bought(id, item, &price);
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
                let had = planned(self);
                self.change(|m| m.plant(&skills))?;
                if had && !planned(self) {
                    (self.s.plan, self.ceiling) = (None, None);
                }
                self.s.rebuild &= !drops;
                self.emit(id, "rebuilt", "skills", None, skills.len() as u64);
            }
            Action::SetOrders(orders) => self.s.orders = orders,
            Action::StartTask(kind) => self.start_task(kind, id.into())?,
            Action::SetAutoTasks(on) => self.s.tasks.auto = on,
            Action::ChooseBreakthrough(i) => {
                self.change(|m| m.choose(i))?;
                self.note(id, "breakthroughChosen", &c.breakthroughs[i].item);
            }
        }
        Ok(())
    }
    fn finish(mut self) -> (NetworksState, Vec<Effect>) {
        (self.s.cycles, self.s.cycles_remainder) = split(&self.books.cycles);
        (self.s.operations, self.s.ops_remainder) = split(&self.books.operations);
        (self.s.speed, self.s.price_level) = (self.speed.to_string(), self.price_level.to_string());
        [self.s.cores, self.s.memory, self.s.supplies, self.s.links] = self.counts.each_ref().map(BigUint::to_string);
        self.s.tasks.running = self.tasks.into_iter().map(|t| RunningTask {
            done: t.done.to_string(), item: self.rules.catalog.tasks.kinds[t.kind].item.clone(), pay: t.pay.to_string(), seconds: t.seconds, size: t.size.to_string(), start_id: t.start_id,
        }).collect();
        self.s.challenge = self.trial.map(|t| RunningChallenge { done: t.done.to_string(), goal: t.goal.to_string(), item: t.item });
        (self.s, self.books.effects)
    }
}

/// A save from which a history starts: one of these rules, or an older one that moves here first.
pub trait Start: Sized {
    /// Whether the save comes from older rules.
    const ENTERS: bool = true;
    /// The save in the shape of rule 5, and what happened on the way.
    fn enter(self, catalog: &NetworksCatalog, initial_tick: u64) -> Result<(NetworksState, Vec<Effect>), Fault>;
}
impl Start for NetworksState {
    const ENTERS: bool = false;
    fn enter(self, _: &NetworksCatalog, _: u64) -> Result<(NetworksState, Vec<Effect>), Fault> {
        Ok((self, vec![]))
    }
}
// @spec ECO-MOVE-032, ECO-MOVE-033
impl<S: skills::Start> Start for S {
    fn enter(self, catalog: &NetworksCatalog, initial_tick: u64) -> Result<(NetworksState, Vec<Effect>), Fault> {
        let (state, effects) = skills::Start::enter(self, &older(catalog), initial_tick)?;
        Ok((convert(state)?, effects))
    }
}
/// The catalog as rule 4 would read it, for saves that are older still. What no such save can own is left out.
fn older(c: &NetworksCatalog) -> SkillsCatalog {
    let known = |from: &str| c.earlier_goals.iter().any(|g| g.feature == from);
    let part = |part| match part {
        NetworkPart::Core => Some(Part::Core),
        NetworkPart::Memory => Some(Part::Memory),
        NetworkPart::Supply => Some(Part::Supply),
        NetworkPart::Link => None,
    };
    let whole = |text: &str| text.parse::<u64>().ok().filter(|&n| n <= MAX_INTEGER);
    let grows = |g: &NetworkGrowth| {
        let with = match g.with {
            NetworkGrower::Core => Grower::Core,
            NetworkGrower::Memory => Grower::Memory,
            NetworkGrower::Supply => Grower::Supply,
            NetworkGrower::Research => Grower::Research,
            _ => return None,
        };
        Some(Growth { every: g.every, most: g.most, with })
    };
    let design = |d: &NetworkDesign| {
        let first = d.effects.first().filter(|_| d.from.as_deref().is_none_or(known))?;
        Some(DesignRule {
            base_cost: d.base_cost.clone(), bonus: first.bonus, from: d.from.clone(), grows: match &first.grows { Some(g) => Some(grows(g)?), None => None }, item: d.item.clone(), name: d.name.clone(),
            needs: d.needs.iter().map(|n| Some(Need { count: whole(&n.count)?, item: part(n.item)? })).collect::<Option<_>>()?, raises: first.raises.older()?,
        })
    };
    let upgrade = |u: &NetworkUpgrade| {
        let raises = u.raises.older().filter(|_| known(&u.from))?;
        Some(LevelledRule { base_cost: u.base_cost.clone(), bonus: u.bonus, compounds: u.compounds, from: u.from.clone(), growth: u.growth, item: u.item.clone(), limit: u.limit, name: u.name.clone(), raises })
    };
    SkillsCatalog {
        away_seconds: c.away_seconds, boost: c.boost.clone(), catalog_id: c.catalog_id.clone(), designs: c.designs.iter().filter_map(design).collect(), earlier_goals: c.earlier_goals.clone(),
        milestones: c.milestones.iter().filter_map(|m| whole(m)).collect(), minimum_build: c.minimum_build,
        parts: c.parts.iter().filter_map(|p| Some(PartRule { base_cost: p.base_cost.clone(), from: p.from.clone(), item: part(p.item)?, limit: whole(&p.limit).unwrap_or(MAX_INTEGER), rate: p.rate })).collect(),
        plan_from: c.plan_from.clone(), plan_skill: None, research: c.research.clone(), rule_version: 4,
        stages: c.stages.iter().map(|s| SteppedStage { feature: s.feature.clone(), insights: s.insights, operations: s.operations.clone(), prices: s.prices, speed: s.speed, steps: s.steps.clone() }).collect(),
        start_cycles: c.start_cycles.clone(), state_version: 4, tree: vec![], upgrades: c.upgrades.iter().filter_map(upgrade).collect(),
    }
}

// @spec ECO-VER-019, ECO-VER-025, ECO-MOVE-041
pub fn evaluate<S: Start>(input: EvaluateNetworks<S>, digest: String) -> Result<Evaluated<NetworksState>, Fault> {
    let EvaluateInput { catalog, context, continuation, events, state } = input;
    let rules = Rules::new(&catalog)?;
    let actions = events.iter().map(|e| parse(&e.action, &rules, true)).collect::<Result<Vec<_>, _>>()?;
    check_time(&events, &context)?;
    let (machine, from) = match continuation {
        Some(c) if c.digest != digest => return Err(Fault::Malformed),
        Some(c) => (Networks::new(&rules, c.state, Counted { ordinal: c.ordinal, intervals: c.income_intervals })?, (c.event_index as usize, c.elapsed)),
        None => {
            let older = S::ENTERS && state.is_some();
            let (mut start, before) = state.map_or_else(|| Ok((rules.genesis(), vec![])), |s| s.enter(&catalog, context.initial_tick))?;
            let settles = rules.fixed && start.state_version == 5;
            if settles {
                start.state_version = catalog.state_version;
            }
            let mut fresh = Networks::new(&rules, start, Counted { ordinal: before.len() as u64, intervals: 0 })?;
            if context.initial_tick != fresh.s.tick {
                return Err(Fault::InvalidState);
            }
            fresh.books.effects = before;
            if settles {
                fresh.stand_still()?;
                let stage = fresh.s.goal.feature.clone();
                fresh.note(&stage, "fixedPrices", &stage);
            } else if let Some(by) = fresh.follow()? {
                let stage = fresh.s.goal.feature.clone();
                fresh.emit(&stage, "goal", &stage, None, by);
            }
            fresh.raise();
            fresh.stages(older || settles, false)?;
            (fresh, (0, 0))
        }
    };
    play(machine, &events, actions, &context, from, digest)
}

/// Prices one action without changing anything, and says what the machine does before and after it.
// @spec ECO-CON-028, ECO-CON-029, ECO-CON-030
pub fn quote(input: QuoteInput<NetworksCatalog, NetworksState, NetworksMove>) -> Result<NetworksQuoted, Fault> {
    let rules = Rules::new(&input.catalog)?;
    let mut machine = Networks::new(&rules, input.state, Counted::default())?;
    machine.follow()?;
    machine.raise();
    let action = parse(&input.action, &rules, false)?.ok_or(Fault::Malformed)?;
    let refused = machine.refusal(&action);
    if let Action::StartTask(kind) = action && refused.is_none_or(|reason| reason == "slotBusy") {
        let offer = machine.offer(kind)?;
        let work = Ratio::whole(machine.normal(&machine.base())).times(&machine.factor(NetworkRaises::TaskWork)).floor();
        // A machine has a core, so a second is always worth something. The first time that a kind is done it pays Insights.
        let seconds = until(&offer.size, &BigUint::ZERO, &work).map_or(offer.seconds, |s| s.min(offer.seconds));
        let insights = if machine.finished(kind) > 0 { 0 } else { input.catalog.tasks.kinds[kind].insights };
        return Ok(NetworksQuoted::Task { allowed: refused.is_none(), insights, pay: machine.paid(kind, &offer.pay).to_string(), reason: refused, seconds, size: offer.size.to_string() });
    }
    if let Some(reason) = refused {
        return Ok(NetworksQuoted::Refused { allowed: false, reason });
    }
    let (mut price, present) = (Some(machine.price(&action).to_string()), machine.output()?);
    let (mut most, mut seconds, mut insights) = (None, None, None);
    match action {
        Action::Buy { item, levels, .. } => {
            most = Some(machine.most(item, &machine.balance()).to_string());
            machine.change(|m| m.install(item, &levels))?;
        }
        // As if this level alone had finished, whatever else runs.
        Action::StartResearch { project, .. } => {
            let (rule, next) = (&input.catalog.research[project], machine.next(project));
            let done = machine.s.research.iter().find(|r| r.feature == rule.feature).map_or(0, |r| r.level);
            seconds = Some(machine.length(&next)?);
            machine.change(|m| m.study(&rule.feature, done + 1, rule.bonus_bps))?;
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
        Action::ChooseBreakthrough(i) => {
            price = None;
            machine.change(|m| m.choose(i))?;
        }
        _ => {
            let fresh = machine.overclock()?;
            machine.boost(fresh, "")?;
        }
    }
    let NetworksOutput { away, growing, growing_skills, labs, overclock, part_prices, rates, research_time, shares, tasks } = machine.output()?;
    Ok(NetworksQuoted::Allowed { allowed: true, away, growing, growing_skills, insights, labs, most, overclock, part_prices, present: Box::new(present), price, rates, research_time, seconds, shares, tasks })
}
