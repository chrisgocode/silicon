//! The JSON shapes of Simulation 1, for every rule version. Fields are in alphabetical order, so writing a value gives RFC 8785 canonical JSON.

use num_bigint::BigUint;
use serde::{Deserialize, Serialize};

use crate::Fault;

/// The largest whole number that every JSON host can hold exactly.
pub const MAX_INTEGER: u64 = (1 << 53) - 1;

macro_rules! model {
    ($($(#[$m:meta])* pub struct $n:ident $(<$($g:ident),+>)? { $($body:tt)* })*) => {
        $($(#[$m])* #[derive(Clone, Debug, PartialEq, Deserialize, Serialize)]
        #[serde(rename_all = "camelCase", deny_unknown_fields)]
        pub struct $n $(<$($g),+>)? { $($body)* })*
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

    pub struct Project {
        pub bonus_bps: u64,
        pub due_tick: u64,
        pub feature: String,
        pub level: u64,
        pub paid: String,
        pub start_id: String,
    }
    pub struct Installed {
        pub bonus: u64,
        pub item: String,
        pub level: u64,
    }
    pub struct Studied {
        pub bonus_bps: u64,
        pub feature: String,
        pub level: u64,
    }
    pub struct Plan {
        pub ceiling: String,
        pub order: Vec<String>,
    }
    pub struct MachinesState {
        #[serde(skip_serializing_if = "Option::is_none")]
        pub away: Option<Absence>,
        #[serde(skip_serializing_if = "Option::is_none")]
        pub boost: Option<Boost>,
        pub cooldown_until: u64,
        pub coolers: u64,
        pub cores: u64,
        pub cycles: String,
        pub cycles_remainder: u64,
        #[serde(skip_serializing_if = "Option::is_none")]
        pub job: Option<Project>,
        pub memory: u64,
        pub operations: String,
        pub ops_remainder: u64,
        #[serde(skip_serializing_if = "Option::is_none")]
        pub plan: Option<Plan>,
        pub price_level: String,
        pub research: Vec<Studied>,
        pub speed: String,
        pub state_version: u64,
        pub supplies: u64,
        pub tick: u64,
        pub unlocks: Vec<Unlock>,
        pub upgrades: Vec<Installed>,
    }
    pub struct PartRule {
        pub base_cost: String,
        #[serde(skip_serializing_if = "Option::is_none")]
        pub from: Option<String>,
        pub item: Part,
        pub limit: u64,
        pub rate: u64,
    }
    pub struct CoolerRule {
        pub base_cost: String,
        pub from: String,
        pub limit: u64,
        pub seconds: u64,
    }
    pub struct UpgradeRule {
        pub base_cost: String,
        pub bonus: u64,
        pub cost_power: u32,
        pub from: String,
        pub item: String,
        pub limit: u64,
        pub raises: Raises,
    }
    pub struct ProjectRule {
        pub base_cost: String,
        pub bonus_bps: u64,
        pub cost_power: u32,
        pub feature: String,
        pub from: String,
        pub limit: u64,
        pub raises: Studies,
        pub seconds: u64,
    }
    pub struct Stage {
        pub feature: String,
        pub operations: String,
        pub prices: u64,
        pub speed: u64,
    }
    pub struct MachinesCatalog {
        pub away_seconds: u64,
        pub boost: BoostRule,
        pub catalog_id: String,
        pub cooler: CoolerRule,
        pub minimum_build: u64,
        pub parts: Vec<PartRule>,
        pub plan_from: String,
        pub research: Vec<ProjectRule>,
        pub rule_version: u64,
        pub stages: Vec<Stage>,
        pub start_cycles: String,
        pub state_version: u64,
        pub upgrades: Vec<UpgradeRule>,
    }
    pub struct MachinesMove {
        #[serde(skip_serializing_if = "Option::is_none")]
        pub ceiling: Option<String>,
        #[serde(skip_serializing_if = "Option::is_none")]
        pub item: Option<String>,
        pub kind: String,
        #[serde(skip_serializing_if = "Option::is_none")]
        pub levels: Option<u64>,
        #[serde(skip_serializing_if = "Option::is_none")]
        pub order: Option<Vec<String>>,
        #[serde(skip_serializing_if = "Option::is_none")]
        pub quoted_cost: Option<String>,
    }

    pub struct RunningOverclock {
        pub cycles_bps: u64,
        pub end_tick: u64,
        pub ops_bps: u64,
        /// The tick from which it has run without a break, from state 10 on.
        #[serde(skip_serializing_if = "Option::is_none")]
        pub since: Option<u64>,
        pub start_id: String,
    }
    pub struct Built {
        pub bonus: u64,
        pub item: String,
    }
    pub struct DesignsState {
        #[serde(skip_serializing_if = "Option::is_none")]
        pub away: Option<Absence>,
        #[serde(skip_serializing_if = "Option::is_none")]
        pub boost: Option<RunningOverclock>,
        pub cooldown_until: u64,
        pub cores: u64,
        pub cycles: String,
        pub cycles_remainder: u64,
        pub designs: Vec<Built>,
        #[serde(skip_serializing_if = "Option::is_none")]
        pub job: Option<Project>,
        pub memory: u64,
        pub operations: String,
        pub ops_remainder: u64,
        #[serde(skip_serializing_if = "Option::is_none")]
        pub plan: Option<Plan>,
        pub price_level: String,
        pub research: Vec<Studied>,
        pub speed: String,
        pub state_version: u64,
        pub supplies: u64,
        pub tick: u64,
        pub unlocks: Vec<Unlock>,
        pub upgrades: Vec<Installed>,
    }
    /// An upgrade whose price grows by `growth` tenths with every level. Its levels add up unless it compounds, which only
    /// rule 4 knows. Then every level multiplies everything that the levels before it gave.
    pub struct LevelledRule {
        pub base_cost: String,
        pub bonus: u64,
        #[serde(skip_serializing_if = "Option::is_none")]
        pub compounds: Option<bool>,
        pub from: String,
        pub growth: u32,
        pub item: String,
        pub limit: u64,
        pub name: String,
        pub raises: Effects,
    }
    pub struct Need {
        pub count: u64,
        pub item: Part,
    }
    pub struct Growth {
        pub every: u64,
        #[serde(skip_serializing_if = "Option::is_none")]
        pub most: Option<u64>,
        pub with: Grower,
    }
    pub struct DesignRule {
        pub base_cost: String,
        pub bonus: u64,
        #[serde(skip_serializing_if = "Option::is_none")]
        pub from: Option<String>,
        #[serde(skip_serializing_if = "Option::is_none")]
        pub grows: Option<Growth>,
        pub item: String,
        pub name: String,
        pub needs: Vec<Need>,
        pub raises: Effects,
    }
    pub struct NamedProject {
        pub base_cost: String,
        pub bonus_bps: u64,
        pub cost_power: u32,
        pub feature: String,
        pub from: String,
        pub limit: u64,
        pub name: String,
        pub raises: Effects,
        pub seconds: u64,
    }
    pub struct DesignsCatalog {
        pub away_seconds: u64,
        pub boost: BoostRule,
        pub catalog_id: String,
        pub designs: Vec<DesignRule>,
        pub milestones: Vec<u64>,
        pub minimum_build: u64,
        pub parts: Vec<PartRule>,
        pub plan_from: String,
        pub research: Vec<NamedProject>,
        pub rule_version: u64,
        pub stages: Vec<Stage>,
        pub start_cycles: String,
        pub state_version: u64,
        pub upgrades: Vec<LevelledRule>,
    }

    pub struct Step {
        pub insights: u64,
        pub operations: String,
    }
    /// A stage that pays Insights, with its further steps.
    pub struct SteppedStage {
        pub feature: String,
        pub insights: u64,
        pub operations: String,
        pub prices: u64,
        pub speed: u64,
        pub steps: Vec<Step>,
    }
    pub struct SkillGrowth {
        pub every: u64,
        #[serde(skip_serializing_if = "Option::is_none")]
        pub most: Option<u64>,
        pub with: SkillGrower,
    }
    pub struct SkillEffect {
        pub bonus: u64,
        #[serde(skip_serializing_if = "Option::is_none")]
        pub grows: Option<SkillGrowth>,
        pub raises: SkillRaises,
    }
    pub struct SkillRule {
        pub cost: u64,
        pub effects: Vec<SkillEffect>,
        pub item: String,
        pub name: String,
    }
    pub struct Branch {
        pub branch: String,
        pub name: String,
        pub places: Vec<Vec<SkillRule>>,
    }
    pub struct SkillsCatalog {
        pub away_seconds: u64,
        pub boost: BoostRule,
        pub catalog_id: String,
        pub designs: Vec<DesignRule>,
        pub earlier_goals: Vec<Milestone>,
        pub milestones: Vec<u64>,
        pub minimum_build: u64,
        pub parts: Vec<PartRule>,
        pub plan_from: String,
        /// The skill that opens research plans. Without it every player has them.
        #[serde(skip_serializing_if = "Option::is_none")]
        pub plan_skill: Option<String>,
        pub research: Vec<NamedProject>,
        pub rule_version: u64,
        pub stages: Vec<SteppedStage>,
        pub start_cycles: String,
        pub state_version: u64,
        pub tree: Vec<Branch>,
        pub upgrades: Vec<LevelledRule>,
    }
    /// A learned skill with what it cost and the bonus of each of its effects.
    pub struct Learned {
        pub bonuses: Vec<u64>,
        pub cost: u64,
        pub item: String,
        /// Of a skill with levels, from state 10 on.
        #[serde(skip_serializing_if = "Option::is_none")]
        pub level: Option<u64>,
    }
    /// What automatic orders may buy, and the share of the balance they leave.
    pub struct Orders {
        pub designs: bool,
        pub parts: bool,
        pub reserve_bps: u64,
        pub upgrades: bool,
    }
    pub struct SkillsState {
        #[serde(skip_serializing_if = "Option::is_none")]
        pub away: Option<Absence>,
        #[serde(skip_serializing_if = "Option::is_none")]
        pub boost: Option<RunningOverclock>,
        pub cooldown_until: u64,
        pub cores: u64,
        pub cycles: String,
        pub cycles_remainder: u64,
        pub designs: Vec<Built>,
        pub goal: Milestone,
        pub insights: u64,
        pub jobs: Vec<Project>,
        pub memory: u64,
        pub operations: String,
        pub ops_remainder: u64,
        pub orders: Orders,
        #[serde(skip_serializing_if = "Option::is_none")]
        pub plan: Option<Plan>,
        pub price_level: String,
        pub rebuild: bool,
        pub research: Vec<Studied>,
        pub skills: Vec<Learned>,
        pub speed: String,
        pub state_version: u64,
        pub steps: u64,
        pub supplies: u64,
        pub tick: u64,
        pub unlocks: Vec<Unlock>,
        pub upgrades: Vec<Installed>,
    }
    pub struct SkillsMove {
        #[serde(skip_serializing_if = "Option::is_none")]
        pub ceiling: Option<String>,
        #[serde(skip_serializing_if = "Option::is_none")]
        pub item: Option<String>,
        pub kind: String,
        #[serde(skip_serializing_if = "Option::is_none")]
        pub levels: Option<u64>,
        #[serde(skip_serializing_if = "Option::is_none")]
        pub order: Option<Vec<String>>,
        #[serde(skip_serializing_if = "Option::is_none")]
        pub orders: Option<Orders>,
        #[serde(skip_serializing_if = "Option::is_none")]
        pub quoted_cost: Option<String>,
        #[serde(skip_serializing_if = "Option::is_none")]
        pub quoted_insights: Option<u64>,
        #[serde(skip_serializing_if = "Option::is_none")]
        pub skills: Option<Vec<String>>,
    }

    /// A part whose number has no practical limit.
    pub struct NetworkPartRule {
        pub base_cost: String,
        #[serde(skip_serializing_if = "Option::is_none")]
        pub from: Option<String>,
        pub item: NetworkPart,
        pub limit: String,
        pub rate: u64,
    }
    pub struct NetworkUpgrade {
        pub base_cost: String,
        pub bonus: u64,
        #[serde(skip_serializing_if = "Option::is_none")]
        pub compounds: Option<bool>,
        pub from: String,
        pub growth: u32,
        pub item: String,
        pub limit: u64,
        pub name: String,
        pub raises: NetworkRaises,
    }
    pub struct NetworkNeed {
        pub count: String,
        pub item: NetworkPart,
    }
    pub struct NetworkGrowth {
        pub every: u64,
        #[serde(skip_serializing_if = "Option::is_none")]
        pub most: Option<u64>,
        pub with: NetworkGrower,
    }
    pub struct NetworkEffect {
        pub bonus: u64,
        #[serde(skip_serializing_if = "Option::is_none")]
        pub grows: Option<NetworkGrowth>,
        pub raises: NetworkRaises,
    }
    pub struct NetworkDesign {
        pub base_cost: String,
        pub effects: Vec<NetworkEffect>,
        #[serde(skip_serializing_if = "Option::is_none")]
        pub from: Option<String>,
        pub item: String,
        pub name: String,
        pub needs: Vec<NetworkNeed>,
    }
    pub struct NetworkStage {
        /// Added to the time away once the stage is reached.
        #[serde(skip_serializing_if = "Option::is_none")]
        pub away_seconds: Option<u64>,
        pub feature: String,
        pub insights: u64,
        pub operations: String,
        pub prices: u64,
        pub speed: u64,
        pub steps: Vec<Step>,
    }
    pub struct NetworkSkill {
        pub cost: u64,
        pub effects: Vec<NetworkEffect>,
        /// The step that opens it, from rule 10 on. Without one it opens with its branch.
        #[serde(skip_serializing_if = "Option::is_none")]
        pub from: Option<String>,
        pub item: String,
        /// Every further level costs so many basis points of the one before. Without it the skill is learned once.
        #[serde(skip_serializing_if = "Option::is_none")]
        pub level_bps: Option<u64>,
        /// The last level. Only a perk can have one.
        #[serde(skip_serializing_if = "Option::is_none")]
        pub most: Option<u64>,
        pub name: String,
    }
    pub struct NetworkBranch {
        /// For each place the number of the one that opens it, from 1, and 0 for the first. Without it each place opens the next.
        #[serde(skip_serializing_if = "Option::is_none")]
        pub after: Option<Vec<usize>>,
        pub branch: String,
        /// The step that opens the branch.
        #[serde(skip_serializing_if = "Option::is_none")]
        pub from: Option<String>,
        pub name: String,
        /// For each place the numbers of all places that it needs, from 1. From rule 10 on, in place of `after`.
        #[serde(skip_serializing_if = "Option::is_none")]
        pub needs: Option<Vec<Vec<usize>>>,
        pub places: Vec<Vec<NetworkSkill>>,
    }
    pub struct TaskKind {
        /// The companion whose own task this is. It is never on offer.
        #[serde(skip_serializing_if = "Option::is_none")]
        pub by: Option<String>,
        /// The stage that opens it, from rule 7 on. Without one it comes with tasks.
        #[serde(skip_serializing_if = "Option::is_none")]
        pub from: Option<String>,
        pub insights: u64,
        pub item: String,
        pub length: TaskLength,
        pub name: String,
        pub pays: Pays,
    }
    pub struct TaskSize {
        pub cycles_bps: u64,
        pub lab_bps: u64,
        pub length: TaskLength,
        /// What a companion learns from it, from rule 7 on.
        #[serde(skip_serializing_if = "Option::is_none")]
        pub lessons: Option<u64>,
        pub seconds: u64,
    }
    pub struct TaskRules {
        pub from: String,
        pub kinds: Vec<TaskKind>,
        pub lengths: Vec<TaskSize>,
        /// How often a second counts while Overclock runs.
        pub overclock: u64,
    }
    pub struct ChallengeRule {
        pub from: String,
        pub item: String,
        pub name: String,
        pub operations: String,
        /// The share of the goal that a finished task adds.
        pub task_bps: u64,
    }
    pub struct BreakthroughRule {
        pub effects: Vec<NetworkEffect>,
        /// The Challenge that first offers it.
        pub from: String,
        pub item: String,
        pub name: String,
    }
    /// Somebody who lives in the machine from a step on and always helps.
    pub struct CompanionRule {
        pub effects: Vec<NetworkEffect>,
        /// The step that brings it.
        pub from: String,
        pub item: String,
        /// What it raises for each stage of the outpost that it leads, from rule 8 on.
        #[serde(skip_serializing_if = "Option::is_none")]
        pub leads: Option<Vec<NetworkEffect>>,
        pub name: String,
    }
    /// A place where a small copy of the machine can grow. The bonus is what each of its stages adds to production.
    pub struct PlaceRule {
        pub bonus: u64,
        pub cost: u64,
        /// The step that opens it.
        pub from: String,
        pub item: String,
        pub name: String,
    }
    pub struct OutpostRules {
        /// The seconds of every climb of the first layer.
        pub climbs: Vec<u64>,
        /// The same for every later layer, which begins with a climb to its own transistor.
        pub layer: Vec<u64>,
        /// The stage from which outposts grow later layers, and the one from which Overclock counts for them.
        pub layers_from: String,
        pub overclock_from: String,
        pub places: Vec<PlaceRule>,
        /// The share of the time of a job that pushes an outpost ahead.
        pub push_bps: u64,
    }
    /// A copy that grows by itself, with the companion that leads it.
    pub struct Outpost {
        pub bonus: u64,
        pub climbed: u64,
        pub companion: String,
        pub cost: u64,
        pub item: String,
        /// The seconds of growth since the last climb.
        pub worked: u64,
    }
    /// One of the six laws. A mark adds the bonus to its gift, and a heart multiplies it.
    pub struct LawRule {
        pub bonus: u64,
        /// The step that opens it, unless it is there from the first universe on.
        #[serde(skip_serializing_if = "Option::is_none")]
        pub from: Option<String>,
        /// In basis points.
        pub heart: u64,
        pub item: String,
        pub name: String,
        pub raises: NetworkRaises,
    }
    /// The factors for production of a universe in the first star, of a full star and of a universe in a later one.
    pub struct UniverseGains {
        pub first: u64,
        pub full: u64,
        pub later: u64,
    }
    /// The Insights of a finished universe, and what a full star pays beside them.
    pub struct UniverseInsights {
        pub each: u64,
        pub full: u64,
    }
    /// Amounts are a number and its zeros.
    pub struct UniverseRules {
        /// The factor from star to star after the last listed one.
        pub after: (u64, u32),
        /// The amounts of the first star, in the order in which universes begin.
        pub first: Vec<(u64, u32)>,
        pub gains: UniverseGains,
        /// From rule 10 on.
        #[serde(skip_serializing_if = "Option::is_none")]
        pub insights: Option<UniverseInsights>,
        pub laws: Vec<LawRule>,
        /// The steps that open the places in which universes run.
        pub places: Vec<String>,
        /// The amount of each universe of a later star as a share of the first one there.
        pub shares: Vec<u64>,
        /// The first amount of every later star.
        pub stars: Vec<(u64, u32)>,
    }
    /// A universe that runs. Amount and progress are in thousandths.
    pub struct RunningUniverse {
        pub done: String,
        pub laws: Vec<String>,
        pub number: u64,
        pub size: String,
        pub star: u64,
    }
    /// A star that is not full, with its lit lines and how many universes began in it.
    pub struct OpenStar {
        pub begun: u64,
        pub lit: Vec<Vec<String>>,
        pub star: u64,
    }
    pub struct OwnedLaw {
        pub hearts: u64,
        pub item: String,
        pub marks: u64,
    }
    pub struct Universes {
        pub begun: u64,
        pub done: u64,
        pub full: u64,
        /// The law that was chosen last as a heart.
        #[serde(skip_serializing_if = "Option::is_none")]
        pub heart: Option<String>,
        pub laws: Vec<OwnedLaw>,
        /// The pair that the player chose for the next one.
        #[serde(skip_serializing_if = "Option::is_none")]
        pub next: Option<Vec<String>>,
        pub running: Vec<RunningUniverse>,
        pub stars: Vec<OpenStar>,
    }
    /// Two companions that do one of two things together. A result costs Insights as a skill does.
    pub struct PairRule {
        pub companions: Vec<String>,
        pub item: String,
        pub results: Vec<NetworkSkill>,
    }
    pub struct CompanionRules {
        /// Level `n` needs so many lessons times `n` for the next one.
        pub every: u64,
        pub kinds: Vec<CompanionRule>,
        /// What each level above the first adds to the points of the first.
        pub level_bps: u64,
        pub pairs: Vec<PairRule>,
    }
    pub struct Companion {
        pub item: String,
        pub lessons: u64,
    }
    /// Skills with levels that stand beside the tree. Each stage opens some levels of each, and from one step on there is no such limit.
    pub struct PerkRules {
        pub each: u64,
        pub free: String,
        pub kinds: Vec<NetworkSkill>,
    }
    /// So many of what a kind of goal counts from a step on, or what the machine makes in so many seconds.
    pub struct DailyAmount {
        #[serde(skip_serializing_if = "Option::is_none")]
        pub count: Option<u64>,
        pub from: String,
        #[serde(skip_serializing_if = "Option::is_none")]
        pub seconds: Option<u64>,
    }
    pub struct DailyKindRule {
        pub amounts: Vec<DailyAmount>,
        pub item: DailyKind,
        pub name: String,
        /// The step from which on it is not offered any more.
        #[serde(skip_serializing_if = "Option::is_none")]
        pub until: Option<String>,
    }
    /// So many seconds of income, or so many times the Insights of the last step.
    pub struct DailyPrize {
        pub at: u64,
        #[serde(skip_serializing_if = "Option::is_none")]
        pub seconds: Option<u64>,
        #[serde(skip_serializing_if = "Option::is_none")]
        pub steps: Option<u64>,
    }
    /// What a level pays: so many seconds of income, so many times the Insights of the last step, or the medal of the season.
    pub struct PassReward {
        #[serde(skip_serializing_if = "Option::is_none")]
        pub medal: Option<bool>,
        #[serde(skip_serializing_if = "Option::is_none")]
        pub seconds: Option<u64>,
        #[serde(skip_serializing_if = "Option::is_none")]
        pub steps: Option<u64>,
    }
    /// What completes a level: under rule 12 so many goals, and from rule 13 on so much XP. The goals may stay beside the XP for saves that move.
    pub struct PassLevel {
        pub free: PassReward,
        #[serde(skip_serializing_if = "Option::is_none")]
        pub goals: Option<u64>,
        #[serde(skip_serializing_if = "Option::is_none")]
        pub xp: Option<u64>,
    }
    /// How often a deed must happen for its XP, from a step on.
    pub struct PassBatch {
        pub count: u64,
        pub from: String,
    }
    /// A deed that gives XP. Its name is for the player.
    pub struct PassGain {
        pub amounts: Vec<PassBatch>,
        pub item: PassKind,
        pub name: String,
        /// The step from which on it cannot happen any more.
        #[serde(skip_serializing_if = "Option::is_none")]
        pub until: Option<String>,
        pub xp: u64,
    }
    /// The length and the levels that several seasons can share. `extra` comes again and again after the last level.
    pub struct PassTrack {
        pub extra: PassLevel,
        pub item: String,
        pub levels: Vec<PassLevel>,
        pub weeks: u64,
    }
    /// One season. The engine only reads its ID and its track.
    pub struct PassSeason {
        pub color: String,
        pub item: String,
        pub light: String,
        pub name: String,
        pub track: String,
    }
    /// The seasons in the order in which a player meets them.
    pub struct PassRules {
        /// From rule 13 on: the step from which on XP fills levels.
        #[serde(skip_serializing_if = "Option::is_none")]
        pub from: Option<String>,
        /// From rule 13 on: what gives XP, in the order in which a player reads it.
        #[serde(skip_serializing_if = "Option::is_none")]
        pub gains: Option<Vec<PassGain>>,
        pub seasons: Vec<PassSeason>,
        pub tracks: Vec<PassTrack>,
    }
    /// Goals for each day and prizes for each week.
    pub struct DailyRules {
        pub from: String,
        pub goals: u64,
        pub kinds: Vec<DailyKindRule>,
        pub pays: u64,
        pub prizes: Vec<DailyPrize>,
    }
    pub struct NetworksCatalog {
        pub away_seconds: u64,
        pub boost: BoostRule,
        pub breakthroughs: Vec<BreakthroughRule>,
        pub catalog_id: String,
        pub challenges: Vec<ChallengeRule>,
        /// From rule 7 on.
        #[serde(skip_serializing_if = "Option::is_none")]
        pub companions: Option<CompanionRules>,
        /// From rule 11 on.
        #[serde(skip_serializing_if = "Option::is_none")]
        pub daily: Option<DailyRules>,
        pub designs: Vec<NetworkDesign>,
        pub earlier_goals: Vec<Milestone>,
        /// What each step paid under rule 9, from rule 10 on.
        #[serde(skip_serializing_if = "Option::is_none")]
        pub earlier_insights: Option<Vec<u64>>,
        pub milestones: Vec<String>,
        /// The zeros between two numbers that double a part after the last listed one, from rule 9 on.
        #[serde(skip_serializing_if = "Option::is_none")]
        pub milestones_every: Option<u32>,
        pub minimum_build: u64,
        /// From rule 8 on.
        #[serde(skip_serializing_if = "Option::is_none")]
        pub outposts: Option<OutpostRules>,
        pub parts: Vec<NetworkPartRule>,
        /// From rule 12 on.
        #[serde(skip_serializing_if = "Option::is_none")]
        pub pass: Option<PassRules>,
        /// From rule 10 on, if the list has any.
        #[serde(skip_serializing_if = "Option::is_none")]
        pub perks: Option<PerkRules>,
        pub plan_from: String,
        #[serde(skip_serializing_if = "Option::is_none")]
        pub plan_skill: Option<String>,
        pub research: Vec<NamedProject>,
        pub rule_version: u64,
        pub stages: Vec<NetworkStage>,
        pub start_cycles: String,
        pub state_version: u64,
        pub tasks: TaskRules,
        pub tree: Vec<NetworkBranch>,
        /// From rule 9 on.
        #[serde(skip_serializing_if = "Option::is_none")]
        pub universes: Option<UniverseRules>,
        pub upgrades: Vec<NetworkUpgrade>,
    }
    /// An owned design or a chosen Breakthrough with the bonus of each of its effects.
    pub struct Banked {
        pub bonuses: Vec<u64>,
        pub item: String,
    }
    /// A running task. Size, work done and pay are in thousandths.
    pub struct RunningTask {
        /// Whether the player started or queued it, from state 10 on. Left out if not.
        #[serde(skip_serializing_if = "Option::is_none")]
        pub chosen: Option<bool>,
        /// Whom it trains, from rule 7 on.
        #[serde(skip_serializing_if = "Option::is_none")]
        pub companion: Option<String>,
        pub done: String,
        pub item: String,
        pub pay: String,
        /// The seconds that it will push an outpost ahead, from rule 8 on.
        #[serde(skip_serializing_if = "Option::is_none")]
        pub push: Option<u64>,
        pub seconds: u64,
        pub size: String,
        pub start_id: String,
    }
    pub struct Finished {
        pub count: u64,
        pub item: String,
    }
    /// The task that the player chose to start in the next free slot.
    pub struct NextTask {
        #[serde(skip_serializing_if = "Option::is_none")]
        pub companion: Option<String>,
        pub item: String,
        pub start_id: String,
    }
    pub struct Tasks {
        pub auto: bool,
        /// The companion that the player chose last.
        #[serde(skip_serializing_if = "Option::is_none")]
        pub favorite: Option<String>,
        pub finished: Vec<Finished>,
        pub lab_seconds: u64,
        #[serde(skip_serializing_if = "Option::is_none")]
        pub next: Option<NextTask>,
        pub running: Vec<RunningTask>,
    }
    /// Goal and work done are in thousandths of an Operation.
    pub struct RunningChallenge {
        pub done: String,
        pub goal: String,
        pub item: String,
    }
    /// What steps, and what universes and stars have paid so far.
    pub struct PaidInsights {
        pub steps: u64,
        pub universes: u64,
    }
    /// A goal of today. Amount and what is done are in thousandths.
    pub struct Goal {
        pub done: String,
        pub item: DailyKind,
        pub need: String,
    }
    /// A prize that waits, with thousandths of a Cycle or with Insights.
    pub struct Prize {
        pub at: u64,
        #[serde(skip_serializing_if = "Option::is_none")]
        pub cycles: Option<String>,
        #[serde(skip_serializing_if = "Option::is_none")]
        pub insights: Option<u64>,
    }
    /// The medal of a season and which one of this player's seasons it was.
    pub struct Medal {
        pub item: String,
        pub number: u64,
    }
    /// The season that runs. Rewards wait in the order of their levels. `played` holds the other seasons this player had, the one longest ago first.
    pub struct Pass {
        /// From state 13 on: what was done toward the next XP of a deed that counts several at once, in the order of the kinds.
        #[serde(skip_serializing_if = "Option::is_none")]
        pub counts: Option<Vec<PassCount>>,
        /// The finished goals of this season, in state 12 only.
        #[serde(skip_serializing_if = "Option::is_none")]
        pub goals: Option<u64>,
        pub item: String,
        pub medals: Vec<Medal>,
        pub number: u64,
        pub played: Vec<String>,
        pub rewards: Vec<Prize>,
        /// The beginnings of a week until the season ends. Missing until Daily started.
        #[serde(skip_serializing_if = "Option::is_none")]
        pub weeks: Option<u64>,
        /// The XP of this season, from state 13 on.
        #[serde(skip_serializing_if = "Option::is_none")]
        pub xp: Option<u64>,
    }
    pub struct PassCount {
        pub done: u64,
        pub item: PassKind,
    }
    pub struct Daily {
        pub done: u64,
        pub goals: Vec<Goal>,
        pub next: u64,
        pub prizes: Vec<Prize>,
        /// What is added to the tick so that weeks begin at whole multiples of seven days.
        #[serde(skip_serializing_if = "Option::is_none")]
        pub shift: Option<u64>,
    }
    pub struct NetworksState {
        #[serde(skip_serializing_if = "Option::is_none")]
        pub away: Option<Absence>,
        #[serde(skip_serializing_if = "Option::is_none")]
        pub boost: Option<RunningOverclock>,
        pub breakthroughs: Vec<Banked>,
        #[serde(skip_serializing_if = "Option::is_none")]
        pub challenge: Option<RunningChallenge>,
        pub challenges_done: Vec<String>,
        /// This, the results of pairs and whether one can be exchanged are there from state 7 on.
        #[serde(skip_serializing_if = "Option::is_none")]
        pub companions: Option<Vec<Companion>>,
        pub cooldown_until: u64,
        pub cores: String,
        pub cycles: String,
        pub cycles_remainder: u64,
        /// From state 11 on.
        #[serde(skip_serializing_if = "Option::is_none")]
        pub daily: Option<Daily>,
        pub designs: Vec<Banked>,
        #[serde(skip_serializing_if = "Option::is_none")]
        pub exchange: Option<bool>,
        pub goal: Milestone,
        pub insights: u64,
        pub jobs: Vec<Project>,
        /// This, the outposts and the seconds that none of them could use are there from state 8 on.
        #[serde(skip_serializing_if = "Option::is_none")]
        pub leader_change: Option<bool>,
        pub links: String,
        pub memory: String,
        pub operations: String,
        pub ops_remainder: u64,
        pub orders: Orders,
        #[serde(skip_serializing_if = "Option::is_none")]
        pub outposts: Option<Vec<Outpost>>,
        /// From state 10 on.
        #[serde(skip_serializing_if = "Option::is_none")]
        pub paid_insights: Option<PaidInsights>,
        #[serde(skip_serializing_if = "Option::is_none")]
        pub pairs: Option<Vec<Learned>>,
        /// From state 12 on.
        #[serde(skip_serializing_if = "Option::is_none")]
        pub pass: Option<Pass>,
        #[serde(skip_serializing_if = "Option::is_none")]
        pub plan: Option<Plan>,
        pub price_level: String,
        pub rebuild: bool,
        pub research: Vec<Studied>,
        pub skills: Vec<Learned>,
        #[serde(skip_serializing_if = "Option::is_none")]
        pub spare_seconds: Option<u64>,
        pub speed: String,
        pub state_version: u64,
        pub steps: u64,
        pub supplies: String,
        pub tasks: Tasks,
        pub tick: u64,
        /// From state 9 on.
        #[serde(skip_serializing_if = "Option::is_none")]
        pub universes: Option<Universes>,
        pub unlocks: Vec<Unlock>,
        pub upgrades: Vec<Installed>,
    }
    pub struct NetworksMove {
        #[serde(skip_serializing_if = "Option::is_none")]
        pub ceiling: Option<String>,
        #[serde(skip_serializing_if = "Option::is_none")]
        pub companion: Option<String>,
        #[serde(skip_serializing_if = "Option::is_none")]
        pub item: Option<String>,
        pub kind: String,
        /// A pair of laws and the number of the universe that it is for.
        #[serde(skip_serializing_if = "Option::is_none")]
        pub laws: Option<Vec<String>>,
        #[serde(skip_serializing_if = "Option::is_none")]
        pub levels: Option<String>,
        #[serde(skip_serializing_if = "Option::is_none")]
        pub number: Option<u64>,
        #[serde(skip_serializing_if = "Option::is_none")]
        pub on: Option<bool>,
        #[serde(skip_serializing_if = "Option::is_none")]
        pub order: Option<Vec<String>>,
        #[serde(skip_serializing_if = "Option::is_none")]
        pub orders: Option<Orders>,
        #[serde(skip_serializing_if = "Option::is_none")]
        pub quoted_cost: Option<String>,
        #[serde(skip_serializing_if = "Option::is_none")]
        pub quoted_insights: Option<u64>,
        #[serde(skip_serializing_if = "Option::is_none")]
        pub skills: Option<Vec<String>>,
    }

    // The shapes around a rule version: its catalog `C`, a state `S`, its moves `M` and the state `K` it works on.
    pub struct Event<M> {
        pub action: M,
        pub activity: Activity,
        pub delta_seconds: u64,
        pub event_id: String,
    }
    /// Where a paused evaluation goes on. Hosts store it and return it unchanged.
    pub struct Continuation<K> {
        pub digest: String,
        pub elapsed: u64,
        pub event_index: u64,
        pub income_intervals: u64,
        pub ordinal: u64,
        pub state: K,
    }
    pub struct EvaluateInput<C, S, M, K> {
        pub catalog: C,
        pub context: Context,
        #[serde(skip_serializing_if = "Option::is_none")]
        pub continuation: Option<Continuation<K>>,
        pub events: Vec<Event<M>>,
        #[serde(skip_serializing_if = "Option::is_none")]
        pub state: Option<S>,
    }
    pub struct QuoteInput<C, S, M> {
        pub action: M,
        pub catalog: C,
        pub state: S,
    }
    pub struct Context {
        pub event_allowance: u64,
        pub initial_tick: u64,
        pub mode: Mode,
        pub target_tick: u64,
    }
    pub struct Effect {
        /// How many an automatic order bought under rule 5.
        #[serde(skip_serializing_if = "Option::is_none")]
        pub bought: Option<String>,
        /// Whom a task trained.
        #[serde(skip_serializing_if = "Option::is_none")]
        pub companion: Option<String>,
        /// What came back from a purchase.
        #[serde(skip_serializing_if = "Option::is_none")]
        pub cycles_back: Option<String>,
        #[serde(skip_serializing_if = "Option::is_none")]
        pub cycles_delta: Option<String>,
        /// Paid by a task.
        #[serde(skip_serializing_if = "Option::is_none")]
        pub cycles_milli: Option<String>,
        /// The parts that came without being paid for.
        #[serde(skip_serializing_if = "Option::is_none")]
        pub free: Option<String>,
        /// Paid by steps, and by a kind of task that is done for the first time.
        #[serde(skip_serializing_if = "Option::is_none")]
        pub insights: Option<u64>,
        pub kind: String,
        /// Paid by a task.
        #[serde(skip_serializing_if = "Option::is_none")]
        pub lab_seconds: Option<u64>,
        /// The laws of a universe.
        #[serde(skip_serializing_if = "Option::is_none")]
        pub laws: Option<Vec<String>>,
        #[serde(skip_serializing_if = "Option::is_none")]
        pub lessons: Option<u64>,
        #[serde(skip_serializing_if = "Option::is_none")]
        pub level: Option<u64>,
        /// How many levels an automatic order bought.
        #[serde(skip_serializing_if = "Option::is_none")]
        pub levels: Option<u64>,
        pub ordinal: u64,
        /// The outpost that a task pushed ahead, and by how many seconds.
        #[serde(skip_serializing_if = "Option::is_none")]
        pub outpost: Option<String>,
        /// How many the machine has after a purchase or a grant under rule 5.
        #[serde(skip_serializing_if = "Option::is_none")]
        pub owned: Option<String>,
        #[serde(skip_serializing_if = "Option::is_none")]
        pub push: Option<u64>,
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

/// A production limit, in the order in which a quote names them.
#[derive(Clone, Copy, Debug, PartialEq, Deserialize, Serialize)]
#[serde(rename_all = "camelCase")]
pub enum Part {
    Core,
    Memory,
    Supply,
}
/// What an upgrade raises.
#[derive(Clone, Copy, Debug, PartialEq, Deserialize, Serialize)]
#[serde(rename_all = "camelCase")]
pub enum Raises {
    Core,
    Memory,
    Supply,
    Operations,
    Cycles,
    Overclock,
}
/// What a project raises.
#[derive(Clone, Copy, Debug, PartialEq, Deserialize, Serialize)]
#[serde(rename_all = "camelCase")]
pub enum Studies {
    Production,
    Efficiency,
}

/// What an upgrade, a design or a project of rule 3 raises.
#[derive(Clone, Copy, Debug, PartialEq, Deserialize, Serialize)]
#[serde(rename_all = "camelCase")]
pub enum Effects {
    Core,
    Memory,
    Supply,
    Production,
    Operations,
    Cycles,
    Away,
    AwaySeconds,
    Overclock,
    OverclockSeconds,
    OverclockLength,
    PartPrices,
    ResearchTime,
    Levels,
}
/// What a design grows with.
#[derive(Clone, Copy, Debug, PartialEq, Deserialize, Serialize)]
#[serde(rename_all = "camelCase")]
pub enum Grower {
    Core,
    Memory,
    Supply,
    Research,
}

/// What a skill raises: everything that a design can, and five kinds of its own.
#[derive(Clone, Copy, Debug, PartialEq, Deserialize, Serialize)]
#[serde(rename_all = "camelCase")]
pub enum SkillRaises {
    Core,
    Memory,
    Supply,
    Production,
    Operations,
    Cycles,
    Away,
    AwaySeconds,
    Overclock,
    OverclockSeconds,
    OverclockLength,
    PartPrices,
    ResearchTime,
    Levels,
    Doublings,
    Projects,
    Labs,
    Orders,
    AutoOverclock,
}
impl From<Effects> for SkillRaises {
    fn from(raises: Effects) -> Self {
        match raises {
            Effects::Core => Self::Core,
            Effects::Memory => Self::Memory,
            Effects::Supply => Self::Supply,
            Effects::Production => Self::Production,
            Effects::Operations => Self::Operations,
            Effects::Cycles => Self::Cycles,
            Effects::Away => Self::Away,
            Effects::AwaySeconds => Self::AwaySeconds,
            Effects::Overclock => Self::Overclock,
            Effects::OverclockSeconds => Self::OverclockSeconds,
            Effects::OverclockLength => Self::OverclockLength,
            Effects::PartPrices => Self::PartPrices,
            Effects::ResearchTime => Self::ResearchTime,
            Effects::Levels => Self::Levels,
        }
    }
}
/// What a goal of a day counts.
#[derive(Clone, Copy, Debug, PartialEq, Deserialize, Serialize)]
#[serde(rename_all = "camelCase")]
pub enum DailyKind {
    Parts,
    Overclocks,
    Projects,
    Steps,
    Spend,
    Tasks,
    Upgrades,
    Operations,
    Companions,
    Climbs,
}
/// What gives XP.
#[derive(Clone, Copy, Debug, PartialEq, Eq, PartialOrd, Ord, Deserialize, Serialize)]
#[serde(rename_all = "camelCase")]
pub enum PassKind {
    Stages,
    Steps,
    Goals,
    Designs,
    Skills,
    Projects,
    Tasks,
    Doublings,
    Overclocks,
    Challenges,
    Companions,
    Outposts,
    Climbs,
    Universes,
    Stars,
}
/// What a skill grows with.
#[derive(Clone, Copy, Debug, PartialEq, Deserialize, Serialize)]
#[serde(rename_all = "camelCase")]
pub enum SkillGrower {
    Core,
    Memory,
    Supply,
    Research,
    Designs,
    Skills,
}

#[derive(Serialize)]
#[serde(untagged, rename_all_fields = "camelCase")]
pub enum Evaluated<S> {
    Complete { effects: Vec<Effect>, income_intervals: u64, result: &'static str, state: Box<S> },
    Yield { continuation: Box<Continuation<S>>, effects: Vec<Effect>, result: &'static str },
    Reject { index: u64, reason: &'static str, result: &'static str },
}
#[derive(Serialize)]
#[serde(untagged)]
pub enum Quoted {
    Allowed { allowed: bool, limiting: Vec<&'static str>, price: String, rates: Rates },
    Refused { allowed: bool, reason: &'static str },
}
#[derive(Serialize)]
pub struct Output {
    pub rates: Rates,
    pub shares: Vec<Share>,
}
/// How much of production one part makes, in basis points rounded down.
#[derive(Serialize)]
pub struct Share {
    pub bps: u64,
    pub item: Part,
}
#[derive(Serialize)]
#[serde(untagged)]
pub enum MachinesQuoted {
    Allowed {
        allowed: bool,
        #[serde(skip_serializing_if = "Option::is_none")]
        most: Option<u64>,
        present: Output,
        price: String,
        rates: Rates,
        shares: Vec<Share>,
    },
    Refused { allowed: bool, reason: &'static str },
}
/// Everything a rule 3 machine does, as numbers a screen can show.
#[derive(Serialize)]
#[serde(rename_all = "camelCase")]
pub struct DesignsOutput {
    pub away: AwayOutput,
    pub growing: Vec<Built>,
    pub overclock: Strength,
    pub part_prices: u64,
    pub rates: Rates,
    pub research_time: u64,
    pub shares: Vec<Share>,
}
/// The next paid time away.
#[derive(Serialize)]
pub struct AwayOutput {
    pub rates: Rates,
    pub seconds: u64,
}
/// What a start of Overclock gives.
#[derive(Clone, Copy, PartialEq, Serialize)]
#[serde(rename_all = "camelCase")]
pub struct Strength {
    pub cycles_bps: u64,
    pub ops_bps: u64,
    pub seconds: u64,
}
#[derive(Serialize)]
#[serde(untagged, rename_all_fields = "camelCase")]
pub enum DesignsQuoted {
    Allowed {
        allowed: bool,
        away: AwayOutput,
        growing: Vec<Built>,
        #[serde(skip_serializing_if = "Option::is_none")]
        most: Option<u64>,
        overclock: Strength,
        part_prices: u64,
        present: Box<DesignsOutput>,
        price: String,
        rates: Rates,
        research_time: u64,
        #[serde(skip_serializing_if = "Option::is_none")]
        seconds: Option<u64>,
        shares: Vec<Share>,
    },
    Refused { allowed: bool, reason: &'static str },
}

/// Everything a rule 4 machine does, as numbers a screen can show.
#[derive(Serialize)]
#[serde(rename_all = "camelCase")]
pub struct SkillsOutput {
    pub away: AwayOutput,
    pub growing: Vec<Built>,
    pub growing_skills: Vec<Grown>,
    pub labs: u64,
    pub overclock: Strength,
    pub part_prices: u64,
    pub rates: Rates,
    pub research_time: u64,
    pub shares: Vec<Share>,
}
/// The bonuses of a skill that grows, as things stand.
#[derive(Serialize)]
pub struct Grown {
    pub bonuses: Vec<u64>,
    pub item: String,
}
/// Learning and rebuilding cost Insights and have no price in Cycles.
#[derive(Serialize)]
#[serde(untagged, rename_all_fields = "camelCase")]
pub enum SkillsQuoted {
    Allowed {
        allowed: bool,
        away: AwayOutput,
        growing: Vec<Built>,
        growing_skills: Vec<Grown>,
        #[serde(skip_serializing_if = "Option::is_none")]
        insights: Option<u64>,
        labs: u64,
        #[serde(skip_serializing_if = "Option::is_none")]
        most: Option<u64>,
        overclock: Strength,
        part_prices: u64,
        present: Box<SkillsOutput>,
        #[serde(skip_serializing_if = "Option::is_none")]
        price: Option<String>,
        rates: Rates,
        research_time: u64,
        #[serde(skip_serializing_if = "Option::is_none")]
        seconds: Option<u64>,
        shares: Vec<Share>,
    },
    Refused { allowed: bool, reason: &'static str },
}

/// The four sections of a rule 5 machine.
#[derive(Clone, Copy, Debug, PartialEq, Deserialize, Serialize)]
#[serde(rename_all = "camelCase")]
pub enum NetworkPart {
    Core,
    Memory,
    Supply,
    Link,
}
#[derive(Clone, Copy, Debug, PartialEq, Deserialize, Serialize)]
#[serde(rename_all = "camelCase")]
pub enum TaskLength {
    Short,
    Medium,
    Long,
}
#[derive(Clone, Copy, Debug, PartialEq, Deserialize, Serialize)]
#[serde(rename_all = "camelCase")]
pub enum Pays {
    Cycles,
    LabTime,
}
/// What an entry of rule 5 raises: everything that a skill of rule 4 can, links, and what concerns tasks.
#[derive(Clone, Copy, Debug, PartialEq, Deserialize, Serialize)]
#[serde(rename_all = "camelCase")]
pub enum NetworkRaises {
    Core,
    Memory,
    Supply,
    Link,
    Production,
    Operations,
    Cycles,
    Away,
    AwaySeconds,
    Overclock,
    OverclockSeconds,
    OverclockLength,
    PartPrices,
    ResearchTime,
    Levels,
    Doublings,
    Projects,
    Labs,
    Orders,
    AutoOverclock,
    TaskSlots,
    TaskPay,
    TaskWork,
    AutoTasks,
    /// What follows is only for companions, pairs and Breakthroughs of rule 7.
    OverclockLabs,
    OwnTask,
    Refunds,
    Companions,
    /// Only for Breakthroughs of rule 8.
    Outposts,
    /// Only for laws of rule 9 and skills of rule 10: what the machine makes while Overclock runs.
    Boosted,
    /// What follows is only for skills of rule 10.
    FreeParts,
    FreeLevels,
    PartyPay,
    FirstHour,
    Burn,
    OverclockWork,
    ProjectLevels,
    OrderNow,
    SmartOrders,
    Welcome,
    StampPay,
    ChosenPay,
    AlsoTrains,
    OwnTasks,
    LessonStep,
    Lessons,
    AnyFace,
    BothResults,
    HeadStart,
    ClimbSpeed,
    OutpostWork,
    HomeLeaders,
    ClimbPay,
    Dawn,
    YoungLaws,
    WorldPlaces,
    WeakLaw,
    Laws,
}
/// Each word of rule 3 beside the same one of rule 5.
const SAME: [(Effects, NetworkRaises); 14] = [
    (Effects::Core, NetworkRaises::Core), (Effects::Memory, NetworkRaises::Memory), (Effects::Supply, NetworkRaises::Supply), (Effects::Production, NetworkRaises::Production),
    (Effects::Operations, NetworkRaises::Operations), (Effects::Cycles, NetworkRaises::Cycles), (Effects::Away, NetworkRaises::Away), (Effects::AwaySeconds, NetworkRaises::AwaySeconds),
    (Effects::Overclock, NetworkRaises::Overclock), (Effects::OverclockSeconds, NetworkRaises::OverclockSeconds), (Effects::OverclockLength, NetworkRaises::OverclockLength),
    (Effects::PartPrices, NetworkRaises::PartPrices), (Effects::ResearchTime, NetworkRaises::ResearchTime), (Effects::Levels, NetworkRaises::Levels),
];
impl NetworkRaises {
    /// The word of rule 3, if it had one.
    pub fn older(self) -> Option<Effects> {
        SAME.iter().find(|(_, new)| *new == self).map(|(old, _)| *old)
    }
    /// Whether a project of rule 3 raises this.
    pub fn is(self, old: Effects) -> bool {
        self.older() == Some(old)
    }
}
/// What a design, skill or Breakthrough of rule 5 grows with.
#[derive(Clone, Copy, Debug, PartialEq, Deserialize, Serialize)]
#[serde(rename_all = "camelCase")]
pub enum NetworkGrower {
    Core,
    Memory,
    Supply,
    Link,
    Research,
    Designs,
    Skills,
    Coolers,
    Running,
    NewDesigns,
    NewSteps,
    /// What follows is only for skills of rule 10.
    Challenges,
    Tasks,
    MateLevels,
    Posts,
    Layers,
    Universes,
}
#[derive(Serialize)]
pub struct NetworkShare {
    pub bps: u64,
    pub item: NetworkPart,
}
/// How many tasks can run at once, and the factors of their pay and their speed in millionths.
#[derive(Serialize)]
pub struct TaskOutput {
    pub pay: u64,
    pub slots: u64,
    pub work: u64,
}
/// What an outpost gives: its factor for production in millionths and the points of its leader. The seconds are the most that
/// can pass until its next climb.
#[derive(Serialize)]
pub struct OutpostOutput {
    pub climbed: u64,
    pub factor: u64,
    pub item: String,
    pub points: Vec<u64>,
    #[serde(skip_serializing_if = "Option::is_none")]
    pub seconds: Option<u64>,
}
/// The gift of a law in millionths. No whole number would hold it for long.
#[derive(Serialize)]
pub struct Gift {
    pub factor: String,
    pub item: String,
}
#[derive(Serialize)]
pub struct UniverseAhead {
    pub laws: Vec<String>,
    pub number: u64,
    pub size: String,
    pub star: u64,
}
/// A running universe and the seconds until it is done without Overclock.
#[derive(Serialize)]
pub struct UniverseNow {
    pub done: String,
    pub laws: Vec<String>,
    pub number: u64,
    #[serde(skip_serializing_if = "Option::is_none")]
    pub seconds: Option<u64>,
    pub size: String,
    pub star: u64,
}
#[derive(Serialize)]
pub struct UniversesOutput {
    pub gifts: Vec<Gift>,
    #[serde(skip_serializing_if = "Option::is_none")]
    pub next: Option<UniverseAhead>,
    pub places: u64,
    pub running: Vec<UniverseNow>,
}
/// What a goal would pay now, and each prize of the catalog, in the forms of the state.
#[derive(Serialize)]
pub struct DailyOutput {
    pub pays: String,
    pub prizes: Vec<Prize>,
}
/// What the two kinds of rewards of a season would pay now.
#[derive(Serialize)]
pub struct PassOutput {
    pub pays: Vec<PassPay>,
}
/// What one kind of reward of the season that runs would pay now.
#[derive(Serialize)]
pub struct PassPay {
    #[serde(skip_serializing_if = "Option::is_none")]
    pub cycles: Option<String>,
    #[serde(skip_serializing_if = "Option::is_none")]
    pub insights: Option<u64>,
    #[serde(skip_serializing_if = "Option::is_none")]
    pub seconds: Option<u64>,
    #[serde(skip_serializing_if = "Option::is_none")]
    pub steps: Option<u64>,
}
/// Everything a rule 5 machine does, as numbers a screen can show.
#[derive(Serialize)]
#[serde(rename_all = "camelCase")]
pub struct NetworksOutput {
    pub away: AwayOutput,
    /// The points by which a running Overclock has grown, from a skill of rule 10.
    #[serde(skip_serializing_if = "Option::is_none")]
    pub burn: Option<u64>,
    /// The points that each companion of the catalog gives now, or would give on arrival.
    #[serde(skip_serializing_if = "Option::is_none")]
    pub companions: Option<Vec<Banked>>,
    #[serde(skip_serializing_if = "Option::is_none")]
    pub daily: Option<DailyOutput>,
    pub growing: Vec<Banked>,
    pub growing_skills: Vec<Banked>,
    pub labs: u64,
    #[serde(skip_serializing_if = "Option::is_none")]
    pub outposts: Option<Vec<OutpostOutput>>,
    pub overclock: Strength,
    pub part_prices: u64,
    #[serde(skip_serializing_if = "Option::is_none")]
    pub pass: Option<PassOutput>,
    pub rates: Rates,
    pub research_time: u64,
    pub shares: Vec<NetworkShare>,
    pub tasks: TaskOutput,
    #[serde(skip_serializing_if = "Option::is_none")]
    pub universes: Option<UniversesOutput>,
}
#[derive(Serialize)]
#[serde(untagged, rename_all_fields = "camelCase")]
pub enum NetworksQuoted {
    Allowed {
        allowed: bool,
        away: AwayOutput,
        /// What comes back from the price.
        #[serde(skip_serializing_if = "Option::is_none")]
        back: Option<String>,
        #[serde(skip_serializing_if = "Option::is_none")]
        burn: Option<u64>,
        /// What an order by hand would do.
        #[serde(skip_serializing_if = "Option::is_none")]
        buys: Option<Vec<Effect>>,
        #[serde(skip_serializing_if = "Option::is_none")]
        companions: Option<Vec<Banked>>,
        /// The parts that come without being paid for.
        #[serde(skip_serializing_if = "Option::is_none")]
        free: Option<String>,
        /// One gift of a skill that pays gifts, in thousandths of a Cycle.
        #[serde(skip_serializing_if = "Option::is_none")]
        gift: Option<String>,
        growing: Vec<Banked>,
        growing_skills: Vec<Banked>,
        #[serde(skip_serializing_if = "Option::is_none")]
        insights: Option<u64>,
        labs: u64,
        #[serde(skip_serializing_if = "Option::is_none")]
        most: Option<String>,
        #[serde(skip_serializing_if = "Option::is_none")]
        outposts: Option<Vec<OutpostOutput>>,
        overclock: Strength,
        part_prices: u64,
        present: Box<NetworksOutput>,
        #[serde(skip_serializing_if = "Option::is_none")]
        price: Option<String>,
        rates: Rates,
        research_time: u64,
        #[serde(skip_serializing_if = "Option::is_none")]
        seconds: Option<u64>,
        shares: Vec<NetworkShare>,
        tasks: TaskOutput,
        #[serde(skip_serializing_if = "Option::is_none")]
        universes: Option<UniversesOutput>,
    },
    /// What a task would be. A reason says that no slot is free for it now.
    Task {
        allowed: bool,
        #[serde(skip_serializing_if = "Option::is_none")]
        companion: Option<String>,
        insights: u64,
        #[serde(skip_serializing_if = "Option::is_none")]
        lessons: Option<u64>,
        /// The outpost that it would push ahead.
        #[serde(skip_serializing_if = "Option::is_none")]
        outpost: Option<String>,
        pay: String,
        #[serde(skip_serializing_if = "Option::is_none")]
        reason: Option<&'static str>,
        seconds: u64,
        size: String,
    },
    Refused { allowed: bool, reason: &'static str },
}

/// The most digits of an amount before rule 8.
pub const DIGITS: usize = 256;
/// Reads a canonical amount: digits only, no leading zero, at most 256 digits.
pub fn amount(text: &str) -> Result<BigUint, Fault> {
    amount_of(text, DIGITS)
}
/// The same with another limit.
pub fn amount_of(text: &str, most: usize) -> Result<BigUint, Fault> {
    let digits = text.as_bytes();
    let canonical = match digits {
        [b'0'] => true,
        [b'1'..=b'9', rest @ ..] => rest.len() < most && rest.iter().all(u8::is_ascii_digit),
        _ => false,
    };
    if !canonical {
        return Err(Fault::Malformed);
    }
    BigUint::parse_bytes(digits, 10).ok_or(Fault::Malformed)
}

/// A price is stated by journal events, which carry what the player saw, and never by a proposal.
pub fn quoted_price(cost: &Option<String>, quoted: bool) -> Result<Option<BigUint>, Fault> {
    quoted_of(cost, quoted, DIGITS)
}
pub fn quoted_of(cost: &Option<String>, quoted: bool, most: usize) -> Result<Option<BigUint>, Fault> {
    match (cost, quoted) {
        (Some(c), true) => amount_of(c, most).map(Some),
        (None, false) => Ok(None),
        _ => Err(Fault::Malformed),
    }
}
