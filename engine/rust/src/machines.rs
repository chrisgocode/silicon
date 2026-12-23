//! Rule version 2, the Machines era: stages that multiply, three production limits, upgrades and research plans.

use num_bigint::BigUint;

use crate::Fault;
use crate::history::{Books, Counted, Machine, check_time, play, presence, split, tick, until};
use crate::model::*;

pub type EvaluateMachines<S> = EvaluateInput<MachinesCatalog, S, MachinesMove, MachinesState>;

const ONE: u64 = 10_000;
const MOST_LEVELS: u64 = 1000;

/// Something with levels that Cycles can buy.
#[derive(Clone, Copy, PartialEq)]
enum Item {
    /// Its place in the catalog's list of parts, and what it is.
    Part(usize, Part),
    Cooler,
    Upgrade(usize),
}
/// What a player asked for, with every field already checked. Projects are named by their place in the catalog.
enum Action {
    Buy { item: Item, levels: u64, quoted: Option<BigUint> },
    Overclock,
    StartResearch { project: usize, quoted: Option<BigUint> },
    PlanOn { order: Vec<usize>, ceiling: BigUint },
    PlanOff,
}
impl MachinesMove {
    /// `quoted` is true for journal events, which must state the price the player saw. `None` only lets time pass.
    // @spec ECO-VER-004, ECO-PART-011, ECO-PLAN-011
    fn parse(&self, rules: &Rules, quoted: bool) -> Result<Option<Action>, Fault> {
        let cost = || quoted_price(&self.quoted_cost, quoted);
        let free = self.quoted_cost.is_none();
        Ok(Some(match (self.kind.as_str(), self.item.as_deref(), self.levels, &self.order, &self.ceiling) {
            ("buy", Some(item), Some(levels @ 1..=MOST_LEVELS), None, None) => Action::Buy { item: rules.item(item).ok_or(Fault::Malformed)?, levels, quoted: cost()? },
            ("startResearch", Some(item), None, None, None) => Action::StartResearch { project: rules.project(item).ok_or(Fault::Malformed)?, quoted: cost()? },
            ("overclock", None, None, None, None) if free => Action::Overclock,
            ("wait", None, None, None, None) if quoted && free => return Ok(None),
            ("planOff", None, None, None, None) if quoted && free => Action::PlanOff,
            ("planOn", None, None, Some(names), Some(ceiling)) if quoted && free && !names.is_empty() => {
                let mut order = vec![];
                for name in names {
                    let project = rules.project(name).filter(|p| !order.contains(p)).ok_or(Fault::Malformed)?;
                    order.push(project);
                }
                Action::PlanOn { order, ceiling: amount(ceiling)? }
            }
            _ => return Err(Fault::Malformed),
        }))
    }
}

