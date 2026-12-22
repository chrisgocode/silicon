//! Rule version 1, the foundation era. Published histories depend on every detail here.
//! Time advances from one boundary to the next, never second by second.

use num_bigint::BigUint;

use crate::Fault;
use crate::history::{Books, Counted, Machine, check_time, play, presence, split, until};
use crate::model::*;

type EvaluateFoundation = EvaluateInput<Catalog, State, Move, State>;

/// What a player asked for, with every text field already checked.
pub enum Action {
    BuyCore(Option<BigUint>),
    BuyMemory(Option<BigUint>),
    Overclock,
    StartResearch(Option<BigUint>),
    RepeatOn(BigUint, String),
    RepeatOff,
}
impl Move {
    /// `quoted` is true for journal events, which must state the price the player saw. `None` only lets time pass.
    fn parse(&self, catalog: &Catalog, quoted: bool) -> Result<Option<Action>, Fault> {
        let cost = || quoted_price(&self.quoted_cost, quoted);
        match (self.kind.as_str(), self.item.as_deref(), &self.ceiling) {
            ("buy", Some("core"), None) => Ok(Some(Action::BuyCore(cost()?))),
            ("buy", Some("memory"), None) => Ok(Some(Action::BuyMemory(cost()?))),
            ("startResearch", Some(item), None) if item == catalog.research.feature => Ok(Some(Action::StartResearch(cost()?))),
            ("overclock", None, None) if self.quoted_cost.is_none() => Ok(Some(Action::Overclock)),
            ("wait", None, None) if quoted && self.quoted_cost.is_none() => Ok(None),
            ("repeatOff", None, None) if quoted && self.quoted_cost.is_none() => Ok(Some(Action::RepeatOff)),
            ("repeatOn", None, Some(c)) if quoted && self.quoted_cost.is_none() => Ok(Some(Action::RepeatOn(amount(c)?, c.clone()))),
            _ => Err(Fault::Malformed),
        }
    }
}

/// Rules with their amounts parsed once.
struct Rules<'a> {
    catalog: &'a Catalog,
    core_base: BigUint,
    memory_base: BigUint,
    research_base: BigUint,
    start_cycles: BigUint,
    /// Feature and threshold in milli-Operations. The research unlock comes first.
    goals: Vec<(&'a str, BigUint)>,
}
impl<'a> Rules<'a> {
    fn new(catalog: &'a Catalog) -> Result<Self, Fault> {
        if catalog.rule_version != 1 || catalog.state_version != 1 {
            return Err(Fault::VersionMismatch);
        }
        let numbers = [
            catalog.away_seconds, catalog.core_rate, catalog.memory_rate, catalog.max_level, catalog.minimum_build,
            catalog.boost.cooldown, catalog.boost.duration, catalog.boost.cycles_factor, catalog.boost.ops_factor,
            catalog.research.bonus_bps, catalog.research.limit, catalog.research.seconds,
        ];
        if numbers.iter().any(|&n| n > MAX_INTEGER) || catalog.boost.duration == 0 || catalog.research.seconds == 0 {
            return Err(Fault::Malformed);
        }
        let mut goals = vec![(catalog.research.feature.as_str(), amount(&catalog.research.unlock)? * 1000u32)];
        for m in &catalog.milestones {
            goals.push((&m.feature, amount(&m.operations)? * 1000u32));
        }
        Ok(Rules {
            catalog,
            core_base: amount(&catalog.core_base)?,
            memory_base: amount(&catalog.memory_base)?,
            research_base: amount(&catalog.research.base_cost)?,
            start_cycles: amount(&catalog.start_cycles)?,
            goals,
        })
    }
    fn genesis(&self) -> State {
        State {
            away: None, boost: None, cooldown_until: 0, cores: 1, cycles: self.start_cycles.to_string(), cycles_remainder: 0, job: None, memory: 1,
            operations: "0".into(), ops_remainder: 0, repeat_ceiling: None, research_bonus_bps: 0, research_level: 0, state_version: 1, tick: 0, unlocks: vec![],
        }
    }
}

/// A machine while it is being evaluated.
struct Foundation<'a> {
    rules: &'a Rules<'a>,
    s: State,
    books: Books,
    ceiling: Option<BigUint>,
}

