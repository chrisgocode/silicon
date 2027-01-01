//! Rule version 3, designs: every bonus is a factor of its own, parts double at milestones, and a purchase acts at once.

use num_bigint::BigUint;

use crate::Fault;
use crate::history::{Books, Counted, Machine, check_time, play, presence, split, tick, until};
use crate::machines;
use crate::model::*;

pub type EvaluateDesigns<S> = EvaluateInput<DesignsCatalog, S, MachinesMove, DesignsState>;

const ONE: u64 = 10_000;
/// No price of an upgrade fits in an amount long before this level, and every level is priced on its own.
pub const MOST_UPGRADES: u64 = 1000;
/// What one cooler gave under rule 2.
const COOLER_SECONDS: u64 = 900;

/// An exact fraction. It is rounded only where a number leaves the engine.
#[derive(Clone)]
pub struct Ratio(pub BigUint, pub BigUint);
impl Ratio {
    pub fn whole(n: impl Into<BigUint>) -> Self {
        Ratio(n.into(), 1u32.into())
    }
    pub fn times(self, other: &Ratio) -> Self {
        Ratio(self.0 * &other.0, self.1 * &other.1)
    }
    pub fn plus(self, other: &Ratio) -> Self {
        Ratio(self.0 * &other.1 + &other.0 * &self.1, self.1 * &other.1)
    }
    pub fn over(self, other: &Ratio) -> Self {
        Ratio(self.0 * &other.1, self.1 * &other.0)
    }
    pub fn floor(&self) -> BigUint {
        &self.0 / &self.1
    }
    pub fn ceil(&self) -> BigUint {
        (&self.0 + &self.1 - 1u32) / &self.1
    }
    fn is(&self, other: &Ratio) -> bool {
        &self.0 * &other.1 == &other.0 * &self.1
    }
}
/// A number that every JSON host can hold.
pub fn small(n: BigUint) -> Result<u64, Fault> {
    u64::try_from(n).ok().filter(|&n| n <= MAX_INTEGER).ok_or(Fault::NumericLimit)
}