/// Rules with their amounts parsed once.
struct Rules<'a> {
    catalog: &'a MachinesCatalog,
    /// Base prices in the order of the catalog.
    parts: Vec<BigUint>,
    cooler: BigUint,
    upgrades: Vec<BigUint>,
    projects: Vec<BigUint>,
    /// Thresholds in milli-Operations.
    goals: Vec<BigUint>,
    /// Where cores, memory and power supplies are in the catalog's list.
    core: usize,
    memory: usize,
    supply: usize,
}
impl<'a> Rules<'a> {
    fn new(c: &'a MachinesCatalog) -> Result<Self, Fault> {
        if c.rule_version != 2 || c.state_version != 2 {
            return Err(Fault::VersionMismatch);
        }
        let positive = [c.boost.duration, c.cooler.seconds, c.cooler.limit].into_iter()
            .chain(c.parts.iter().flat_map(|p| [p.rate, p.limit]))
            .chain(c.upgrades.iter().flat_map(|u| [u.bonus, u.limit, u.cost_power.into()]))
            .chain(c.research.iter().flat_map(|p| [p.bonus_bps, p.limit, p.seconds, p.cost_power.into()]))
            .chain(c.stages.iter().flat_map(|s| [s.speed, s.prices]));
        let others = [c.away_seconds, c.minimum_build, c.boost.cooldown, c.boost.cycles_factor, c.boost.ops_factor];
        let powers = c.upgrades.iter().map(|u| u.cost_power).chain(c.research.iter().map(|p| p.cost_power));
        if positive.into_iter().any(|n| n == 0 || n > MAX_INTEGER) || others.iter().any(|&n| n > MAX_INTEGER) || powers.into_iter().any(|p| p > 3) || c.parts.len() != 3 {
            return Err(Fault::Malformed);
        }
        let place = |part| c.parts.iter().position(|p| p.item == part).ok_or(Fault::Malformed);
        let prices = |all: Vec<&String>| all.into_iter().map(|t| amount(t)).collect::<Result<Vec<_>, _>>();
        amount(&c.start_cycles)?;
        Ok(Rules {
            catalog: c,
            parts: prices(c.parts.iter().map(|p| &p.base_cost).collect())?,
            cooler: amount(&c.cooler.base_cost)?,
            upgrades: prices(c.upgrades.iter().map(|u| &u.base_cost).collect())?,
            projects: prices(c.research.iter().map(|p| &p.base_cost).collect())?,
            goals: prices(c.stages.iter().map(|s| &s.operations).collect())?.into_iter().map(|g| g * 1000u32).collect(),
            core: place(Part::Core)?, memory: place(Part::Memory)?, supply: place(Part::Supply)?,
        })
    }
    fn item(&self, id: &str) -> Option<Item> {
        let part = match id {
            "core" => (self.core, Part::Core),
            "memory" => (self.memory, Part::Memory),
            "supply" => (self.supply, Part::Supply),
            "cooler" => return Some(Item::Cooler),
            _ => return self.catalog.upgrades.iter().position(|u| u.item == id).map(Item::Upgrade),
        };
        Some(Item::Part(part.0, part.1))
    }
    fn project(&self, id: &str) -> Option<usize> {
        self.catalog.research.iter().position(|p| p.feature == id)
    }
    // @spec ECO-VER-006
    fn genesis(&self) -> MachinesState {
        MachinesState {
            away: None, boost: None, cooldown_until: 0, coolers: 0, cores: 1, cycles: self.catalog.start_cycles.clone(), cycles_remainder: 0, job: None, memory: 1,
            operations: "0".into(), ops_remainder: 0, plan: None, price_level: "1".into(), research: vec![], speed: "1".into(), state_version: 2, supplies: 0, tick: 0,
            unlocks: vec![], upgrades: vec![],
        }
    }
}

/// A save of rule 1 in the shape of rule 2, before any stage has given its factors.
// @spec ECO-ENTER-001, ECO-ENTER-002, ECO-ENTER-003, ECO-ENTER-007
pub fn convert(old: State) -> Result<MachinesState, Fault> {
    if old.state_version != 1 {
        return Err(Fault::VersionMismatch);
    }
    old.repeat_ceiling.as_deref().map(amount).transpose()?;
    let parallelism = || String::from("parallelism");
    let research = if old.research_level > 0 { vec![Studied { bonus_bps: old.research_bonus_bps, feature: parallelism(), level: old.research_level }] } else { vec![] };
    let job = old.job.map(|j| Project { bonus_bps: j.bonus_bps, due_tick: j.due_tick, feature: parallelism(), level: j.level, paid: j.paid, start_id: j.start_id });
    Ok(MachinesState {
        away: old.away, boost: old.boost, cooldown_until: old.cooldown_until, coolers: 0, cores: old.cores, cycles: old.cycles, cycles_remainder: old.cycles_remainder, job,
        memory: old.memory, operations: old.operations, ops_remainder: old.ops_remainder, plan: None, price_level: "1".into(), research, speed: "1".into(), state_version: 2,
        supplies: 0, tick: old.tick, unlocks: old.unlocks, upgrades: vec![],
    })
}

