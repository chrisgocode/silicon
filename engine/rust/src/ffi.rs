//! The C and WebAssembly boundary, version 1.
//!
//! The caller reserves an input buffer, fills it and calls an operation. The answer is a 4-byte little-endian length
//! followed by that many bytes. The caller copies it and releases it once. A null answer means the engine panicked and
//! the caller must discard the instance. In WebAssembly a panic traps instead.

use std::panic::{AssertUnwindSafe, catch_unwind};
use std::slice;

#[unsafe(no_mangle)]
pub extern "C" fn silicon_abi() -> u32 {
    1
}
/// Reserves `length` zeroed bytes for an input.
#[unsafe(no_mangle)]
pub extern "C" fn silicon_reserve(length: usize) -> *mut u8 {
    Box::into_raw(vec![0u8; length].into_boxed_slice()).cast()
}
/// Clears and releases an input buffer.
///
/// # Safety
/// `input` must come from `silicon_reserve(length)` and be released only once.
#[unsafe(no_mangle)]
pub unsafe extern "C" fn silicon_release(input: *mut u8, length: usize) {
    if !input.is_null() {
        // SAFETY: The caller promises this is the buffer that `silicon_reserve` returned for this length.
        let mut buffer = unsafe { Box::from_raw(std::ptr::slice_from_raw_parts_mut(input, length)) };
        buffer.fill(0);
        std::hint::black_box(&buffer);
    }
}
/// Clears and releases an answer.
///
/// # Safety
/// `answer` must come from an operation and be released only once.
#[unsafe(no_mangle)]
pub unsafe extern "C" fn silicon_release_answer(answer: *mut u8) {
    if !answer.is_null() {
        // SAFETY: Every answer starts with its own 4-byte length and was allocated as one buffer of that size.
        unsafe {
            let length = u32::from_le_bytes(*answer.cast::<[u8; 4]>()) as usize + 4;
            silicon_release(answer, length);
        }
    }
}
fn hand_over(work: impl FnOnce() -> Vec<u8>) -> *mut u8 {
    catch_unwind(AssertUnwindSafe(|| {
        let body = work();
        let mut framed = Vec::with_capacity(body.len() + 4);
        framed.extend_from_slice(&(body.len() as u32).to_le_bytes());
        framed.extend_from_slice(&body);
        Box::into_raw(framed.into_boxed_slice()).cast()
    }))
    .unwrap_or(std::ptr::null_mut())
}
#[unsafe(no_mangle)]
pub extern "C" fn silicon_describe() -> *mut u8 {
    hand_over(crate::describe)
}
/// # Safety
/// `input` must point to `length` readable bytes that do not change during the call.
#[unsafe(no_mangle)]
pub unsafe extern "C" fn silicon_evaluate(input: *const u8, length: usize) -> *mut u8 {
    // SAFETY: The caller promises a readable buffer of this length.
    hand_over(|| crate::evaluate(unsafe { slice::from_raw_parts(input, length) }))
}
/// # Safety
/// `input` must point to `length` readable bytes that do not change during the call.
#[unsafe(no_mangle)]
pub unsafe extern "C" fn silicon_quote(input: *const u8, length: usize) -> *mut u8 {
    // SAFETY: The caller promises a readable buffer of this length.
    hand_over(|| crate::quote(unsafe { slice::from_raw_parts(input, length) }))
}
