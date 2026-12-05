# Should the integers keep `Shl(Self)` and `Shr(Self)`?

**Kind:** design question: an open decision, not a defect. Filed 2026-12-05
from the GENERIC_CONTRACT_MODEL GCM-1b ruling (Fable 5.2, 2026-12-05, risk 5).

## The question

Since GCM-1b, every integer implements both `Shl(Self)`/`Shr(Self)` and
`Shl(u32)`/`Shr(u32)`, so `i8(1) << i8(3)` and `i8(1) << u32(3)` both
compile. `Integer` requires only the `u32` pair, because a bound on both
makes `x << n` ambiguous (E0604). Rust has one count type for its generic
code and accepts any integer count only through separate impls. Should Yo
delete the `Self` pair, so a shift count is always a `u32`?

## What the ruling found

- **One count type is simpler to read and to bound.** A generic body and
  a concrete body would spell a shift the same way.
- **The `Self` pair is what an untyped literal count resolves to today.**
  Operator selection takes the first candidate whose right operand accepts the
  argument, and `Shl(Self)` is registered first, so `x << 1` on an `i8` reads
  `1` as an `i8`. Deleting the pair moves every literal count to `u32`.
- **Typed-count sites** that would need `u32(...)`: std 142, tests 37,
  docs 14 (the ruling's count). A `yo fix` migration could rewrite them.

## Recommendation

Delete `Shl(Self)` and `Shr(Self)` from the ten integers, with a `yo fix`
rewrite of typed counts, in GCM-2 or later. The literal-count tests GCM-1b
added (`tests/integer-shift-count.test.yo`) pin today's behaviour and would
change with it.