/// A machine while it is being evaluated.
struct Machines<'a> {
    rules: &'a Rules<'a>,
    s: MachinesState,
    books: Books,
    speed: BigUint,
    price_level: BigUint,
    /// The highest price of the plan in force.
    ceiling: Option<BigUint>,
}
/// The next level of a project, and its price.
struct Next {
    project: usize,
    level: u64,
    price: BigUint,
}

impl<'a> Machines<'a> {
    fn new(rules: &'a Rules<'a>, s: MachinesState, counted: Counted) -> Result<Self, Fault> {
        if s.state_version != 2 {
            return Err(Fault::VersionMismatch);
        }
        let books = Books::new((&s.cycles, s.cycles_remainder), (&s.operations, s.ops_remainder), counted)?;
        let (speed, price_level) = (amount(&s.speed)?, amount(&s.price_level)?);
        let ceiling = s.plan.as_ref().map(|p| amount(&p.ceiling)).transpose()?;
        if let Some(j) = &s.job {
            amount(&j.paid)?;
        }
        let job = s.job.as_ref().map_or([0; 3], |j| [j.level, j.due_tick, j.bonus_bps]);
        let boost = s.boost.as_ref().map_or([0; 3], |b| [b.end_tick, b.cycles_factor, b.ops_factor]);
        let away = s.away.as_ref().map_or([0; 2], |a| [a.used, a.allowance]);
        let numbers = [s.tick, s.cooldown_until, s.cores, s.memory, s.supplies, s.coolers];
        let sound = s.cycles_remainder <= 999 && s.ops_remainder <= 999 && s.cores >= 1 && s.memory >= 1 && away[0] <= away[1]
            && speed != BigUint::ZERO && price_level != BigUint::ZERO
            && numbers.iter().chain(&job).chain(&boost).chain(&away).chain(s.unlocks.iter().map(|u| &u.tick))
                .chain(s.research.iter().flat_map(|r| [&r.level, &r.bonus_bps])).chain(s.upgrades.iter().flat_map(|u| [&u.level, &u.bonus]))
                .all(|&n| n <= MAX_INTEGER);
        if !sound {
            return Err(Fault::InvalidState);
        }
        Ok(Machines { rules, s, books, speed, price_level, ceiling })
    }
    fn emit(&mut self, source: &str, kind: &str, target: &str, cost: Option<&BigUint>, level: u64) {
        self.books.emit(self.s.tick, source, kind, target, cost, level);
    }
    fn reached(&self, stage: &str) -> bool {
        self.s.unlocks.iter().any(|u| u.feature == stage)
    }

    // MARK: Production

