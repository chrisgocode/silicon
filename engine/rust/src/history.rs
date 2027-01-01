//! What every rule version shares: exact balances, ordered effects, and one loop that plays a history.

use num_bigint::BigUint;

use crate::Fault;
use crate::model::*;

/// Exact milli-balances and what has happened to them.
pub struct Books {
    pub cycles: BigUint,
    pub operations: BigUint,
    pub effects: Vec<Effect>,
    /// The first milli-amount that has too many digits.
    limit: BigUint,
    /// Whether a balance stays at the limit instead of ending the evaluation, as from rule 9 on.
    pub stops: bool,
    ordinal: u64,
    intervals: u64,
}
/// Where an earlier part of the same evaluation stopped counting.
#[derive(Clone, Copy, Default)]
pub struct Counted {
    pub ordinal: u64,
    pub intervals: u64,
}
impl Books {
    pub fn new(cycles: (&str, u64), operations: (&str, u64), counted: Counted) -> Result<Self, Fault> {
        Books::with(DIGITS, cycles, operations, counted)
    }
    /// The same for balances of so many digits.
    pub fn with(digits: usize, cycles: (&str, u64), operations: (&str, u64), counted: Counted) -> Result<Self, Fault> {
        let milli = |(whole, rest): (&str, u64)| amount_of(whole, digits).map(|w| w * 1000u32 + rest);
        Ok(Books {
            cycles: milli(cycles)?, operations: milli(operations)?, effects: vec![],
            limit: BigUint::from(10u32).pow(digits as u32 + 3), stops: false, ordinal: counted.ordinal, intervals: counted.intervals,
        })
    }
    pub fn emit(&mut self, tick: u64, source: &str, kind: &str, target: &str, cost: Option<&BigUint>, level: u64) {
        let effect = self.note(tick, source, kind, target);
        (effect.cycles_delta, effect.level) = (cost.map(|c| format!("-{c}")), Some(level));
    }
    /// An effect that has no level. The caller adds what else it says.
    pub fn note(&mut self, tick: u64, source: &str, kind: &str, target: &str) -> &mut Effect {
        self.effects.push(Effect {
            bought: None, companion: None, cycles_back: None, cycles_delta: None, cycles_milli: None, free: None, insights: None, kind: kind.into(), lab_seconds: None, laws: None, lessons: None, level: None, levels: None, ordinal: self.ordinal, outpost: None, owned: None, push: None,
            source_id: source.into(), target_id: target.into(), tick,
        });
        self.ordinal += 1;
        let last = self.effects.len() - 1;
        &mut self.effects[last]
    }
    /// Whether the balance pays for a price in whole Cycles.
    pub fn affords(&self, price: &BigUint) -> bool {
        self.cycles >= price * 1000u32
    }
    pub fn pay(&mut self, price: &BigUint) {
        self.cycles -= price * 1000u32;
    }
    /// Income for one constant span, at the rate that held from its start.
    pub fn earn(&mut self, operations: &BigUint, cycles: &BigUint, span: u64) -> Result<(), Fault> {
        self.operations += operations * span;
        self.cycles += cycles * span;
        self.check()
    }
    // @spec ECO-NUM-004, ECO-NUM-009
    pub fn check(&mut self) -> Result<(), Fault> {
        if self.stops {
            for balance in [&mut self.operations, &mut self.cycles] {
                if *balance >= self.limit {
                    *balance = &self.limit - 1u32;
                }
            }
        }
        if self.operations >= self.limit || self.cycles >= self.limit { Err(Fault::NumericLimit) } else { Ok(()) }
    }
    pub fn count_interval(&mut self) {
        self.intervals += 1;
    }
}
/// A milli-balance as whole units and the rest.
pub fn split(milli: &BigUint) -> (String, u64) {
    ((milli / 1000u32).to_string(), u64::try_from(milli % 1000u32).unwrap_or(0))
}
/// The whole seconds until `have` reaches `need` at `rate` per second.
pub fn until(need: &BigUint, have: &BigUint, rate: &BigUint) -> Option<u64> {
    if *rate == BigUint::ZERO {
        return None;
    }
    u64::try_from((need - have + rate - 1u32) / rate).ok()
}
/// A sum of ticks that every JSON host can hold.
pub fn tick(parts: &[u64]) -> Result<u64, Fault> {
    parts.iter().try_fold(0u64, |sum, &p| sum.checked_add(p)).filter(|&t| t <= MAX_INTEGER).ok_or(Fault::NumericLimit)
}

