//! Rule version 5, networks: numbers of parts without a practical limit, a fourth part, branches that split, tasks (jobs to
//! the player), a Grand Challenge and Breakthroughs. Everything else is as under rule 4.
//! Rule version 6, fixed prices: a stage multiplies production and nothing else. Its state has the fields of version 5, with a
//! price level that is always 1.
//! Rule version 7, Awakening: companions that live in the machine, learn from tasks and work in pairs, and a task that the
//! player chooses for the next free slot. Everything else is as under rule 6.
//! Rule version 8, Expansion: outposts that pass through every stage by themselves, each led by a companion, and amounts of
//! up to 1,024 digits. Everything else is as under rule 7.
//! Rule version 9, Infinite: universes with two laws that grow with Operations, stars of 15 of them, and a machine that stops
//! growing at the largest amount. Everything else is as under rule 8.
//! Rule version 10, the big tree: skills with a step of their own, places that need two others, crowns with levels without an
//! end, skills that pay gifts and change single rules, and Insights from universes. Everything else is as under rule 9.
//! Rule version 11, Daily: goals for each day of the machine and prizes for each week. Everything else is as under rule 10.
//! Rule version 12, the season pass: finished goals fill the levels of a season of several weeks.
//! Rule version 13: everything a player does gives XP, which fills the levels instead of goals.

use std::cell::{Cell, RefCell};

use num_bigint::BigUint;

use crate::Fault;
use crate::designs::{MOST_UPGRADES, Ratio, small};
use crate::history::{Books, Counted, Machine, check_time, play, presence, split, tick, until};
use crate::model::*;
use crate::skills::{self, first_orders, points};

pub type EvaluateNetworks<S> = EvaluateInput<NetworksCatalog, S, NetworksMove, NetworksState>;

const ONE: u64 = 10_000;
/// How many things an effect can raise.
const KINDS: usize = NetworkRaises::Laws as usize + 1;
const MOST_RESERVE: u64 = 9000;
/// The most levels of upgrades that one automatic order buys.
const MOST_ORDERED: usize = 100;
/// The most digits of an amount from rule 8 on.
const MORE_DIGITS: usize = 1024;
/// The same from rule 9 on.
const MOST_DIGITS: usize = 4096;
/// The laws of a universe, the lines between them, and the lines of one law.
const LAWS: usize = 6;
const LINES: usize = 15;
const OWN_LINES: usize = LAWS - 1;
/// The factor of an outpost is counted in these.
const MILLION: u32 = 1_000_000;
/// The seconds of an unbroken Overclock after which it gets stronger once more.
const BURNS: [u64; 3] = [600, 1200, 1800];
/// The seconds of an absence in which a skill can raise what the machine earns.
const FIRST: u64 = 3600;
/// The seconds of a day and of a week.
const DAY: u64 = 86_400;
const WEEK: u64 = 7 * DAY;
/// The first number of levels at which a project counts as one without an end.
const ENDLESS: u64 = 1000;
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
/// What the next level of a skill costs after so many.
// @spec ECO-TREE-005, ECO-PERK-003
fn dearer(rule: &NetworkSkill, level: u64, perk: bool) -> u64 {
    let Some(bps) = rule.level_bps.filter(|_| level > 0) else { return rule.cost };
    let (times, unit) = (u32::try_from(level).unwrap_or(u32::MAX).min(ENDLESS as u32), if perk { 1u32 } else { 10 });
    let price = BigUint::from(rule.cost) * BigUint::from(bps).pow(times) / (BigUint::from(ONE).pow(times) * unit) * unit;
    u64::try_from(price).unwrap_or(MAX_INTEGER).min(MAX_INTEGER)
}
/// Words that only a skill of rule 10 can have.
fn is_new(effect: &NetworkEffect) -> bool {
    use NetworkGrower::*;
    effect.raises as usize > NetworkRaises::Boosted as usize || effect.grows.as_ref().is_some_and(|g| matches!(g.with, Challenges | Tasks | MateLevels | Posts | Layers | Universes))
}

/// Something that Cycles can buy, by its place in the catalog.
#[derive(Clone, Copy, PartialEq)]
enum Item {
    Part(usize),
    Upgrade(usize),
    Design(usize),
}
/// A result of a pair, by the places of both.
type Result2 = (usize, usize);
/// Two different laws by their places, the smaller one first.
type Line = (usize, usize);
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
    /// The kind of task, and whom it trains if the player said so.
    StartTask(usize, Option<usize>),
    NextTask(usize, Option<usize>),
    ChoosePair { result: Result2, quoted: Option<u64> },
    /// The place, and the companion that leads there.
    OpenOutpost { place: usize, companion: usize, quoted: Option<u64> },
    LeadOutpost(usize, usize),
    SetAutoTasks(bool),
    ChooseBreakthrough(usize),
    /// Two laws and the number of the universe.
    ChooseUniverse(Line, u64),
    ChooseHeart(usize),
    PlaceOrder,
    /// The seconds until a week begins.
    StartDaily(u64),
    /// A kind of goal by its place in the catalog.
    SwapGoal(usize),
    /// The number of goals that the prize came with.
    OpenPrize(u64),
    CollectPass,
}
/// `quoted` is true for journal events, which must state the price the player saw. `None` only lets time pass.
// @spec ECO-COUNT-003, ECO-NEXT-007, ECO-TASK-020, ECO-BREAK-006, ECO-MATE-004, ECO-LESSON-007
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
            let levels = rules.amount(&rest.levels.take().ok_or(Fault::Malformed)?).ok().filter(|n| *n != BigUint::ZERO).ok_or(Fault::Malformed)?;
            Some(Action::Buy { item, levels, quoted: quoted_of(&rest.quoted_cost.take(), quoted, rules.digits)? })
        }
        "startResearch" => Some(Action::StartResearch { project: item(&|id| rules.project(id))?, quoted: quoted_of(&rest.quoted_cost.take(), quoted, rules.digits)? }),
        "overclock" => Some(Action::Overclock),
        "learn" => Some(Action::Learn { skill: item(&|id| rules.skill(id))?, quoted: insights(rest.quoted_insights.take())? }),
        "rebuild" => {
            let skills = all(rest.skills.take().ok_or(Fault::Malformed)?, |id| rules.skill(id))?;
            Some(Action::Rebuild { skills, quoted: insights(rest.quoted_insights.take())? })
        }
        "startTask" | "nextTask" if asked.kind == "startTask" || rules.companions.is_some() => {
            let kind = item(&|id| rules.kind(id))?;
            let companion = rest.companion.take().map(|id| rules.companion(&id).ok_or(Fault::Malformed)).transpose()?;
            Some(if asked.kind == "startTask" { Action::StartTask(kind, companion) } else { Action::NextTask(kind, companion) })
        }
        "choosePair" => {
            let result = rest.item.take().and_then(|id| rules.result(&id)).ok_or(Fault::Malformed)?;
            Some(Action::ChoosePair { result, quoted: insights(rest.quoted_insights.take())? })
        }
        "openOutpost" | "leadOutpost" => {
            let place = item(&|id| rules.place(id))?;
            let companion = rest.companion.take().and_then(|id| rules.companion(&id)).ok_or(Fault::Malformed)?;
            Some(if asked.kind == "leadOutpost" { Action::LeadOutpost(place, companion) } else { Action::OpenOutpost { place, companion, quoted: insights(rest.quoted_insights.take())? } })
        }
        // @spec ECO-UNI-002, ECO-UNI-016
        "chooseUniverse" if rules.universes.is_some() => {
            let line = rules.line(&rest.laws.take().ok_or(Fault::Malformed)?).ok_or(Fault::Malformed)?;
            Some(Action::ChooseUniverse(line, rest.number.take().filter(|&n| n <= MAX_INTEGER).ok_or(Fault::Malformed)?))
        }
        "chooseHeart" if rules.universes.is_some() => Some(Action::ChooseHeart(item(&|id| rules.law(id))?)),
        // @spec ECO-HAND-001
        "placeOrder" if rules.tall => Some(Action::PlaceOrder),
        // @spec ECO-DAY-004
        "startDaily" if rules.daily.is_some() => Some(Action::StartDaily(rest.number.take().filter(|&n| n <= WEEK).ok_or(Fault::Malformed)?)),
        "swapGoal" if rules.daily.is_some() => Some(Action::SwapGoal(item(&|id| rules.wanted(id))?)),
        "collectPass" if rules.pass.is_some() => Some(Action::CollectPass),
        "openPrize" if rules.daily.is_some() => Some(Action::OpenPrize(rest.number.take().filter(|&n| n > 0 && n <= MAX_INTEGER).ok_or(Fault::Malformed)?)),
        "chooseBreakthrough" => Some(Action::ChooseBreakthrough(item(&|id| rules.breakthrough(id))?)),
        "wait" if quoted => None,
        "planOff" if quoted => Some(Action::PlanOff),
        "planOn" if quoted => {
            let order = all(rest.order.take().filter(|o| !o.is_empty()).ok_or(Fault::Malformed)?, |id| rules.project(id))?;
            Some(Action::PlanOn { order, ceiling: rules.amount(&rest.ceiling.take().ok_or(Fault::Malformed)?)? })
        }
        "setOrders" if quoted => Some(Action::SetOrders(rest.orders.take().filter(|o| o.reserve_bps <= MOST_RESERVE).ok_or(Fault::Malformed)?)),
        "setAutoTasks" if quoted => Some(Action::SetAutoTasks(rest.on.take().ok_or(Fault::Malformed)?)),
        _ => return Err(Fault::Malformed),
    };
    let NetworksMove { ceiling: None, companion: None, item: None, kind: _, laws: None, levels: None, number: None, on: None, order: None, orders: None, quoted_cost: None, quoted_insights: None, skills: None } = rest else {
        return Err(Fault::Malformed);
    };
    Ok(action)
}