    /// 10,000 plus the points of the owned upgrades that raise something.
    fn upgraded(&self, raises: Raises) -> BigUint {
        BigUint::from(ONE) + self.banked(raises)
    }
    fn banked(&self, raises: Raises) -> u64 {
        self.rules.catalog.upgrades.iter().filter(|u| u.raises == raises).filter_map(|u| self.s.upgrades.iter().find(|o| o.item == u.item)).map(|o| o.bonus).sum()
    }
    /// 10,000 plus the points of the finished projects that raise something.
    // @spec ECO-LAB-004
    fn studied(&self, raises: Studies) -> BigUint {
        let points: u64 = self.rules.catalog.research.iter().filter(|p| p.raises == raises).filter_map(|p| self.s.research.iter().find(|o| o.feature == p.feature)).map(|o| o.bonus_bps).sum();
        BigUint::from(ONE) + points
    }
    /// What one unit of a part contributes, in units of 1/10^8, so nothing is rounded.
    // @spec ECO-PART-002, ECO-UP-003
    fn single(&self, part: Part) -> BigUint {
        let (place, raises) = match part {
            Part::Core => (self.rules.core, Raises::Core),
            Part::Memory => (self.rules.memory, Raises::Memory),
            Part::Supply => (self.rules.supply, Raises::Supply),
        };
        let efficiency = if part == Part::Supply { self.studied(Studies::Efficiency) } else { ONE.into() };
        self.upgraded(raises) * efficiency * self.rules.catalog.parts[place].rate
    }
    fn count(&self, part: Part) -> u64 {
        match part {
            Part::Core => self.s.cores,
            Part::Memory => self.s.memory,
            Part::Supply => self.s.supplies,
        }
    }
    /// What every part that counts contributes, in the order of the catalog.
    fn contributions(&self) -> Vec<(Part, BigUint)> {
        self.rules.catalog.parts.iter().filter(|p| p.from.as_ref().is_none_or(|f| self.reached(f))).map(|p| (p.item, self.single(p.item) * self.count(p.item))).collect()
    }
    /// Production per second in milli-units, rounded down once (Operations, Cycles), and how much of it each part makes.
    // @spec ECO-PART-001, ECO-PART-003, ECO-PART-015, ECO-UP-004, ECO-UP-005
    fn output(&self) -> (BigUint, BigUint, Vec<Share>) {
        let all = self.contributions();
        let base: BigUint = all.iter().map(|c| &c.1).sum();
        // Every machine has a core, so the sum is never zero.
        let shares = all.iter().map(|(item, part)| Share { bps: u64::try_from(part * ONE / &base).unwrap_or_default(), item: *item }).collect();
        let (ops, cycles) = match &self.s.boost {
            Some(b) if self.s.tick < b.end_tick => (b.ops_factor, b.cycles_factor),
            _ => (1, 1),
        };
        let shared = base * 1000u32 * self.studied(Studies::Production) * &self.speed;
        let rate = |raises, factor: u64| &shared * self.upgraded(raises) * factor / 10_000_000_000_000_000u64;
        (rate(Raises::Operations, ops), rate(Raises::Cycles, cycles), shares)
    }

    // MARK: Prices

    fn owned(&self, item: Item) -> u64 {
        match item {
            Item::Part(_, part) => self.count(part),
            Item::Cooler => self.s.coolers,
            Item::Upgrade(i) => self.s.upgrades.iter().find(|u| u.item == self.rules.catalog.upgrades[i].item).map_or(0, |u| u.level),
        }
    }
    /// The stage that opens an item, and its last level.
    fn terms(&self, item: Item) -> (Option<&'a str>, u64) {
        let c = self.rules.catalog;
        match item {
            Item::Part(i, _) => (c.parts[i].from.as_deref(), c.parts[i].limit),
            Item::Cooler => (Some(&c.cooler.from), c.cooler.limit),
            Item::Upgrade(i) => (Some(&c.upgrades[i].from), c.upgrades[i].limit),
        }
    }
    /// The price of each further level, from the next one on.
    // @spec ECO-PART-005, ECO-PART-006, ECO-UP-001
    fn prices(&self, item: Item) -> impl Iterator<Item = BigUint> {
        let owned = self.owned(item);
        let (base, power, first) = match item {
            Item::Part(i, _) => (&self.rules.parts[i], 2, owned),
            Item::Cooler => (&self.rules.cooler, 2, owned + 1),
            Item::Upgrade(i) => (&self.rules.upgrades[i], self.rules.catalog.upgrades[i].cost_power, owned + 1),
        };
        let base = base * &self.price_level;
        (first..).map(move |n| &base * BigUint::from(n).pow(power))
    }
    // @spec ECO-LAB-001
    fn next(&self, project: usize) -> Next {
        let rule = &self.rules.catalog.research[project];
        let level = self.s.research.iter().find(|r| r.feature == rule.feature).map_or(0, |r| r.level) + 1;
        Next { project, level, price: &self.rules.projects[project] * BigUint::from(level).pow(rule.cost_power) * &self.price_level }
    }
    fn price(&self, action: &Action) -> BigUint {
        match action {
            Action::Buy { item, levels, .. } => self.prices(*item).take(*levels as usize).sum(),
            Action::StartResearch { project, .. } => self.next(*project).price,
            _ => BigUint::ZERO,
        }
    }
    /// How many further levels the balance pays for.
    // @spec ECO-PART-012
    fn most(&self, item: Item) -> u64 {
        let room = self.terms(item).1.saturating_sub(self.owned(item)).min(MOST_LEVELS);
        let (mut total, mut levels) = (BigUint::ZERO, 0);
        for price in self.prices(item).take(room as usize) {
            total += price;
            if !self.books.affords(&total) {
                break;
            }
            levels += 1;
        }
        levels
    }

