#pragma once
#include <stddef.h>
#include <stdint.h>

// The boundary that engine/rust/src/ffi.rs describes. An answer is a 4-byte little-endian length and that many bytes.
// The caller releases it once. A null answer means the engine failed.
uint32_t silicon_abi(void);
void silicon_release_answer(uint8_t *_Nullable answer);
uint8_t *_Nullable silicon_describe(void);
uint8_t *_Nullable silicon_evaluate(const uint8_t *_Nonnull input, size_t length);
uint8_t *_Nullable silicon_quote(const uint8_t *_Nonnull input, size_t length);