/// Something that Cycles can buy, by its place in the catalog.
#[derive(Clone, Copy, PartialEq)]
enum Item {
    Part(usize),
    Upgrade(usize),
    Design(usize),
}
/// What a player asked for, with every field already checked. Projects are named by their place in the catalog.
enum Action {
    Buy { item: Item, levels: u64, quoted: Option<BigUint> },
    Overclock,
    StartResearch { project: usize, quoted: Option<BigUint> },
    PlanOn { order: Vec<usize>, ceiling: BigUint },
    PlanOff,
}
/// `quoted` is true for journal events, which must state the price the player saw. `None` only lets time pass.
// @spec ECO-VER-004, ECO-PART-022
fn parse(asked: &MachinesMove, rules: &Rules, quoted: bool) -> Result<Option<Action>, Fault> {
    let cost = || quoted_price(&asked.quoted_cost, quoted);
    let free = asked.quoted_cost.is_none();
    Ok(Some(match (asked.kind.as_str(), asked.item.as_deref(), asked.levels, &asked.order, &asked.ceiling) {
        ("buy", Some(item), Some(levels @ 1..=MAX_INTEGER), None, None) => Action::Buy { item: rules.item(item).ok_or(Fault::Malformed)?, levels, quoted: cost()? },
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

/// Rules with their amounts parsed once.
struct Rules<'a> {
    catalog: &'a DesignsCatalog,
    /// Base prices in the order of the catalog.
    parts: Vec<BigUint>,
    upgrades: Vec<BigUint>,
    designs: Vec<BigUint>,
    projects: Vec<BigUint>,
    /// Thresholds in milli-Operations.
    goals: Vec<BigUint>,
}
impl<'a> Rules<'a> {
    fn new(c: &'a DesignsCatalog) -> Result<Self, Fault> {
        if c.rule_version != 3 || c.state_version != 3 {
            return Err(Fault::VersionMismatch);
        }
        let positive = [c.boost.duration].into_iter()
            .chain(c.milestones.iter().copied())
            .chain(c.parts.iter().flat_map(|p| [p.rate, p.limit]))
            .chain(c.upgrades.iter().flat_map(|u| [u.bonus, u.limit, u.growth.into()]))
            .chain(c.designs.iter().flat_map(|d| [d.bonus, d.grows.as_ref().map_or(1, |g| g.every), d.grows.as_ref().and_then(|g| g.most).unwrap_or(1)]))
            .chain(c.designs.iter().flat_map(|d| d.needs.iter().map(|n| n.count)))
            .chain(c.research.iter().flat_map(|p| [p.bonus_bps, p.limit, p.seconds, p.cost_power.into()]))
            .chain(c.stages.iter().flat_map(|s| [s.speed, s.prices]));
        let others = [c.away_seconds, c.minimum_build, c.boost.cooldown, c.boost.cycles_factor, c.boost.ops_factor];
        let steep = c.upgrades.iter().any(|u| u.limit > MOST_UPGRADES || u.growth > 100) || c.research.iter().any(|p| p.cost_power > 3);
        let steep = steep || c.upgrades.iter().any(|u| u.compounds.is_some());
        let complete = c.parts.len() == 3 && [Part::Core, Part::Memory, Part::Supply].iter().all(|&item| c.parts.iter().any(|p| p.item == item));
        if positive.into_iter().any(|n| n == 0 || n > MAX_INTEGER) || others.iter().any(|&n| n > MAX_INTEGER) || steep || !complete {
            return Err(Fault::Malformed);
        }
        let prices = |all: Vec<&String>| all.into_iter().map(|t| amount(t)).collect::<Result<Vec<_>, _>>();
        amount(&c.start_cycles)?;
        Ok(Rules {
            catalog: c,
            parts: prices(c.parts.iter().map(|p| &p.base_cost).collect())?,
            upgrades: prices(c.upgrades.iter().map(|u| &u.base_cost).collect())?,
            designs: prices(c.designs.iter().map(|d| &d.base_cost).collect())?,
            projects: prices(c.research.iter().map(|p| &p.base_cost).collect())?,
            goals: prices(c.stages.iter().map(|s| &s.operations).collect())?.into_iter().map(|g| g * 1000u32).collect(),
        })
    }
    fn item(&self, id: &str) -> Option<Item> {
        let c = self.catalog;
        c.parts.iter().position(|p| name(p.item) == id).map(Item::Part)
            .or_else(|| self.upgrade(id).map(Item::Upgrade))
            .or_else(|| self.design(id).map(Item::Design))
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
    // @spec ECO-VER-011
    fn genesis(&self) -> DesignsState {
        DesignsState {
            away: None, boost: None, cooldown_until: 0, cores: 1, cycles: self.catalog.start_cycles.clone(), cycles_remainder: 0, designs: vec![], job: None, memory: 1,
            operations: "0".into(), ops_remainder: 0, plan: None, price_level: "1".into(), research: vec![], speed: "1".into(), state_version: 3, supplies: 0, tick: 0,
            unlocks: vec![], upgrades: vec![],
        }
    }
}
pub fn name(part: Part) -> &'static str {
    match part {
        Part::Core => "core",
        Part::Memory => "memory",
        Part::Supply => "supply",
    }
}

/// A save of rule 2 in the shape of rule 3. No stage gives its factors again, and the plan stops.
// @spec ECO-MOVE-001, ECO-MOVE-002, ECO-MOVE-003, ECO-MOVE-004, ECO-MOVE-010
fn convert(old: MachinesState) -> Result<DesignsState, Fault> {
    if old.state_version != 2 {
        return Err(Fault::VersionMismatch);
    }
    old.plan.map(|p| amount(&p.ceiling)).transpose()?;
    let times = |n: u64, by: u64| n.checked_mul(by).filter(|&n| n <= MAX_INTEGER).ok_or(Fault::InvalidState);
    let mut upgrades = old.upgrades;
    if old.coolers > 0 {
        upgrades.push(Installed { bonus: times(old.coolers, COOLER_SECONDS)?, item: "cooler".into(), level: old.coolers });
    }
    let boost = old.boost.map(|b| Ok(RunningOverclock { cycles_bps: times(b.cycles_factor, ONE)?, end_tick: b.end_tick, ops_bps: times(b.ops_factor, ONE)?, since: None, start_id: b.start_id })).transpose()?;
    Ok(DesignsState {
        away: old.away, boost, cooldown_until: old.cooldown_until, cores: old.cores, cycles: old.cycles, cycles_remainder: old.cycles_remainder, designs: vec![], job: old.job,
        memory: old.memory, operations: old.operations, ops_remainder: old.ops_remainder, plan: None, price_level: old.price_level, research: old.research, speed: old.speed,
        state_version: 3, supplies: old.supplies, tick: old.tick, unlocks: old.unlocks, upgrades,
    })
}

/// A machine while it is being evaluated.
struct Designs<'a> {
    rules: &'a Rules<'a>,
    s: DesignsState,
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

impl<'a> Designs<'a> {
    fn new(rules: &'a Rules<'a>, s: DesignsState, counted: Counted) -> Result<Self, Fault> {
        if s.state_version != 3 {
            return Err(Fault::VersionMismatch);
        }
        let books = Books::new((&s.cycles, s.cycles_remainder), (&s.operations, s.ops_remainder), counted)?;
        let (speed, price_level) = (amount(&s.speed)?, amount(&s.price_level)?);
        let ceiling = s.plan.as_ref().map(|p| amount(&p.ceiling)).transpose()?;
        if let Some(j) = &s.job {
            amount(&j.paid)?;
        }
        let job = s.job.as_ref().map_or([0; 3], |j| [j.level, j.due_tick, j.bonus_bps]);
        let boost = s.boost.as_ref().map_or([0; 3], |b| [b.end_tick, b.cycles_bps, b.ops_bps]);
        let away = s.away.as_ref().map_or([0; 2], |a| [a.used, a.allowance]);
        let numbers = [s.tick, s.cooldown_until, s.cores, s.memory, s.supplies];
        let sound = s.cycles_remainder <= 999 && s.ops_remainder <= 999 && s.cores >= 1 && s.memory >= 1 && away[0] <= away[1]
            && speed != BigUint::ZERO && price_level != BigUint::ZERO
            && numbers.iter().chain(&job).chain(&boost).chain(&away).chain(s.unlocks.iter().map(|u| &u.tick)).chain(s.designs.iter().map(|d| &d.bonus))
                .chain(s.research.iter().flat_map(|r| [&r.level, &r.bonus_bps])).chain(s.upgrades.iter().flat_map(|u| [&u.level, &u.bonus]))
                .all(|&n| n <= MAX_INTEGER);
        if !sound {
            return Err(Fault::InvalidState);
        }
        Ok(Designs { rules, s, books, speed, price_level, ceiling })
    }
    /// Bonuses that the catalog in force makes stronger are raised, and never lowered. A running Overclock and the time
    /// left of a project stay as they are.
    // @spec ECO-MOVE-005, ECO-MOVE-006, ECO-MOVE-009, ECO-MOVE-011, ECO-MOVE-012
    fn raise(&mut self) {
        let c = self.rules.catalog;
        for own in &mut self.s.upgrades {
            if let Some(u) = c.upgrades.iter().find(|u| u.item == own.item) {
                own.bonus = own.bonus.max(own.level.min(u.limit).saturating_mul(u.bonus).min(MAX_INTEGER));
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
        if let Some(job) = &mut self.s.job && let Some(p) = c.research.iter().find(|p| p.feature == job.feature) && job.level <= p.limit {
            job.bonus_bps = job.bonus_bps.max(p.bonus_bps);
        }
        self.sort();
    }
    fn sort(&mut self) {
        let rules = self.rules;
        self.s.upgrades.sort_by_key(|u| rules.upgrade(&u.item));
        self.s.designs.sort_by_key(|d| rules.design(&d.item));
        self.s.research.sort_by_key(|r| rules.project(&r.feature));
    }
    fn emit(&mut self, source: &str, kind: &str, target: &str, cost: Option<&BigUint>, level: u64) {
        self.books.emit(self.s.tick, source, kind, target, cost, level);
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

    /// The points of a design as things stand. `bonus` is that of one step if it grows.
    // @spec ECO-GAIN-005, ECO-GAIN-006
    fn grown(&self, design: &DesignRule, bonus: u64) -> BigUint {
        let Some(g) = &design.grows else { return bonus.into() };
        let have = match g.with {
            Grower::Core => self.s.cores,
            Grower::Memory => self.s.memory,
            Grower::Supply => self.s.supplies,
            Grower::Research => self.s.research.iter().map(|r| r.level).sum::<u64>() + 1,
        };
        let all = BigUint::from(have / g.every) * bonus;
        g.most.map_or(all.clone(), |most| all.min(most.into()))
    }
    /// The bonuses of every owned entry that raises something, from upgrades and from the rest.
    fn owned(&self, raises: Effects) -> (Vec<u64>, Vec<BigUint>) {
        let c = self.rules.catalog;
        let upgrades = c.upgrades.iter().filter(|u| u.raises == raises).filter_map(|u| self.s.upgrades.iter().find(|o| o.item == u.item)).map(|o| o.bonus).collect();
        let designs = c.designs.iter().filter(|d| d.raises == raises).filter_map(|d| self.s.designs.iter().find(|o| o.item == d.item).map(|o| self.grown(d, o.bonus)));
        let research = c.research.iter().filter(|p| p.raises == raises).filter_map(|p| self.s.research.iter().find(|o| o.feature == p.feature)).map(|o| o.bonus_bps.into());
        (upgrades, designs.chain(research).collect())
    }
    /// Each entry is a factor of its own, and nothing is rounded.
    // @spec ECO-GAIN-004, ECO-GAIN-007
    fn factor(&self, raises: Effects) -> Ratio {
        let (upgrades, others) = self.owned(raises);
        let mut all = Ratio::whole(1u32);
        if matches!(raises, Effects::PartPrices | Effects::ResearchTime) {
            // The release service keeps every discount far from the whole price. One point always stays, so nothing divides by zero.
            for points in upgrades.into_iter().map(BigUint::from).chain(others) {
                all = all.times(&Ratio(ONE - points.min((ONE - 1).into()), ONE.into()));
            }
            return all;
        }
        if !upgrades.is_empty() {
            let refined = if raises == Effects::Levels { Ratio::whole(1u32) } else { self.factor(Effects::Levels) };
            for points in upgrades {
                all = all.times(&Ratio(&refined.1 * ONE + &refined.0 * points, &refined.1 * ONE));
            }
        }
        others.into_iter().fold(all, |all, points| all.times(&Ratio(points + ONE, ONE.into())))
    }
    fn seconds(&self, raises: Effects) -> BigUint {
        let (upgrades, others) = self.owned(raises);
        upgrades.into_iter().map(BigUint::from).chain(others).sum()
    }

    // MARK: Production

    /// What every part that counts contributes, in the order of the catalog.
    // @spec ECO-GAIN-001, ECO-GAIN-002, ECO-GAIN-008
    fn contributions(&self) -> Vec<(Part, Ratio)> {
        let c = self.rules.catalog;
        c.parts.iter().filter(|p| p.from.as_ref().is_none_or(|f| self.reached(f))).map(|p| {
            let (count, raises) = (self.count(p.item), match p.item {
                Part::Core => Effects::Core,
                Part::Memory => Effects::Memory,
                Part::Supply => Effects::Supply,
            });
            let doubled = c.milestones.iter().filter(|&&m| count >= m).count();
            (p.item, Ratio::whole((BigUint::from(count) * p.rate) << doubled).times(&self.factor(raises)))
        }).collect()
    }
    /// Production per second in milli-units (Operations, Cycles), rounded down once.
    // @spec ECO-GAIN-003, ECO-GAIN-009, ECO-GAIN-010
    fn rates(&self, away: bool, boosted: bool) -> (BigUint, BigUint) {
        let base = self.contributions().iter().fold(Ratio::whole(0u32), |sum, part| sum.plus(&part.1));
        let (ops, cycles) = match &self.s.boost {
            Some(b) if boosted && self.s.tick < b.end_tick => (b.ops_bps, b.cycles_bps),
            _ => (ONE, ONE),
        };
        let mut shared = base.times(&Ratio::whole(&self.speed * 1000u32)).times(&self.factor(Effects::Production));
        if away {
            shared = shared.times(&self.factor(Effects::Away));
        }
        let rate = |raises, bps: u64| shared.clone().times(&self.factor(raises)).times(&Ratio(bps.into(), ONE.into())).floor();
        (rate(Effects::Operations, ops), rate(Effects::Cycles, cycles))
    }
    // @spec ECO-AWAY-008
    fn allowance(&self) -> Result<u64, Fault> {
        small(self.seconds(Effects::AwaySeconds) + self.rules.catalog.away_seconds)
    }
    /// What an Overclock would be if it started now.
    // @spec ECO-OC-001, ECO-OC-002
    fn overclock(&self) -> Result<Strength, Fault> {
        let (b, strength) = (&self.rules.catalog.boost, self.factor(Effects::Overclock));
        let bps = |factor: u64| small(Ratio::whole(BigUint::from(factor) * ONE).times(&strength).floor());
        let length = Ratio::whole(self.seconds(Effects::OverclockSeconds) + b.duration).times(&self.factor(Effects::OverclockLength));
        Ok(Strength { cycles_bps: bps(b.cycles_factor)?, ops_bps: bps(b.ops_factor)?, seconds: small(length.floor())? })
    }
    // @spec ECO-CON-021, ECO-CON-023
    fn output(&self) -> Result<DesignsOutput, Fault> {
        let all = self.contributions();
        let base = all.iter().fold(Ratio::whole(0u32), |sum, part| sum.plus(&part.1));
        // Every machine has a core, so the sum is never zero.
        let shares = all.into_iter().map(|(item, part)| Ok(Share { bps: small(part.times(&Ratio::whole(ONE)).over(&base).floor())?, item })).collect::<Result<_, _>>()?;
        let rates = |(operations, cycles): (BigUint, BigUint)| Rates { cycles_milli: cycles.to_string(), operations_milli: operations.to_string() };
        let millionths = |raises| small(self.factor(raises).times(&Ratio::whole(1_000_000u32)).floor());
        let growing = self.rules.catalog.designs.iter().filter(|d| d.grows.is_some()).map(|d| {
            let bonus = self.s.designs.iter().find(|o| o.item == d.item).map_or(d.bonus, |o| o.bonus);
            Ok(Built { bonus: small(self.grown(d, bonus))?, item: d.item.clone() })
        });
        Ok(DesignsOutput {
            away: AwayOutput { rates: rates(self.rates(true, false)), seconds: self.allowance()? },
            growing: growing.collect::<Result<_, _>>()?,
            overclock: self.overclock()?,
            part_prices: millionths(Effects::PartPrices)?,
            rates: rates(self.rates(false, true)),
            research_time: millionths(Effects::ResearchTime)?,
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
    /// The price of further levels, bought together. Reaching a stage multiplies those of everything but parts exactly.
    // @spec ECO-COST-001, ECO-COST-002, ECO-COST-003, ECO-COST-004, ECO-COST-005
    fn cost(&self, item: Item, levels: u64) -> BigUint {
        let own = self.level(item);
        match item {
            Item::Part(i) => {
                // The sum of (n - 1)^2 up to a level, in one step.
                let squares = |n: u64| if n == 0 { BigUint::ZERO } else { BigUint::from(n - 1) * n * (2 * n - 1) / 6u32 };
                Ratio::whole((squares(own + levels) - squares(own)) * &self.rules.parts[i] * &self.price_level).times(&self.factor(Effects::PartPrices)).ceil()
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
    /// How many further levels the balance pays for.
    // @spec ECO-PART-023
    fn most(&self, item: Item) -> u64 {
        let room = self.limit(item).saturating_sub(self.level(item));
        if let Item::Upgrade(i) = item {
            let mut total = BigUint::ZERO;
            return self.steps(i).take(room as usize).take_while(|price| { total += price; self.books.affords(&total) }).count() as u64;
        }
        let (mut low, mut high) = (0, room);
        while low < high {
            let middle = low + (high - low).div_ceil(2);
            if self.books.affords(&self.cost(item, middle)) { low = middle } else { high = middle - 1 }
        }
        low
    }
    fn next(&self, project: usize) -> Next {
        let rule = &self.rules.catalog.research[project];
        let level = self.s.research.iter().find(|r| r.feature == rule.feature).map_or(0, |r| r.level) + 1;
        Next { project, level, price: &self.rules.projects[project] * BigUint::from(level).pow(rule.cost_power) * &self.price_level }
    }
    /// The seconds that a level of a project takes if it starts now.
    // @spec ECO-LAB-008, ECO-CON-022
    fn length(&self, next: &Next) -> Result<u64, Fault> {
        small(Ratio::whole(BigUint::from(self.rules.catalog.research[next.project].seconds) * next.level).times(&self.factor(Effects::ResearchTime)).ceil())
    }
    fn price(&self, action: &Action) -> BigUint {
        match action {
            Action::Buy { item, levels, .. } => self.cost(*item, *levels),
            Action::StartResearch { project, .. } => self.next(*project).price,
            _ => BigUint::ZERO,
        }
    }

    // MARK: Changes

    /// Whatever a purchase or a finished project improves, a running Overclock and a running project have it at once.
    // @spec ECO-OC-003, ECO-OC-004, ECO-LAB-009
    fn change<T>(&mut self, apply: impl FnOnce(&mut Self) -> Result<T, Fault>) -> Result<T, Fault> {
        let (old, share) = (self.overclock()?, self.factor(Effects::ResearchTime));
        let result = apply(self)?;
        let (new, now) = (self.overclock()?, self.factor(Effects::ResearchTime));
        let at = self.s.tick;
        if let Some(b) = self.s.boost.as_mut().filter(|b| at < b.end_tick) {
            b.end_tick = tick(&[b.end_tick, new.seconds.saturating_sub(old.seconds)])?;
            if new.ops_bps > old.ops_bps {
                b.ops_bps = b.ops_bps.max(new.ops_bps);
            }
            if new.cycles_bps > old.cycles_bps {
                b.cycles_bps = b.cycles_bps.max(new.cycles_bps);
            }
        }
        if let Some(j) = &mut self.s.job && !share.is(&now) {
            let left = Ratio::whole(j.due_tick.saturating_sub(at)).times(&now).over(&share).ceil();
            j.due_tick = tick(&[at, small(left)?])?;
        }
        Ok(result)
    }
    /// Adds levels without charging for them, and returns the final level.
    // @spec ECO-DES-002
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
                let bonus = rule.bonus.checked_mul(levels).ok_or(Fault::NumericLimit)?;
                match self.s.upgrades.iter_mut().find(|u| u.item == rule.item) {
                    Some(u) => (u.level, u.bonus) = (level, tick(&[u.bonus, bonus])?),
                    None => self.s.upgrades.push(Installed { bonus: tick(&[bonus])?, item: rule.item.clone(), level }),
                }
            }
            Item::Design(i) => self.s.designs.push(Built { bonus: c.designs[i].bonus, item: c.designs[i].item.clone() }),
        }
        self.sort();
        Ok(level)
    }
    // @spec ECO-LAB-007
    fn bank(&mut self, feature: &str, level: u64, bonus: u64) -> Result<(), Fault> {
        match self.s.research.iter_mut().find(|r| r.feature == feature) {
            Some(r) => (r.level, r.bonus_bps) = (level, tick(&[r.bonus_bps, bonus])?),
            None => self.s.research.push(Studied { bonus_bps: bonus, feature: feature.into(), level }),
        }
        self.sort();
        Ok(())
    }
    fn start(&mut self, next: Next, id: String) -> Result<(), Fault> {
        let rule = &self.rules.catalog.research[next.project];
        let due_tick = tick(&[self.s.tick, self.length(&next)?])?;
        self.books.pay(&next.price);
        self.emit(&id, "jobStarted", &rule.feature, Some(&next.price), next.level);
        self.s.job = Some(Project { bonus_bps: rule.bonus_bps, due_tick, feature: rule.feature.clone(), level: next.level, paid: next.price.to_string(), start_id: id });
        Ok(())
    }
    /// The project the plan is waiting for or can start: the first that is open, not finished and within the ceiling.
    // @spec ECO-PLAN-014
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
    // @spec ECO-MOVE-007
    fn stages(&mut self) -> Result<(), Fault> {
        for (stage, goal) in self.rules.catalog.stages.iter().zip(&self.rules.goals) {
            if self.books.operations >= *goal && !self.reached(&stage.feature) {
                self.s.unlocks.push(Unlock { catalog_id: self.rules.catalog.catalog_id.clone(), feature: stage.feature.clone(), source: stage.feature.clone(), tick: self.s.tick });
                self.arrive(stage, "unlock")?;
            }
        }
        Ok(())
    }
    /// Stages that a save of rule 1 had before it moved here give their factors now.
    // @spec ECO-MOVE-008
    fn catch_up(&mut self) -> Result<(), Fault> {
        for stage in &self.rules.catalog.stages {
            if self.reached(&stage.feature) {
                self.arrive(stage, "advance")?;
            }
        }
        Ok(())
    }
    // @spec ECO-STAGE-013, CAT-MIG-018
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
        let opens_power = self.rules.catalog.parts.iter().any(|p| p.item == Part::Supply && p.from.as_deref() == Some(&stage.feature));
        if opens_power && self.s.cores > self.s.supplies {
            self.s.supplies = self.s.cores;
            self.emit(&stage.feature, "grant", "supply", None, self.s.supplies);
        }
        Ok(())
    }
}

impl Machine for Designs<'_> {
    type State = DesignsState;
    type Action = Action;
    fn books(&self) -> &Books {
        &self.books
    }
    /// Reasons are checked in the order the contract gives.
    // @spec ECO-DES-001, ECO-DES-003, ECO-OC-006, ECO-PART-021, ECO-LAB-007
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
                let from = match *item {
                    Item::Part(i) => c.parts[i].from.as_ref(),
                    Item::Upgrade(i) => Some(&c.upgrades[i].from),
                    Item::Design(i) => c.designs[i].from.as_ref(),
                };
                // A design that is owned is never locked again.
                let (built, ready) = match *item {
                    Item::Design(i) => (self.level(*item) > 0, c.designs[i].needs.iter().all(|n| self.count(n.item) >= n.count)),
                    _ => (false, true),
                };
                if !(built || ready && from.is_none_or(|f| self.reached(f))) {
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
    // @spec ECO-AWAY-009
    fn advance(&mut self, left: u64, activity: Activity, mode: Mode) -> Result<u64, Fault> {
        let mut span = left;
        let mut stop = |seconds: u64| span = span.min(seconds.max(1));
        let c = self.rules.catalog;
        let allowance = self.allowance()?;
        let (paid, ends) = presence(&mut self.s.away, activity, mode, allowance);
        if let Some(seconds) = ends {
            stop(seconds);
        }
        let away = activity == Activity::Away && mode != Mode::Season;
        let (ops_rate, cycle_rate) = if paid { self.rates(away, true) } else { (BigUint::ZERO, BigUint::ZERO) };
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
            self.change(|m| m.bank(&j.feature, j.level, j.bonus_bps))?;
            self.emit(&j.start_id, "jobFinished", &j.feature, None, j.level);
        }
        self.stages()?;
        if let Some(next) = self.planned().filter(|n| self.books.affords(&n.price)) {
            let id = format!("repeat.{}.{}", c.research[next.project].feature, next.level);
            self.start(next, id)?;
        }
        Ok(span)
    }
    // @spec ECO-OC-005
    fn decide(&mut self, action: Action, id: &str) -> Result<(), Fault> {
        self.s.away = None;
        let c = self.rules.catalog;
        match action {
            Action::Buy { item, levels, .. } => {
                let price = self.cost(item, levels);
                self.books.pay(&price);
                let level = self.change(|m| m.install(item, levels))?;
                let name = match item {
                    Item::Part(i) => name(c.parts[i].item),
                    Item::Upgrade(i) => &c.upgrades[i].item,
                    Item::Design(i) => &c.designs[i].item,
                };
                self.emit(id, "purchase", name, Some(&price), level);
            }
            Action::Overclock => {
                let fresh = self.overclock()?;
                self.boost(fresh, id)?;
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
    fn finish(mut self) -> (DesignsState, Vec<Effect>) {
        (self.s.cycles, self.s.cycles_remainder) = split(&self.books.cycles);
        (self.s.operations, self.s.ops_remainder) = split(&self.books.operations);
        (self.s.speed, self.s.price_level) = (self.speed.to_string(), self.price_level.to_string());
        (self.s, self.books.effects)
    }
}
impl Designs<'_> {
    /// Starts Overclock. The better values of one that still runs stay.
    fn boost(&mut self, fresh: Strength, id: &str) -> Result<(), Fault> {
        let old = self.s.boost.as_ref().map_or([0; 3], |b| [b.end_tick, b.cycles_bps, b.ops_bps]);
        let end_tick = tick(&[self.s.tick, fresh.seconds])?.max(old[0]);
        self.s.boost = Some(RunningOverclock { cycles_bps: fresh.cycles_bps.max(old[1]), end_tick, ops_bps: fresh.ops_bps.max(old[2]), since: None, start_id: id.into() });
        Ok(())
    }
}

/// A save from which a history starts: one of these rules, or an older one that moves here first. The answer also says
/// whether the stages of the save have still to give their factors.
pub trait Start {
    fn enter(self) -> Result<(DesignsState, bool), Fault>;
}
impl Start for DesignsState {
    fn enter(self) -> Result<(DesignsState, bool), Fault> {
        Ok((self, false))
    }
}
impl Start for MachinesState {
    fn enter(self) -> Result<(DesignsState, bool), Fault> {
        convert(self).map(|s| (s, false))
    }
}
impl Start for State {
    fn enter(self) -> Result<(DesignsState, bool), Fault> {
        machines::convert(self).and_then(convert).map(|s| (s, true))
    }
}

// @spec ECO-VER-010
pub fn evaluate<S: Start>(input: EvaluateDesigns<S>, digest: String) -> Result<Evaluated<DesignsState>, Fault> {
    let EvaluateInput { catalog, context, continuation, events, state } = input;
    let rules = Rules::new(&catalog)?;
    let actions = events.iter().map(|e| parse(&e.action, &rules, true)).collect::<Result<Vec<_>, _>>()?;
    check_time(&events, &context)?;
    let (machine, from) = match continuation {
        Some(c) if c.digest != digest => return Err(Fault::Malformed),
        Some(c) => (Designs::new(&rules, c.state, Counted { ordinal: c.ordinal, intervals: c.income_intervals })?, (c.event_index as usize, c.elapsed)),
        None => (begin(&rules, state, context.initial_tick)?, (0, 0)),
    };
    play(machine, &events, actions, &context, from, digest)
}
/// The machine from which a history starts, before any time passes.
fn begin<'a, S: Start>(rules: &'a Rules<'a>, state: Option<S>, initial_tick: u64) -> Result<Designs<'a>, Fault> {
    let (start, moved) = state.map_or_else(|| Ok((rules.genesis(), false)), Start::enter)?;
    let mut fresh = Designs::new(rules, start, Counted::default())?;
    if initial_tick != fresh.s.tick {
        return Err(Fault::InvalidState);
    }
    if moved {
        fresh.catch_up()?;
    }
    fresh.raise();
    fresh.stages()?;
    Ok(fresh)
}
/// A save of an older rule in the shape of rule 3, and what happened on the way.
pub fn arrive<S: Start>(catalog: &DesignsCatalog, state: S, initial_tick: u64) -> Result<(DesignsState, Vec<Effect>), Fault> {
    Ok(begin(&Rules::new(catalog)?, Some(state), initial_tick)?.finish())
}

/// Prices one action without changing anything, and says what the machine does before and after it.
pub fn quote(input: QuoteInput<DesignsCatalog, DesignsState, MachinesMove>) -> Result<DesignsQuoted, Fault> {
    let rules = Rules::new(&input.catalog)?;
    let mut machine = Designs::new(&rules, input.state, Counted::default())?;
    machine.raise();
    let action = parse(&input.action, &rules, false)?.ok_or(Fault::Malformed)?;
    if let Some(reason) = machine.refusal(&action) {
        return Ok(DesignsQuoted::Refused { allowed: false, reason });
    }
    let (price, present) = (machine.price(&action).to_string(), machine.output()?);
    let (mut most, mut seconds) = (None, None);
    match action {
        Action::Buy { item, levels, .. } => {
            most = Some(machine.most(item));
            machine.change(|m| m.install(item, levels))?;
        }
        Action::StartResearch { project, .. } => {
            let (rule, next) = (&input.catalog.research[project], machine.next(project));
            seconds = Some(machine.length(&next)?);
            machine.change(|m| m.bank(&rule.feature, next.level, rule.bonus_bps))?;
        }
        _ => {
            let fresh = machine.overclock()?;
            machine.boost(fresh, "")?;
        }
    }
    let DesignsOutput { away, growing, overclock, part_prices, rates, research_time, shares } = machine.output()?;
    Ok(DesignsQuoted::Allowed { allowed: true, away, growing, most, overclock, part_prices, present: Box::new(present), price, rates, research_time, seconds, shares })
}