/// The levels of a season with the goals or the XP that complete each, counted from its start.
struct Track<'a> {
    rule: &'a PassTrack,
    ends: Vec<u64>,
    /// What each reward after the last level takes.
    extra: u64,
    /// The level that gives the medal.
    medal: Option<u64>,
}
impl Track<'_> {
    /// The level that so many goals or so much XP completes, and how many rewards after the last one.
    fn level(&self, points: u64) -> (u64, u64) {
        let beyond = points.saturating_sub(self.ends.last().copied().unwrap_or(0));
        (self.ends.partition_point(|&n| n <= points) as u64, beyond / self.extra)
    }
    /// The XP for the goals of a save of rule 12: the same level, and the same share of the next one.
    // @spec ECO-XP-014
    fn moved(&self, mut goals: u64) -> Option<u64> {
        let mut xp: u64 = 0;
        for l in &self.rule.levels {
            let (need, gives) = (l.goals?, l.xp?);
            if goals < need {
                return Some(xp + goals * gives / need);
            }
            (goals, xp) = (goals - need, xp + gives);
        }
        let (need, gives) = (self.rule.extra.goals?, self.extra);
        xp.checked_add((goals / need).checked_mul(gives)?)?.checked_add(goals % need * gives / need)
    }
    /// What a level pays, or a reward after the last one.
    fn pays(&self, at: u64) -> &PassReward {
        &self.rule.levels.get(at as usize - 1).unwrap_or(&self.rule.extra).free
    }
    /// The beginnings of a week in a season that starts now.
    // @spec ECO-PASS-003
    fn weeks(&self, tick: u64, shift: u64) -> u64 {
        self.rule.weeks + u64::from(!(tick + shift).is_multiple_of(WEEK))
    }
}
/// What gives XP from rule 13 on, with its steps as numbers.
struct Earning<'a> {
    from: u64,
    gains: &'a [PassGain],
    /// For every gain the steps from which its amounts count.
    since: Vec<Vec<u64>>,
}
/// The seasons in their order, each with the place of its track.
struct Path<'a> {
    seasons: Vec<(&'a str, usize)>,
    tracks: Vec<Track<'a>>,
    earning: Option<Earning<'a>>,
}
impl<'a> Path<'a> {
    // @spec ECO-PASS-002, ECO-XP-002
    fn new(rule: &'a PassRules, steps: impl Fn(&String) -> Result<u64, Fault>) -> Option<Self> {
        let (small, large) = (|n: u64| n > 0 && n <= 1000, |n: u64| n > 0 && n <= 100_000);
        let earning = match (&rule.from, &rule.gains) {
            (None, None) => None,
            (Some(from), Some(gains)) => {
                let since = gains.iter().enumerate().map(|(i, g)| {
                    let since = g.amounts.iter().map(|a| steps(&a.from).ok()).collect::<Option<Vec<_>>>()?;
                    let until = g.until.as_ref().map_or(Some(u64::MAX), |u| steps(u).ok())?;
                    let fits = large(g.xp) && g.amounts.iter().all(|a| large(a.count)) && since.windows(2).all(|w| w[0] < w[1]) && *since.first()? < until && !gains[..i].iter().any(|o| o.item == g.item);
                    fits.then_some(since)
                }).collect::<Option<Vec<_>>>()?;
                Some(Earning { from: steps(from).ok()?, gains, since })
            }
            _ => return None,
        };
        // Under rule 13 a track may name goals too, for all of its levels or for none.
        let points = |l: &PassLevel| if earning.is_some() { l.xp.filter(|&n| large(n)) } else { l.goals.filter(|&n| small(n) && l.xp.is_none()) };
        let whole = |l: &PassLevel| points(l).is_some() && l.goals.is_none_or(small) && match (l.free.medal, l.free.seconds, l.free.steps) { (Some(medal), None, None) => medal, (None, Some(n), None) => n > 0 && n <= MAX_INTEGER, (None, None, Some(n)) => small(n), _ => false };
        let tracks = rule.tracks.iter().map(|t| {
            let medals: Vec<_> = t.levels.iter().zip(1..).filter(|(l, _)| l.free.medal.is_some()).map(|(_, at)| at).collect();
            let fits = small(t.weeks) && small(t.levels.len() as u64) && t.levels.iter().all(whole) && whole(&t.extra) && t.extra.free.medal.is_none() && medals.len() < 2
                && t.levels.iter().all(|l| l.goals.is_some() == t.extra.goals.is_some());
            let ends = t.levels.iter().scan(0, |sum, l| { *sum += points(l).unwrap_or(0); Some(*sum) }).collect();
            fits.then(|| Track { rule: t, ends, extra: points(&t.extra).unwrap_or(1), medal: medals.first().copied() })
        }).collect::<Option<Vec<_>>>()?;
        let seasons = rule.seasons.iter().map(|s| Some((s.item.as_str(), rule.tracks.iter().position(|t| t.item == s.track)?))).collect::<Option<Vec<_>>>()?;
        let twice = rule.tracks.iter().enumerate().any(|(i, t)| rule.tracks[..i].iter().any(|o| o.item == t.item)) || seasons.iter().enumerate().any(|(i, s)| seasons[..i].iter().any(|o| o.0 == s.0));
        (!seasons.is_empty() && !twice).then_some(Path { seasons, tracks, earning })
    }
    fn track(&self, item: &str) -> Result<&Track<'a>, Fault> {
        self.seasons.iter().find(|s| s.0 == item).map(|s| &self.tracks[s.1]).ok_or(Fault::InvalidState)
    }
    /// The first season of the list that this player has not had, or else the one that is longest ago.
    // @spec ECO-PASS-011
    fn next(&self, played: &mut Vec<String>) -> String {
        let new = self.seasons.iter().find(|s| !played.iter().any(|p| p == s.0)).map(|s| s.0.to_string());
        new.unwrap_or_else(|| if played.is_empty() { String::new() } else { played.remove(0) })
    }
    fn first(&self) -> Pass {
        Pass { counts: self.earning.as_ref().map(|_| vec![]), goals: if self.earning.is_none() { Some(0) } else { None }, item: self.next(&mut vec![]), medals: vec![], number: 1, played: vec![], rewards: vec![], weeks: None, xp: self.earning.as_ref().map(|_| 0) }
    }
    /// Whether the levels are open after so many steps. Under rule 12 goals fill them from the first one on.
    // @spec ECO-XP-004
    fn open(&self, steps: u64) -> bool {
        self.earning.as_ref().is_none_or(|e| steps >= e.from)
    }
}
/// The kinds of goals of a day with their steps as numbers.
struct Calendar<'a> {
    rule: &'a DailyRules,
    /// How many steps open Daily.
    from: u64,
    /// For every kind the steps from which its amounts count, and the one that ends it.
    kinds: Vec<(Vec<u64>, Option<u64>)>,
}
/// A skill and where it stands in the tree. A perk stands on a branch of its own beside it.
struct Place<'a> {
    branch: usize,
    depth: usize,
    /// The depths of the places that open this one. A skill must be learned in each.
    openers: Vec<usize>,
    /// How many steps open it.
    from: u64,
    /// Whether it is one side of a choice.
    choice: bool,
    rule: &'a NetworkSkill,
}
/// One step of the list that runs through all stages. A stage is the first of its own steps.
struct Rung<'a> {
    stage: &'a str,
    number: u64,
    goal: BigUint,
    insights: u64,
}
/// The sum of (n - 1)^2 up to a level, in one step.
fn squares(n: &BigUint) -> BigUint {
    if *n == BigUint::ZERO { BigUint::ZERO } else { (n - 1u32) * n * (n * 2u32 - 1u32) / 6u32 }
}
/// The cube root, or a number just beside it. The root of the first half of the digits leads to all of them in one step.
fn root(n: &BigUint) -> BigUint {
    if let Ok(n) = u128::try_from(n) {
        return BigUint::from((n as f64).cbrt() as u64);
    }
    let cut = n.bits() / 6 - 2;
    let near = root(&(n >> (cut * 3))) << cut;
    (&near * 2u32 + n / (&near * &near)) / 3u32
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
    /// How many of them are in the tree. The perks follow.
    planted: usize,
    /// The step from which on the levels of perks are free.
    free: u64,
    /// The first stage that brings a rebuild, which is the one that opens power.
    rebuilds: usize,
    /// Whether a factor can grow with a part, by what it raises.
    growing: [bool; KINDS],
    /// The same for things that change often, and after how many of them something grows.
    moves: [(NetworkGrower, [bool; KINDS], Vec<u64>); 3],
    /// By what they raise: the upgrades, whether a design or Breakthrough does, and whether a pair does.
    sold: [Vec<usize>; KINDS],
    banked: [bool; KINDS],
    paired: [bool; KINDS],
    /// Whether the rules of the big tree are in force, as from rule 10 on.
    tall: bool,
    /// Whether prices stand still when a stage is reached, as from rule 6 on.
    fixed: bool,
    /// From rule 7 on.
    companions: Option<&'a CompanionRules>,
    /// From rule 8 on.
    outposts: Option<&'a OutpostRules>,
    /// For every place how many steps open it.
    openings: Vec<u64>,
    /// From rule 9 on.
    universes: Option<&'a UniverseRules>,
    /// For every law and for every place of a universe how many steps open it.
    laws: Vec<u64>,
    worlds: Vec<u64>,
    /// From rule 11 on.
    daily: Option<Calendar<'a>>,
    /// From rule 12 on.
    pass: Option<Path<'a>>,
    /// The largest amount, where a machine stops growing.
    top: Option<BigUint>,
    /// The most digits of an amount.
    digits: usize,
    /// For every companion how many steps bring it.
    arrivals: Vec<u64>,
    /// The place of the first stage that brings a companion, and the steps before it.
    since: (usize, u64),
}
impl<'a> Rules<'a> {
    // @spec ECO-PATH-002, ECO-VER-025, ECO-COST-006, ECO-VER-032, ECO-VER-038
    fn new(c: &'a NetworksCatalog) -> Result<Self, Fault> {
        if !matches!((c.rule_version, c.state_version), (5, 5) | (6, 6) | (7, 7) | (8, 8) | (9, 9) | (10, 10) | (11, 11) | (12, 12) | (13, 13)) {
            return Err(Fault::VersionMismatch);
        }
        let (expands, endless, tall) = (c.rule_version > 7, c.rule_version > 8, c.rule_version > 9);
        let leads = || c.companions.iter().flat_map(|m| &m.kinds).map(|k| &k.leads);
        if (c.rule_version > 6) != c.companions.is_some() || expands != c.outposts.is_some() || leads().any(|l| l.as_ref().is_some_and(|l| !l.is_empty()) != expands) {
            return Err(Fault::Malformed);
        }
        // @spec ECO-VER-046
        if endless != c.universes.is_some() || endless != c.milestones_every.is_some() || c.milestones_every == Some(0) {
            return Err(Fault::Malformed);
        }
        // @spec ECO-VER-057
        let odd = |b: &NetworkBranch| b.needs.is_some() != tall || tall && b.after.is_some() || !tall && b.places.iter().flatten().any(|k| k.from.is_some() || k.level_bps.is_some());
        if c.earlier_insights.is_some() != tall || c.universes.iter().any(|u| u.insights.is_some() != tall) || c.tree.iter().any(odd) {
            return Err(Fault::Malformed);
        }
        let digits = if endless { MOST_DIGITS } else if expands { MORE_DIGITS } else { DIGITS };
        let amount = |text: &str| amount_of(text, digits);
        let fixed = c.rule_version > 5;
        let mut skills = vec![];
        for (branch, b) in c.tree.iter().enumerate() {
            // An opener stands before what it opens.
            if b.after.as_ref().is_some_and(|after| after.len() != b.places.len() || after.iter().enumerate().any(|(depth, &opener)| opener > depth)) {
                return Err(Fault::Malformed);
            }
            if b.needs.as_ref().is_some_and(|needs| needs.len() != b.places.len() || needs.iter().enumerate().any(|(depth, all)| all.iter().any(|&n| n == 0 || n > depth) || all.is_empty() != (depth == 0))) {
                return Err(Fault::Malformed);
            }
            for (depth, place) in b.places.iter().enumerate() {
                let openers: Vec<_> = match &b.needs {
                    Some(needs) => needs[depth].iter().map(|n| n - 1).collect(),
                    None => b.after.as_ref().map_or(depth, |after| after[depth]).checked_sub(1).into_iter().collect(),
                };
                skills.extend(place.iter().map(|rule| Place { branch, depth, openers: openers.clone(), from: 0, choice: place.len() > 1, rule }));
            }
        }
        // @spec ECO-VER-064
        let planted = skills.len();
        if let Some(p) = &c.perks {
            let wrong = |(i, k): (usize, &NetworkSkill)| k.from.is_none() || k.level_bps.is_none() || k.most == Some(0) || k.effects.is_empty() || skills.iter().any(|s| s.rule.item == k.item) || p.kinds[..i].iter().any(|o| o.item == k.item);
            if !tall || p.each == 0 || p.each > MAX_INTEGER || p.kinds.is_empty() || p.kinds.iter().enumerate().any(wrong) {
                return Err(Fault::Malformed);
            }
        }
        if skills.iter().any(|k| k.rule.most.is_some()) {
            return Err(Fault::Malformed);
        }
        skills.extend(c.perks.iter().flat_map(|p| &p.kinds).enumerate().map(|(depth, rule)| Place { branch: c.tree.len(), depth, openers: vec![], from: 0, choice: false, rule }));
        let effects = || skills.iter().flat_map(|k| &k.rule.effects).chain(c.designs.iter().flat_map(|d| &d.effects)).chain(c.breakthroughs.iter().flat_map(|b| &b.effects))
            .chain(c.companions.iter().flat_map(|m| m.kinds.iter().flat_map(|k| &k.effects).chain(m.pairs.iter().flat_map(|p| p.results.iter().flat_map(|r| &r.effects)))));
        // What a leader raises grows with its outpost and with nothing else.
        if !expands && effects().any(|e| e.raises == NetworkRaises::Outposts) || leads().flatten().flatten().any(|e| e.grows.is_some()) || effects().chain(leads().flatten().flatten()).any(|e| !tall && (is_new(e) || e.raises == NetworkRaises::Boosted)) {
            return Err(Fault::Malformed);
        }
        // Only a skill has the words of rule 10. One with levels has the same effect at each of them.
        let taught = skills.iter().flat_map(|k| &k.rule.effects).filter(|e| is_new(e) || e.raises == NetworkRaises::Boosted).count();
        if effects().any(|e| e.raises as usize > NetworkRaises::Boosted as usize && e.grows.is_some()) || effects().chain(leads().flatten().flatten()).filter(|e| is_new(e) || e.raises == NetworkRaises::Boosted).count() != taught || skills.iter().any(|k| k.rule.level_bps.is_some_and(|bps| bps <= ONE || k.choice || k.rule.effects.iter().any(|e| e.grows.is_some()))) {
            return Err(Fault::Malformed);
        }
        let positive = [c.boost.duration, c.tasks.overclock].into_iter()
            .chain(c.parts.iter().map(|p| p.rate))
            .chain(c.upgrades.iter().flat_map(|u| [u.bonus, u.limit, u.growth.into()]))
            .chain(c.research.iter().flat_map(|p| [p.bonus_bps, p.limit, p.seconds, p.cost_power.into()]))
            .chain(c.stages.iter().flat_map(|s| [s.speed, s.prices]))
            .chain(c.tasks.lengths.iter().map(|l| l.seconds))
            .chain(skills.iter().flat_map(|k| [k.rule.cost, k.rule.level_bps.unwrap_or(1), k.rule.most.unwrap_or(1)]))
            .chain(c.universes.iter().filter_map(|u| u.insights.as_ref()).flat_map(|i| [i.each, i.full]))
            .chain(c.companions.iter().flat_map(|m| [m.every].into_iter().chain(m.pairs.iter().flat_map(|p| p.results.iter().map(|r| r.cost)))))
            .chain(c.outposts.iter().flat_map(|o| o.climbs.iter().chain(&o.layer).copied().chain(o.places.iter().flat_map(|p| [p.bonus, p.cost]))))
            .chain(leads().flatten().flatten().map(|e| e.bonus))
            .chain(c.universes.iter().flat_map(|u| [u.gains.first, u.gains.full, u.gains.later, u.after.0].into_iter().chain(u.laws.iter().flat_map(|l| [l.bonus, l.heart])).chain(u.shares.iter().copied()).chain(u.first.iter().chain(&u.stars).map(|a| a.0))))
            .chain(effects().flat_map(|e| [e.bonus, e.grows.as_ref().map_or(1, |g| g.every), e.grows.as_ref().and_then(|g| g.most).unwrap_or(1)]));
        let paid = c.stages.iter().flat_map(|s| [s.insights, s.away_seconds.unwrap_or(0)].into_iter().chain(s.steps.iter().map(|x| x.insights)));
        let others = [c.away_seconds, c.minimum_build, c.boost.cooldown, c.boost.cycles_factor, c.boost.ops_factor].into_iter().chain(paid)
            .chain(c.tasks.lengths.iter().flat_map(|l| [l.cycles_bps, l.lab_bps])).chain(c.tasks.kinds.iter().map(|k| k.insights)).chain(c.challenges.iter().map(|x| x.task_bps))
            .chain(c.companions.iter().map(|m| m.level_bps)).chain(c.tasks.lengths.iter().filter_map(|l| l.lessons)).chain(c.earlier_insights.iter().flatten().copied());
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
        if c.earlier_insights.as_ref().is_some_and(|all| all.len() != ladder.len()) {
            return Err(Fault::Malformed);
        }
        // What grows with one of these things, and everything that such a factor is part of.
        let touched = |with: &[NetworkGrower]| {
            let mut all = [false; KINDS];
            for e in effects().filter(|e| e.grows.as_ref().is_some_and(|g| with.contains(&g.with))) {
                all[e.raises as usize] = true;
            }
            all[NetworkRaises::Production as usize] |= all[NetworkRaises::Outposts as usize];
            let every = [NetworkRaises::Levels, NetworkRaises::Projects, NetworkRaises::Laws, NetworkRaises::Companions].iter().any(|&r| all[r as usize]);
            if every { [true; KINDS] } else { all }
        };
        let growing = touched(&[NetworkGrower::Core, NetworkGrower::Memory, NetworkGrower::Supply, NetworkGrower::Link]);
        let moves = [NetworkGrower::Challenges, NetworkGrower::Running, NetworkGrower::Tasks].map(|g| (g, touched(&[g]), effects().filter_map(|e| e.grows.as_ref().filter(|w| w.with == g).map(|w| w.every)).collect::<Vec<_>>()));
        let mut sold = [const { Vec::new() }; KINDS];
        c.upgrades.iter().enumerate().for_each(|(i, u)| sold[u.raises as usize].push(i));
        let (mut banked, mut paired) = ([false; KINDS], [false; KINDS]);
        c.designs.iter().flat_map(|d| &d.effects).chain(c.breakthroughs.iter().flat_map(|b| &b.effects)).for_each(|e| banked[e.raises as usize] = true);
        c.companions.iter().flat_map(|m| &m.pairs).flat_map(|p| &p.results).flat_map(|r| &r.effects).for_each(|e| paired[e.raises as usize] = true);
        let steps = |from: &String| {
            let named = from.rsplit_once('.').and_then(|(stage, number)| ladder.iter().position(|r| *r.stage == *stage && r.number.to_string() == number));
            named.map(|i| i as u64 + 1).ok_or(Fault::Malformed)
        };
        for k in &mut skills {
            k.from = k.rule.from.as_ref().map_or(Ok(0), steps)?;
        }
        let free = c.perks.as_ref().map_or(Ok(0), |p| steps(&p.free))?;
        // No lesson may be left out of a level, and a doubled pay needs two jobs at least.
        let sum = |raises| skills.iter().flat_map(|k| &k.rule.effects).filter(|e| e.raises == raises).map(|e| e.bonus).sum::<u64>();
        if c.companions.as_ref().is_some_and(|m| sum(NetworkRaises::LessonStep) >= m.every) || sum(NetworkRaises::Dawn) >= ONE || tall && skills.iter().flat_map(|k| &k.rule.effects).any(|e| e.raises == NetworkRaises::StampPay && e.bonus < 2) {
            return Err(Fault::Malformed);
        }
        // @spec ECO-DAY-002
        if (c.rule_version > 10) != c.daily.is_some() {
            return Err(Fault::Malformed);
        }
        let daily = c.daily.as_ref().map(|d| {
            let positive = |n: &Option<u64>| n.is_none_or(|n| n > 0 && n <= MAX_INTEGER);
            let rising = |all: &[u64]| all.windows(2).all(|w| w[0] < w[1]);
            let kinds = d.kinds.iter().enumerate().map(|(i, k)| {
                let (from, until) = (k.amounts.iter().map(|a| steps(&a.from)).collect::<Result<Vec<_>, _>>()?, k.until.as_ref().map(steps).transpose()?);
                let timed = matches!(k.item, DailyKind::Spend | DailyKind::Operations);
                let odd = k.amounts.iter().any(|a| a.seconds.is_some() != timed || a.count.is_none() != timed || !positive(&a.seconds) || !positive(&a.count));
                if from.is_empty() || odd || !rising(&from) || until.is_some_and(|u| u <= from[0]) || d.kinds[..i].iter().any(|o| o.item == k.item) { Err(Fault::Malformed) } else { Ok((from, until)) }
            }).collect::<Result<Vec<_>, _>>()?;
            let odd = d.prizes.iter().any(|p| p.at == 0 || p.seconds.is_some() == p.steps.is_some() || !positive(&p.seconds) || !positive(&p.steps));
            if kinds.is_empty() || d.goals == 0 || d.goals > 10 || d.pays == 0 || d.pays > MAX_INTEGER || odd || !rising(&d.prizes.iter().map(|p| p.at).collect::<Vec<_>>()) {
                return Err(Fault::Malformed);
            }
            Ok(Calendar { from: steps(&d.from)?, kinds, rule: d })
        }).transpose()?;
        // @spec ECO-PASS-002
        if (c.rule_version > 11) != c.pass.is_some() {
            return Err(Fault::Malformed);
        }
        let pass = c.pass.as_ref().map(|p| Path::new(p, steps).ok_or(Fault::Malformed)).transpose()?;
        // @spec ECO-XP-002
        if (c.rule_version > 12) != pass.as_ref().is_some_and(|p| p.earning.is_some()) && pass.is_some() {
            return Err(Fault::Malformed);
        }
        let arrivals = c.companions.iter().flat_map(|m| &m.kinds).map(|k| steps(&k.from)).collect::<Result<Vec<_>, _>>()?;
        let openings = c.outposts.iter().flat_map(|o| &o.places).map(|p| steps(&p.from)).collect::<Result<Vec<_>, _>>()?;
        let laws = c.universes.iter().flat_map(|u| &u.laws).map(|l| l.from.as_ref().map_or(Ok(0), steps)).collect::<Result<Vec<_>, _>>()?;
        let worlds = c.universes.iter().flat_map(|u| &u.places).map(steps).collect::<Result<Vec<_>, _>>()?;
        let gives = [NetworkRaises::Production, NetworkRaises::Operations, NetworkRaises::Cycles, NetworkRaises::Away, NetworkRaises::Boosted, NetworkRaises::PartPrices];
        if c.universes.as_ref().is_some_and(|u| u.laws.len() != LAWS || u.shares.len() != LINES || u.places.is_empty() || u.first.len() < LINES || u.stars.is_empty() || u.first.iter().chain(&u.stars).chain([&u.after]).any(|a| a.1 as usize > MOST_DIGITS)
            || u.laws.iter().enumerate().any(|(i, l)| !gives.contains(&l.raises) || u.laws[..i].iter().any(|o| o.item == l.item || o.raises == l.raises))) {
            return Err(Fault::Malformed);
        }
        let stage = |id: &String| c.stages.iter().any(|s| s.feature == *id);
        if c.outposts.as_ref().is_some_and(|o| o.climbs.is_empty() || o.layer.len() != o.climbs.len() + 1 || o.places.is_empty() || o.push_bps == 0 || o.push_bps > ONE || !stage(&o.layers_from) || !stage(&o.overclock_from)) {
            return Err(Fault::Malformed);
        }
        // A companion that raised companions would raise itself. A pair needs its two, and a task of its own its companion.
        let known = |id: &String| c.companions.as_ref().is_some_and(|m| m.kinds.iter().any(|k| k.item == *id));
        if c.companions.iter().any(|m| m.kinds.iter().any(|k| k.effects.iter().any(|e| e.raises == NetworkRaises::Companions)) || m.pairs.iter().any(|p| !p.companions.iter().all(known))) || c.tasks.kinds.iter().any(|k| k.by.as_ref().is_some_and(|id| !known(id)) || k.from.as_ref().is_some_and(|f| c.companions.is_none() || !c.stages.iter().any(|s| s.feature == *f))) {
            return Err(Fault::Malformed);
        }
        let first = arrivals.iter().min().map_or(0, |&n| n as usize - 1);
        let since = c.stages.iter().position(|s| ladder.get(first).is_some_and(|r| r.stage == s.feature)).unwrap_or(0);
        let before = ladder.iter().position(|r| r.stage == c.stages[since].feature).unwrap_or(0) as u64;
        let limits = numbers(c.parts.iter().map(|p| &p.limit).collect())?;
        let mut milestones = numbers(c.milestones.iter().collect())?;
        // @spec ECO-VER-052
        if let (Some(zeros), Some(most), Some(last)) = (c.milestones_every, limits.iter().max(), milestones.last().cloned()) {
            let step = BigUint::from(10u32).pow(zeros);
            milestones.extend(std::iter::successors(Some(last * &step), |m| Some(m * &step)).take_while(|m| m <= most));
        }
        let power = c.parts.iter().find(|p| p.item == NetworkPart::Supply).and_then(|p| p.from.as_ref());
        Ok(Rules {
            catalog: c,
            parts: amounts(c.parts.iter().map(|p| &p.base_cost).collect())?,
            limits, laws, worlds, daily, pass, universes: c.universes.as_ref(), top: endless.then(|| BigUint::from(10u32).pow(digits as u32) - 1u32),
            upgrades: amounts(c.upgrades.iter().map(|u| &u.base_cost).collect())?,
            designs: amounts(c.designs.iter().map(|d| &d.base_cost).collect())?,
            needs: c.designs.iter().map(|d| Ok(d.needs.iter().map(|n| n.item).zip(numbers(d.needs.iter().map(|n| &n.count).collect())?).collect())).collect::<Result<_, _>>()?,
            projects: amounts(c.research.iter().map(|p| &p.base_cost).collect())?,
            milestones,
            challenges: numbers(c.challenges.iter().map(|x| &x.operations).collect())?.into_iter().map(|n| n * 1000u32).collect(),
            growing, moves, sold, banked, paired, ladder, skills, planted, free, tall, fixed, arrivals, companions: c.companions.as_ref(), outposts: c.outposts.as_ref(), openings, digits, since: (since, before),
            rebuilds: power.and_then(|f| c.stages.iter().position(|s| s.feature == *f)).unwrap_or(0),
        })
    }
    /// Reads an amount with as many digits as these rules allow.
    // @spec ECO-NUM-003
    fn amount(&self, text: &str) -> Result<BigUint, Fault> {
        amount_of(text, self.digits)
    }
    fn place(&self, id: &str) -> Option<usize> {
        self.outposts?.places.iter().position(|p| p.item == id)
    }
    fn law(&self, id: &str) -> Option<usize> {
        self.universes?.laws.iter().position(|l| l.item == id)
    }
    /// Two different laws in the order of the catalog.
    fn line(&self, laws: &[String]) -> Option<Line> {
        let [a, b] = laws else { return None };
        let (a, b) = (self.law(a)?, self.law(b)?);
        (a != b).then_some((a.min(b), a.max(b)))
    }
    fn named(&self, (a, b): Line) -> Vec<String> {
        self.universes.map_or(vec![], |u| vec![u.laws[a].item.clone(), u.laws[b].item.clone()])
    }
    /// What a universe needs in thousandths, after so many others in its star. None if the catalog has no amount for it.
    // @spec ECO-UNI-009, ECO-UNI-010
    fn amount_for(&self, star: u64, before: u64) -> Option<BigUint> {
        let u = self.universes?;
        let whole = |&(n, zeros): &(u64, u32)| BigUint::from(10u32).pow(zeros) * n;
        let size = if star == 1 {
            whole(u.first.get(usize::try_from(before).ok()?)?)
        } else {
            let (share, at) = (*u.shares.get(usize::try_from(before).ok()?)?, usize::try_from(star - 2).ok()?);
            let first = match u.stars.get(at) {
                Some(a) => whole(a),
                // No star so late can have an amount that fits.
                None if at - u.stars.len() >= MOST_DIGITS => return None,
                None => whole(&u.stars[u.stars.len() - 1]) * whole(&u.after).pow((at + 1 - u.stars.len()) as u32),
            };
            Ratio(first * share, ONE.into()).ceil()
        } * 1000u32;
        self.top.as_ref().is_some_and(|top| size <= *top).then_some(size)
    }
    fn capped(&self, n: BigUint) -> BigUint {
        match &self.top {
            Some(top) if n > *top => top.clone(),
            _ => n,
        }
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
    /// Whether a design opens with the first stage that brings a companion, or later.
    fn recent(&self, design: usize) -> bool {
        self.catalog.designs[design].from.as_ref().is_some_and(|f| self.catalog.stages.iter().skip(self.since.0).any(|s| s.feature == *f))
    }
    fn kind(&self, id: &str) -> Option<usize> {
        self.catalog.tasks.kinds.iter().position(|k| k.item == id)
    }
    fn breakthrough(&self, id: &str) -> Option<usize> {
        self.catalog.breakthroughs.iter().position(|b| b.item == id)
    }
    /// A kind of goal by its ID.
    fn wanted(&self, id: &str) -> Option<usize> {
        self.daily.as_ref()?.rule.kinds.iter().position(|k| counted(k.item) == id)
    }
    fn companion(&self, id: &str) -> Option<usize> {
        self.companions?.kinds.iter().position(|k| k.item == id)
    }
    fn result(&self, id: &str) -> Option<Result2> {
        self.companions?.pairs.iter().enumerate().find_map(|(i, p)| p.results.iter().position(|r| r.item == id).map(|j| (i, j)))
    }
    /// The next stage that a machine without some of them is heading for, or the last one.
    fn heading(&self, reached: impl Fn(&str) -> bool) -> Milestone {
        let stages = &self.catalog.stages;
        let next = stages.iter().find(|s| !reached(&s.feature)).unwrap_or(&stages[stages.len() - 1]);
        Milestone { feature: next.feature.clone(), operations: next.operations.clone() }
    }
    // @spec ECO-VER-024, ECO-VER-026, ECO-VER-036, ECO-VER-042
    fn genesis(&self) -> NetworksState {
        let (awake, expands) = (self.companions.is_some(), self.outposts.is_some());
        NetworksState {
            daily: self.daily.as_ref().map(|_| no_goals()), pass: self.pass.as_ref().map(Path::first), universes: self.universes.map(|_| nothing_yet()), paid_insights: self.tall.then_some(PaidInsights { steps: 0, universes: 0 }),
            outposts: expands.then(Vec::new), leader_change: expands.then_some(false), spare_seconds: expands.then_some(0),
            companions: awake.then(Vec::new), pairs: awake.then(Vec::new), exchange: awake.then_some(false),
            away: None, boost: None, breakthroughs: vec![], challenge: None, challenges_done: vec![], cooldown_until: 0, cores: "1".into(), cycles: self.catalog.start_cycles.clone(), cycles_remainder: 0, designs: vec![],
            goal: self.heading(|_| false), insights: 0, jobs: vec![], links: "0".into(), memory: "1".into(), operations: "0".into(), ops_remainder: 0, orders: first_orders(), plan: None, price_level: "1".into(), rebuild: false,
            research: vec![], skills: vec![], speed: "1".into(), state_version: self.catalog.state_version, steps: 0, supplies: "0".into(), tasks: no_tasks(), tick: 0, unlocks: vec![], upgrades: vec![],
        }
    }
}
/// The ID of a kind of goal.
fn counted(kind: DailyKind) -> &'static str {
    match kind {
        DailyKind::Parts => "parts",
        DailyKind::Overclocks => "overclocks",
        DailyKind::Projects => "projects",
        DailyKind::Steps => "steps",
        DailyKind::Spend => "spend",
        DailyKind::Tasks => "tasks",
        DailyKind::Upgrades => "upgrades",
        DailyKind::Operations => "operations",
        DailyKind::Companions => "companions",
        DailyKind::Climbs => "climbs",
    }
}
fn no_goals() -> Daily {
    Daily { done: 0, goals: vec![], next: 0, prizes: vec![], shift: None }
}
fn no_tasks() -> Tasks {
    Tasks { auto: true, favorite: None, finished: vec![], lab_seconds: 0, next: None, running: vec![] }
}
fn nothing_yet() -> Universes {
    Universes { begun: 0, done: 0, full: 0, heart: None, laws: vec![], next: None, running: vec![], stars: vec![] }
}
/// A save of rule 4 in the shape of rule 5, before it moves with its goal.
// @spec ECO-MOVE-028, ECO-MOVE-029, ECO-MOVE-030
fn convert(old: SkillsState) -> Result<NetworksState, Fault> {
    if old.state_version != 4 {
        return Err(Fault::VersionMismatch);
    }
    Ok(NetworksState {
        companions: None, pairs: None, exchange: None, outposts: None, leader_change: None, spare_seconds: None, universes: None, paid_insights: None, daily: None, pass: None,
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
    /// What a paid second adds at least.
    least: BigUint,
    done: BigUint,
    pay: BigUint,
    companion: Option<String>,
    push: Option<u64>,
    /// Whether the player chose it.
    chosen: bool,
}
/// The least that a paid second adds, so that a task never takes longer than its length.
// @spec ECO-TASK-010, ECO-TASK-017, ECO-TASK-022
fn least(size: &BigUint, seconds: u64) -> BigUint {
    (size + seconds - 1u32) / seconds
}
/// A running universe with its numbers parsed.
struct World {
    line: Line,
    number: u64,
    star: u64,
    size: BigUint,
    done: BigUint,
}
/// The universe that would begin next.
struct Coming {
    line: Line,
    star: u64,
    size: BigUint,
}
/// A goal of today with its numbers parsed. `kind` is its place in the catalog.
struct Wish {
    kind: usize,
    need: BigUint,
    done: BigUint,
}
/// The goals of today, those that were just finished and the rest of the state of Daily.
struct Days {
    goals: Vec<Wish>,
    /// The places of goals that are finished and not paid yet. It is empty between two seconds.
    earned: Vec<usize>,
    done: u64,
    next: usize,
    prizes: Vec<Prize>,
    shift: Option<u64>,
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
    /// Whether it is the first hour of an absence, and how often Overclock has grown.
    first: bool,
    burnt: u64,
    operations: BigUint,
    cycles: BigUint,
    /// What it adds to a task and to a Challenge.
    work: BigUint,
    trial: BigUint,
}
/// Amounts that are asked for often between two changes of a machine.
#[derive(Default)]
struct Made {
    base: RefCell<Option<Ratio>>,
    normal: RefCell<Option<BigUint>>,
    /// Milli-Cycles of a second away.
    away: RefCell<Option<BigUint>>,
}
/// What is kept, or what is worked out and then kept.
fn kept<T: Clone>(place: &RefCell<Option<T>>, fresh: impl FnOnce() -> T) -> T {
    if let Some(known) = &*place.borrow() {
        return known.clone();
    }
    let fresh = fresh();
    *place.borrow_mut() = Some(fresh.clone());
    fresh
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
    worlds: Vec<World>,
    daily: Option<Days>,
    /// The XP of this moment that still has to fill the season.
    earned: u64,
    /// Whether the levels of the season were open at the last look.
    opened: bool,
    pace: Option<Pace>,
    /// The place in the rules of every learned skill, in the order of the state.
    known: Vec<Option<usize>>,
    /// By what it raises, every effect of a learned skill: the place of the skill, of the effect and of the rule.
    lessons: [Vec<(usize, usize, usize)>; KINDS],
    /// What the learned skills give together for each word of rule 10.
    sums: [u64; KINDS],
    /// Every factor worked out since something that it depends on changed, by what it raises.
    factors: RefCell<[Option<Ratio>; KINDS]>,
    /// What it makes, worked out since something that it depends on changed.
    made: Made,
    /// For every part of the catalog a count and the sum of the squares below it.
    squared: RefCell<Vec<Option<(BigUint, BigUint)>>>,
    /// For every upgrade a level and the fraction that its base price has grown to there.
    asked: RefCell<Vec<Option<(u64, BigUint, BigUint)>>>,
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
        // @spec ECO-VER-032, ECO-VER-038
        let (awake, expands) = (rules.companions.is_some(), rules.outposts.is_some());
        let camps = s.outposts.as_deref().unwrap_or_default();
        let settled = camps.iter().enumerate().all(|(i, o)| rules.place(&o.item).is_some() && rules.companion(&o.companion).is_some() && [o.bonus, o.climbed, o.cost, o.worked].iter().all(|&n| n <= MAX_INTEGER)
            && !camps[..i].iter().any(|p| p.item == o.item || p.companion == o.companion)) && s.tasks.running.iter().all(|t| t.push.is_none_or(|p| expands && p <= MAX_INTEGER)) && s.spare_seconds.is_none_or(|n| n <= MAX_INTEGER);
        if !settled || [s.outposts.is_some(), s.leader_change.is_some(), s.spare_seconds.is_some()].iter().any(|&there| there != expands) {
            return Err(Fault::InvalidState);
        }
        let mine = s.companions.iter().flatten().all(|m| m.lessons <= MAX_INTEGER && rules.companion(&m.item).is_some())
            && s.pairs.iter().flatten().all(|p| p.cost <= MAX_INTEGER && p.bonuses.iter().all(|&b| b <= MAX_INTEGER) && rules.result(&p.item).is_some_and(|(i, j)| rules.companions.is_some_and(|m| m.pairs[i].results[j].effects.len() == p.bonuses.len())))
            && s.tasks.next.as_ref().is_none_or(|n| awake && rules.kind(&n.item).is_some())
            && s.tasks.favorite.iter().chain(s.tasks.next.iter().flat_map(|n| &n.companion)).chain(s.tasks.running.iter().flat_map(|t| &t.companion)).all(|id| rules.companion(id).is_some());
        if !mine || [s.companions.is_some(), s.pairs.is_some(), s.exchange.is_some()].iter().any(|&there| there != awake) {
            return Err(Fault::InvalidState);
        }
        // @spec ECO-VER-046
        let worlds = match (&mut s.universes, rules.universes) {
            (None, None) => vec![],
            (Some(u), Some(_)) => settled_universes(rules, u)?,
            _ => return Err(Fault::InvalidState),
        };
        // @spec ECO-BURN-001, ECO-VER-058
        let since = s.boost.as_ref().and_then(|b| b.since);
        let levels = s.skills.iter().all(|k| k.level.is_some_and(|n| n > 0) == rules.skill(&k.item).is_some_and(|i| rules.skills[i].rule.level_bps.is_some()) && k.level.is_none_or(|n| n <= ENDLESS));
        let received = s.paid_insights.as_ref().is_none_or(|p| p.steps.checked_add(p.universes).is_some_and(|n| n <= s.insights));
        if s.paid_insights.is_some() != rules.tall || s.boost.is_some() && since.is_some() != rules.tall || since.is_some_and(|at| at > s.tick) || !levels || !received || s.tasks.running.iter().any(|t| t.chosen.is_some_and(|c| !c || !rules.tall)) {
            return Err(Fault::InvalidState);
        }
        let daily = match (s.daily.take(), &rules.daily) {
            (None, None) => None,
            (Some(d), Some(c)) => Some(settled_days(rules, c, d)?),
            _ => return Err(Fault::InvalidState),
        };
        match (&s.pass, &rules.pass) {
            (None, None) => (),
            (Some(p), Some(path)) => settled_season(rules, path, p, daily.as_ref().is_some_and(|d| d.shift.is_some()), s.steps)?,
            _ => return Err(Fault::InvalidState),
        }
        let opened = rules.pass.as_ref().is_some_and(|p| p.open(s.steps));
        let mut books = Books::with(rules.digits, (&s.cycles, s.cycles_remainder), (&s.operations, s.ops_remainder), counted)?;
        books.stops = rules.top.is_some();
        let (speed, price_level) = (rules.amount(&s.speed)?, rules.amount(&s.price_level)?);
        let ceiling = s.plan.as_ref().map(|p| rules.amount(&p.ceiling)).transpose()?;
        for j in &s.jobs {
            rules.amount(&j.paid)?;
        }
        // @spec ECO-COUNT-001
        let counts = [rules.amount(&s.cores)?, rules.amount(&s.memory)?, rules.amount(&s.supplies)?, rules.amount(&s.links)?];
        let tasks = std::mem::take(&mut s.tasks.running).into_iter().map(|t| {
            let kind = rules.kind(&t.item).ok_or(Fault::InvalidState)?;
            let size = rules.amount(&t.size)?;
            if t.seconds == 0 {
                return Err(Fault::InvalidState);
            }
            Ok(Work { kind, start_id: t.start_id, seconds: t.seconds, least: least(&size, t.seconds), size, done: rules.amount(&t.done)?, pay: rules.amount(&t.pay)?, companion: t.companion, push: t.push, chosen: t.chosen.is_some() })
        }).collect::<Result<Vec<_>, _>>()?;
        let trial = s.challenge.take().map(|x| Ok(Trial { goal: rules.amount(&x.goal)?, done: rules.amount(&x.done)?, item: x.item })).transpose()?;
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
        let mut machine = Networks { rules, s, books, speed, price_level, ceiling, counts, tasks, trial, worlds, daily, earned: 0, opened, pace: None, known, lessons: [const { Vec::new() }; KINDS], sums: [0; KINDS], factors: RefCell::new([const { None }; KINDS]), made: Made::default(), squared: RefCell::new(vec![None; rules.catalog.parts.len()]), asked: RefCell::new(vec![None; rules.catalog.upgrades.len()]), sorted: false };
        machine.add_up();
        Ok(machine)
    }
    /// If the goal a machine is heading for has risen, the machine grows by the same factor, and the factor is returned.
    // @spec ECO-TASK-016, ECO-CHAL-007, ECO-GOAL-008
    fn follow(&mut self) -> Result<Option<u64>, Fault> {
        self.still()?;
        let stage = self.rules.catalog.stages.iter().find(|s| s.feature == self.s.goal.feature).ok_or(Fault::InvalidState)?;
        let (next, kept) = (self.rules.amount(&stage.operations)?, self.rules.amount(&self.s.goal.operations)?);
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
        self.made = Made::default();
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
        let (goal, kept) = (self.rules.amount(&next.operations)?, self.rules.amount(&self.s.goal.operations)?);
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
            let balance = self.rules.amount(&balance)?;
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
            t.least = least(&t.size, t.seconds);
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
        let more = self.sum(NetworkRaises::ProjectLevels);
        for own in &mut self.s.research {
            if let Some(p) = c.research.iter().find(|p| p.feature == own.feature) {
                own.bonus_bps = own.bonus_bps.max(own.level.min(p.limit.saturating_add(more)).saturating_mul(p.bonus_bps).min(MAX_INTEGER));
            }
        }
        for job in &mut self.s.jobs {
            if let Some(p) = c.research.iter().find(|p| p.feature == job.feature && job.level <= p.limit.saturating_add(more)) {
                job.bonus_bps = job.bonus_bps.max(p.bonus_bps);
            }
        }
        for own in &mut self.s.skills {
            if let Some(i) = rules.skill(&own.item) {
                let rule = rules.skills[i].rule;
                own.cost = own.cost.min(own.level.map_or(rule.cost, |n| (0..n).map(|level| dearer(rule, level, i >= rules.planted)).fold(0, u64::saturating_add)));
                for (bonus, effect) in own.bonuses.iter_mut().zip(&rule.effects) {
                    *bonus = if is_interval(effect.raises) { effect.bonus.min(*bonus) } else { effect.bonus.max(*bonus) };
                }
            }
        }
        for own in self.s.pairs.iter_mut().flatten() {
            if let (Some(m), Some((i, j))) = (rules.companions, rules.result(&own.item)) {
                let rule = &m.pairs[i].results[j];
                own.cost = own.cost.min(rule.cost);
                own.bonuses.iter_mut().zip(&rule.effects).for_each(|(bonus, effect)| *bonus = effect.bonus.max(*bonus));
            }
        }
        // @spec ECO-POST-025
        for own in self.s.outposts.iter_mut().flatten() {
            if let (Some(o), Some(i)) = (rules.outposts, rules.place(&own.item)) {
                (own.bonus, own.cost) = (own.bonus.max(o.places[i].bonus), own.cost.min(o.places[i].cost));
            }
        }
        if let Some(all) = &mut self.s.outposts {
            all.sort_by_key(|o| rules.place(&o.item));
        }
        if !rules.tall {
            let paid = rules.ladder.iter().take(self.s.steps as usize).map(|r| r.insights).sum::<u64>();
            self.s.insights = self.s.insights.max(paid.min(MAX_INTEGER));
        }
        self.sort();
    }
    /// Pays what the catalog in force gives for steps, universes and stars and the machine has not received yet.
    // @spec ECO-PAY-003
    fn top_up(&mut self) -> Result<(), Fault> {
        let rules = self.rules;
        let Some(pays) = rules.universes.and_then(|u| u.insights.as_ref()) else { return Ok(()) };
        let steps = rules.ladder.iter().take(self.s.steps as usize).map(|r| r.insights).sum::<u64>();
        let (done, full) = self.universes().map_or((0, 0), |u| (u.done, u.full));
        let universes = done.saturating_mul(pays.each).saturating_add(full.saturating_mul(pays.full)).min(MAX_INTEGER);
        let Some(paid) = &mut self.s.paid_insights else { return Ok(()) };
        let missing = [("steps", steps.saturating_sub(paid.steps)), ("universes", universes.saturating_sub(paid.universes))];
        (paid.steps, paid.universes) = (paid.steps.max(steps), paid.universes.max(universes));
        for (from, insights) in missing.into_iter().filter(|m| m.1 > 0) {
            self.s.insights = tick(&[self.s.insights, insights])?;
            self.note(&rules.catalog.catalog_id, "insights", from).insights = Some(insights);
        }
        Ok(())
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
        self.add_up();
        self.forget();
        self.sorted = true;
    }
    /// Everything that was worked out is worked out again when it is needed.
    fn forget(&mut self) {
        *self.factors.get_mut() = [const { None }; KINDS];
        self.made = Made::default();
    }
    /// The machine makes so many times more in every second.
    fn hasten(&mut self, by: impl Into<BigUint>) {
        self.speed = self.rules.capped(&self.speed * by.into());
        self.made = Made::default();
    }
    /// Something changed that companions and pairs grow with.
    fn refresh(&mut self) {
        if self.rules.companions.is_some() {
            self.forget();
            self.pace = None;
        }
    }
    /// There is one more of something, `now` of them. Only what grows with it is worked out again, and only at a whole step.
    fn moved(&mut self, with: NetworkGrower, now: u64) {
        if let Some((_, moves, _)) = self.rules.moves.iter().find(|(g, _, steps)| *g == with && steps.iter().any(|&every| now % every == 0)) {
            for (factor, _) in self.factors.get_mut().iter_mut().zip(moves).filter(|(_, moves)| **moves) {
                *factor = None;
            }
            self.made = Made::default();
            self.pace = None;
        }
    }
    /// An upgrade got stronger. Only what it raises is worked out again, unless that is part of every other factor.
    fn stronger(&mut self, raises: NetworkRaises) {
        self.made = Made::default();
        let factors = self.factors.get_mut();
        if matches!(raises, NetworkRaises::Levels | NetworkRaises::Projects) {
            *factors = [const { None }; KINDS];
        } else {
            factors[raises as usize] = None;
        }
    }
    /// The only way to change a count. What grows with a part is worked out again.
    fn set(&mut self, part: NetworkPart, count: BigUint) {
        self.counts[part as usize] = count;
        self.made = Made::default();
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
        self.multiple(effect, bonus.into(), skill)
    }
    // @spec ECO-MATE-005
    fn multiple(&self, effect: &NetworkEffect, bonus: BigUint, skill: Option<&str>) -> BigUint {
        let Some(g) = &effect.grows else { return bonus };
        let part = |part| self.count(part) / g.every * &bonus;
        let have = |n: u64| BigUint::from(n / g.every) * &bonus;
        let all = match g.with {
            NetworkGrower::Core => part(NetworkPart::Core),
            NetworkGrower::Memory => part(NetworkPart::Memory),
            NetworkGrower::Supply => part(NetworkPart::Supply),
            NetworkGrower::Link => part(NetworkPart::Link),
            // Counted one ahead, so that something helps from the start.
            NetworkGrower::Research => have(self.s.research.iter().map(|r| r.level).sum::<u64>() + 1),
            NetworkGrower::Designs => have(self.s.designs.len() as u64 + 1),
            // @spec ECO-PERK-006
            NetworkGrower::Skills => have(self.known.iter().flatten().filter(|&&i| i < self.rules.planted).count() as u64 + u64::from(skill.is_none_or(|id| self.learned(id).is_none()))),
            NetworkGrower::Coolers => have(self.rules.catalog.upgrades.iter().enumerate().filter(|(_, u)| u.raises == NetworkRaises::AwaySeconds).map(|(i, _)| self.upgraded(i)).sum::<u64>() + 1),
            NetworkGrower::Running => have(self.s.jobs.len() as u64 + 1),
            NetworkGrower::NewDesigns => have(self.s.designs.iter().filter(|d| self.rules.design(&d.item).is_some_and(|i| self.rules.recent(i))).count() as u64 + 1),
            NetworkGrower::NewSteps => have(self.s.steps.saturating_sub(self.rules.since.1).max(1)),
            // @spec ECO-GROW-001, ECO-GROW-002
            NetworkGrower::Challenges => have((self.s.challenges_done.len() as u64).saturating_add(g.every)),
            NetworkGrower::Tasks => have(self.s.tasks.finished.iter().map(|f| f.count).fold(g.every, u64::saturating_add)),
            NetworkGrower::MateLevels => have(self.mates().iter().map(|m| self.level_at(m.lessons)).sum()),
            NetworkGrower::Posts => have(self.outposts().len() as u64),
            NetworkGrower::Layers => have(self.outposts().iter().map(|o| self.layers(o)).fold(g.every, u64::saturating_add)),
            NetworkGrower::Universes => have(self.universes().map_or(0, |u| u.done).saturating_add(g.every)),
        };
        g.most.map_or(all.clone(), |most| all.min(most.into()))
    }
    fn learned(&self, item: &str) -> Option<&Learned> {
        self.s.skills.iter().find(|k| k.item == item)
    }
    /// What the learned skills give to one kind of bonus, one entry for each effect.
    fn taught(&self, raises: NetworkRaises) -> Vec<BigUint> {
        // @spec ECO-TREE-006
        self.lessons[raises as usize].iter().flat_map(|&(at, effect, skill)| {
            let own = &self.s.skills[at];
            std::iter::repeat_n(self.grown(&self.rules.skills[skill].rule.effects[effect], own.bonuses[effect], Some(&own.item)), own.level.unwrap_or(1) as usize)
        }).collect()
    }
    /// The sum of what the learned skills give to one kind of bonus. Nothing under earlier rules.
    fn sum(&self, raises: NetworkRaises) -> u64 {
        self.sums[raises as usize]
    }
    /// Adds up the words of rule 10. None of them grows, so they change only together with the learned skills.
    fn add_up(&mut self) {
        self.lessons.iter_mut().for_each(Vec::clear);
        for (at, known) in self.known.iter().enumerate() {
            let &Some(skill) = known else { continue };
            for (effect, rule) in self.rules.skills[skill].rule.effects.iter().enumerate() {
                self.lessons[rule.raises as usize].push((at, effect, skill));
            }
        }
        self.sums = [0; KINDS];
        for (own, known) in self.s.skills.iter().zip(&self.known) {
            let &Some(i) = known else { continue };
            for (effect, &bonus) in self.rules.skills[i].rule.effects.iter().zip(&own.bonuses).filter(|(e, _)| is_new(e) && e.grows.is_none()) {
                let all = &mut self.sums[effect.raises as usize];
                *all = all.saturating_add(bonus.saturating_mul(own.level.unwrap_or(1))).min(MAX_INTEGER);
            }
        }
    }
    /// The skill that raises something, if it is learned.
    fn teaches(&self, raises: NetworkRaises) -> Option<&'a str> {
        let rules = self.rules;
        self.known.iter().flatten().map(|&i| rules.skills[i].rule).find(|k| rules.tall && k.effects.iter().any(|e| e.raises == raises)).map(|k| &k.item[..])
    }
    /// The layers that an outpost has finished.
    fn layers(&self, post: &Outpost) -> u64 {
        let Some(o) = self.rules.outposts else { return 0 };
        post.climbed.checked_sub(o.climbs.len() as u64).map_or(0, |more| 1 + more / o.layer.len() as u64)
    }
    /// The companions that are there, in the order of the catalog, with their lessons.
    fn mates(&self) -> &[Companion] {
        self.s.companions.as_deref().unwrap_or_default()
    }
    /// The outposts that are open, in the order of the catalog.
    fn outposts(&self) -> &[Outpost] {
        self.s.outposts.as_deref().unwrap_or_default()
    }
    fn holds(&self) -> &[Learned] {
        self.s.pairs.as_deref().unwrap_or_default()
    }
    /// The level that so many lessons are worth.
    // @spec ECO-LESSON-002
    fn level_at(&self, lessons: u64) -> u64 {
        let Some(m) = self.rules.companions else { return 1 };
        // @spec ECO-STAMP-007
        let every = m.every.saturating_sub(self.sum(NetworkRaises::LessonStep)).max(1);
        let (mut low, mut high) = (1u64, 1 << 27);
        while low < high {
            let middle = (low + high).div_ceil(2);
            if u128::from(every) * u128::from(middle) * u128::from(middle - 1) / 2 <= u128::from(lessons) { low = middle } else { high = middle - 1 }
        }
        low
    }
    /// The points that a companion gives with so many lessons, one entry for each effect.
    // @spec ECO-MATE-003, ECO-MATE-009
    fn given(&self, companion: usize, lessons: u64) -> Vec<BigUint> {
        let Some(m) = self.rules.companions else { return vec![] };
        let (more, all) = (BigUint::from(ONE) + BigUint::from(m.level_bps) * (self.level_at(lessons) - 1), self.factor(NetworkRaises::Companions));
        m.kinds[companion].effects.iter().map(|e| self.multiple(e, Ratio::whole(&more * e.bonus / ONE).times(&all).floor(), None)).collect()
    }
    /// The bonuses of every owned entry that raises something: from upgrades, from projects and from the rest.
    // @spec ECO-NET-003, ECO-NET-004, ECO-BREAK-004
    fn owned(&self, raises: NetworkRaises) -> [Vec<BigUint>; 3] {
        let c = self.rules.catalog;
        // @spec ECO-FREE-003
        let extra = if raises == NetworkRaises::FreeLevels { 0 } else { self.sum(NetworkRaises::FreeLevels) };
        let upgrades = self.rules.sold[raises as usize].iter().map(|&i| &c.upgrades[i]).filter_map(|u| {
            let own = self.s.upgrades.iter().find(|o| o.item == u.item).map(|o| o.bonus);
            if extra == 0 || !self.reached(&u.from) {
                return own.map(BigUint::from);
            }
            Some(points(u.bonus, u.compounds.is_some(), own.unwrap_or(0), extra).unwrap_or(MAX_INTEGER).into())
        });
        let projects = c.research.iter().filter(|p| raises.is(p.raises)).filter_map(|p| self.s.research.iter().find(|o| o.feature == p.feature)).map(|o| o.bonus_bps.into());
        let mut others = self.taught(raises);
        let mut bank = |effects: &[NetworkEffect], own: &[Banked], item: &str| {
            if effects.iter().any(|e| e.raises == raises) && let Some(own) = own.iter().find(|o| o.item == item) {
                others.extend(effects.iter().zip(&own.bonuses).filter(|(e, _)| e.raises == raises).map(|(e, &bonus)| self.grown(e, bonus, None)));
            }
        };
        if self.rules.banked[raises as usize] {
            c.designs.iter().for_each(|d| bank(&d.effects, &self.s.designs, &d.item));
            c.breakthroughs.iter().for_each(|b| bank(&b.effects, &self.s.breakthroughs, &b.item));
        }
        if let Some(m) = self.rules.companions {
            for own in self.holds().iter().filter(|_| self.rules.paired[raises as usize]) {
                let Some((i, j)) = self.rules.result(&own.item) else { continue };
                others.extend(m.pairs[i].results[j].effects.iter().zip(&own.bonuses).filter(|(e, _)| e.raises == raises).map(|(e, &bonus)| self.grown(e, bonus, None)));
                // @spec ECO-STAMP-009
                let share = if raises == NetworkRaises::BothResults { 0 } else { self.sum(NetworkRaises::BothResults) };
                let other = m.pairs[i].results.iter().enumerate().filter(|(k, _)| share > 0 && *k != j).flat_map(|(_, r)| &r.effects);
                others.extend(other.filter(|e| e.raises == raises).map(|e| self.multiple(e, BigUint::from(e.bonus) * share / ONE, None)));
            }
            for own in self.mates() {
                let Some(i) = self.rules.companion(&own.item).filter(|&i| m.kinds[i].effects.iter().any(|e| e.raises == raises)) else { continue };
                others.extend(m.kinds[i].effects.iter().zip(self.given(i, own.lessons)).filter(|(e, _)| e.raises == raises).map(|(_, points)| points));
            }
            for post in self.outposts() {
                let Some(leads) = self.rules.companion(&post.companion).and_then(|i| m.kinds[i].leads.as_ref()) else { continue };
                others.extend(leads.iter().filter(|e| e.raises == raises).map(|e| led(e, post)));
            }
            // @spec ECO-CLIMB-005
            let home = if raises == NetworkRaises::HomeLeaders || self.outposts().is_empty() { 0 } else { self.sum(NetworkRaises::HomeLeaders) };
            if home > 0 {
                let stages = self.outposts().iter().map(|o| o.climbed + 1).sum::<u64>() / self.outposts().len() as u64;
                for mate in self.mates().iter().filter(|m| !self.outposts().iter().any(|o| o.companion == m.item)) {
                    let Some(leads) = self.rules.companion(&mate.item).and_then(|i| m.kinds[i].leads.as_ref()) else { continue };
                    others.extend(leads.iter().filter(|e| e.raises == raises).map(|e| BigUint::from(e.bonus) * stages * home / ONE));
                }
            }
        }
        [upgrades.collect(), projects.collect(), others]
    }
    /// Each entry is a factor of its own, and nothing is rounded.
    fn factor(&self, raises: NetworkRaises) -> Ratio {
        if let Some(known) = &self.factors.borrow()[raises as usize] {
            return known.clone();
        }
        let fresh = shortened(self.multiplied(raises));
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
            return if raises == NetworkRaises::PartPrices { all.over(&self.gift(raises)) } else { all };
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
        all = others.into_iter().fold(all, |all, points| all.times(&share(points + ONE)));
        if raises == NetworkRaises::Production {
            for post in self.outposts() {
                all = all.times(&Ratio(self.grown_by(post), MILLION.into()));
            }
        }
        if self.rules.universes.is_some() { all.times(&self.gift(raises)) } else { all }
    }
    /// What a law gives with so many marks and hearts.
    // @spec ECO-UNI-017
    fn gives(&self, law: &LawRule) -> Ratio {
        let own = self.s.universes.iter().flat_map(|u| &u.laws).find(|o| o.item == law.item).map_or((0, 0), |o| (o.marks, o.hearts));
        // @spec ECO-DAWN-003, ECO-DAWN-007
        let young = self.sum(NetworkRaises::YoungLaws);
        let now = if young > 0 { self.rules.law(&law.item).map_or(0, |at| self.worlds.iter().filter(|w| w.line.0 == at || w.line.1 == at).count() as u64) * young } else { 0 };
        let (heart, times) = (share(law.heart.into()), u32::try_from(own.1).unwrap_or(u32::MAX));
        let gift = share(BigUint::from(law.bonus) * (own.0 + now) + ONE).times(&Ratio(heart.0.pow(times), heart.1.pow(times)));
        if self.rules.tall { gift.times(&self.factor(NetworkRaises::Laws)) } else { gift }
    }
    /// The gift of the law that raises this, or 1.
    // @spec ECO-UNI-018
    fn gift(&self, raises: NetworkRaises) -> Ratio {
        self.rules.universes.and_then(|u| u.laws.iter().find(|l| l.raises == raises)).map_or(Ratio::whole(1u32), |l| self.gives(l))
    }
    /// What the machine makes, with the gift for the time in which Overclock runs.
    fn driven(&self, base: Ratio, on: bool) -> Ratio {
        if on && self.rules.universes.is_some() { base.times(&self.factor(NetworkRaises::Boosted)) } else { base }
    }
    /// The factor of an outpost for production in millionths: a share of a share for each stage of the first layer, and equal
    /// shares after that.
    // @spec ECO-POST-009
    fn grown_by(&self, post: &Outpost) -> BigUint {
        let first = self.rules.outposts.map_or(0, |o| o.climbs.len() as u64 + 1);
        let (stages, share) = (post.climbed + 1, Ratio::whole(post.bonus).times(&self.factor(NetworkRaises::Outposts)).floor());
        let (early, late) = (stages.min(first) as u32, stages.saturating_sub(first));
        let whole = (&share + ONE).pow(early) * (share * late + ONE) * MILLION;
        whole / BigUint::from(ONE).pow(early + 1)
    }
    /// The seconds until the next climb of an outpost, or none if it has finished for now.
    // @spec ECO-POST-007, ECO-POST-008
    fn ahead(&self, post: &Outpost) -> Option<u64> {
        let o = self.rules.outposts?;
        let (climbed, first) = (post.climbed as usize, o.climbs.len());
        let need = o.climbs.get(climbed).copied().or_else(|| self.reached(&o.layers_from).then(|| o.layer[(climbed - first) % o.layer.len()]));
        need.map(|seconds| self.faster(seconds))
    }
    /// The seconds of a climb after what makes climbs faster.
    // @spec ECO-CLIMB-003
    fn faster(&self, seconds: u64) -> u64 {
        match self.sum(NetworkRaises::ClimbSpeed) {
            0 => seconds,
            more => (u128::from(seconds) * u128::from(ONE)).div_ceil(u128::from(ONE + more)) as u64,
        }
    }
    /// The outpost that a finished task would push now: the one of its companion, or the one furthest behind.
    // @spec ECO-POST-013
    fn pushed(&self, companion: Option<&String>) -> Option<usize> {
        let all = || self.outposts().iter().enumerate().filter(|(_, o)| self.ahead(o).is_some());
        let own = all().find(|(_, o)| companion == Some(&o.companion));
        own.or_else(|| all().min_by_key(|(_, o)| o.climbed)).map(|(i, _)| i)
    }
    /// The longest time until an outpost climbs, with the pushes of the tasks that run.
    // @spec ECO-POST-022
    fn soonest(&self, index: usize, work: &BigUint) -> Option<u64> {
        let post = &self.outposts()[index];
        let mut missing = self.ahead(post)?.saturating_sub(post.worked).max(1);
        let mut pushes: Vec<_> = self.tasks.iter().filter(|t| t.push.is_some() && self.pushed(t.companion.as_ref()) == Some(index))
            .filter_map(|t| Some((if t.done < t.size { until(&t.size, &t.done, (&t.least).max(work))? } else { 1 }, t.push?))).collect();
        pushes.sort_unstable();
        for (end, push) in pushes {
            if end >= missing {
                break;
            }
            missing = missing.saturating_sub(push).max(end);
        }
        Some(missing)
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
    /// What every part that counts contributes, in the order of the catalog, and by what all of it is still to be divided.
    // @spec ECO-LINK-001
    fn contributions(&self) -> (Vec<(NetworkPart, Ratio)>, BigUint) {
        let stronger = self.factor(NetworkRaises::Doublings);
        let parts: Vec<_> = self.rules.catalog.parts.iter().filter(|p| self.opened(p)).map(|p| (p, self.doubled(p.item))).collect();
        let most = parts.iter().map(|p| p.1).max().unwrap_or(0);
        let all = parts.into_iter().map(|(p, doubled)| {
            let whole = (self.count(p.item) * p.rate * stronger.0.pow(doubled) * stronger.1.pow(most - doubled)) << doubled;
            (p.item, Ratio::whole(whole).times(&self.factor(raised_by(p.item))))
        });
        (all.collect(), stronger.1.pow(most))
    }
    /// Production per second in milli-units before anything that concerns only Operations, Cycles, time away or Overclock.
    fn base(&self) -> Ratio {
        kept(&self.made.base, || self.summed())
    }
    fn summed(&self) -> Ratio {
        let (parts, under) = self.contributions();
        parts.iter().fold(Ratio::whole(0u32), |sum, part| sum.plus(&part.1)).times(&Ratio(&self.speed * 1000u32, under)).times(&self.factor(NetworkRaises::Production))
    }
    /// Milli-Operations or milli-Cycles per second, rounded down once.
    fn rate(&self, base: &Ratio, raises: NetworkRaises, bps: u64) -> BigUint {
        self.rules.capped(base.clone().times(&self.factor(raises)).times(&Ratio(bps.into(), ONE.into())).floor())
    }
    fn away_base(&self, base: &Ratio) -> Ratio {
        base.clone().times(&self.factor(NetworkRaises::Away))
    }
    /// Operations without Overclock and without what concerns time away. Tasks and Challenges are measured in it.
    fn normal(&self) -> BigUint {
        kept(&self.made.normal, || self.normal_of(&self.base()))
    }
    fn normal_of(&self, base: &Ratio) -> BigUint {
        self.rate(base, NetworkRaises::Operations, ONE)
    }
    // @spec ECO-TASK-005, ECO-CHAL-002
    fn pace(&mut self, away: bool) -> Pace {
        let first = away && self.rules.tall && self.s.away.as_ref().is_some_and(|a| a.used < FIRST);
        let burnt = self.burnt();
        if let Some(p) = self.pace.as_ref().filter(|p| p.away == away && p.first == first && p.burnt == burnt) {
            return p.clone();
        }
        let base = self.base();
        let on = self.s.boost.as_ref().filter(|b| self.s.tick < b.end_tick);
        let (ops, cycles) = on.map_or((ONE, ONE), |b| (b.ops_bps, b.cycles_bps));
        let mut shared = self.driven(if away { self.away_base(&base) } else { base.clone() }, on.is_some());
        if burnt > 0 {
            shared = shared.times(&share((ONE + burnt).into()));
        }
        // @spec ECO-BURN-004
        if first {
            shared = shared.times(&self.factor(NetworkRaises::FirstHour));
        }
        // @spec ECO-BURN-003
        let trial = self.normal() * on.map_or(1, |_| self.overclocked());
        let work = Ratio::whole(trial.clone()).times(&self.factor(NetworkRaises::TaskWork)).floor();
        let pace = Pace { away, first, burnt, operations: self.rate(&shared, NetworkRaises::Operations, ops), cycles: self.rate(&shared, NetworkRaises::Cycles, cycles), work, trial };
        self.pace = Some(pace.clone());
        pace
    }
    /// How often a second counts for tasks, Challenges and universes while Overclock runs.
    fn overclocked(&self) -> u64 {
        self.rules.catalog.tasks.overclock + self.sum(NetworkRaises::OverclockWork)
    }
    /// The points by which the running Overclock has grown until now.
    // @spec ECO-BURN-002
    fn burnt(&self) -> u64 {
        let Some(since) = self.s.boost.as_ref().filter(|b| self.s.tick < b.end_tick).and_then(|b| b.since) else { return 0 };
        BURNS.iter().filter(|&&after| self.s.tick - since >= after).count() as u64 * self.sum(NetworkRaises::Burn)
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
        let (all, _) = self.contributions();
        let sum = all.iter().fold(Ratio::whole(0u32), |sum, part| sum.plus(&part.1));
        // Every machine has a core, so the sum is never zero.
        let shares = all.into_iter().map(|(item, part)| Ok(NetworkShare { bps: small(part.times(&Ratio::whole(ONE)).over(&sum).floor())?, item })).collect::<Result<_, _>>()?;
        let base = self.base();
        let running = self.s.boost.as_ref().filter(|b| self.s.tick < b.end_tick);
        let on = running.map_or((ONE, ONE), |b| (b.ops_bps, b.cycles_bps));
        let burnt = self.burnt();
        let present = self.driven(base.clone(), running.is_some()).times(&share((ONE + burnt).into()));
        let rates = |base: &Ratio, bps: (u64, u64)| Rates { cycles_milli: self.rate(base, NetworkRaises::Cycles, bps.1).to_string(), operations_milli: self.rate(base, NetworkRaises::Operations, bps.0).to_string() };
        let millionths = |raises| small(self.factor(raises).times(&Ratio::whole(1_000_000u32)).floor());
        let growing = |item: &str, effects: &[NetworkEffect], own: Option<&[u64]>, skill: Option<&str>| {
            let bonuses = effects.iter().enumerate().map(|(i, e)| small(self.grown(e, own.map_or(e.bonus, |o| o[i]), skill)));
            Ok(Banked { bonuses: bonuses.collect::<Result<_, _>>()?, item: item.into() })
        };
        let grows = |effects: &[NetworkEffect]| effects.iter().any(|e| e.grows.is_some());
        let designs = self.rules.catalog.designs.iter().filter(|d| grows(&d.effects)).map(|d| growing(&d.item, &d.effects, self.s.designs.iter().find(|o| o.item == d.item).map(|o| &o.bonuses[..]), None));
        let skills = self.rules.skills.iter().map(|k| k.rule).filter(|k| grows(&k.effects)).map(|k| growing(&k.item, &k.effects, self.learned(&k.item).map(|o| &o.bonuses[..]), Some(&k.item)));
        let newcomer = self.average();
        let companions = self.rules.companions.map(|m| m.kinds.iter().enumerate().map(|(i, k)| {
            let lessons = self.mates().iter().find(|o| o.item == k.item).map_or(newcomer, |o| o.lessons);
            Ok(Banked { bonuses: self.given(i, lessons).into_iter().map(small).collect::<Result<_, _>>()?, item: k.item.clone() })
        }).collect::<Result<Vec<_>, Fault>>()).transpose()?;
        // @spec ECO-POST-021
        let work = if self.outposts().is_empty() { BigUint::ZERO } else { Ratio::whole(self.normal()).times(&self.factor(NetworkRaises::TaskWork)).floor() };
        let outposts = self.rules.outposts.map(|_| self.outposts().iter().enumerate().map(|(i, o)| {
            let leads = self.rules.companions.zip(self.rules.companion(&o.companion)).and_then(|(m, k)| m.kinds[k].leads.as_ref());
            Ok(OutpostOutput { climbed: o.climbed, factor: small(self.grown_by(o))?, item: o.item.clone(), points: leads.iter().copied().flatten().map(|e| small(led(e, o))).collect::<Result<_, _>>()?, seconds: self.soonest(i, &work) })
        }).collect::<Result<Vec<_>, Fault>>()).transpose()?;
        Ok(NetworksOutput {
            companions, outposts, universes: self.rules.universes.map(|u| self.sky(u, &base)), daily: self.today()?, pass: self.levels()?,
            burn: self.teaches(NetworkRaises::Burn).map(|_| burnt),
            away: AwayOutput { rates: rates(&self.away_base(&base), (ONE, ONE)), seconds: self.allowance()? },
            growing: designs.collect::<Result<_, _>>()?,
            growing_skills: skills.collect::<Result<_, _>>()?,
            labs: self.slots(NetworkRaises::Labs)?,
            overclock: self.overclock()?,
            part_prices: millionths(NetworkRaises::PartPrices)?,
            rates: rates(&present, on),
            research_time: millionths(NetworkRaises::ResearchTime)?,
            shares,
            tasks: TaskOutput { pay: millionths(NetworkRaises::TaskPay)?, slots: self.slots(NetworkRaises::TaskSlots)?, work: millionths(NetworkRaises::TaskWork)? },
        })
    }

    // MARK: Daily

    fn kind_of(&self, goal: &Wish) -> Option<DailyKind> {
        self.rules.daily.as_ref().map(|c| c.rule.kinds[goal.kind].item)
    }
    /// Adds to the goal of a kind, if today has one.
    // @spec ECO-DAY-010, ECO-DAY-011
    fn achieve(&mut self, kind: DailyKind, by: impl Into<BigUint>) {
        self.achieve_milli(kind, || by.into() * 1000u32);
    }
    fn achieve_milli(&mut self, kind: DailyKind, by: impl FnOnce() -> BigUint) {
        let (Some(d), Some(c)) = (&mut self.daily, &self.rules.daily) else { return };
        let Some(at) = d.goals.iter().position(|g| g.done < g.need && c.rule.kinds[g.kind].item == kind) else { return };
        let goal = &mut d.goals[at];
        goal.done += by();
        if goal.done >= goal.need {
            goal.done = goal.need.clone();
            d.earned.push(at);
        }
    }
    /// Pays a price, which can be what a goal asks for.
    fn spend(&mut self, price: &BigUint) {
        self.books.pay(price);
        self.achieve(DailyKind::Spend, price.clone());
    }
    /// Whether the machine can do so many of a kind from now on.
    // @spec ECO-DAY-008
    fn manages(&self, kind: DailyKind, count: u64) -> bool {
        let c = self.rules.catalog;
        let enough = |left: &mut dyn Iterator<Item = u64>| left.scan(0u64, |sum, n| { *sum = sum.saturating_add(n); Some(*sum) }).any(|sum| sum >= count);
        match kind {
            DailyKind::Parts | DailyKind::Overclocks | DailyKind::Spend | DailyKind::Operations | DailyKind::Tasks => true,
            DailyKind::Steps => (self.rules.ladder.len() as u64).saturating_sub(self.s.steps) >= count,
            DailyKind::Projects => enough(&mut (0..c.research.len()).filter(|&p| self.reached(&c.research[p].from)).map(|p| (self.last(p) + 1).saturating_sub(self.next(p).level))),
            DailyKind::Upgrades => enough(&mut (0..c.upgrades.len()).map(Item::Upgrade).chain((0..c.designs.len()).map(Item::Design)).filter(|&i| self.on_sale(i)).map(|i| match i {
                Item::Upgrade(u) => c.upgrades[u].limit.saturating_sub(self.upgraded(u)),
                _ => 1,
            })),
            DailyKind::Companions => !self.mates().is_empty(),
            DailyKind::Climbs => enough(&mut self.outposts().iter().filter(|o| self.ahead(o).is_some()).map(|o| match self.rules.outposts {
                Some(rule) if !self.reached(&rule.layers_from) => (rule.climbs.len() as u64).saturating_sub(o.climbed),
                _ => u64::MAX,
            })),
        }
    }
    /// The next kind in turn that is on offer, with its amount in the catalog.
    // @spec ECO-DAY-007, ECO-DAY-008
    fn turned(&self) -> Option<(usize, &'a DailyAmount)> {
        let (d, c) = (self.daily.as_ref()?, self.rules.daily.as_ref()?);
        let all = c.kinds.len();
        (d.next..d.next + all).map(|i| i % all).find_map(|kind| {
            let (from, until) = &c.kinds[kind];
            let at = from.iter().rposition(|&n| self.s.steps >= n)?;
            let (rule, amount) = (&c.rule.kinds[kind], &c.rule.kinds[kind].amounts[at]);
            let fits = until.is_none_or(|u| self.s.steps < u) && !d.goals.iter().any(|g| g.kind == kind) && self.manages(rule.item, amount.count.unwrap_or(0));
            fits.then_some((kind, amount))
        })
    }
    /// Takes the next kind in turn with the amount of this moment.
    // @spec ECO-DAY-009
    fn pick(&mut self) -> Result<Option<Wish>, Fault> {
        let Some((kind, amount)) = self.turned() else { return Ok(None) };
        let need = match (amount.count, amount.seconds) {
            (Some(count), _) => BigUint::from(count) * 1000u32,
            (None, seconds) => {
                let (seconds, all) = (seconds.unwrap_or(0), self.rules.daily.as_ref().map(|c| c.rule.kinds[kind].item));
                let worth = if all == Some(DailyKind::Spend) { self.worth_of(seconds)? } else { self.rules.capped(self.rate(&self.away_base(&self.base()), NetworkRaises::Operations, ONE) * seconds) };
                worth.max(BigUint::from(1u32))
            }
        };
        if let Some(d) = &mut self.daily {
            d.next = (kind + 1) % self.rules.catalog.daily.as_ref().map_or(1, |c| c.kinds.len());
        }
        Ok(Some(Wish { kind, need, done: BigUint::ZERO }))
    }
    /// Replaces the goals of the day before.
    // @spec ECO-DAY-006
    fn deal(&mut self) -> Result<(), Fault> {
        let goals = self.rules.daily.as_ref().map_or(0, |c| c.rule.goals);
        if let Some(d) = &mut self.daily {
            d.goals.clear();
        }
        for _ in 0..goals {
            let Some(goal) = self.pick()? else { break };
            if let Some(d) = &mut self.daily {
                d.goals.push(goal);
            }
        }
        Ok(())
    }
    /// So many times the Insights of the last step.
    fn stepped(&self, times: u64) -> u64 {
        (self.s.steps as usize).checked_sub(1).map_or(0, |i| self.rules.ladder[i].insights.saturating_mul(times))
    }
    /// What a prize of the catalog is worth now.
    // @spec ECO-DAY-013
    fn prize(&self, rule: &DailyPrize) -> Result<Prize, Fault> {
        let insights = rule.steps.map(|n| self.stepped(n));
        let cycles = rule.seconds.map(|n| self.worth_of(n)).transpose()?.map(|n| n.to_string());
        Ok(Prize { at: rule.at, cycles, insights })
    }
    /// Pays the goals that were just finished, in the order in which they stand, and lays their prizes ready.
    // @spec ECO-DAY-012, ECO-DAY-013
    fn reward(&mut self) -> Result<(), Fault> {
        let Some(c) = &self.rules.daily else { return Ok(()) };
        let mut earned = self.daily.as_mut().map(|d| std::mem::take(&mut d.earned)).unwrap_or_default();
        earned.sort_unstable();
        for at in earned {
            let pay = self.worth_of(c.rule.pays)?;
            self.books.cycles += &pay;
            self.books.check()?;
            let Some(d) = &mut self.daily else { break };
            (d.done, self.pace) = (tick(&[d.done, 1])?, None);
            let (done, kind) = (d.done, c.rule.kinds[d.goals[at].kind].item);
            let effect = self.note(&format!("daily.{}", self.s.tick), "goalFinished", counted(kind));
            (effect.cycles_milli, effect.level) = (Some(pay.to_string()), Some(done));
            if let Some(rule) = c.rule.prizes.iter().find(|p| p.at == done) {
                let prize = self.prize(rule)?;
                if let Some(d) = &mut self.daily {
                    d.prizes.push(prize);
                }
            }
            self.gain(PassKind::Goals, 1);
            if self.s.pass.as_ref().is_some_and(|p| p.goals.is_some()) {
                self.level_up(1)?;
            }
        }
        if self.earned > 0 || !self.opened {
            let earned = std::mem::take(&mut self.earned);
            self.level_up(earned)?;
        }
        Ok(())
    }
    /// Counts a deed for the season. Its XP fills the levels at the end of this moment.
    // @spec ECO-XP-003, ECO-XP-005, ECO-XP-006
    fn gain(&mut self, kind: PassKind, times: u64) {
        let Some((earning, p)) = self.rules.pass.as_ref().and_then(|p| p.earning.as_ref()).zip(self.s.pass.as_mut()) else { return };
        let Some(i) = earning.gains.iter().position(|g| g.item == kind) else { return };
        let Some(at) = earning.since[i].iter().rposition(|&n| self.s.steps >= n) else { return };
        let (rule, counts) = (&earning.gains[i], p.counts.get_or_insert_default());
        let before = counts.iter().position(|c| c.item == kind).map_or(0, |at| counts.remove(at).done);
        let (done, need) = (before.saturating_add(times), rule.amounts[at].count);
        self.earned = self.earned.saturating_add((done / need).saturating_mul(rule.xp));
        if done % need > 0 {
            counts.push(PassCount { done: done % need, item: kind });
            counts.sort_by_key(|c| c.item);
        }
    }
    /// Adds finished goals or XP to the season and lays the reward of every completed level ready.
    // @spec ECO-PASS-004, ECO-PASS-005, ECO-PASS-006, ECO-PASS-007, ECO-XP-004, ECO-XP-008
    fn level_up(&mut self, by: u64) -> Result<(), Fault> {
        let rules = self.rules;
        let (Some(path), Some(p)) = (&rules.pass, &mut self.s.pass) else { return Ok(()) };
        let track = path.track(&p.item)?;
        let Some(points) = (if path.earning.is_some() { p.xp.as_mut() } else { p.goals.as_mut() }) else { return Err(Fault::InvalidState) };
        let was = if self.opened { track.level(*points) } else { (0, 0) };
        *points = tick(&[*points, by])?;
        self.opened = path.open(self.s.steps);
        if !self.opened {
            return Ok(());
        }
        let (level, extra) = track.level(*points);
        let (item, number) = (p.item.clone(), p.number);
        for at in was.0 + was.1 + 1..=level + extra {
            let risen = at > was.0 && at <= level;
            if risen && track.medal == Some(at) {
                if let Some(p) = &mut self.s.pass {
                    p.medals.push(Medal { item: item.clone(), number });
                }
            } else {
                let pay = self.waits(track.pays(at))?;
                let Some(p) = &mut self.s.pass else { break };
                // @spec ECO-XP-011
                let waits = p.rewards.last_mut().filter(|r| path.earning.is_some() && r.at > track.ends.len() as u64 && r.cycles.is_some() == pay.cycles.is_some());
                match waits {
                    Some(r) => {
                        r.at = at;
                        if let (Some(old), Some(new)) = (&r.cycles, &pay.cycles) {
                            let sum = rules.amount(old)? + rules.amount(new)?;
                            r.cycles = Some(rules.top.clone().map_or(sum.clone(), |top| sum.min(top)).to_string());
                        }
                        if let (Some(old), Some(new)) = (r.insights, pay.insights) {
                            r.insights = Some(tick(&[old, new])?);
                        }
                    }
                    None => p.rewards.push(Prize { at, cycles: pay.cycles, insights: pay.insights }),
                }
            }
            if risen {
                self.note(&format!("daily.{}", self.s.tick), "passLevel", &item).level = Some(at);
            }
        }
        Ok(())
    }
    /// What a reward is worth now.
    fn waits(&self, rule: &PassReward) -> Result<PassPay, Fault> {
        Ok(PassPay { cycles: rule.seconds.map(|n| self.worth_of(n)).transpose()?.map(|n| n.to_string()), insights: rule.steps.map(|n| self.stepped(n)), seconds: rule.seconds, steps: rule.steps })
    }
    /// Pays every reward that waits.
    // @spec ECO-PASS-008, ECO-PASS-009
    fn collect(&mut self, id: &str) -> Result<(), Fault> {
        let Some(p) = &mut self.s.pass else { return Ok(()) };
        let (rewards, item) = (std::mem::take(&mut p.rewards), p.item.clone());
        rewards.into_iter().try_for_each(|r| self.pay_out(r, id, "passReward", &item))
    }
    /// Ends a week of the season, and the season if it was its last.
    // @spec ECO-PASS-009, ECO-PASS-010, ECO-PASS-011
    fn conclude(&mut self) -> Result<(), Fault> {
        let id = format!("daily.{}", self.s.tick);
        self.collect(&id)?;
        let rules = self.rules;
        let (Some(path), Some(p)) = (&rules.pass, &mut self.s.pass) else { return Ok(()) };
        let left = p.weeks.unwrap_or(1).saturating_sub(1);
        if left > 0 {
            p.weeks = Some(left);
            return Ok(());
        }
        let level = path.track(&p.item)?.level(p.xp.or(p.goals).unwrap_or(0)).0;
        p.played.push(p.item.clone());
        let next = path.next(&mut p.played);
        (p.number, p.goals, p.xp, p.weeks) = (tick(&[p.number, 1])?, p.goals.map(|_| 0), p.xp.map(|_| 0), Some(path.track(&next)?.rule.weeks));
        let over = std::mem::replace(&mut p.item, next);
        self.note(&id, "passEnded", &over).level = Some(level);
        Ok(())
    }
    /// What each kind of reward of the present season would pay, each once, in the order of the levels.
    // @spec ECO-PASS-013
    fn levels(&self) -> Result<Option<PassOutput>, Fault> {
        let (Some(path), Some(p)) = (&self.rules.pass, &self.s.pass) else { return Ok(None) };
        let track = path.track(&p.item)?.rule;
        let mut kinds: Vec<&PassReward> = vec![];
        for l in track.levels.iter().chain([&track.extra]).filter(|l| l.free.medal.is_none()) {
            if !kinds.iter().any(|k| (k.seconds, k.steps) == (l.free.seconds, l.free.steps)) {
                kinds.push(&l.free);
            }
        }
        Ok(Some(PassOutput { pays: kinds.into_iter().map(|k| self.waits(k)).collect::<Result<_, _>>()? }))
    }
    fn pay_out(&mut self, prize: Prize, id: &str, kind: &str, target: &str) -> Result<(), Fault> {
        if let Some(cycles) = &prize.cycles {
            self.books.cycles += self.rules.amount(cycles)?;
            self.books.check()?;
        }
        self.s.insights = tick(&[self.s.insights, prize.insights.unwrap_or(0)])?;
        let effect = self.note(id, kind, target);
        (effect.cycles_milli, effect.insights, effect.level) = (prize.cycles, prize.insights, Some(prize.at));
        Ok(())
    }
    /// Begins a day, and a week if it is the first of one.
    // @spec ECO-DAY-006, ECO-DAY-015
    fn turn(&mut self) -> Result<(), Fault> {
        if let Some(d) = self.daily.as_mut().filter(|d| d.shift.is_some_and(|shift| (self.s.tick + shift) % WEEK == 0)) {
            d.done = 0;
            for prize in std::mem::take(&mut d.prizes) {
                self.pay_out(prize, &format!("daily.{}", self.s.tick), "prize", "daily")?;
            }
            self.conclude()?;
        }
        self.deal()
    }
    // @spec ECO-DAY-018
    fn today(&self) -> Result<Option<DailyOutput>, Fault> {
        self.rules.daily.as_ref().map(|c| Ok(DailyOutput { pays: self.worth_of(c.rule.pays)?.to_string(), prizes: c.rule.prizes.iter().map(|p| self.prize(p)).collect::<Result<_, _>>()? })).transpose()
    }

    // MARK: Universes

    fn universes(&self) -> Option<&Universes> {
        self.s.universes.as_ref()
    }
    /// How many universes can run at once.
    fn places(&self) -> usize {
        let open = self.rules.worlds.iter().filter(|&&steps| steps <= self.s.steps).count();
        // @spec ECO-DAWN-004
        if open > 0 { open + self.sum(NetworkRaises::WorldPlaces) as usize } else { 0 }
    }
    /// The lines of a star that are lit or whose universe runs.
    fn taken(&self, star: &OpenStar) -> Vec<Line> {
        let mut all: Vec<_> = star.lit.iter().filter_map(|l| self.rules.line(l)).collect();
        all.extend(self.worlds.iter().filter(|w| w.star == star.star).map(|w| w.line).filter(|l| !star.lit.iter().any(|lit| self.rules.line(lit) == Some(*l))));
        all
    }
    /// The star in which the next universe begins, with its taken lines and how many began there. The last value says whether
    /// it has a free line.
    // @spec ECO-UNI-007
    fn aim(&self) -> Option<(u64, Vec<Line>, u64, bool)> {
        let u = self.universes()?;
        if self.places() == 0 {
            return None;
        }
        let free = |taken: &[Line]| (0..LAWS).any(|a| (a + 1..LAWS).any(|b| self.grants(a) && self.grants(b) && !taken.contains(&(a, b))));
        for star in &u.stars {
            let taken = self.taken(star);
            if free(&taken) {
                return Some((star.star, taken, star.begun, true));
            }
            if taken.len() < LINES {
                return Some((star.star, taken, star.begun, false));
            }
        }
        Some((u.full + u.stars.len() as u64 + 1, vec![], 0, true))
    }
    /// Whether a law is open.
    fn grants(&self, law: usize) -> bool {
        self.rules.laws[law] <= self.s.steps
    }
    /// The next universe: what the player chose if it still can be, or the proposal.
    // @spec ECO-UNI-005, ECO-UNI-006, ECO-UNI-008
    fn coming(&self) -> Option<Coming> {
        let (u, (star, taken, before, dark)) = (self.universes()?, self.aim()?);
        let size = self.rules.amount_for(star, before)?;
        if !dark {
            let lit = &u.stars.iter().find(|s| s.star == star)?.lit;
            let line = self.rules.line(lit.get((before as usize).checked_sub(taken.len())? % lit.len().max(1))?)?;
            return Some(Coming { line, star, size });
        }
        let free = |a: usize, b: usize| a != b && self.grants(a) && self.grants(b) && !taken.contains(&(a.min(b), a.max(b)));
        let chosen = u.next.as_ref().and_then(|n| self.rules.line(n)).filter(|&(a, b)| free(a, b));
        let line = match chosen {
            Some(line) => line,
            None => {
                let heart = u.heart.as_ref().filter(|_| star > 1).and_then(|h| self.rules.law(h));
                // Of several with the same number the last one of a reversed list is the first in the catalog.
                let law = (0..LAWS).rev().filter(|&a| (0..LAWS).any(|b| free(a, b))).max_by_key(|&a| (heart == Some(a), taken.iter().filter(|l| l.0 == a || l.1 == a).count()))?;
                let other = (0..LAWS).find(|&b| free(law, b))?;
                (law.min(other), law.max(other))
            }
        };
        Some(Coming { line, star, size })
    }
    /// Whether a universe can begin now.
    fn dawns(&self) -> bool {
        self.universes().is_some_and(|u| u.begun > 0 || u.next.is_some()) && self.worlds.len() < self.places() && self.coming().is_some()
    }
    /// Begins a universe in every free place.
    // @spec ECO-UNI-001, ECO-UNI-004, ECO-UNI-021
    fn begin(&mut self) -> Result<(), Fault> {
        while self.dawns() && let Some(Coming { line, star, size }) = self.coming() {
            let rules = self.rules;
            let Some(u) = &mut self.s.universes else { return Err(Fault::InvalidState) };
            u.begun = tick(&[u.begun, 1])?;
            // A choice is for one universe only.
            u.next = None;
            match u.stars.iter_mut().find(|s| s.star == star) {
                Some(s) => s.begun = tick(&[s.begun, 1])?,
                None => u.stars.push(OpenStar { begun: 1, lit: vec![], star }),
            }
            let number = u.begun;
            // @spec ECO-DAWN-001
            let done = &size * self.sum(NetworkRaises::Dawn) / ONE;
            self.worlds.push(World { line, number, star, size, done });
            if rules.tall {
                self.refresh();
            }
            let effect = self.note(&format!("universe.{number}"), "universeStarted", "universe");
            (effect.laws, effect.level) = (Some(rules.named(line)), Some(number));
        }
        Ok(())
    }
    /// Ends every universe that has what it needs, first begun first.
    // @spec ECO-UNI-012, ECO-UNI-013, ECO-UNI-014, ECO-UNI-015
    fn complete(&mut self) -> Result<(), Fault> {
        let Some(rule) = self.rules.universes else { return Ok(()) };
        while let Some(at) = self.worlds.iter().position(|w| w.done >= w.size) {
            let (World { line, number, star, .. }, rules) = (self.worlds.remove(at), self.rules);
            self.hasten(if star == 1 { rule.gains.first } else { rule.gains.later });
            let Some(u) = &mut self.s.universes else { return Err(Fault::InvalidState) };
            u.done = tick(&[u.done, 1])?;
            let i = u.stars.iter().position(|s| s.star == star).ok_or(Fault::InvalidState)?;
            let (names, mut filled) = (rules.named(line), vec![]);
            if !u.stars[i].lit.contains(&names) {
                u.stars[i].lit.push(names.clone());
                for law in &names {
                    let full = u.stars[i].lit.iter().filter(|l| l.contains(law)).count() == OWN_LINES;
                    let marks = if full { 1 + OWN_LINES as u64 } else { 1 };
                    u.own(law).marks += marks;
                    if full {
                        filled.push(law.clone());
                    }
                }
                u.laws.sort_by_key(|l| rules.law(&l.item));
            }
            let lines = u.stars[i].lit.len();
            let last = lines == LINES;
            if last {
                u.stars.remove(i);
                u.full += 1;
                self.hasten(rule.gains.full);
                (self.s.rebuild, self.s.exchange, self.s.leader_change) = (true, Some(true), Some(true));
            }
            self.mark(self.sum(NetworkRaises::WeakLaw));
            self.refresh();
            let effect = self.note(&format!("universe.{number}"), "universeFinished", "universe");
            (effect.laws, effect.level) = (Some(names), Some(lines as u64));
            self.gain(PassKind::Universes, 1);
            for law in filled {
                self.note(&format!("star.{star}"), "lawFilled", &law);
            }
            if last {
                self.note(&format!("star.{star}"), "starFilled", "star").level = Some(star);
                self.gain(PassKind::Stars, 1);
            }
            // @spec ECO-PAY-002
            if let Some(pays) = &rule.insights {
                for (source, target, insights) in [(format!("universe.{number}"), "universe", pays.each), (format!("star.{star}"), "star", pays.full)].into_iter().take(if last { 2 } else { 1 }) {
                    self.s.insights = tick(&[self.s.insights, insights])?;
                    if let Some(paid) = &mut self.s.paid_insights {
                        paid.universes = tick(&[paid.universes, insights])?;
                    }
                    self.note(&source, "insights", target).insights = Some(insights);
                }
            }
        }
        Ok(())
    }
    /// Gives so many marks, one by one, to the open law that has the fewest at that moment.
    // @spec ECO-DAWN-005, ECO-DAWN-006
    fn mark(&mut self, mut marks: u64) {
        let (rules, open): (_, Vec<_>) = (self.rules, (0..LAWS).filter(|&a| self.grants(a)).collect());
        let (Some(rule), Some(u)) = (rules.universes, &mut self.s.universes) else { return };
        if open.is_empty() {
            return;
        }
        while marks > 0 {
            let have = |u: &Universes, law: usize| u.laws.iter().find(|l| l.item == rule.laws[law].item).map_or(0, |l| l.marks);
            let least = open.iter().map(|&a| have(u, a)).min().unwrap_or(0);
            let lowest: Vec<_> = open.iter().copied().filter(|&a| have(u, a) == least).collect();
            let (next, count) = (open.iter().map(|&a| have(u, a)).filter(|&n| n > least).min(), lowest.len() as u64);
            // Whole rounds are given at once.
            let rounds = (marks / count).min(next.map_or(u64::MAX, |n| n - least));
            for (i, &law) in lowest.iter().enumerate() {
                let more = if rounds > 0 { rounds } else { u64::from((i as u64) < marks) };
                if more > 0 {
                    u.own(&rule.laws[law].item).marks += more;
                }
            }
            marks -= if rounds > 0 { rounds * count } else { marks };
        }
        u.laws.sort_by_key(|l| rules.law(&l.item));
    }
    /// What a quote says about universes.
    // @spec ECO-UNI-023
    fn sky(&self, rule: &UniverseRules, base: &Ratio) -> UniversesOutput {
        let work = self.normal_of(base);
        UniversesOutput {
            gifts: rule.laws.iter().map(|l| Gift { factor: self.gives(l).times(&Ratio::whole(MILLION)).floor().to_string(), item: l.item.clone() }).collect(),
            next: self.coming().map(|c| UniverseAhead { laws: self.rules.named(c.line), number: self.universes().map_or(0, |u| u.begun) + 1, size: c.size.to_string(), star: c.star }),
            places: self.places() as u64,
            running: self.worlds.iter().map(|w| UniverseNow { done: w.done.to_string(), laws: self.rules.named(w.line), number: w.number, seconds: until(&w.size, &w.done, &work).filter(|&n| n <= MAX_INTEGER), size: w.size.to_string(), star: w.star }).collect(),
        }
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
    /// The sum of the squares below the count of a part. It is asked for again and again while the count stays.
    fn beneath(&self, part: usize) -> BigUint {
        let own = self.count(self.rules.catalog.parts[part].item);
        if let Some((of, sum)) = &self.squared.borrow()[part] && of == own {
            return sum.clone();
        }
        let sum = squares(own);
        self.squared.borrow_mut()[part] = Some((own.clone(), sum.clone()));
        sum
    }
    fn part_cost(&self, part: usize, levels: &BigUint, discount: &Ratio) -> BigUint {
        let own = self.count(self.rules.catalog.parts[part].item);
        Ratio((squares(&(own + levels)) - self.beneath(part)) * &self.rules.parts[part] * &self.price_level * &discount.0, discount.1.clone()).ceil()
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
    /// The price of the next level of an upgrade. It is asked for after every level that an order buys.
    fn step(&self, upgrade: usize) -> BigUint {
        let (own, rule) = (self.upgraded(upgrade), &self.rules.catalog.upgrades[upgrade]);
        let asked = &mut self.asked.borrow_mut()[upgrade];
        let (level, over, under) = match asked.take() {
            // One level more is one multiplication more.
            Some((level, over, under)) if level == own => (level, over, under),
            Some((level, over, under)) if level + 1 == own => (own, over * rule.growth, under * 10u32),
            _ => (own, &self.rules.upgrades[upgrade] * BigUint::from(rule.growth).pow(own as u32), BigUint::from(10u32).pow(own as u32)),
        };
        let price = &over / &under * &self.price_level;
        *asked = Some((level, over, under));
        price
    }
    /// The whole Cycles that the machine holds.
    fn balance(&self) -> BigUint {
        &self.books.cycles / 1000u32
    }
    /// How many further levels an amount pays for. For a part this takes one step.
    // @spec ECO-COUNT-004
    fn most(&self, item: Item, money: &BigUint) -> BigUint {
        let (own, limit) = (self.level(item), self.limit(item));
        let room = if own < limit { limit - &own } else { BigUint::ZERO };
        let part = match item {
            Item::Upgrade(i) => {
                let mut total = BigUint::ZERO;
                return self.steps(i).take(usize::try_from(&room).unwrap_or(0)).take_while(|price| { total += price; total <= *money }).count().into();
            }
            Item::Design(_) => return if room != BigUint::ZERO && self.cost(item, &room) <= *money { room } else { BigUint::ZERO },
            Item::Part(i) => i,
        };
        // The parts up to a level cost the sum of squares below it, which is almost a third of its cube. So a root finds the last
        // level that the money pays for, or one just beside it.
        let discount = self.factor(NetworkRaises::PartPrices);
        let each = &self.rules.parts[part] * &self.price_level * &discount.0;
        if each == BigUint::ZERO {
            return room;
        }
        let sum = self.beneath(part) + money * &discount.1 / each;
        let mut level = root(&(&sum * 3u32));
        let mut square = &level * &level;
        let mut below = (&level * (&square * 2u32 + 1u32) - &square * 3u32) / 6u32;
        while level > own && below > sum {
            level -= 1u32;
            square = &level * &level;
            below -= &square;
        }
        loop {
            below += square;
            if below > sum {
                break;
            }
            level += 1u32;
            square = &level * &level;
        }
        if level > own { (level - own).min(room) } else { BigUint::ZERO }
    }
    /// The last level of a project.
    // @spec ECO-FREE-004
    fn last(&self, project: usize) -> u64 {
        let limit = self.rules.catalog.research[project].limit;
        if limit < ENDLESS { limit + self.sum(NetworkRaises::ProjectLevels) } else { limit }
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
    /// What learning a skill costs now: its first level, or the next one.
    // @spec ECO-TREE-004
    fn asks(&self, skill: usize) -> u64 {
        let rule = self.rules.skills[skill].rule;
        dearer(rule, self.learned(&rule.item).and_then(|k| k.level).unwrap_or(0), skill >= self.rules.planted)
    }
    /// Why a perk has no further level now. A skill of the tree never has such a reason.
    // @spec ECO-PERK-004, ECO-PERK-005
    fn held_back(&self, skill: usize) -> Option<&'static str> {
        let (rules, own) = (self.rules, &self.rules.skills[skill]);
        let perks = rules.catalog.perks.as_ref().filter(|_| skill >= rules.planted)?;
        let level = self.learned(&own.rule.item).and_then(|k| k.level).unwrap_or(0);
        if own.rule.most.is_some_and(|most| level >= most) {
            return Some("maxLevel");
        }
        let stage = |step: u64| rules.ladder[..(step as usize).min(rules.ladder.len())].iter().filter(|r| r.number == 1).count() as u64;
        let open = (stage(self.s.steps) + 1).saturating_sub(stage(own.from)).saturating_mul(perks.each);
        (self.s.steps < rules.free && level >= open).then_some("locked")
    }
    /// The Insights that pairs and outposts do not hold. A rebuild can use all of them.
    // @spec ECO-PAIR-007, ECO-POST-018
    fn unpaired(&self) -> u64 {
        self.holds().iter().map(|k| k.cost).chain(self.outposts().iter().map(|o| o.cost)).fold(self.s.insights, |left, cost| left.saturating_sub(cost))
    }
    /// The Insights that no learned skill, pair or outpost holds.
    fn spendable(&self) -> u64 {
        self.s.skills.iter().fold(self.unpaired(), |left, k| left.saturating_sub(k.cost))
    }
    /// The result that a pair has.
    fn paired(&self, pair: usize) -> Option<usize> {
        self.holds().iter().filter_map(|k| self.rules.result(&k.item)).find(|&(i, _)| i == pair).map(|(_, j)| j)
    }
    /// What a result costs now. An exchange costs nothing.
    fn joining(&self, (pair, result): Result2, held: Option<usize>) -> u64 {
        if held.is_some() { 0 } else { self.rules.companions.map_or(0, |m| m.pairs[pair].results[result].cost) }
    }
    fn present(&self, companion: usize) -> bool {
        self.rules.companions.is_some_and(|m| self.mates().iter().any(|o| o.item == m.kinds[companion].item))
    }
    /// The lessons that a newcomer brings.
    fn average(&self) -> u64 {
        let all = self.mates();
        (all.iter().map(|m| u128::from(m.lessons)).sum::<u128>() / all.len().max(1) as u128) as u64
    }
    /// Whether the places allow a skill next to those named, and the machine has something for it to act on.
    // @spec ECO-PATH-001, ECO-PATH-003, ECO-PATH-004, ECO-PATH-005, ECO-PATH-006, ECO-TREE-001, ECO-TREE-002, ECO-TREE-003, ECO-TREE-009
    fn learnable(&self, skill: usize, named: impl Fn(usize) -> bool) -> bool {
        let (c, all, own) = (self.rules.catalog, &self.rules.skills, &self.rules.skills[skill]);
        let near = |depth: usize| all.iter().enumerate().any(|(i, k)| k.branch == own.branch && k.depth == depth && i != skill && named(i));
        let gate = |step: &String| self.rules.ladder.iter().take(self.s.steps as usize).any(|r| format!("{}.{}", r.stage, r.number) == *step);
        if self.s.insights == 0 || !c.tree.get(own.branch).and_then(|b| b.from.as_ref()).is_none_or(gate) || own.from > self.s.steps || own.openers.iter().any(|&depth| !near(depth)) || near(own.depth) {
            return false;
        }
        own.rule.effects.iter().any(|e| match e.raises {
            NetworkRaises::Doublings => c.parts.iter().any(|p| self.opened(p) && self.doubled(p.item) > 0),
            NetworkRaises::Projects => c.research.iter().any(|p| !matches!(p.raises, Effects::PartPrices | Effects::ResearchTime) && self.s.research.iter().any(|r| r.feature == p.feature && r.level > 0)),
            NetworkRaises::Levels => c.upgrades.iter().any(|u| !matches!(u.raises, NetworkRaises::PartPrices | NetworkRaises::ResearchTime | NetworkRaises::AwaySeconds | NetworkRaises::OverclockSeconds) && self.s.upgrades.iter().any(|o| o.item == u.item && o.level > 0)),
            NetworkRaises::Supply | NetworkRaises::Link => c.parts.iter().any(|p| raised_by(p.item) == e.raises && self.opened(p)),
            raises if is_task(raises) => self.reached(&c.tasks.from),
            NetworkRaises::HeadStart => !self.outposts().is_empty(),
            NetworkRaises::BothResults => !self.holds().is_empty(),
            NetworkRaises::YoungLaws => self.universes().is_some_and(|u| u.begun > 0),
            _ => true,
        })
    }
    /// Whether these are the learned skills, with any choice turned to its other side.
    fn swaps(&self, skills: &[usize]) -> bool {
        let all = &self.rules.skills;
        let same = |a: usize, b: usize| a == b || all[a].choice && all[b].choice && all[a].branch == all[b].branch && all[a].depth == all[b].depth;
        let own: Vec<_> = self.known.iter().flatten().copied().collect();
        own.len() == skills.len() && own.iter().all(|&a| skills.iter().filter(|&&b| same(a, b)).count() == 1)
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
    /// A kind that is chosen for the next free slot counts as running, unless the player looks. The task of a companion is
    /// never on offer.
    // @spec ECO-TASK-011, ECO-QUEUE-004, ECO-QUEUE-008, ECO-QUEUE-011
    fn offers(&self, looking: bool) -> Vec<usize> {
        let c = &self.rules.catalog.tasks;
        if !self.reached(&c.from) {
            return vec![];
        }
        c.lengths.iter().filter_map(|l| (0..c.kinds.len()).filter(|&k| c.kinds[k].length == l.length && c.kinds[k].by.is_none() && c.kinds[k].from.as_ref().is_none_or(|f| self.reached(f)) && !self.tasks.iter().any(|t| t.kind == k) && (looking || self.s.tasks.next.as_ref().is_none_or(|n| n.item != c.kinds[k].item))).min_by_key(|&k| self.finished(k))).collect()
    }
    /// The companion that each of these offers trains, by its place among those that are there. All differ if there are enough.
    // @spec ECO-LESSON-004
    fn faces(&self, offers: &[usize]) -> Vec<usize> {
        let (all, mut faces) = (self.mates().len(), vec![]);
        for &kind in offers.iter().filter(|_| all > 0) {
            let mut face = ((kind as u64 + self.finished(kind)) % all as u64) as usize;
            while faces.len() < all && faces.contains(&face) {
                face = (face + 1) % all;
            }
            faces.push(face);
        }
        faces
    }
    /// Whom a kind on offer trains if nobody is named.
    fn face(&self, kind: usize) -> Option<String> {
        let offers = self.offers(true);
        let face = *self.faces(&offers).get(offers.iter().position(|&k| k == kind)?)?;
        Some(self.mates()[face].item.clone())
    }
    /// Whom a chosen task trains. Automatic tasks stay with somebody whom the player named.
    fn trainee(&mut self, kind: usize, named: Option<usize>) -> Option<String> {
        let named = named.and_then(|i| self.rules.companions.map(|m| m.kinds[i].item.clone()));
        if named.is_some() {
            self.s.tasks.favorite.clone_from(&named);
        }
        named.or_else(|| self.face(kind))
    }
    /// Whether a slot is free for a task that is not the own one of a companion.
    fn slot(&self) -> Result<bool, Fault> {
        let busy = self.tasks.iter().filter(|t| self.rules.catalog.tasks.kinds[t.kind].by.is_none()).count() as u64;
        Ok(busy < self.slots(NetworkRaises::TaskSlots)?)
    }
    /// A task as it would start now.
    // @spec ECO-TASK-001, ECO-TASK-002, ECO-TASK-003, ECO-TASK-004
    fn offer(&self, kind: usize) -> Result<Offer, Fault> {
        let c = &self.rules.catalog.tasks;
        // The catalog has a length for every kind.
        let length = c.lengths.iter().find(|l| l.length == c.kinds[kind].length).ok_or(Fault::Malformed)?;
        let size = self.rules.capped(self.normal() * length.seconds);
        let pay = if c.kinds[kind].pays == Pays::LabTime {
            BigUint::from(length.seconds) * 1000u32 * length.lab_bps / ONE
        } else {
            self.alone()?.times(&Ratio(BigUint::from(length.seconds) * length.cycles_bps, ONE.into())).floor()
        };
        Ok(Offer { seconds: length.seconds, size, pay: self.rules.capped(pay) })
    }
    /// The milli-Cycles that the machine makes alone in a second, with the average of automatic Overclock.
    fn alone(&self) -> Result<Ratio, Fault> {
        let alone = Ratio::whole(kept(&self.made.away, || self.rate(&self.away_base(&self.base()), NetworkRaises::Cycles, ONE)));
        // Without a skill that starts Overclock by itself nothing is added. An Overclock never covers more than its interval.
        let Some(every) = self.interval(NetworkRaises::AutoOverclock)? else { return Ok(alone) };
        let on = self.overclock()?;
        let covered = on.seconds.min(every);
        // @spec ECO-UNI-019
        let strength = self.driven(Ratio(on.cycles_bps.into(), ONE.into()), true);
        let Ratio(over, under) = match self.sum(NetworkRaises::Burn) {
            0 => strength,
            burn => {
                let grown = BURNS.iter().map(|&after| covered.saturating_sub(after)).sum::<u64>() * burn;
                strength.times(&Ratio((covered * ONE + grown).into(), (covered * ONE).max(1).into()))
            }
        };
        let more = if over > under { over - &under } else { BigUint::ZERO };
        Ok(alone.clone().plus(&alone.times(&Ratio(more * covered, under * every))))
    }
    /// What the first gift of this evaluation paid, in milli-Cycles.
    fn first_gift(&self) -> Option<String> {
        self.books.effects.iter().find(|e| e.kind == "gift").and_then(|e| e.cycles_milli.clone())
    }
    /// A gift of so many seconds, in milli-Cycles.
    // @spec ECO-GIFT-001
    fn worth_of(&self, seconds: u64) -> Result<BigUint, Fault> {
        Ok(self.rules.capped(self.alone()?.times(&Ratio::whole(seconds)).floor()))
    }
    /// Pays so many gifts of a skill, if it is learned.
    // @spec ECO-GIFT-002
    fn give(&mut self, raises: NetworkRaises, id: &str, times: u64) -> Result<(), Fault> {
        let Some(skill) = self.teaches(raises).filter(|_| times > 0) else { return Ok(()) };
        let pay = self.rules.capped(self.worth_of(self.sum(raises))? * times);
        self.books.cycles += &pay;
        self.books.check()?;
        let effect = self.note(id, "gift", skill);
        (effect.cycles_milli, effect.level) = (Some(pay.to_string()), Some(times));
        Ok(())
    }
    /// What a task pays with the bonuses of this moment, in thousandths. Lab time comes in whole seconds.
    // @spec ECO-TASK-008
    fn paid(&self, kind: usize, pay: &BigUint, chosen: bool) -> BigUint {
        let mut all = Ratio::whole(pay.clone()).times(&self.factor(NetworkRaises::TaskPay));
        // @spec ECO-STAMP-003
        if chosen {
            all = all.times(&share((ONE + self.sum(NetworkRaises::ChosenPay)).into()));
        }
        // @spec ECO-QUEUE-009
        if self.rules.catalog.tasks.kinds[kind].by.is_some() {
            all = all.times(&self.factor(NetworkRaises::OwnTask));
        }
        match self.rules.catalog.tasks.kinds[kind].pays {
            Pays::Cycles => all.floor(),
            Pays::LabTime => all.floor() / 1000u32 * 1000u32,
        }
    }
    /// The seconds that a task takes at most if it starts now, without an Overclock.
    // @spec ECO-POST-012
    fn lasts(&self, size: &BigUint, length: u64) -> u64 {
        let work = Ratio::whole(self.normal()).times(&self.factor(NetworkRaises::TaskWork)).floor();
        // A machine has a core, so a second is always worth something.
        until(size, &BigUint::ZERO, &work).map_or(length, |s| s.min(length))
    }
    fn start_task(&mut self, kind: usize, id: String, companion: Option<String>, chosen: bool) -> Result<(), Fault> {
        let Offer { seconds, size, pay } = self.offer(kind)?;
        let push = self.rules.outposts.filter(|_| !self.outposts().is_empty()).map(|o| (u128::from(self.lasts(&size, seconds)) * u128::from(o.push_bps)).div_ceil(u128::from(ONE)) as u64);
        self.note(&id, "taskStarted", &self.rules.catalog.tasks.kinds[kind].item).companion = companion.clone();
        self.tasks.push(Work { kind, start_id: id, seconds, least: least(&size, seconds), size, done: BigUint::ZERO, pay, companion, push, chosen: chosen && self.rules.tall });
        Ok(())
    }
    /// Gives lessons to a companion, which can bring it to a higher level.
    // @spec ECO-LESSON-001, ECO-LESSON-003
    fn teach(&mut self, id: &str, companion: &str, lessons: u64) -> Result<(), Fault> {
        let Some(own) = self.s.companions.iter_mut().flatten().find(|m| m.item == companion) else { return Ok(()) };
        let before = own.lessons;
        own.lessons = tick(&[before, lessons])?;
        let (old, new) = (self.level_at(before), self.level_at(before + lessons));
        if new > old {
            self.refresh();
            self.note(id, "companionLevel", companion).level = Some(new);
            self.achieve(DailyKind::Companions, new - old);
        }
        Ok(())
    }
    /// Pays tasks whose work is done, first started first. True if a Challenge ended.
    // @spec ECO-TASK-007, ECO-TASK-009, ECO-TASK-014, ECO-CHAL-003, ECO-CHAL-004, ECO-CHAL-009
    fn settle(&mut self) -> Result<bool, Fault> {
        let c = self.rules.catalog;
        while let Some(i) = self.tasks.iter().position(|t| t.done >= t.size) {
            let t = self.tasks.remove(i);
            self.achieve(DailyKind::Tasks, 1u32);
            self.gain(PassKind::Tasks, 1);
            let (kind, mut pay) = (&c.tasks.kinds[t.kind], self.paid(t.kind, &t.pay, t.chosen));
            // @spec ECO-STAMP-001
            let round = self.sum(NetworkRaises::StampPay);
            if round > 0 && kind.by.is_none() && (self.stamps() + 1) % round == 0 {
                pay *= 2u32;
            }
            let lessons = t.companion.as_ref().and_then(|_| self.lessons(t.kind));
            let effect = if kind.pays == Pays::Cycles {
                self.books.cycles += &pay;
                self.books.check()?;
                let effect = self.note(&t.start_id, "taskFinished", &kind.item);
                effect.cycles_milli = Some(pay.to_string());
                effect
            } else {
                let seconds = self.lab(pay / 1000u32)?;
                let effect = self.note(&t.start_id, "taskFinished", &kind.item);
                effect.lab_seconds = Some(seconds);
                effect
            };
            (effect.companion, effect.lessons, effect.push) = (t.companion.clone(), lessons, t.push);
            if let Some(push) = t.push {
                let to = self.pushed(t.companion.as_ref());
                if let (Some(i), Some(all)) = (to, &mut self.s.outposts) {
                    all[i].worked = tick(&[all[i].worked, push])?;
                    let item = all[i].item.clone();
                    if let Some(effect) = self.books.effects.last_mut() {
                        effect.outpost = Some(item);
                    }
                } else {
                    self.spare(push)?;
                }
            }
            if let (Some(companion), Some(lessons)) = (&t.companion, lessons) {
                self.teach(&t.start_id, companion, lessons)?;
                // @spec ECO-STAMP-004
                if self.sum(NetworkRaises::AlsoTrains) > 0 && let Some(behind) = self.behind() {
                    let effect = self.note(&t.start_id, "lessons", &behind);
                    effect.lessons = Some(lessons);
                    self.teach(&t.start_id, &behind, lessons)?;
                }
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
            self.moved(NetworkGrower::Tasks, self.s.tasks.finished.iter().map(|f| f.count).fold(0, u64::saturating_add));
        }
        let Some(t) = self.trial.take_if(|t| t.done >= t.goal) else { return Ok(false) };
        self.note(&t.item, "challengeFinished", &t.item);
        self.gain(PassKind::Challenges, 1);
        self.s.challenges_done.push(t.item);
        self.moved(NetworkGrower::Challenges, self.s.challenges_done.len() as u64);
        Ok(true)
    }
    /// How many tasks were done that do not belong to a companion.
    fn stamps(&self) -> u64 {
        let c = &self.rules.catalog.tasks;
        self.s.tasks.finished.iter().filter(|f| self.rules.kind(&f.item).is_some_and(|k| c.kinds[k].by.is_none())).map(|f| f.count).fold(0, u64::saturating_add)
    }
    /// What a companion learns from a kind of task.
    // @spec ECO-STAMP-006
    fn lessons(&self, kind: usize) -> Option<u64> {
        let c = &self.rules.catalog.tasks;
        let lessons = c.lengths.iter().find(|l| l.length == c.kinds[kind].length)?.lessons?;
        Some(lessons.saturating_mul(ONE + self.sum(NetworkRaises::Lessons)) / ONE)
    }
    /// The companion with the fewest lessons, the first of several.
    fn behind(&self) -> Option<String> {
        self.mates().iter().min_by_key(|m| m.lessons).map(|m| m.item.clone())
    }
    /// Keeps growth that no outpost can use now.
    fn spare(&mut self, seconds: u64) -> Result<(), Fault> {
        self.s.spare_seconds = Some(tick(&[self.s.spare_seconds.unwrap_or(0), seconds])?);
        Ok(())
    }
    /// The seconds of growth that a paid second is worth.
    // @spec ECO-POST-005, ECO-CLIMB-004
    fn growth(&self) -> u64 {
        let on = self.s.boost.as_ref().is_some_and(|b| self.s.tick < b.end_tick);
        if on && self.rules.outposts.is_some_and(|o| self.reached(&o.overclock_from)) { self.rules.catalog.tasks.overclock + self.sum(NetworkRaises::OutpostWork) } else { 1 }
    }
    /// Whether there are spare seconds that an outpost can use.
    fn hands_out(&self) -> bool {
        self.s.spare_seconds.is_some_and(|n| n > 0) && self.pushed(None).is_some()
    }
    /// Lets every outpost climb that has grown enough, once and in the order of the catalog.
    // @spec ECO-POST-006, ECO-POST-007, ECO-POST-019, ECO-POST-024
    fn rise(&mut self) -> Result<(), Fault> {
        for i in 0..self.outposts().len() {
            let Some(need) = self.ahead(&self.outposts()[i]).filter(|&need| self.outposts()[i].worked >= need) else { continue };
            let item = self.outposts()[i].item.clone();
            self.ascend(i, need, &item)?;
        }
        Ok(())
    }
    /// One climb of an outpost for so many seconds of its growth.
    // @spec ECO-GIFT-004
    fn ascend(&mut self, i: usize, need: u64, id: &str) -> Result<(), Fault> {
        let level = self.change(|m| {
            let own = &mut m.s.outposts.as_mut().ok_or(Fault::InvalidState)?[i];
            own.worked -= need;
            own.climbed = tick(&[own.climbed, 1])?;
            let level = own.climbed + 1;
            m.refresh();
            Ok(level)
        })?;
        let item = self.outposts()[i].item.clone();
        self.note(id, "outpostStage", &item).level = Some(level);
        self.achieve(DailyKind::Climbs, 1u32);
        self.gain(PassKind::Climbs, 1);
        if self.ahead(&self.outposts()[i]).is_none() && let Some(all) = &mut self.s.outposts {
            let left = std::mem::take(&mut all[i].worked);
            self.spare(left)?;
        }
        self.give(NetworkRaises::ClimbPay, id, 1)
    }
    /// Opens an outpost with everything that it gets at once.
    fn found(&mut self, place: usize, companion: usize, id: &str) -> Result<(), Fault> {
        self.change(|m| m.open_outpost(place, companion))?;
        self.name_leader(id, "outpostOpened", place, companion);
        self.gain(PassKind::Outposts, 1);
        match self.rules.outposts.and_then(|o| self.outposts().iter().position(|p| p.item == o.places[place].item)) {
            Some(i) => self.lift(i, id),
            None => Ok(()),
        }
    }
    /// Lets an outpost climb without growth for it. One that has finished leaves the seconds of its next climb to the others.
    // @spec ECO-CLIMB-001, ECO-CLIMB-002
    fn lift(&mut self, i: usize, id: &str) -> Result<(), Fault> {
        for _ in 0..self.sum(NetworkRaises::HeadStart).min(ENDLESS) {
            if self.ahead(&self.outposts()[i]).is_some() {
                self.ascend(i, 0, id)?;
            } else if let Some(o) = self.rules.outposts {
                let beyond = (self.outposts()[i].climbed as usize).saturating_sub(o.climbs.len());
                self.spare(self.faster(o.layer[beyond % o.layer.len()]))?;
            }
        }
        Ok(())
    }
    /// The place in the catalog of the Challenge that starts next.
    fn waiting(&self) -> Option<usize> {
        if self.trial.is_some() {
            return None;
        }
        self.rules.catalog.challenges.iter().position(|x| self.reached(&x.from) && !self.s.challenges_done.contains(&x.item))
    }
    /// Adds lab time and returns how much. From rule 9 on a full store stays full and the machine goes on.
    // @spec ECO-NUM-004, ECO-NUM-010
    fn lab(&mut self, paid: BigUint) -> Result<u64, Fault> {
        let seconds = if self.rules.top.is_some() { u64::try_from(paid).unwrap_or(MAX_INTEGER).min(MAX_INTEGER) } else { small(paid)? };
        let all = self.s.tasks.lab_seconds.saturating_add(seconds);
        self.s.tasks.lab_seconds = if self.rules.top.is_some() { all.min(MAX_INTEGER) } else { tick(&[all])? };
        Ok(seconds)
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
        Ok(self.s.tasks.auto && !self.taught(NetworkRaises::AutoTasks).is_empty() && self.slot()? && !self.offers(false).is_empty())
    }
    /// The kind of task that belongs to a companion who is there and does not do it now.
    fn idle_own(&self) -> Option<usize> {
        let c = &self.rules.catalog.tasks;
        // @spec ECO-STAMP-005
        let most = 1 + self.sum(NetworkRaises::OwnTasks) as usize;
        let within = |k: usize, by: &String| !self.rules.tall || c.kinds[..k].iter().filter(|o| o.by.as_ref() == Some(by)).count() < most;
        (0..c.kinds.len()).find(|&k| c.kinds[k].by.as_ref().is_some_and(|by| within(k, by) && self.mates().iter().any(|m| m.item == *by)) && !self.tasks.iter().any(|t| t.kind == k)).filter(|_| self.reached(&c.from))
    }
    /// Whether the task that the player chose can start.
    fn next_ready(&self) -> Result<bool, Fault> {
        let Some(next) = &self.s.tasks.next else { return Ok(false) };
        Ok(self.rules.kind(&next.item).is_some_and(|k| !self.tasks.iter().any(|t| t.kind == k)) && self.slot()?)
    }
    /// Starts the task of a companion, and then the one that the player chose.
    // @spec ECO-QUEUE-003, ECO-QUEUE-007, ECO-QUEUE-010
    fn take_next(&mut self) -> Result<(), Fault> {
        if let Some(kind) = self.idle_own() {
            // Of several with the fewest lessons the first is found.
            let least = self.behind();
            self.start_task(kind, format!("own.task.{}", self.s.tick), least, false)?;
        }
        if self.next_ready()? && let Some(next) = self.s.tasks.next.take() && let Some(kind) = self.rules.kind(&next.item) {
            self.start_task(kind, next.start_id, next.companion, true)?;
        }
        Ok(())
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
        if matches!(item, Item::Upgrade(i) if c.upgrades[i].raises == NetworkRaises::AwaySeconds) {
            self.refresh();
        }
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
            self.learned(&rule.item).cloned().unwrap_or_else(|| Learned { bonuses: rule.effects.iter().map(|e| e.bonus).collect(), cost: rule.cost, item: rule.item.clone(), level: rule.level_bps.map(|_| 1) })
        }).collect();
        self.sort();
        Ok(())
    }
    /// Learns a skill, or one more level of it, and returns the level.
    fn grow(&mut self, skill: usize) -> Result<u64, Fault> {
        let (item, price) = (&self.rules.skills[skill].rule.item, self.asks(skill));
        match self.s.skills.iter_mut().find(|k| k.item == *item) {
            Some(own) => {
                let level = tick(&[own.level.unwrap_or(0), 1])?;
                (own.cost, own.level) = (tick(&[own.cost, price])?, Some(level));
                self.sort();
                Ok(level)
            }
            None => self.plant(&self.with(skill)).map(|_| 1),
        }
    }
    /// What a skill does once, at the moment it is learned.
    // @spec ECO-GIFT-005, ECO-STAMP-008, ECO-CLIMB-001, ECO-DAWN-002, ECO-DAWN-006
    fn greet(&mut self, skill: usize, id: &str, before: &[u64]) -> Result<(), Fault> {
        if !self.rules.tall {
            return Ok(());
        }
        let rules = self.rules;
        for effect in &rules.skills[skill].rule.effects {
            match effect.raises {
                NetworkRaises::PartyPay | NetworkRaises::ClimbPay => self.give(effect.raises, id, 1)?,
                NetworkRaises::LessonStep => {
                    for (i, &old) in before.iter().enumerate() {
                        let mate = self.mates()[i].clone();
                        let now = self.level_at(mate.lessons);
                        if now > old {
                            self.note(id, "companionLevel", &mate.item).level = Some(now);
                            continue;
                        }
                        let every = rules.companions.map_or(1, |m| m.every).saturating_sub(self.sum(NetworkRaises::LessonStep));
                        let missing = (u128::from(every) * u128::from(old) * u128::from(old + 1) / 2).saturating_sub(u128::from(mate.lessons));
                        self.teach(id, &mate.item, u64::try_from(missing).unwrap_or(0))?;
                    }
                }
                NetworkRaises::HeadStart => {
                    for i in 0..self.outposts().len() {
                        self.lift(i, id)?;
                    }
                }
                NetworkRaises::Dawn => {
                    for w in &mut self.worlds {
                        w.done = (&w.done + &w.size * effect.bonus / ONE).min(&w.size - 1u32);
                    }
                }
                NetworkRaises::WeakLaw => self.mark(self.universes().map_or(0, |u| u.done).saturating_mul(effect.bonus)),
                _ => (),
            }
        }
        self.refresh();
        Ok(())
    }
    /// The level of every companion.
    fn ranks(&self) -> Vec<u64> {
        self.mates().iter().map(|m| self.level_at(m.lessons)).collect()
    }
    /// Learns a skill with everything that it does at once.
    fn learn(&mut self, skill: usize, id: &str) -> Result<(), Fault> {
        let (ranks, item) = (self.ranks(), &self.rules.skills[skill].rule.item);
        let level = self.change(|m| m.grow(skill))?;
        self.emit(id, "learned", item, None, level);
        self.change(|m| m.greet(skill, id, &ranks))
    }
    /// Gives a pair this result, in place of another one, whose cost it keeps.
    // @spec ECO-PAIR-001, ECO-PAIR-004
    fn join(&mut self, (pair, result): Result2) -> Result<(), Fault> {
        let Some(m) = self.rules.companions else { return Err(Fault::Malformed) };
        let (rules, rule) = (self.rules, &m.pairs[pair].results[result]);
        let all = self.s.pairs.get_or_insert_default();
        let held = all.iter().position(|k| rules.result(&k.item).is_some_and(|(i, _)| i == pair)).map(|at| all.remove(at).cost);
        all.push(Learned { bonuses: rule.effects.iter().map(|e| e.bonus).collect(), cost: held.unwrap_or(rule.cost), item: rule.item.clone(), level: None });
        all.sort_by_key(|k| rules.result(&k.item));
        self.refresh();
        Ok(())
    }
    fn name_leader(&mut self, id: &str, kind: &str, place: usize, companion: usize) {
        if let (Some(o), Some(m)) = (self.rules.outposts, self.rules.companions) {
            self.note(id, kind, &o.places[place].item).companion = Some(m.kinds[companion].item.clone());
        }
    }
    /// Opens a place with nothing built yet.
    // @spec ECO-POST-001
    fn open_outpost(&mut self, place: usize, companion: usize) -> Result<(), Fault> {
        let (Some(o), Some(m)) = (self.rules.outposts, self.rules.companions) else { return Err(Fault::Malformed) };
        let (rules, rule) = (self.rules, &o.places[place]);
        let all = self.s.outposts.get_or_insert_default();
        all.push(Outpost { bonus: rule.bonus, climbed: 0, companion: m.kinds[companion].item.clone(), cost: rule.cost, item: rule.item.clone(), worked: 0 });
        all.sort_by_key(|o| rules.place(&o.item));
        self.refresh();
        Ok(())
    }
    /// Gives an outpost another leader. One that leads already trades places with the one before.
    // @spec ECO-POST-015
    fn lead(&mut self, place: usize, companion: usize) -> Result<(), Fault> {
        let (Some(o), Some(m)) = (self.rules.outposts, self.rules.companions) else { return Err(Fault::Malformed) };
        let (item, new) = (&o.places[place].item, &m.kinds[companion].item);
        let all = self.s.outposts.get_or_insert_default();
        let at = all.iter().position(|p| p.item == *item).ok_or(Fault::InvalidState)?;
        let before = std::mem::replace(&mut all[at].companion, new.clone());
        if let Some((_, other)) = all.iter_mut().enumerate().find(|(i, p)| *i != at && p.companion == *new) {
            other.companion = before;
        }
        self.s.leader_change = Some(false);
        self.refresh();
        Ok(())
    }
    fn prefer(&mut self, line: Line) {
        let named = self.rules.named(line);
        if let Some(u) = &mut self.s.universes {
            u.next = Some(named);
        }
    }
    fn adore(&mut self, law: usize) -> Result<(), Fault> {
        let rules = self.rules;
        let (Some(u), Some(rule)) = (&mut self.s.universes, rules.universes) else { return Err(Fault::Malformed) };
        u.own(&rule.laws[law].item).hearts += 1;
        u.laws.sort_by_key(|l| rules.law(&l.item));
        u.heart = Some(rule.laws[law].item.clone());
        self.refresh();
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
        self.spend(&next.price);
        self.emit(&id, "jobStarted", &rule.feature, Some(&next.price), next.level);
        self.s.jobs.push(Project { bonus_bps: rule.bonus_bps, due_tick, feature: rule.feature.clone(), level: next.level, paid: next.price.to_string(), start_id: id });
        // The one after the last job counts as well.
        self.moved(NetworkGrower::Running, self.s.jobs.len() as u64 + 1);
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
            Some(self.next(project)).filter(|n| self.reached(&rule.from) && n.level <= self.last(project) && n.price <= *ceiling)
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
                // @spec ECO-PAIR-006
                self.s.exchange = self.s.exchange.map(|_| true);
                // @spec ECO-POST-017
                self.s.leader_change = self.s.leader_change.map(|_| true);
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
        self.hasten(stage.speed);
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
            // @spec ECO-PAY-001
            if let Some(paid) = &mut self.s.paid_insights {
                paid.steps = tick(&[paid.steps, rung.insights])?;
            }
            if !entering {
                let effect = self.note(&format!("{}.{}", rung.stage, rung.number), "step", rung.stage);
                (effect.level, effect.insights) = (Some(rung.number), Some(rung.insights));
                self.gain(PassKind::Steps, 1);
                if rung.number == 1 {
                    self.gain(PassKind::Stages, 1);
                }
            }
        }
        if entering && to > from {
            let (top, insights) = (&rules.ladder[to as usize - 1], self.s.insights - before);
            let effect = self.note(&format!("{}.{}", top.stage, top.number), "steps", top.stage);
            (effect.level, effect.insights) = (Some(to), Some(insights));
        }
        if to > from {
            self.refresh();
            if !entering {
                self.achieve(DailyKind::Steps, to - from);
            }
        }
        self.meet(entering);
        Ok(())
    }
    /// Welcomes every companion whose step was recorded.
    // @spec ECO-MATE-001, ECO-MATE-002
    fn meet(&mut self, entering: bool) {
        let Some(m) = self.rules.companions else { return };
        let (rules, lessons) = (self.rules, self.average());
        for (i, kind) in m.kinds.iter().enumerate() {
            if rules.arrivals[i] <= self.s.steps && !self.present(i) {
                let all = self.s.companions.get_or_insert_default();
                all.push(Companion { item: kind.item.clone(), lessons });
                all.sort_by_key(|o| rules.companion(&o.item));
                self.refresh();
                self.note(&kind.from, "companionArrived", &kind.item).lessons = Some(lessons);
                if !entering {
                    self.gain(PassKind::Companions, 1);
                }
            }
        }
    }
    /// Starts Overclock. The better values of one that still runs stay.
    fn boost(&mut self, fresh: Strength, id: &str) -> Result<(), Fault> {
        let old = self.s.boost.as_ref().map_or([0; 3], |b| [b.end_tick, b.cycles_bps, b.ops_bps]);
        let end_tick = tick(&[self.s.tick, fresh.seconds])?.max(old[0]);
        // @spec ECO-BURN-001
        let since = self.rules.tall.then(|| self.s.boost.as_ref().and_then(|b| b.since).unwrap_or(self.s.tick));
        self.s.boost = Some(RunningOverclock { cycles_bps: fresh.cycles_bps.max(old[1]), end_tick, ops_bps: fresh.ops_bps.max(old[2]), since, start_id: id.into() });
        Ok(())
    }
    /// Ends an absence. Overclock can greet the player.
    // @spec ECO-BURN-005
    fn come_back(&mut self) -> Result<(), Fault> {
        let paid = self.s.away.take().is_some_and(|a| a.used > 0);
        if paid && self.sum(NetworkRaises::Welcome) > 0 && self.s.tick >= self.s.cooldown_until && self.s.boost.is_none() {
            let wait = self.s.cooldown_until;
            self.start_overclock(&format!("auto.return.{}", self.s.tick))?;
            self.s.cooldown_until = wait;
        }
        Ok(())
    }
    fn start_overclock(&mut self, id: &str) -> Result<(), Fault> {
        let fresh = self.overclock()?;
        let end = |m: &Self| m.s.boost.as_ref().map_or(0, |b| b.end_tick).max(m.s.tick);
        let before = end(self);
        self.boost(fresh, id)?;
        self.achieve(DailyKind::Overclocks, 1u32);
        self.s.cooldown_until = tick(&[self.s.tick, self.rules.catalog.boost.cooldown])?;
        self.emit(id, "boostStarted", "overclock", None, 1);
        // @spec ECO-MATE-006, ECO-MATE-007
        let Ratio(over, under) = self.factor(NetworkRaises::OverclockLabs);
        let seconds = self.lab((over - &under) * (end(self) - before) / under)?;
        if seconds > 0 {
            if let Some(effect) = self.books.effects.last_mut() {
                effect.lab_seconds = Some(seconds);
            }
        }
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
            let offers = self.offers(false);
            let faces: Vec<_> = self.faces(&offers).into_iter().map(|i| self.mates()[i].item.clone()).collect();
            // @spec ECO-QUEUE-006
            let liked = self.s.tasks.favorite.as_ref().and_then(|id| faces.iter().position(|f| f == id));
            if let Some(i) = liked.or_else(|| (0..offers.len()).min_by_key(|&i| (self.finished(offers[i]), offers[i]))) {
                self.start_task(offers[i], format!("auto.task.{}", self.s.tick), faces.get(i).cloned(), false)?;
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
            self.order(&format!("auto.orders.{}", self.s.tick))?;
        }
        Ok(())
    }
    /// What an order can spend: the balance less the reserve of the player.
    fn allowed(&self) -> BigUint {
        let balance = self.balance();
        &balance - Ratio(&balance * self.s.orders.reserve_bps, ONE.into()).ceil()
    }
    /// Whether an order would buy anything now.
    // @spec ECO-HAND-002
    fn finds(&self) -> bool {
        let (c, one, rest, set) = (self.rules.catalog, BigUint::from(1u32), self.allowed(), &self.s.orders);
        let within = |item: Item, times: u32| self.on_sale(item) && self.cost(item, &one) * times <= rest;
        let sale = (0..c.parts.len()).map(Item::Part).filter(|&p| self.on_sale(p)).count();
        let share = sale as u32;
        set.designs && (0..c.designs.len()).any(|i| within(Item::Design(i), 1)) || set.upgrades && (0..c.upgrades.len()).any(|i| within(Item::Upgrade(i), 3)) || set.parts && (0..c.parts.len()).any(|i| within(Item::Part(i), share))
    }
    /// Spends the balance less the reserve: on designs, then on cheap upgrades, then on parts in equal shares.
    fn order(&mut self, source: &str) -> Result<(), Fault> {
        let (c, one) = (self.rules.catalog, BigUint::from(1u32));
        let mut rest = self.allowed();
        let (mut designs, mut upgrades, mut parts) = (vec![], vec![(0u64, BigUint::ZERO, BigUint::ZERO); c.upgrades.len()], vec![]);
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
            let price = |m: &Self, i: usize| m.on_sale(Item::Upgrade(i)).then(|| m.step(i));
            let mut sale: Vec<_> = (0..c.upgrades.len()).map(|i| price(self, i)).collect();
            for _ in 0..MOST_ORDERED {
                // Of several smallest ones the first is found.
                let Some((i, cheapest)) = sale.iter().enumerate().filter_map(|(i, p)| p.as_ref().map(|p| (i, p))).min_by(|a, b| a.1.cmp(b.1)) else { break };
                if cheapest * 3u32 > rest {
                    break;
                }
                let cheapest = cheapest.clone();
                let back = self.back(Item::Upgrade(i), &cheapest);
                self.purchase(Item::Upgrade(i), &one, &cheapest, &mut rest)?;
                upgrades[i].0 += 1;
                rest += &back;
                upgrades[i].1 += cheapest;
                upgrades[i].2 += back;
                sale[i] = price(self, i);
            }
        }
        if self.s.orders.parts {
            let sale: Vec<_> = (0..c.parts.len()).filter(|&i| self.on_sale(Item::Part(i))).collect();
            let share = &rest / sale.len().max(1);
            for item in sale.into_iter().map(Item::Part) {
                let levels = self.most(item, &share);
                if levels != BigUint::ZERO {
                    let price = self.cost(item, &levels);
                    let extra = self.purchase(item, &levels, &price, &mut rest)?;
                    parts.push((item, levels, price, extra));
                }
            }
        }
        let upgrades = upgrades.into_iter().enumerate().filter(|(_, u)| u.0 > 0).map(|(i, (levels, paid, back))| (Item::Upgrade(i), levels.into(), paid, back));
        for (item, levels, paid, back) in designs.into_iter().map(|(item, levels, paid)| (item, levels, paid, BigUint::ZERO)).chain(upgrades) {
            self.bought(source, item, &paid, &back).bought = Some(levels.to_string());
        }
        let mut doublings = 0;
        for (item, levels, paid, extra) in parts {
            let effect = self.bought(source, item, &paid, &BigUint::ZERO);
            (effect.bought, effect.free) = (Some(levels.to_string()), extra.stated());
            doublings += extra.doublings;
        }
        self.give(NetworkRaises::PartyPay, source, doublings)
    }
    /// The parts that come with a purchase of so many without being paid for. An order can bring more.
    // @spec ECO-FREE-001, ECO-HAND-003
    fn free(&self, item: Item, levels: &BigUint, ordered: bool) -> BigUint {
        let share = self.sum(NetworkRaises::FreeParts) + if ordered { self.sum(NetworkRaises::SmartOrders) } else { 0 };
        if share == 0 || !matches!(item, Item::Part(_)) {
            return BigUint::ZERO;
        }
        let (own, limit) = (self.level(item) + levels, self.limit(item));
        if own < limit { (levels * share / ONE).min(limit - own) } else { BigUint::ZERO }
    }
    /// Adds what was paid for and what comes with it.
    // @spec ECO-FREE-002, ECO-GIFT-003
    fn receive(&mut self, item: Item, levels: &BigUint, ordered: bool) -> Result<Extra, Fault> {
        let free = self.free(item, levels, ordered);
        let doubled = |m: &Self| if let Item::Part(i) = item { m.doubled(m.rules.catalog.parts[i].item) } else { 0 };
        // Only the skill for it asks how many numbers that double a part were passed.
        let pays = self.sum(NetworkRaises::PartyPay) > 0;
        // From rule 13 on they give XP too.
        let counts = pays || self.rules.pass.as_ref().is_some_and(|p| p.earning.is_some());
        let before = if counts { doubled(self) } else { 0 };
        self.change(|m| m.install(item, &(levels + &free)))?;
        self.achieve(if matches!(item, Item::Part(_)) { DailyKind::Parts } else { DailyKind::Upgrades }, levels.clone());
        let doublings = if counts { u64::from(doubled(self) - before) } else { 0 };
        if doublings > 0 {
            self.gain(PassKind::Doublings, doublings);
        }
        if matches!(item, Item::Design(_)) {
            self.gain(PassKind::Designs, 1);
        }
        Ok(Extra { doublings: if pays { doublings } else { 0 }, free })
    }
    /// Tells of a purchase that was made.
    fn bought(&mut self, source: &str, item: Item, paid: &BigUint, back: &BigUint) -> &mut Effect {
        let owned = self.level(item).to_string();
        let effect = self.note(source, "purchase", self.rules.id(item));
        (effect.cycles_delta, effect.owned) = (Some(format!("-{paid}")), Some(owned));
        effect.cycles_back = (*back != BigUint::ZERO).then(|| back.to_string());
        effect
    }
    /// What comes back from the price of an item.
    // @spec ECO-MATE-008
    fn back(&self, item: Item, price: &BigUint) -> BigUint {
        if !matches!(item, Item::Upgrade(_)) || self.rules.companions.is_none() {
            return BigUint::ZERO;
        }
        price - Ratio::whole(price.clone()).over(&self.factor(NetworkRaises::Refunds)).ceil()
    }
    fn purchase(&mut self, item: Item, levels: &BigUint, price: &BigUint, rest: &mut BigUint) -> Result<Extra, Fault> {
        self.spend(price);
        *rest -= price;
        self.books.cycles += self.back(item, price) * 1000u32;
        self.receive(item, levels, true)
    }
}
/// What a purchase brought beside what was paid for.
#[derive(Clone, Default)]
struct Extra {
    free: BigUint,
    /// How many numbers that double a part it passed.
    doublings: u64,
}
impl Extra {
    fn stated(&self) -> Option<String> {
        (self.free != BigUint::ZERO).then(|| self.free.to_string())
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
/// The same value without the twos and fives that both sides share. Shares of 10,000 leave many of them.
fn shortened(Ratio(mut over, mut under): Ratio) -> Ratio {
    let twos = over.trailing_zeros().unwrap_or(0).min(under.trailing_zeros().unwrap_or(0));
    (over, under) = (over >> twos, under >> twos);
    for fives in [5u32.pow(13), 5u32.pow(4), 5] {
        while &under % fives == BigUint::ZERO && &over % fives == BigUint::ZERO {
            (over, under) = (over / fives, under / fives);
        }
    }
    Ratio(over, under)
}
/// The points that a leader gives through one effect.
// @spec ECO-POST-010
fn led(effect: &NetworkEffect, post: &Outpost) -> BigUint {
    BigUint::from(effect.bonus) * (post.climbed + 1)
}
impl Universes {
    /// What the player has of a law, from the first mark or heart on.
    fn own(&mut self, law: &str) -> &mut OwnedLaw {
        let at = self.laws.iter().position(|l| l.item == law).unwrap_or_else(|| {
            self.laws.push(OwnedLaw { hearts: 0, item: law.into(), marks: 0 });
            self.laws.len() - 1
        });
        &mut self.laws[at]
    }
}
/// Checks the universes of a state and takes those that run.
fn settled_universes(rules: &Rules, u: &mut Universes) -> Result<Vec<World>, Fault> {
    // A line is written in the order of the catalog, so it has one form only.
    let line = |laws: &Vec<String>| rules.line(laws).filter(|&l| rules.named(l) == *laws).ok_or(Fault::InvalidState);
    let twice = |all: &[Line]| all.iter().enumerate().any(|(i, l)| all[..i].contains(l));
    for (i, star) in u.stars.iter().enumerate() {
        let lit = star.lit.iter().map(line).collect::<Result<Vec<_>, _>>()?;
        if twice(&lit) || lit.len() >= LINES || star.star == 0 || star.begun > MAX_INTEGER || star.begun < lit.len() as u64 || u.stars[..i].iter().any(|s| s.star >= star.star) {
            return Err(Fault::InvalidState);
        }
    }
    u.next.iter().try_for_each(|n| line(n).map(|_| ()))?;
    let hearts = u.laws.iter().try_fold(0u64, |sum, l| sum.checked_add(l.hearts));
    let known = u.laws.iter().enumerate().all(|(i, l)| l.marks <= MAX_INTEGER && rules.law(&l.item).is_some() && !u.laws[..i].iter().any(|o| o.item == l.item)) && u.heart.iter().all(|h| rules.law(h).is_some());
    if !known || [u.begun, u.done, u.full].iter().any(|&n| n > MAX_INTEGER) || hearts.is_none_or(|n| n > u.full) {
        return Err(Fault::InvalidState);
    }
    let worlds = std::mem::take(&mut u.running).into_iter().map(|w| Ok(World { line: line(&w.laws)?, number: w.number, star: w.star, size: rules.amount(&w.size)?, done: rules.amount(&w.done)? })).collect::<Result<Vec<_>, Fault>>()?;
    if worlds.iter().enumerate().any(|(i, w)| w.number == 0 || w.number > u.begun || w.done >= w.size || !u.stars.iter().any(|s| s.star == w.star) || worlds[..i].iter().any(|o| o.number >= w.number)) {
        return Err(Fault::InvalidState);
    }
    Ok(worlds)
}
/// Checks the season of a state.
// @spec ECO-PASS-014, ECO-XP-013
fn settled_season(rules: &Rules, path: &Path, p: &Pass, started: bool, steps: u64) -> Result<(), Fault> {
    let track = path.track(&p.item)?;
    let earns = path.earning.is_some();
    if [p.xp.is_some(), p.counts.is_some(), p.goals.is_none()].iter().any(|&there| there != earns) {
        return Err(Fault::InvalidState);
    }
    let points = p.xp.or(p.goals).unwrap_or(0);
    let (level, extra) = if path.open(steps) { track.level(points) } else { (0, 0) };
    let counts = p.counts.as_deref().unwrap_or_default();
    if counts.iter().any(|c| c.done == 0 || c.done > MAX_INTEGER) || !counts.windows(2).all(|w| w[0].item < w[1].item) {
        return Err(Fault::InvalidState);
    }
    let rising = |all: &[u64]| all.windows(2).all(|w| w[0] < w[1]);
    for r in &p.rewards {
        r.cycles.as_ref().map(|n| rules.amount(n)).transpose()?;
    }
    for item in p.played.iter().chain(p.medals.iter().map(|m| &m.item)) {
        path.track(item)?;
    }
    let odd = p.rewards.iter().any(|r| r.at == 0 || Some(r.at) == track.medal || r.at > level + extra || r.cycles.is_some() == r.insights.is_some() || r.insights.is_some_and(|n| n > MAX_INTEGER));
    let numbers: Vec<u64> = p.medals.iter().map(|m| m.number).collect();
    let medals = numbers.first() == Some(&0) || !rising(&numbers) || p.medals.last().is_some_and(|m| m.number > p.number || m.number == p.number && m.item != p.item);
    let played = p.played.len() as u64 >= p.number || p.played.iter().enumerate().any(|(i, item)| *item == p.item || p.played[..i].contains(item));
    let weeks = p.weeks.is_some() != started || p.weeks.is_some_and(|n| n == 0 || n > track.rule.weeks + 1) || !earns && !started && (points > 0 || !p.rewards.is_empty());
    // Otherwise the level would give it a second time.
    let early = earns && numbers.last() == Some(&p.number) && track.medal.is_none_or(|at| level < at);
    if odd || medals || early || played || weeks || !rising(&p.rewards.iter().map(|r| r.at).collect::<Vec<_>>()) || p.number > MAX_INTEGER || points > MAX_INTEGER {
        return Err(Fault::InvalidState);
    }
    Ok(())
}
/// Checks the goals and prizes of a state.
// @spec ECO-DAY-019
fn settled_days(rules: &Rules, c: &Calendar, d: Daily) -> Result<Days, Fault> {
    let goals = d.goals.iter().map(|g| Ok(Wish { kind: rules.wanted(counted(g.item)).ok_or(Fault::InvalidState)?, need: rules.amount(&g.need)?, done: rules.amount(&g.done)? })).collect::<Result<Vec<_>, Fault>>()?;
    let wrong = goals.iter().enumerate().any(|(i, g)| g.need == BigUint::ZERO || g.done > g.need || goals[..i].iter().any(|o| o.kind == g.kind));
    for p in &d.prizes {
        p.cycles.as_ref().map(|n| rules.amount(n)).transpose()?;
    }
    let odd = d.prizes.iter().enumerate().any(|(i, p)| p.at == 0 || p.at > d.done || p.cycles.is_some() == p.insights.is_some() || p.insights.is_some_and(|n| n > MAX_INTEGER) || i > 0 && d.prizes[i - 1].at >= p.at);
    if wrong || odd || goals.len() > 10 || d.next >= c.kinds.len() as u64 || d.done > MAX_INTEGER || d.shift.is_some_and(|n| n >= WEEK) || d.shift.is_none() && (!goals.is_empty() || d.done > 0) {
        return Err(Fault::InvalidState);
    }
    Ok(Days { goals, earned: vec![], done: d.done, next: d.next as usize, prizes: d.prizes, shift: d.shift })
}
/// Something owned, with the bonuses that the catalog gives it now.
fn bank(item: &str, effects: &[NetworkEffect]) -> Banked {
    Banked { bonuses: effects.iter().map(|e| e.bonus).collect(), item: item.into() }
}

impl Machine for Networks<'_> {
    type State = NetworksState;
    type Action = Action;
    fn books(&self) -> &Books {
        &self.books
    }
    /// Amounts make effects longer than under earlier rules.
    // @spec ECO-VER-044
    fn full(&self) -> bool {
        let most = |digits: usize| (900_000 / (400 + 4 * digits)).min(1500);
        let have = self.books.effects.len();
        if have >= 1500 || self.rules.digits <= DIGITS || have < most(self.rules.digits) {
            return have >= 1500;
        }
        // The length in bits tells the number of digits to within one or two. They are counted only when that matters.
        let (balance, digits) = (self.balance(), |bits: u64| (bits as f64 * std::f64::consts::LOG10_2) as usize);
        let bits = balance.bits();
        have >= most(digits(bits.saturating_sub(2))) || have >= most(digits(bits + 1) + 2) && have >= most(balance.to_string().len())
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
            // @spec ECO-DAY-004, ECO-DAY-014, ECO-DAY-016
            Action::StartDaily(_) => {
                let open = self.daily.as_ref().zip(self.rules.daily.as_ref()).is_some_and(|(d, c)| d.shift.is_none() && self.s.steps >= c.from);
                return if open { None } else { Some("locked") };
            }
            Action::SwapGoal(kind) => {
                let left = self.daily.as_ref().is_some_and(|d| d.goals.iter().any(|g| g.kind == *kind && g.done < g.need));
                return if left && self.turned().is_some() { None } else { Some("locked") };
            }
            // @spec ECO-PASS-008
            Action::CollectPass => return if self.s.pass.as_ref().is_some_and(|p| !p.rewards.is_empty()) { None } else { Some("locked") },
            Action::OpenPrize(at) => return if self.daily.as_ref().is_some_and(|d| d.prizes.iter().any(|p| p.at == *at)) { None } else { Some("locked") },
            Action::SetOrders(_) => return if self.taught(NetworkRaises::Orders).is_empty() { Some("locked") } else { None },
            Action::SetAutoTasks(_) => return if self.taught(NetworkRaises::AutoTasks).is_empty() { Some("locked") } else { None },
            // @spec ECO-LESSON-007, ECO-QUEUE-002
            Action::StartTask(kind, companion) | Action::NextTask(kind, companion) => {
                return if !self.offers(true).contains(kind) || companion.is_some_and(|i| !self.present(i)) {
                    Some("locked")
                } else if matches!(action, Action::StartTask(..)) && self.slot().is_ok_and(|free| !free) {
                    Some("slotBusy")
                } else {
                    None
                };
            }
            // @spec ECO-PAIR-002, ECO-PAIR-003, ECO-PAIR-005, ECO-PAIR-008
            Action::ChoosePair { result: (pair, result), quoted } => {
                let ready = self.rules.companions.is_some_and(|m| m.pairs[*pair].companions.iter().all(|id| self.mates().iter().any(|o| o.item == *id)));
                return match self.paired(*pair) {
                    Some(held) if held == *result => Some("maxLevel"),
                    Some(_) if self.s.exchange != Some(true) => Some("locked"),
                    None if !ready => Some("locked"),
                    held => insights(quoted, self.joining((*pair, *result), held), self.spendable()),
                };
            }
            // @spec ECO-POST-002, ECO-POST-003, ECO-POST-004
            Action::OpenOutpost { place, companion, quoted } => {
                let (Some(o), Some(m)) = (self.rules.outposts, self.rules.companions) else { return Some("locked") };
                let (rule, leader) = (&o.places[*place], &m.kinds[*companion].item);
                return if self.outposts().iter().any(|p| p.item == rule.item) {
                    Some("maxLevel")
                } else if self.s.steps < self.rules.openings[*place] || !self.present(*companion) || self.outposts().iter().any(|p| p.companion == *leader) {
                    Some("locked")
                } else {
                    insights(quoted, rule.cost, self.spendable())
                };
            }
            // @spec ECO-POST-016
            Action::LeadOutpost(place, companion) => {
                let (Some(o), Some(m)) = (self.rules.outposts, self.rules.companions) else { return Some("locked") };
                return match self.outposts().iter().find(|p| p.item == o.places[*place].item) {
                    Some(own) if own.companion == m.kinds[*companion].item => Some("maxLevel"),
                    Some(_) if self.s.leader_change == Some(true) && self.present(*companion) => None,
                    _ => Some("locked"),
                };
            }
            Action::ChooseBreakthrough(i) => {
                let rule = &c.breakthroughs[*i];
                return if self.s.breakthroughs.iter().any(|b| b.item == rule.item) {
                    Some("maxLevel")
                } else if self.s.challenges_done.len() as u64 + self.universes().map_or(0, |u| u.full) > self.s.breakthroughs.len() as u64 && self.s.challenges_done.contains(&rule.from) {
                    None
                } else {
                    Some("locked")
                };
            }
            // @spec ECO-UNI-003
            Action::ChooseUniverse(line, number) => {
                let begun = self.universes().map_or(0, |u| u.begun);
                return match self.aim() {
                    Some((_, taken, _, dark)) if *number == begun + 1 && self.grants(line.0) && self.grants(line.1) && (dark || taken.contains(line)) => taken.contains(line).then_some("maxLevel"),
                    _ => Some("locked"),
                };
            }
            // @spec ECO-UNI-016
            Action::ChooseHeart(_) => return if self.universes().is_some_and(|u| u.laws.iter().map(|l| l.hearts).sum::<u64>() < u.full) { None } else { Some("locked") },
            Action::Learn { skill, quoted } => {
                return if self.knows(*skill) && self.rules.skills[*skill].rule.level_bps.is_none() {
                    Some("maxLevel")
                } else if !self.learnable(*skill, |i| self.knows(i)) {
                    Some("locked")
                } else if let Some(reason) = self.held_back(*skill) {
                    Some(reason)
                } else {
                    insights(quoted, self.asks(*skill), self.spendable())
                };
            }
            Action::PlaceOrder => {
                return if self.sum(NetworkRaises::OrderNow) == 0 {
                    Some("locked")
                } else if !self.finds() {
                    Some("insufficientCycles")
                } else {
                    None
                };
            }
            // @spec ECO-TREE-007
            Action::Rebuild { skills, .. } if self.rules.tall && !self.swaps(skills) => return Some("locked"),
            Action::Rebuild { skills, quoted } => {
                if !self.s.rebuild || !skills.iter().all(|&k| self.learnable(k, |i| skills.contains(&i))) {
                    return Some("locked");
                }
                return insights(quoted, skills.iter().map(|&k| self.worth(k)).sum(), self.unpaired());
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
                if self.next(*project).level > self.last(*project) {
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
    // @spec ECO-TASK-006, ECO-TASK-019, ECO-ORDER-001, ECO-ORDER-002, ECO-ORDER-003
    fn advance(&mut self, left: u64, activity: Activity, mode: Mode) -> Result<u64, Fault> {
        let span = Cell::new(left);
        let stop = |seconds: u64| span.set(span.get().min(seconds.max(1)));
        // Whether an amount is reached after the span does not take a division.
        let reach = |need: &BigUint, have: &BigUint, rate: &BigUint| {
            if need - have <= rate * span.get() && let Some(seconds) = until(need, have, rate) {
                stop(seconds);
            }
        };
        if activity == Activity::Active && self.rules.tall {
            self.come_back()?;
            self.reward()?;
        }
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
            if self.sum(NetworkRaises::Burn) > 0 && let Some(since) = b.since && let Some(next) = BURNS.iter().map(|after| since + after).find(|&at| at > self.s.tick) {
                stop(next - self.s.tick);
            }
        }
        if self.sum(NetworkRaises::FirstHour) > 0 && let Some(a) = self.s.away.as_ref().filter(|a| paid && a.used < FIRST) {
            stop(FIRST - a.used);
        }
        for j in &self.s.jobs {
            let due = j.due_tick.saturating_sub(self.s.tick);
            // Lab time that is left over shortens a project at the end of the next second.
            stop(if self.s.tasks.lab_seconds > 0 && due > 2 { 1 } else { due });
        }
        let works = paid && mode != Mode::Season;
        if works && (self.idle_own().is_some() || self.next_ready()?) {
            stop(1);
        }
        let growth = self.growth();
        if works {
            if self.hands_out() {
                stop(1);
            }
            for post in self.outposts() {
                if let Some(need) = self.ahead(post) {
                    stop(need.saturating_sub(post.worked).div_ceil(growth));
                }
            }
        }
        if works && self.dawns() {
            stop(1);
        }
        // A Challenge that waits for the one before it starts on the next tick.
        if self.waiting().is_some() {
            stop(1);
        }
        if let Some(pace) = &pace {
            for t in &self.tasks {
                let rate = (&t.least).max(&pace.work);
                if t.done < t.size { reach(&t.size, &t.done, rate) } else { stop(1) }
            }
            // Only what is certain stops the clock: a universe never ends before its amount is reached.
            for w in self.worlds.iter().filter(|_| works) {
                reach(&w.size, &w.done, &pace.trial);
            }
            if let Some(t) = &self.trial {
                if t.done < t.goal { reach(&t.goal, &t.done, &pace.trial) } else { stop(1) }
            }
            let ahead = self.rules.ladder.iter().enumerate().filter(|(i, r)| self.books.operations < r.goal && (*i as u64 >= self.s.steps || r.number == 1 && !self.reached(r.stage)));
            if let Some(goal) = ahead.map(|(_, r)| &r.goal).min() {
                reach(goal, &self.books.operations, &pace.operations);
            }
        }
        // @spec ECO-DAY-005
        if let Some(d) = &self.daily {
            if let Some(shift) = d.shift {
                stop(DAY - (self.s.tick + shift) % DAY);
            }
            if let Some(pace) = &pace && let Some(g) = d.goals.iter().find(|g| g.done < g.need && self.kind_of(g) == Some(DailyKind::Operations)) {
                reach(&g.need, &g.done, &pace.operations);
            }
        }
        if let Some(next) = self.planned()? {
            if self.books.affords(&next.price) {
                stop(1);
            } else if let Some(pace) = &pace {
                reach(&(next.price * 1000u32), &self.books.cycles, &pace.cycles);
            }
        }

        let span = span.get();
        self.books.count_interval();
        if let Some(pace) = pace {
            self.books.earn(&pace.operations, &pace.cycles, span)?;
            self.achieve_milli(DailyKind::Operations, || &pace.operations * span);
            for t in &mut self.tasks {
                t.done += (&t.least).max(&pace.work) * span;
            }
            // @spec ECO-UNI-011
            for w in self.worlds.iter_mut().filter(|_| works) {
                w.done += &pace.trial * span;
            }
            if let Some(t) = &mut self.trial {
                t.done += pace.trial * span;
            }
            if mode != Mode::Season && let Some(away) = &mut self.s.away {
                away.used += span;
            }
        }
        // @spec ECO-POST-014
        if works {
            let grows: Vec<_> = self.outposts().iter().map(|o| self.ahead(o).is_some()).collect();
            for (post, _) in self.s.outposts.iter_mut().flatten().zip(grows).filter(|(_, grows)| *grows) {
                post.worked = tick(&[post.worked, span.saturating_mul(growth)])?;
            }
        }
        self.s.tick += span;

        // What is due now, in the fixed order.
        if let Some(b) = self.s.boost.take_if(|b| b.end_tick <= self.s.tick) {
            self.emit(&b.start_id, "boostEnded", "overclock", None, 0);
        }
        while let Some(i) = self.s.jobs.iter().position(|j| j.due_tick <= self.s.tick) {
            let j = self.s.jobs.remove(i);
            // What grows with running projects has one less now, before this one counts as finished.
            self.refresh();
            self.change(|m| m.study(&j.feature, j.level, j.bonus_bps))?;
            self.emit(&j.start_id, "jobFinished", &j.feature, None, j.level);
            self.achieve(DailyKind::Projects, 1u32);
            self.gain(PassKind::Projects, 1);
        }
        let ended = self.settle()?;
        if works {
            if self.hands_out() && let Some(i) = self.pushed(None) {
                let seconds = self.s.spare_seconds.replace(0).unwrap_or(0);
                if let Some(all) = &mut self.s.outposts {
                    all[i].worked = tick(&[all[i].worked, seconds])?;
                }
            }
            self.rise()?;
            self.complete()?;
        }
        self.stages(false, !ended)?;
        self.shorten();
        if works && self.s.away.as_ref().is_none_or(|a| a.used < a.allowance) {
            self.take_next()?;
        }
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
        if works && self.s.away.as_ref().is_none_or(|a| a.used < a.allowance) {
            self.begin()?;
        }
        self.reward()?;
        // @spec ECO-DAY-006
        if self.daily.as_ref().and_then(|d| d.shift).is_some_and(|shift| (self.s.tick + shift) % DAY == 0) {
            self.turn()?;
        }
        Ok(span)
    }
    // @spec ECO-NEXT-005, ECO-NEXT-008
    fn decide(&mut self, action: Action, id: &str) -> Result<(), Fault> {
        self.come_back()?;
        let c = self.rules.catalog;
        match action {
            Action::Buy { item, levels, .. } => {
                let price = self.cost(item, &levels);
                let back = self.back(item, &price);
                self.spend(&price);
                self.books.cycles += &back * 1000u32;
                let extra = self.receive(item, &levels, false)?;
                self.bought(id, item, &price, &back).free = extra.stated();
                self.give(NetworkRaises::PartyPay, id, extra.doublings)?;
            }
            Action::PlaceOrder => self.order(id)?,
            Action::Overclock => {
                self.start_overclock(id)?;
                self.gain(PassKind::Overclocks, 1);
            }
            Action::StartResearch { project, .. } => self.start(self.next(project), id.into())?,
            Action::PlanOn { order, ceiling } => {
                self.s.plan = Some(Plan { ceiling: ceiling.to_string(), order: order.iter().map(|&p| c.research[p].feature.clone()).collect() });
                self.ceiling = Some(ceiling);
            }
            Action::PlanOff => (self.s.plan, self.ceiling) = (None, None),
            Action::Learn { skill, .. } => {
                self.learn(skill, id)?;
                self.gain(PassKind::Skills, 1);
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
            // @spec ECO-LESSON-005, ECO-LESSON-006, ECO-QUEUE-001, ECO-QUEUE-005
            Action::StartTask(kind, companion) => {
                let companion = self.trainee(kind, companion);
                self.s.tasks.next.take_if(|n| n.item == c.tasks.kinds[kind].item);
                self.start_task(kind, id.into(), companion, true)?;
            }
            Action::NextTask(kind, companion) => {
                let companion = self.trainee(kind, companion);
                self.s.tasks.next = Some(NextTask { companion, item: c.tasks.kinds[kind].item.clone(), start_id: id.into() });
                self.pace = None;
            }
            Action::ChoosePair { result: (pair, result), .. } => {
                let held = self.paired(pair).is_some();
                self.change(|m| m.join((pair, result)))?;
                if held {
                    self.s.exchange = Some(false);
                }
                let chosen = self.rules.companions.map_or("", |m| &m.pairs[pair].results[result].item);
                self.note(id, if held { "pairExchanged" } else { "pairChosen" }, chosen);
            }
            Action::OpenOutpost { place, companion, .. } => {
                self.found(place, companion, id)?;
            }
            Action::LeadOutpost(place, companion) => {
                self.change(|m| m.lead(place, companion))?;
                self.name_leader(id, "leaderChanged", place, companion);
            }
            Action::SetAutoTasks(on) => self.s.tasks.auto = on,
            Action::ChooseBreakthrough(i) => {
                self.change(|m| m.choose(i))?;
                self.note(id, "breakthroughChosen", &c.breakthroughs[i].item);
            }
            Action::ChooseUniverse(line, _) => self.prefer(line),
            Action::ChooseHeart(law) => {
                self.change(|m| m.adore(law))?;
                self.note(id, "heartChosen", &c.universes.as_ref().map_or("", |u| &u.laws[law].item));
            }
            // @spec ECO-DAY-003
            Action::StartDaily(wait) => {
                let shift = (self.s.tick + wait).next_multiple_of(WEEK) - (self.s.tick + wait);
                if let Some(d) = &mut self.daily {
                    d.shift = Some(shift);
                }
                // @spec ECO-XP-009
                if let (Some(path), Some(p)) = (&self.rules.pass, &mut self.s.pass) {
                    // The list may have another first season by now. One that was already filled goes on.
                    if p.xp.is_none_or(|n| n == 0) {
                        p.item = path.next(&mut p.played);
                    }
                    p.weeks = Some(path.track(&p.item)?.weeks(self.s.tick, shift));
                }
                self.deal()?;
            }
            // @spec ECO-DAY-016
            Action::SwapGoal(kind) => {
                if let Some(at) = self.daily.as_ref().and_then(|d| d.goals.iter().position(|g| g.kind == kind)) {
                    let fresh = self.pick()?;
                    if let (Some(d), Some(fresh)) = (&mut self.daily, fresh) {
                        d.goals[at] = fresh;
                    }
                }
            }
            // @spec ECO-PASS-008
            Action::CollectPass => self.collect(id)?,
            // @spec ECO-DAY-014
            Action::OpenPrize(at) => {
                let prize = self.daily.as_mut().and_then(|d| d.prizes.iter().position(|p| p.at == at).map(|i| d.prizes.remove(i)));
                if let Some(prize) = prize {
                    self.pay_out(prize, id, "prize", "daily")?;
                }
            }
        }
        self.reward()
    }
    fn finish(mut self) -> (NetworksState, Vec<Effect>) {
        (self.s.cycles, self.s.cycles_remainder) = split(&self.books.cycles);
        (self.s.operations, self.s.ops_remainder) = split(&self.books.operations);
        (self.s.speed, self.s.price_level) = (self.speed.to_string(), self.price_level.to_string());
        [self.s.cores, self.s.memory, self.s.supplies, self.s.links] = self.counts.each_ref().map(BigUint::to_string);
        self.s.tasks.running = self.tasks.into_iter().map(|t| RunningTask {
            chosen: t.chosen.then_some(true), companion: t.companion, done: t.done.to_string(), item: self.rules.catalog.tasks.kinds[t.kind].item.clone(), pay: t.pay.to_string(), push: t.push, seconds: t.seconds, size: t.size.to_string(), start_id: t.start_id,
        }).collect();
        if let Some(u) = &mut self.s.universes {
            u.running = self.worlds.into_iter().map(|w| RunningUniverse { done: w.done.to_string(), laws: self.rules.named(w.line), number: w.number, size: w.size.to_string(), star: w.star }).collect();
        }
        self.s.daily = self.daily.zip(self.rules.daily.as_ref()).map(|(d, c)| Daily {
            done: d.done, goals: d.goals.into_iter().map(|g| Goal { done: g.done.to_string(), item: c.rule.kinds[g.kind].item, need: g.need.to_string() }).collect(), next: d.next as u64, prizes: d.prizes, shift: d.shift,
        });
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
        plan_from: c.plan_from.clone(), plan_skill: None, research: c.research.iter().filter(|p| known(&p.from)).cloned().collect(), rule_version: 4,
        stages: c.stages.iter().map(|s| SteppedStage { feature: s.feature.clone(), insights: s.insights, operations: s.operations.clone(), prices: s.prices, speed: s.speed, steps: s.steps.clone() }).collect(),
        start_cycles: c.start_cycles.clone(), state_version: 4, tree: vec![], upgrades: c.upgrades.iter().filter_map(upgrade).collect(),
    }
}

// @spec ECO-VER-019, ECO-VER-025, ECO-VER-031, ECO-MOVE-041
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
            // @spec ECO-MOVE-044, ECO-MOVE-045
            let wakes = rules.companions.is_some() && start.state_version < catalog.state_version;
            if wakes && start.state_version < 7 {
                (start.companions, start.pairs, start.exchange) = (Some(vec![]), Some(vec![]), Some(false));
            }
            // @spec ECO-MOVE-047, ECO-MOVE-048
            if wakes && start.state_version < 8 && rules.outposts.is_some() {
                (start.outposts, start.leader_change, start.spare_seconds) = (Some(vec![]), Some(false), Some(0));
            }
            // @spec ECO-MOVE-050, ECO-MOVE-051
            if wakes && start.state_version < 9 && rules.universes.is_some() {
                start.universes = Some(nothing_yet());
            }
            // @spec ECO-DAY-022, ECO-DAY-023
            if wakes && start.state_version < 11 && rules.daily.is_some() {
                start.daily = Some(no_goals());
            }
            // @spec ECO-PASS-017, ECO-PASS-018
            if wakes && start.state_version < 12 && let Some(path) = &rules.pass {
                if start.pass.is_some() {
                    return Err(Fault::InvalidState);
                }
                let first = path.first();
                let weeks = start.daily.as_ref().and_then(|d| d.shift).map(|shift| path.track(&first.item).map(|t| t.weeks(start.tick, shift))).transpose()?;
                start.pass = Some(Pass { weeks, ..first });
            }
            // @spec ECO-XP-014
            if wakes && start.state_version == 12 && let Some(path) = &rules.pass {
                let p = start.pass.as_mut().ok_or(Fault::InvalidState)?;
                if p.xp.is_some() || p.counts.is_some() {
                    return Err(Fault::InvalidState);
                }
                let goals = p.goals.take().ok_or(Fault::InvalidState)?;
                let xp = path.track(&p.item)?.moved(goals).ok_or(Fault::InvalidState)?;
                (p.counts, p.xp) = (Some(vec![]), Some(xp));
            }
            // @spec ECO-MOVE-053, ECO-MOVE-054
            if wakes && start.state_version < 10 && let Some(earlier) = &catalog.earlier_insights {
                let steps = earlier.iter().take(start.steps as usize).fold(0, |sum: u64, n| sum.saturating_add(*n));
                start.insights = start.insights.max(steps);
                start.paid_insights = Some(PaidInsights { steps, universes: 0 });
                if let Some(b) = &mut start.boost {
                    b.since = Some(start.tick);
                }
            }
            if settles || wakes {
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
            fresh.top_up()?;
            fresh.stages(older || settles || wakes, false)?;
            fresh.reward()?;
            (fresh, (0, 0))
        }
    };
    play(machine, &events, actions, &context, from, digest)
}

/// Prices one action without changing anything, and says what the machine does before and after it.
// @spec ECO-CON-028, ECO-CON-029, ECO-CON-030, ECO-MATE-010, ECO-VER-035
pub fn quote(input: QuoteInput<NetworksCatalog, NetworksState, NetworksMove>) -> Result<NetworksQuoted, Fault> {
    priced(&input.catalog, input.state, &input.action)
}
/// The same for a catalog that was read before.
pub fn priced(catalog: &NetworksCatalog, state: NetworksState, asked: &NetworksMove) -> Result<NetworksQuoted, Fault> {
    let rules = Rules::new(catalog)?;
    let mut machine = Networks::new(&rules, state, Counted::default())?;
    machine.follow()?;
    machine.raise();
    machine.top_up()?;
    let action = parse(asked, &rules, false)?.ok_or(Fault::Malformed)?;
    let refused = machine.refusal(&action);
    if let Action::StartTask(kind, companion) | Action::NextTask(kind, companion) = action && refused.is_none_or(|reason| reason == "slotBusy") {
        let offer = machine.offer(kind)?;
        let seconds = machine.lasts(&offer.size, offer.seconds);
        // The first time that a kind is done it pays Insights.
        let insights = if machine.finished(kind) > 0 { 0 } else { catalog.tasks.kinds[kind].insights };
        // @spec ECO-LESSON-008
        let companion = machine.trainee(kind, companion);
        let lessons = companion.as_ref().and_then(|_| machine.lessons(kind));
        // @spec ECO-POST-023
        let outpost = machine.pushed(companion.as_ref()).map(|i| machine.outposts()[i].item.clone());
        return Ok(NetworksQuoted::Task { allowed: refused.is_none(), companion, insights, lessons, outpost, pay: machine.paid(kind, &offer.pay, rules.tall).to_string(), reason: refused, seconds, size: offer.size.to_string() });
    }
    if let Some(reason) = refused {
        return Ok(NetworksQuoted::Refused { allowed: false, reason });
    }
    let (mut price, present) = (Some(machine.price(&action).to_string()), machine.output()?);
    let (mut most, mut seconds, mut insights, mut back) = (None, None, None, None);
    let (mut free, mut gift, mut buys) = (None, None, None);
    match action {
        Action::Buy { item, levels, .. } => {
            most = Some(machine.most(item, &machine.balance()).to_string());
            back = Some(machine.back(item, &machine.cost(item, &levels))).filter(|b| *b != BigUint::ZERO).map(|b| b.to_string());
            let extra = machine.receive(item, &levels, false)?;
            free = extra.stated();
            machine.give(NetworkRaises::PartyPay, "quote", extra.doublings)?;
            gift = machine.first_gift();
        }
        // @spec ECO-HAND-004
        Action::PlaceOrder => {
            price = None;
            let before = machine.books.effects.len();
            machine.order("order")?;
            buys = Some(machine.books.effects.split_off(before));
        }
        // As if this level alone had finished, whatever else runs.
        Action::StartResearch { project, .. } => {
            let (rule, next) = (&catalog.research[project], machine.next(project));
            let done = machine.s.research.iter().find(|r| r.feature == rule.feature).map_or(0, |r| r.level);
            seconds = Some(machine.length(&next)?);
            machine.change(|m| m.study(&rule.feature, done + 1, rule.bonus_bps))?;
        }
        Action::Learn { skill, .. } => {
            (price, insights) = (None, Some(machine.asks(skill)));
            machine.learn(skill, "quote")?;
            if rules.skills[skill].rule.effects.iter().any(|e| matches!(e.raises, NetworkRaises::PartyPay | NetworkRaises::ClimbPay)) {
                gift = machine.first_gift();
            }
        }
        Action::Rebuild { skills, .. } => {
            (price, insights) = (None, Some(skills.iter().map(|&k| machine.worth(k)).sum()));
            machine.change(|m| m.plant(&skills))?;
        }
        Action::ChoosePair { result: (pair, result), .. } => {
            (price, insights) = (None, Some(machine.joining((pair, result), machine.paired(pair))));
            machine.change(|m| m.join((pair, result)))?;
        }
        Action::OpenOutpost { place, companion, .. } => {
            (price, insights) = (None, catalog.outposts.as_ref().map(|o| o.places[place].cost));
            machine.found(place, companion, "quote")?;
        }
        Action::LeadOutpost(place, companion) => {
            price = None;
            machine.change(|m| m.lead(place, companion))?;
        }
        Action::ChooseBreakthrough(i) => {
            price = None;
            machine.change(|m| m.choose(i))?;
        }
        Action::ChooseUniverse(line, _) => {
            price = None;
            machine.prefer(line);
        }
        Action::ChooseHeart(law) => {
            price = None;
            machine.change(|m| m.adore(law))?;
        }
        Action::OpenPrize(at) => {
            price = None;
            if let Some(prize) = machine.daily.as_ref().and_then(|d| d.prizes.iter().find(|p| p.at == at)) {
                (gift, insights) = (prize.cycles.clone(), prize.insights);
            }
        }
        Action::CollectPass => {
            price = None;
            let waiting = machine.s.pass.as_ref().map_or(&[][..], |p| &p.rewards);
            let cycles = waiting.iter().filter_map(|r| r.cycles.as_ref()).map(|n| rules.amount(n)).collect::<Result<Vec<_>, _>>()?;
            gift = (!cycles.is_empty()).then(|| cycles.iter().sum::<BigUint>().to_string());
            insights = waiting.iter().filter_map(|r| r.insights).reduce(u64::saturating_add);
        }
        Action::StartDaily(_) | Action::SwapGoal(_) => price = None,
        _ => {
            let fresh = machine.overclock()?;
            machine.boost(fresh, "")?;
        }
    }
    let NetworksOutput { away, burn, companions, growing, growing_skills, labs, outposts, overclock, part_prices, rates, research_time, shares, tasks, universes, daily: _, pass: _ } = machine.output()?;
    Ok(NetworksQuoted::Allowed { allowed: true, away, back, burn, buys, companions, free, gift, growing, growing_skills, insights, labs, most, outposts, overclock, part_prices, present: Box::new(present), price, rates, research_time, seconds, shares, tasks, universes })
}
