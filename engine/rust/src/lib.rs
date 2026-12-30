//! SILICON's simulation engine. Three pure operations over canonical JSON bytes, for iOS, the Worker and tools.
//! The rules it follows are in docs/intent/economy. It reads no clock, file, network, locale or random source.

mod designs;
mod ffi;
mod foundation;
mod history;
mod machines;
mod model;
mod networks;
mod skills;

use serde::de::DeserializeOwned;
use serde::{Deserialize, Serialize};
use sha2::{Digest, Sha256};

use model::{DesignsState, EvaluateInput, MachinesState, NetworksState, SkillsState, State};

pub const LIMIT_BYTES: usize = 1 << 20;

/// Why an input could not be evaluated at all.
#[derive(Clone, Copy, Debug, PartialEq)]
pub enum Fault {
    VersionMismatch,
    Malformed,
    NumericLimit,
    InvalidState,
    ExhaustedMemory,
}
impl Fault {
    // @spec ECO-CON-010
    fn answer(self) -> Vec<u8> {
        let cause = match self {
            Fault::VersionMismatch => "versionMismatch",
            Fault::Malformed => "malformed",
            Fault::NumericLimit => "numericLimit",
            Fault::InvalidState => "invalidState",
            Fault::ExhaustedMemory => "exhaustedMemory",
        };
        format!(r#"{{"cause":"{cause}","result":"fault"}}"#).into_bytes()
    }
}

/// Reads canonical JSON. Writing the value again must give the same bytes, which rules out duplicate and unknown keys,
/// spacing, other key orders, fractions and exponents.
// @spec ECO-NUM-001, ECO-NUM-002, ECO-CON-018, ECO-NUM-003
fn read<T: DeserializeOwned + Serialize>(input: &[u8]) -> Result<T, Fault> {
    if input.len() > LIMIT_BYTES {
        return Err(Fault::ExhaustedMemory);
    }
    let value: T = serde_json::from_slice(input).map_err(|_| Fault::Malformed)?;
    if write(&value) == input { Ok(value) } else { Err(Fault::Malformed) }
}
fn write(value: &impl Serialize) -> Vec<u8> {
    serde_json::to_vec(value).expect("engine values always serialize")
}
fn answer(result: Result<impl Serialize, Fault>) -> Vec<u8> {
    match result.map(|value| write(&value)) {
        Ok(bytes) if bytes.len() <= LIMIT_BYTES => bytes,
        Ok(_) => Fault::ExhaustedMemory.answer(),
        Err(fault) => fault.answer(),
    }
}

// @spec ECO-CON-001
pub fn describe() -> Vec<u8> {
    let build = env!("CARGO_PKG_VERSION");
    format!(r#"{{"abiMajor":1,"engineBuild":"rust-{build}","features":[],"limits":{{"inputBytes":{LIMIT_BYTES},"outputBytes":{LIMIT_BYTES}}},"ruleVersions":[1,2,3,4,5,6,7],"stateVersions":[1,2,3,4,5,6,7]}}"#).into_bytes()
}

/// The versions a call names, read before its other fields. Everything is checked again when the call is read in full.
#[derive(Deserialize)]
struct Versions {
    catalog: Rule,
    state: Option<Format>,
}
#[derive(Deserialize)]
#[serde(rename_all = "camelCase")]
struct Rule {
    rule_version: u64,
}
#[derive(Deserialize)]
#[serde(rename_all = "camelCase")]
struct Format {
    state_version: u64,
}
/// The rule version of the catalog and the format of the state, if there is one.
// @spec ECO-VER-001
fn versions(input: &[u8]) -> Result<(u64, Option<u64>), Fault> {
    if input.len() > LIMIT_BYTES {
        return Err(Fault::ExhaustedMemory);
    }
    let v: Versions = serde_json::from_slice(input).map_err(|_| Fault::Malformed)?;
    Ok((v.catalog.rule_version, v.state.map(|s| s.state_version)))
}
/// Sound JSON for a combination of versions that no rules cover.
// @spec ECO-VER-003, ECO-VER-008, ECO-VER-009
fn mismatch(input: &[u8]) -> Vec<u8> {
    answer(read::<serde_json::Value>(input).and(Err::<(), _>(Fault::VersionMismatch)))
}

/// Reads a call and plays it. A digest of everything else ties a continuation to its call.
fn opened<C, S, M, K, T>(input: &[u8], play: impl FnOnce(EvaluateInput<C, S, M, K>, String) -> Result<T, Fault>) -> Result<T, Fault>
where
    EvaluateInput<C, S, M, K>: DeserializeOwned + Serialize,
{
    let mut value = read::<EvaluateInput<C, S, M, K>>(input)?;
    let continuation = value.continuation.take();
    let digest = Sha256::digest(write(&value)).iter().map(|b| format!("{b:02x}")).collect();
    value.continuation = continuation;
    play(value, digest)
}
// @spec ECO-CON-016, ECO-CON-017, ECO-VER-002, ECO-VER-007
pub fn evaluate(input: &[u8]) -> Vec<u8> {
    match versions(input) {
        Err(fault) => fault.answer(),
        Ok((1, None | Some(1))) => answer(opened(input, foundation::evaluate)),
        Ok((2, Some(1))) => answer(opened(input, machines::evaluate::<State>)),
        Ok((2, None | Some(2))) => answer(opened(input, machines::evaluate::<MachinesState>)),
        Ok((3, Some(1))) => answer(opened(input, designs::evaluate::<State>)),
        Ok((3, Some(2))) => answer(opened(input, designs::evaluate::<MachinesState>)),
        Ok((3, None | Some(3))) => answer(opened(input, designs::evaluate::<DesignsState>)),
        Ok((4, Some(1))) => answer(opened(input, skills::evaluate::<State>)),
        Ok((4, Some(2))) => answer(opened(input, skills::evaluate::<MachinesState>)),
        Ok((4, Some(3))) => answer(opened(input, skills::evaluate::<DesignsState>)),
        Ok((4, None | Some(4))) => answer(opened(input, skills::evaluate::<SkillsState>)),
        Ok((5..=7, Some(1))) => answer(opened(input, networks::evaluate::<State>)),
        Ok((5..=7, Some(2))) => answer(opened(input, networks::evaluate::<MachinesState>)),
        Ok((5..=7, Some(3))) => answer(opened(input, networks::evaluate::<DesignsState>)),
        Ok((5..=7, Some(4))) => answer(opened(input, networks::evaluate::<SkillsState>)),
        Ok((5, None | Some(5)) | (6, None | Some(5 | 6)) | (7, None | Some(5..=7))) => answer(opened(input, networks::evaluate::<NetworksState>)),
        Ok(_) => mismatch(input),
    }
}
pub fn quote(input: &[u8]) -> Vec<u8> {
    match versions(input) {
        Err(fault) => fault.answer(),
        Ok((1, Some(1))) => answer(read(input).and_then(foundation::quote)),
        Ok((2, Some(2))) => answer(read(input).and_then(machines::quote)),
        Ok((3, Some(3))) => answer(read(input).and_then(designs::quote)),
        Ok((4, Some(4))) => answer(read(input).and_then(skills::quote)),
        Ok((5, Some(5)) | (6, Some(6)) | (7, Some(7))) => answer(read(input).and_then(networks::quote)),
        Ok((_, None)) => Fault::Malformed.answer(),
        Ok(_) => mismatch(input),
    }
}
