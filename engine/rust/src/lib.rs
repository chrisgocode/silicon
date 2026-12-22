//! SILICON's simulation engine. Three pure operations over canonical JSON bytes, for iOS, the Worker and tools.
//! The rules it follows are in docs/intent/economy. It reads no clock, file, network, locale or random source.

mod ffi;
mod machine;
mod model;

use serde::Serialize;
use serde::de::DeserializeOwned;
use sha2::{Digest, Sha256};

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
    format!(r#"{{"abiMajor":1,"engineBuild":"rust-{build}","features":[],"limits":{{"inputBytes":{LIMIT_BYTES},"outputBytes":{LIMIT_BYTES}}},"ruleVersions":[1],"stateVersions":[1]}}"#).into_bytes()
}
// @spec ECO-CON-016, ECO-CON-017
pub fn evaluate(input: &[u8]) -> Vec<u8> {
    answer(read::<model::EvaluateInput>(input).and_then(|mut value| {
        // The digest ties a continuation to everything else in the call.
        let continuation = value.continuation.take();
        let digest = Sha256::digest(write(&value)).iter().map(|b| format!("{b:02x}")).collect();
        value.continuation = continuation;
        machine::evaluate(value, digest)
    }))
}
pub fn quote(input: &[u8]) -> Vec<u8> {
    answer(read::<model::QuoteInput>(input).and_then(machine::quote))
}