/// Opens the paid time of an absence, or closes it. Returns whether the coming seconds pay and for how long at most.
// @spec ECO-AWAY-001, ECO-AWAY-002, ECO-AWAY-003, ECO-AWAY-004, ECO-AWAY-006, ECO-AWAY-007
pub fn presence(away: &mut Option<Absence>, activity: Activity, mode: Mode, allowance: u64) -> (bool, Option<u64>) {
    if activity == Activity::Active {
        *away = None;
        return (true, None);
    }
    if mode == Mode::Season {
        return (true, None);
    }
    let a = away.get_or_insert(Absence { allowance, used: 0 });
    let left = a.allowance.saturating_sub(a.used);
    (left > 0, Some(left).filter(|&l| l > 0))
}

/// One rule version's machine while it is being evaluated.
pub trait Machine: Sized {
    type State;
    type Action;
    fn books(&self) -> &Books;
    /// Whether an answer has as many effects as one can hold. With IDs of at most 96 characters it stays below 1 MiB.
    fn full(&self) -> bool {
        self.books().effects.len() >= 3000
    }
    /// Settles up to `left` seconds, stopping at the first boundary, and returns the seconds settled.
    fn advance(&mut self, left: u64, activity: Activity, mode: Mode) -> Result<u64, Fault>;
    /// Why an action is not allowed now.
    fn refusal(&self, action: &Self::Action) -> Option<&'static str>;
    /// Applies an allowed decision. It ends any absence.
    fn decide(&mut self, action: Self::Action, id: &str) -> Result<(), Fault>;
    /// Writes the balances back into the public state.
    fn finish(self) -> (Self::State, Vec<Effect>);
}

/// The events must fill the time between the two ticks exactly.
pub fn check_time<M>(events: &[Event<M>], context: &Context) -> Result<(), Fault> {
    let end = events.iter().try_fold(context.initial_tick, |t, e| t.checked_add(e.delta_seconds)).filter(|&t| t <= MAX_INTEGER);
    if end == Some(context.target_tick) { Ok(()) } else { Err(Fault::Malformed) }
}

/// Runs a history from event `first`, `elapsed` seconds into it, or the part that fits in the allowance.
/// An action of `None` only lets time pass.
///
/// One unit of allowance pays for one boundary or one decision, so every call does a bounded amount of work.
// @spec ECO-CON-002, ECO-CON-003, ECO-CON-005, ECO-CON-006, ECO-CON-007, ECO-TIME-006, ECO-TIME-008, ECO-TIME-001
pub fn play<M: Machine, A>(mut machine: M, events: &[Event<A>], actions: Vec<Option<M::Action>>, context: &Context, from: (usize, u64), digest: String) -> Result<Evaluated<M::State>, Fault> {
    let (first, mut elapsed) = from;
    let mut allowance = context.event_allowance.max(1);
    for (index, (event, action)) in events.iter().zip(actions).enumerate().skip(first) {
        let mut spend = |machine: &M| {
            allowance = allowance.saturating_sub(1);
            allowance == 0 || machine.full()
        };
        let pause = |machine: M, event_index: usize, elapsed: u64| {
            let (ordinal, income_intervals) = (machine.books().ordinal, machine.books().intervals);
            let (state, effects) = machine.finish();
            let continuation = Box::new(Continuation { digest: digest.clone(), elapsed, event_index: event_index as u64, income_intervals, ordinal, state });
            Ok(Evaluated::Yield { continuation, effects, result: "yield" })
        };
        while elapsed < event.delta_seconds {
            elapsed += machine.advance(event.delta_seconds - elapsed, event.activity, context.mode)?;
            let over = index + 1 == events.len() && elapsed == event.delta_seconds && action.is_none();
            if spend(&machine) && !over {
                return pause(machine, index, elapsed);
            }
        }
        elapsed = 0;
        if let Some(action) = action {
            if let Some(reason) = machine.refusal(&action) {
                return Ok(Evaluated::Reject { index: index as u64, reason, result: "reject" });
            }
            machine.decide(action, &event.event_id)?;
            if spend(&machine) && index + 1 < events.len() {
                return pause(machine, index + 1, 0);
            }
        }
    }
    let income_intervals = machine.books().intervals;
    let (state, effects) = machine.finish();
    Ok(Evaluated::Complete { effects, income_intervals, result: "complete", state: Box::new(state) })
}
