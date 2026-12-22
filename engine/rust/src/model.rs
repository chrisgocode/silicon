//! The JSON shapes of Simulation 1. Fields are in alphabetical order, so writing a value gives RFC 8785 canonical JSON.

use num_bigint::BigUint;
use serde::{Deserialize, Serialize};

use crate::Fault;

/// The largest whole number that every JSON host can hold exactly.
pub const MAX_INTEGER: u64 = (1 << 53) - 1;

macro_rules! model {
    ($($(#[$m:meta])* pub struct $n:ident { $($body:tt)* })*) => {
        $($(#[$m])* #[derive(Clone, Debug, PartialEq, Deserialize, Serialize)]
        #[serde(rename_all = "camelCase", deny_unknown_fields)]
        pub struct $n { $($body)* })*
    };
}

model! {
    pub struct Unlock {
        pub catalog_id: String,
        pub feature: String,
        pub source: String,
        pub tick: u64,
    }
    pub struct Absence {
        pub allowance: u64,
        pub used: u64,
    }
    pub struct Boost {
        pub cycles_factor: u64,
        pub end_tick: u64,
        pub ops_factor: u64,
        pub start_id: String,
    }
    pub struct Job {
        pub bonus_bps: u64,
        pub due_tick: u64,
        pub level: u64,
        pub paid: String,
        pub start_id: String,
    }
    pub struct State {
        #[serde(skip_serializing_if = "Option::is_none")]
        pub away: Option<Absence>,
        #[serde(skip_serializing_if = "Option::is_none")]
        pub boost: Option<Boost>,
        pub cooldown_until: u64,
        pub cores: u64,
        pub cycles: String,
        pub cycles_remainder: u64,
        #[serde(skip_serializing_if = "Option::is_none")]
        pub job: Option<Job>,
        pub memory: u64,
        pub operations: String,
        pub ops_remainder: u64,
        #[serde(skip_serializing_if = "Option::is_none")]
        pub repeat_ceiling: Option<String>,
        pub research_bonus_bps: u64,
        pub research_level: u64,
        pub state_version: u64,
        pub tick: u64,
        pub unlocks: Vec<Unlock>,
    }
    pub struct BoostRule {
        pub cooldown: u64,
        pub cycles_factor: u64,
        pub duration: u64,
        pub ops_factor: u64,
    }
    pub struct Milestone {
        pub feature: String,
        pub operations: String,
    }
    pub struct ResearchRule {
        pub base_cost: String,
        pub bonus_bps: u64,
        pub feature: String,
        pub limit: u64,
        pub seconds: u64,
        pub unlock: String,
    }
    pub struct Catalog {
        pub away_seconds: u64,
        pub boost: BoostRule,
        pub catalog_id: String,
        pub core_base: String,
        pub core_rate: u64,
        pub max_level: u64,
        pub memory_base: String,
        pub memory_rate: u64,
        pub milestones: Vec<Milestone>,
        pub minimum_build: u64,
        pub research: ResearchRule,
        pub rule_version: u64,
        pub start_cycles: String,
        pub state_version: u64,
    }
    pub struct Move {
        #[serde(skip_serializing_if = "Option::is_none")]
        pub ceiling: Option<String>,
        #[serde(skip_serializing_if = "Option::is_none")]
        pub item: Option<String>,
        pub kind: String,
        #[serde(skip_serializing_if = "Option::is_none")]
        pub quoted_cost: Option<String>,
    }
    pub struct Event {
        pub action: Move,
        pub activity: Activity,
        pub delta_seconds: u64,
        pub event_id: String,
    }
    pub struct Context {
        pub event_allowance: u64,
        pub initial_tick: u64,
        pub mode: Mode,
        pub target_tick: u64,
    }
    /// Where a paused evaluation goes on. Hosts store it and return it unchanged.
    pub struct Continuation {
        pub digest: String,
        pub elapsed: u64,
        pub event_index: u64,
        pub income_intervals: u64,
        pub ordinal: u64,
        pub state: State,
    }
    pub struct EvaluateInput {
        pub catalog: Catalog,
        pub context: Context,
        #[serde(skip_serializing_if = "Option::is_none")]
        pub continuation: Option<Continuation>,
        pub events: Vec<Event>,
        #[serde(skip_serializing_if = "Option::is_none")]
        pub state: Option<State>,
    }
    pub struct QuoteInput {
        pub action: Move,
        pub catalog: Catalog,
        pub state: State,
    }
    pub struct Effect {
        #[serde(skip_serializing_if = "Option::is_none")]
        pub cycles_delta: Option<String>,
        pub kind: String,
        pub level: u64,
        pub ordinal: u64,
        pub source_id: String,
        pub target_id: String,
        pub tick: u64,
    }
    pub struct Rates {
        pub cycles_milli: String,
        pub operations_milli: String,
    }
}

#[derive(Clone, Copy, Debug, PartialEq, Deserialize, Serialize)]
#[serde(rename_all = "camelCase")]
pub enum Activity {
    Active,
    Away,
}
#[derive(Clone, Copy, Debug, PartialEq, Deserialize, Serialize)]
#[serde(rename_all = "camelCase")]
pub enum Mode {
    Solo,
    Season,
    Benchmark,
}

#[derive(Serialize)]
#[serde(untagged, rename_all_fields = "camelCase")]
pub enum Evaluated {
    Complete { effects: Vec<Effect>, income_intervals: u64, result: &'static str, state: Box<State> },
    Yield { continuation: Box<Continuation>, effects: Vec<Effect>, result: &'static str },
    Reject { index: u64, reason: &'static str, result: &'static str },
}
#[derive(Serialize)]
#[serde(untagged)]
pub enum Quoted {
    Allowed { allowed: bool, limiting: Vec<&'static str>, price: String, rates: Rates },
    Refused { allowed: bool, reason: &'static str },
}

/// Reads a canonical amount: digits only, no leading zero, at most 256 digits.
pub fn amount(text: &str) -> Result<BigUint, Fault> {
    let digits = text.as_bytes();
    let canonical = match digits {
        [b'0'] => true,
        [b'1'..=b'9', rest @ ..] => rest.len() < 256 && rest.iter().all(u8::is_ascii_digit),
        _ => false,
    };
    if !canonical {
        return Err(Fault::Malformed);
    }
    BigUint::parse_bytes(digits, 10).ok_or(Fault::Malformed)
}

/// What a player asked for, with every text field already checked.
pub enum Action {
    Wait,
    BuyCore(Option<BigUint>),
    BuyMemory(Option<BigUint>),
    Overclock,
    StartResearch(Option<BigUint>),
    RepeatOn(BigUint, String),
    RepeatOff,
}
impl Move {
    /// `quoted` is true for journal events, which must state the price the player saw.
    pub fn parse(&self, catalog: &Catalog, quoted: bool) -> Result<Action, Fault> {
        let cost = || match (&self.quoted_cost, quoted) {
            (Some(c), true) => amount(c).map(Some),
            (None, false) => Ok(None),
            _ => Err(Fault::Malformed),
        };
        match (self.kind.as_str(), self.item.as_deref(), &self.ceiling) {
            ("buy", Some("core"), None) => Ok(Action::BuyCore(cost()?)),
            ("buy", Some("memory"), None) => Ok(Action::BuyMemory(cost()?)),
            ("startResearch", Some(item), None) if item == catalog.research.feature => Ok(Action::StartResearch(cost()?)),
            ("overclock", None, None) if self.quoted_cost.is_none() => Ok(Action::Overclock),
            ("wait", None, None) if quoted && self.quoted_cost.is_none() => Ok(Action::Wait),
            ("repeatOff", None, None) if quoted && self.quoted_cost.is_none() => Ok(Action::RepeatOff),
            ("repeatOn", None, Some(c)) if quoted && self.quoted_cost.is_none() => Ok(Action::RepeatOn(amount(c)?, c.clone())),
            _ => Err(Fault::Malformed),
        }
    }
}