    // MARK: Changes

    /// Adds levels without charging for them, and returns the final level.
    // @spec ECO-UP-002, ECO-UP-007
    fn install(&mut self, item: Item, levels: u64) -> Result<u64, Fault> {
        let level = tick(&[self.owned(item), levels])?;
        match item {
            Item::Part(_, Part::Core) => self.s.cores = level,
            Item::Part(_, Part::Memory) => self.s.memory = level,
            Item::Part(_, Part::Supply) => self.s.supplies = level,
            Item::Cooler => self.s.coolers = level,
            Item::Upgrade(i) => {
                let all = &self.rules.catalog.upgrades;
                let place = |id: &str| all.iter().position(|u| u.item == id);
                let bonus = all[i].bonus.checked_mul(levels).ok_or(Fault::NumericLimit)?;
                if let (Raises::Overclock, Some(b)) = (all[i].raises, &mut self.s.boost) {
                    b.end_tick = tick(&[b.end_tick, bonus])?;
                }
                match self.s.upgrades.iter_mut().find(|u| u.item == all[i].item) {
                    Some(u) => (u.level, u.bonus) = (level, tick(&[u.bonus, bonus])?),
                    None => {
                        self.s.upgrades.push(Installed { bonus: tick(&[bonus])?, item: all[i].item.clone(), level });
                        self.s.upgrades.sort_by_key(|u| place(&u.item));
                    }
                }
            }
        }
        Ok(level)
    }
    // @spec ECO-LAB-003
    fn bank(&mut self, feature: &str, level: u64, bonus: u64) -> Result<(), Fault> {
        match self.s.research.iter_mut().find(|r| r.feature == feature) {
            Some(r) => (r.level, r.bonus_bps) = (level, tick(&[r.bonus_bps, bonus])?),
            None => {
                self.s.research.push(Studied { bonus_bps: bonus, feature: feature.into(), level });
                self.s.research.sort_by_key(|r| self.rules.project(&r.feature));
            }
        }
        Ok(())
    }
    // @spec ECO-LAB-002
    fn start(&mut self, next: Next, id: String) -> Result<(), Fault> {
        let rule = &self.rules.catalog.research[next.project];
        let seconds = rule.seconds.checked_mul(next.level).ok_or(Fault::NumericLimit)?;
        let due_tick = tick(&[self.s.tick, seconds])?;
        self.books.pay(&next.price);
        self.emit(&id, "jobStarted", &rule.feature, Some(&next.price), next.level);
        self.s.job = Some(Project { bonus_bps: rule.bonus_bps, due_tick, feature: rule.feature.clone(), level: next.level, paid: next.price.to_string(), start_id: id });
        Ok(())
    }
    /// The project the plan is waiting for or can start: the first that is open, not finished and within the ceiling.
    // @spec ECO-PLAN-001, ECO-PLAN-003, ECO-PLAN-012, ECO-PLAN-013
    fn planned(&self) -> Option<Next> {
        let (plan, ceiling) = (self.s.plan.as_ref()?, self.ceiling.as_ref()?);
        if self.s.job.is_some() {
            return None;
        }
        let mut order = plan.order.iter().filter_map(|id| self.rules.project(id));
        order.find_map(|project| {
            let rule = &self.rules.catalog.research[project];
            Some(self.next(project)).filter(|n| self.reached(&rule.from) && n.level <= rule.limit && n.price <= *ceiling)
        })
    }
    /// Reaches every stage whose threshold is met, one after the other, in catalog order.
    // @spec ECO-STAGE-005, ECO-STAGE-006, ECO-STAGE-010, ECO-ENTER-006
    fn stages(&mut self) -> Result<(), Fault> {
        for (stage, goal) in self.rules.catalog.stages.iter().zip(&self.rules.goals) {
            if self.books.operations >= *goal && !self.reached(&stage.feature) {
                self.s.unlocks.push(Unlock { catalog_id: self.rules.catalog.catalog_id.clone(), feature: stage.feature.clone(), source: stage.feature.clone(), tick: self.s.tick });
                self.arrive(stage, "unlock")?;
            }
        }
        Ok(())
    }
    /// Stages that a save had before it moved here give their factors now.
    // @spec ECO-ENTER-004, ECO-ENTER-005, ECO-ENTER-008
    fn catch_up(&mut self) -> Result<(), Fault> {
        for stage in &self.rules.catalog.stages {
            if self.reached(&stage.feature) {
                self.arrive(stage, "advance")?;
            }
        }
        Ok(())
    }
    // @spec ECO-STAGE-001, ECO-STAGE-002, ECO-STAGE-003, ECO-STAGE-004, ECO-STAGE-007, ECO-STAGE-008, ECO-STAGE-009, ECO-STAGE-011, ECO-STAGE-012
    fn arrive(&mut self, stage: &Stage, kind: &str) -> Result<(), Fault> {
        self.emit(&stage.feature, kind, &stage.feature, None, 1);
        self.speed *= stage.speed;
        self.price_level *= stage.prices;
        self.books.cycles *= stage.prices;
        self.books.check()?;
        if let (Some(plan), Some(ceiling)) = (&mut self.s.plan, &mut self.ceiling) {
            *ceiling *= stage.prices;
            plan.ceiling = ceiling.to_string();
        }
        if self.rules.catalog.parts[self.rules.supply].from.as_deref() == Some(&stage.feature) {
            if self.s.cores > self.s.supplies {
                self.s.supplies = self.s.cores;
                self.emit(&stage.feature, "grant", "supply", None, self.s.supplies);
            }
        }
        Ok(())
    }
}