impl<'a> Foundation<'a> {
    fn new(rules: &'a Rules<'a>, s: State, counted: Counted) -> Result<Self, Fault> {
        if s.state_version != 1 {
            return Err(Fault::VersionMismatch);
        }
        let books = Books::new((&s.cycles, s.cycles_remainder), (&s.operations, s.ops_remainder), counted)?;
        let ceiling = s.repeat_ceiling.as_deref().map(amount).transpose()?;
        if let Some(j) = &s.job {
            amount(&j.paid)?;
        }
        let job = s.job.as_ref().map_or([0; 3], |j| [j.level, j.due_tick, j.bonus_bps]);
        let boost = s.boost.as_ref().map_or([0; 3], |b| [b.end_tick, b.cycles_factor, b.ops_factor]);
        let away = s.away.as_ref().map_or([0; 2], |a| [a.used, a.allowance]);
        let numbers = [s.tick, s.cooldown_until, s.cores, s.memory, s.research_level, s.research_bonus_bps];
        let sound = s.cycles_remainder <= 999 && s.ops_remainder <= 999 && s.cores >= 1 && s.memory >= 1 && away[0] <= away[1]
            && numbers.iter().chain(&job).chain(&boost).chain(&away).chain(s.unlocks.iter().map(|u| &u.tick)).all(|&n| n <= MAX_INTEGER);
        if !sound {
            return Err(Fault::InvalidState);
        }
        Ok(Foundation { rules, s, books, ceiling })
    }
    fn emit(&mut self, source: &str, kind: &str, target: &str, cost: Option<&BigUint>, level: u64) {
        self.books.emit(self.s.tick, source, kind, target, cost, level);
    }
    fn unlocked(&self, feature: &str) -> bool {
        self.s.unlocks.iter().any(|u| u.feature == feature)
    }

    /// Production per second in milli-units, rounded down once. (Operations, Cycles)
    // @spec ECO-NUM-007, ECO-RULE-002, ECO-RULE-003, ECO-NUM-004, ECO-RES-002
    fn rates(&self) -> Result<(BigUint, BigUint), Fault> {
        let (s, c) = (&self.s, self.rules.catalog);
        let base = (u128::from(s.cores) * u128::from(c.core_rate)).min(u128::from(s.memory) * u128::from(c.memory_rate));
        let (ops, cycles) = match &s.boost {
            Some(b) if s.tick < b.end_tick => (b.ops_factor, b.cycles_factor),
            _ => (1, 1),
        };
        let bonus = u128::from(10_000 + s.research_bonus_bps);
        let rate = |factor: u64| base.checked_mul(1000)?.checked_mul(bonus)?.checked_mul(factor.into()).map(|r| BigUint::from(r / 10_000));
        Ok((rate(ops).ok_or(Fault::NumericLimit)?, rate(cycles).ok_or(Fault::NumericLimit)?))
    }
    fn research_cost(&self) -> BigUint {
        &self.rules.research_base * (self.s.research_level + 1)
    }
    fn price(&self, action: &Action) -> BigUint {
        match action {
            Action::BuyCore(_) => &self.rules.core_base * self.s.cores * self.s.cores,
            Action::BuyMemory(_) => &self.rules.memory_base * self.s.memory * self.s.memory,
            Action::StartResearch(_) => self.research_cost(),
            _ => BigUint::ZERO,
        }
    }
    fn start_research(&mut self, id: String) -> Result<(), Fault> {
        let (level, cost, rule) = (self.s.research_level + 1, self.research_cost(), &self.rules.catalog.research);
        let due_tick = rule.seconds.checked_mul(level).and_then(|d| d.checked_add(self.s.tick)).filter(|&t| t <= MAX_INTEGER).ok_or(Fault::NumericLimit)?;
        self.books.pay(&cost);
        self.emit(&id, "jobStarted", &rule.feature, Some(&cost), level);
        self.s.job = Some(Job { bonus_bps: rule.bonus_bps, due_tick, level, paid: cost.to_string(), start_id: id });
        Ok(())
    }
    /// Grants every threshold that is met, once each, in catalog order.
    // @spec ECO-MILE-001, ECO-MILE-003, ECO-MILE-004, ECO-MILE-005, ECO-MILE-007, ECO-MILE-008, ECO-MILE-002, ECO-MILE-006, ECO-RULE-010, ECO-RULE-011
    fn milestones(&mut self) {
        for i in 0..self.rules.goals.len() {
            let (feature, need) = &self.rules.goals[i];
            if self.books.operations >= *need && !self.unlocked(feature) {
                self.s.unlocks.push(Unlock { catalog_id: self.rules.catalog.catalog_id.clone(), feature: (*feature).into(), source: (*feature).into(), tick: self.s.tick });
                self.emit(feature, "unlock", feature, None, 1);
            }
        }
    }
    /// The next automatic start if the slot is free and the price is within the player's ceiling.
    fn automatic_cost(&self) -> Option<BigUint> {
        let ceiling = self.ceiling.as_ref()?;
        if self.s.job.is_some() || self.s.research_level >= self.rules.catalog.research.limit {
            return None;
        }
        Some(self.research_cost()).filter(|cost| cost <= ceiling)
    }

}

impl Machine for Foundation<'_> {
    type State = State;
    type Action = Action;
    fn books(&self) -> &Books {
        &self.books
    }
    /// Why an action is not allowed now. Reasons are checked in the order the contract gives.
    // @spec ECO-CON-008, ECO-CON-009, ECO-CON-020, ECO-NUM-006, ECO-RES-003, ECO-RES-004, ECO-RES-010, ECO-RULE-007, ECO-RULE-009
    fn refusal(&self, action: &Action) -> Option<&'static str> {
        let (s, c) = (&self.s, self.rules.catalog);
        if matches!(action, Action::StartResearch(_) | Action::RepeatOn(..)) && !self.unlocked(&c.research.feature) {
            return Some("locked");
        }
        let full = match action {
            Action::BuyCore(_) => s.cores >= c.max_level,
            Action::BuyMemory(_) => s.memory >= c.max_level,
            Action::StartResearch(_) => s.research_level + u64::from(s.job.is_some()) >= c.research.limit,
            _ => false,
        };
        if full {
            return Some("maxLevel");
        }
        match action {
            Action::StartResearch(_) if s.job.is_some() => Some("slotBusy"),
            Action::Overclock if s.tick < s.cooldown_until => Some("cooling"),
            Action::BuyCore(quoted) | Action::BuyMemory(quoted) | Action::StartResearch(quoted) => {
                let price = self.price(action);
                if quoted.as_ref().is_some_and(|q| *q != price) {
                    Some("priceChanged")
                } else if !self.books.affords(&price) {
                    Some("insufficientCycles")
                } else {
                    None
                }
            }
            _ => None,
        }
    }
    /// Settles up to `left` seconds, stopping at the first boundary, and returns the seconds settled.
    // @spec ECO-TIME-002, ECO-TIME-005, ECO-TIME-007, ECO-NUM-005, ECO-AWAY-001, ECO-AWAY-002, ECO-AWAY-003, ECO-RES-005, ECO-RES-009, ECO-NUM-008, ECO-TIME-003, ECO-AWAY-004, ECO-AWAY-006, ECO-AWAY-007, ECO-RULE-013, ECO-RES-007, ECO-RES-012, ECO-RULE-012, ECO-PERF-003
    fn advance(&mut self, left: u64, activity: Activity, mode: Mode) -> Result<u64, Fault> {
        let mut span = left;
        let mut stop = |seconds: u64| span = span.min(seconds.max(1));
        let (paid, ends) = presence(&mut self.s.away, activity, mode, self.rules.catalog.away_seconds);
        if let Some(seconds) = ends {
            stop(seconds);
        }
        let (ops_rate, cycle_rate) = if paid { self.rates()? } else { (BigUint::ZERO, BigUint::ZERO) };
        if let Some(b) = &self.s.boost {
            stop(b.end_tick.saturating_sub(self.s.tick));
        }
        if let Some(j) = &self.s.job {
            stop(j.due_tick.saturating_sub(self.s.tick));
        }
        for (feature, need) in &self.rules.goals {
            if !self.unlocked(feature) && self.books.operations < *need && let Some(seconds) = until(need, &self.books.operations, &ops_rate) {
                stop(seconds);
            }
        }
        if let Some(cost) = self.automatic_cost() {
            if self.books.affords(&cost) {
                stop(1);
            } else if let Some(seconds) = until(&(cost * 1000u32), &self.books.cycles, &cycle_rate) {
                stop(seconds);
            }
        }

        // Income for the span just chosen, at the rate that held from its start.
        self.books.count_interval();
        if paid {
            self.books.earn(&ops_rate, &cycle_rate, span)?;
            if mode != Mode::Season && let Some(away) = &mut self.s.away {
                away.used += span;
            }
        }
        self.s.tick += span;

        // What is due now, in the fixed order: boosts, jobs, milestones, automation.
        if let Some(b) = self.s.boost.take_if(|b| b.end_tick <= self.s.tick) {
            self.emit(&b.start_id, "boostEnded", "overclock", None, 0);
        }
        if let Some(j) = self.s.job.take_if(|j| j.due_tick <= self.s.tick) {
            self.s.research_level = j.level;
            self.s.research_bonus_bps += j.bonus_bps;
            let feature = self.rules.catalog.research.feature.as_str();
            self.emit(&j.start_id, "jobFinished", feature, None, j.level);
        }
        self.milestones();
        if let Some(cost) = self.automatic_cost() && self.books.affords(&cost) {
            let id = format!("repeat.{}.{}", self.rules.catalog.research.feature, self.s.research_level + 1);
            self.start_research(id)?;
        }
        Ok(span)
    }
    /// Applies an allowed decision. It ends any absence.
    // @spec ECO-TIME-004, ECO-AWAY-005, ECO-RULE-005, ECO-RULE-006, ECO-RULE-008, ECO-RES-001, ECO-RES-006, ECO-RES-008, ECO-RES-011, ECO-CON-004
    fn decide(&mut self, action: Action, id: &str) -> Result<(), Fault> {
        self.s.away = None;
        let price = self.price(&action);
        match action {
            Action::BuyCore(_) => {
                self.books.pay(&price);
                self.s.cores += 1;
                self.emit(id, "purchase", "core", Some(&price), self.s.cores);
            }
            Action::BuyMemory(_) => {
                self.books.pay(&price);
                self.s.memory += 1;
                self.emit(id, "purchase", "memory", Some(&price), self.s.memory);
            }
            Action::Overclock => {
                let rule = &self.rules.catalog.boost;
                self.s.boost = Some(Boost { cycles_factor: rule.cycles_factor, end_tick: self.s.tick + rule.duration, ops_factor: rule.ops_factor, start_id: id.into() });
                self.s.cooldown_until = self.s.tick + rule.cooldown;
                self.emit(id, "boostStarted", "overclock", None, 1);
            }
            Action::StartResearch(_) => self.start_research(id.into())?,
            Action::RepeatOn(ceiling, text) => {
                self.ceiling = Some(ceiling);
                self.s.repeat_ceiling = Some(text);
            }
            Action::RepeatOff => {
                self.ceiling = None;
                self.s.repeat_ceiling = None;
            }
        }
        Ok(())
    }
    fn finish(mut self) -> (State, Vec<Effect>) {
        (self.s.cycles, self.s.cycles_remainder) = split(&self.books.cycles);
        (self.s.operations, self.s.ops_remainder) = split(&self.books.operations);
        (self.s, self.books.effects)
    }
}