impl Machine for Machines<'_> {
    type State = MachinesState;
    type Action = Action;
    fn books(&self) -> &Books {
        &self.books
    }
    /// Reasons are checked in the order the contract gives.
    // @spec ECO-PART-007, ECO-PART-009, ECO-PART-010, ECO-PART-017, ECO-LAB-005, ECO-LAB-006, ECO-PLAN-008, ECO-PLAN-009, ECO-PLAN-010
    fn refusal(&self, action: &Action) -> Option<&'static str> {
        let c = self.rules.catalog;
        let quoted = match action {
            Action::PlanOff => return None,
            Action::PlanOn { order, .. } => {
                let one_open = matches!(order[..], [p] if self.reached(&c.research[p].from));
                return if one_open || self.reached(&c.plan_from) { None } else { Some("locked") };
            }
            Action::Overclock => return if self.s.tick < self.s.cooldown_until { Some("cooling") } else { None },
            Action::Buy { item, levels, quoted } => {
                let (from, limit) = self.terms(*item);
                if from.is_some_and(|f| !self.reached(f)) {
                    return Some("locked");
                }
                if self.owned(*item) + levels > limit {
                    return Some("maxLevel");
                }
                quoted
            }
            Action::StartResearch { project, quoted } => {
                let rule = &c.research[*project];
                if !self.reached(&rule.from) {
                    return Some("locked");
                }
                let running = self.s.job.as_ref().is_some_and(|j| j.feature == rule.feature);
                if self.next(*project).level + u64::from(running) > rule.limit {
                    return Some("maxLevel");
                }
                if self.s.job.is_some() {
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
    // @spec ECO-PLAN-002, ECO-PLAN-004, ECO-PART-013, ECO-RES-012, ECO-UP-009, ECO-TIME-007
    fn advance(&mut self, left: u64, activity: Activity, mode: Mode) -> Result<u64, Fault> {
        let mut span = left;
        let mut stop = |seconds: u64| span = span.min(seconds.max(1));
        let c = self.rules.catalog;
        let allowance = self.s.coolers.checked_mul(c.cooler.seconds).ok_or(Fault::NumericLimit).and_then(|more| tick(&[c.away_seconds, more]))?;
        let (paid, ends) = presence(&mut self.s.away, activity, mode, allowance);
        if let Some(seconds) = ends {
            stop(seconds);
        }
        let (ops_rate, cycle_rate) = if paid { let o = self.output(); (o.0, o.1) } else { (BigUint::ZERO, BigUint::ZERO) };
        if let Some(b) = &self.s.boost {
            stop(b.end_tick.saturating_sub(self.s.tick));
        }
        if let Some(j) = &self.s.job {
            stop(j.due_tick.saturating_sub(self.s.tick));
        }
        for (stage, goal) in c.stages.iter().zip(&self.rules.goals) {
            if self.books.operations < *goal && !self.reached(&stage.feature) && let Some(seconds) = until(goal, &self.books.operations, &ops_rate) {
                stop(seconds);
            }
        }
        if let Some(next) = self.planned() {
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

        // What is due now, in the fixed order: boosts, jobs, stages, automation.
        if let Some(b) = self.s.boost.take_if(|b| b.end_tick <= self.s.tick) {
            self.emit(&b.start_id, "boostEnded", "overclock", None, 0);
        }
        if let Some(j) = self.s.job.take_if(|j| j.due_tick <= self.s.tick) {
            self.bank(&j.feature, j.level, j.bonus_bps)?;
            self.emit(&j.start_id, "jobFinished", &j.feature, None, j.level);
        }
        self.stages()?;
        if let Some(next) = self.planned().filter(|n| self.books.affords(&n.price)) {
            let id = format!("repeat.{}.{}", c.research[next.project].feature, next.level);
            self.start(next, id)?;
        }
        Ok(span)
    }
    // @spec ECO-PART-008, ECO-PART-016, ECO-UP-006, ECO-UP-007, ECO-UP-008, ECO-PLAN-005, ECO-PLAN-006, ECO-PLAN-007
    fn decide(&mut self, action: Action, id: &str) -> Result<(), Fault> {
        self.s.away = None;
        let c = self.rules.catalog;
        match action {
            Action::Buy { item, levels, .. } => {
                let price = self.price(&Action::Buy { item, levels, quoted: None });
                self.books.pay(&price);
                let level = self.install(item, levels)?;
                let name = match item {
                    Item::Part(_, Part::Core) => "core",
                    Item::Part(_, Part::Memory) => "memory",
                    Item::Part(_, Part::Supply) => "supply",
                    Item::Cooler => "cooler",
                    Item::Upgrade(i) => &c.upgrades[i].item,
                };
                self.emit(id, "purchase", name, Some(&price), level);
            }
            Action::Overclock => {
                let end = tick(&[self.s.tick, c.boost.duration, self.banked(Raises::Overclock)])?;
                let end_tick = end.max(self.s.boost.as_ref().map_or(0, |b| b.end_tick));
                self.s.boost = Some(Boost { cycles_factor: c.boost.cycles_factor, end_tick, ops_factor: c.boost.ops_factor, start_id: id.into() });
                self.s.cooldown_until = tick(&[self.s.tick, c.boost.cooldown])?;
                self.emit(id, "boostStarted", "overclock", None, 1);
            }
            Action::StartResearch { project, .. } => self.start(self.next(project), id.into())?,
            Action::PlanOn { order, ceiling } => {
                self.s.plan = Some(Plan { ceiling: ceiling.to_string(), order: order.iter().map(|&p| c.research[p].feature.clone()).collect() });
                self.ceiling = Some(ceiling);
            }
            Action::PlanOff => (self.s.plan, self.ceiling) = (None, None),
        }
        Ok(())
    }
    fn finish(mut self) -> (MachinesState, Vec<Effect>) {
        (self.s.cycles, self.s.cycles_remainder) = split(&self.books.cycles);
        (self.s.operations, self.s.ops_remainder) = split(&self.books.operations);
        (self.s.speed, self.s.price_level) = (self.speed.to_string(), self.price_level.to_string());
        (self.s, self.books.effects)
    }
}

/// A save from which a history starts: one of these rules, or an older one that moves here first.
pub trait Start {
    fn enter(self) -> Result<(MachinesState, bool), Fault>;
}
impl Start for MachinesState {
    fn enter(self) -> Result<(MachinesState, bool), Fault> {
        Ok((self, false))
    }
}
impl Start for State {
    fn enter(self) -> Result<(MachinesState, bool), Fault> {
        convert(self).map(|s| (s, true))
    }
}

// @spec CAT-MIG-013, CAT-MIG-014, ECO-VER-005
pub fn evaluate<S: Start>(input: EvaluateMachines<S>, digest: String) -> Result<Evaluated<MachinesState>, Fault> {
    let EvaluateInput { catalog, context, continuation, events, state } = input;
    let rules = Rules::new(&catalog)?;
    let actions = events.iter().map(|e| e.action.parse(&rules, true)).collect::<Result<Vec<_>, _>>()?;
    check_time(&events, &context)?;
    let (machine, from) = match continuation {
        Some(c) if c.digest != digest => return Err(Fault::Malformed),
        Some(c) => (Machines::new(&rules, c.state, Counted { ordinal: c.ordinal, intervals: c.income_intervals })?, (c.event_index as usize, c.elapsed)),
        None => {
            let (start, moved) = state.map_or_else(|| Ok((rules.genesis(), false)), Start::enter)?;
            let mut fresh = Machines::new(&rules, start, Counted::default())?;
            if context.initial_tick != fresh.s.tick {
                return Err(Fault::InvalidState);
            }
            if moved {
                fresh.catch_up()?;
            }
            fresh.stages()?;
            (fresh, (0, 0))
        }
    };
    play(machine, &events, actions, &context, from, digest)
}

/// Prices one action without changing anything, and says what the machine makes before and after it.
// @spec ECO-PART-004
pub fn quote(input: QuoteInput<MachinesCatalog, MachinesState, MachinesMove>) -> Result<MachinesQuoted, Fault> {
    let rules = Rules::new(&input.catalog)?;
    let mut machine = Machines::new(&rules, input.state, Counted::default())?;
    let action = input.action.parse(&rules, false)?.ok_or(Fault::Malformed)?;
    if let Some(reason) = machine.refusal(&action) {
        return Ok(MachinesQuoted::Refused { allowed: false, reason });
    }
    let output = |machine: &Machines| {
        let (operations, cycles, shares) = machine.output();
        Output { rates: Rates { cycles_milli: cycles.to_string(), operations_milli: operations.to_string() }, shares }
    };
    let (price, present) = (machine.price(&action).to_string(), output(&machine));
    let mut most = None;
    match action {
        Action::Buy { item, levels, .. } => {
            most = Some(machine.most(item));
            machine.install(item, levels)?;
        }
        Action::StartResearch { project, .. } => {
            let (rule, level) = (&input.catalog.research[project], machine.next(project).level);
            machine.bank(&rule.feature, level, rule.bonus_bps)?;
        }
        _ => {
            let (b, end_tick) = (&input.catalog.boost, tick(&[machine.s.tick, 1])?);
            machine.s.boost = Some(Boost { cycles_factor: b.cycles_factor, end_tick, ops_factor: b.ops_factor, start_id: String::new() });
        }
    }
    let Output { rates, shares } = output(&machine);
    Ok(MachinesQuoted::Allowed { allowed: true, most, present, price, rates, shares })
}