// @spec ECO-CON-002, ECO-RULE-001
pub fn evaluate(input: EvaluateFoundation, digest: String) -> Result<Evaluated<State>, Fault> {
    let EvaluateInput { catalog, context, continuation, events, state } = input;
    let rules = Rules::new(&catalog)?;
    let actions = events.iter().map(|e| e.action.parse(&catalog, true)).collect::<Result<Vec<_>, _>>()?;
    check_time(&events, &context)?;
    let (machine, from) = match continuation {
        Some(c) if c.digest != digest => return Err(Fault::Malformed),
        Some(c) => (Foundation::new(&rules, c.state, Counted { ordinal: c.ordinal, intervals: c.income_intervals })?, (c.event_index as usize, c.elapsed)),
        None => {
            let start = state.as_ref().map_or(0, |s| s.tick);
            let mut fresh = Foundation::new(&rules, state.unwrap_or_else(|| rules.genesis()), Counted::default())?;
            if context.initial_tick != start {
                return Err(Fault::InvalidState);
            }
            fresh.milestones();
            (fresh, (0, 0))
        }
    };
    play(machine, &events, actions, &context, from, digest)
}

/// Prices one action without changing anything.
// @spec ECO-CON-013, ECO-CON-014, ECO-CON-015, ECO-RULE-004
pub fn quote(input: QuoteInput<Catalog, State, Move>) -> Result<Quoted, Fault> {
    let rules = Rules::new(&input.catalog)?;
    let mut machine = Foundation::new(&rules, input.state, Counted::default())?;
    let action = input.action.parse(&input.catalog, false)?.ok_or(Fault::Malformed)?;
    if let Some(reason) = machine.refusal(&action) {
        return Ok(Quoted::Refused { allowed: false, reason });
    }
    let price = machine.price(&action).to_string();
    let (c, s) = (&input.catalog, &mut machine.s);
    match action {
        Action::BuyCore(_) => s.cores += 1,
        Action::BuyMemory(_) => s.memory += 1,
        Action::StartResearch(_) => s.research_bonus_bps += c.research.bonus_bps,
        _ => s.boost = Some(Boost { cycles_factor: c.boost.cycles_factor, end_tick: s.tick + 1, ops_factor: c.boost.ops_factor, start_id: String::new() }),
    }
    let (core, memory) = (u128::from(s.cores) * u128::from(c.core_rate), u128::from(s.memory) * u128::from(c.memory_rate));
    let limiting = [(core <= memory, "core"), (memory <= core, "memory")].into_iter().filter(|l| l.0).map(|l| l.1).collect();
    let (operations, cycles) = machine.rates()?;
    Ok(Quoted::Allowed { allowed: true, limiting, price, rates: Rates { cycles_milli: cycles.to_string(), operations_milli: operations.to_string() } })
}
