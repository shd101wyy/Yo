# VERDICTS-126 — `comptime_int` is unbounded on PROOF_KERNEL K1's `BigNat`: every fold is exact at any size, a magnitude of 2^65536 or more is E0952, and an integer above a float's finite range is E1102 (design advisor Fable, 2026-12-21)

Status: **Adopted 2026-12-21 by the coordinator, under the maintainer's standing delegation to Fable. Implemented on `v0292/comptime-int`** (stacked on K1, `v0292/k1`), for v0.2.92 or, with K1, v0.2.93; it lands whole or not at all (§8). The registry rows are `VERDICTS-126.comptime-int-unbounded` and `VERDICTS-126.comptime-int-float-range` in `plans/DECISIONS.tsv`; they supersede `VERDICTS-124.comptime-int-interim-window`. It closes `issues/fixed/2026-12-20-comptime-int-is-64-bit-in-the-compiler-arithmetic-wraps-silently-and-a-larger-literal-is-a-parse-error.md`, and corrects VERDICTS-124's "K1 unifies" (§3, Q4).

The ruling follows as delivered. The design note it answers (`lanes/v92-comptime-int.md`) and the scratch paths it names are outside the tree; its line numbers are `v0292/comptime-int` `885d1d2e35`'s.

Fable consult, 2026-12-21. Design note read: `~/Workspace/Yo-wt/v0273/lanes/v92-comptime-int.md`. Branch read: `v0292/comptime-int` @ `885d1d2e35` (K1 `f945b53043` + develop `1b9722312b`); every `file:line` below is that head. Read-only: nothing was built or run. A row marked **[probe]** is a behaviour I derived from the code and the lane must run before relying on it.

## 1. Verdict

**GO.** The design is the one VERDICTS-124 built the seam for: the value is already text, only the operations were 64-bit, and the lane swaps the `u64` magnitude for a `BigNat` and turns the window check into a size cap. Implement it as written, with the amendments of §4. None of them changes the shape; two are correctness fixes to the note (A1, A2), one adds a gate (A7).

| Question | Decision |
| --- | --- |
| Q1 the cap | **Yes.** A magnitude of `2^65536` or more is E0952, kept and re-titled. Checked before the work where the size is known beforehand, and on every result (A1–A3) |
| Q2 integer above a float's range | **E1102, not `inf`.** The test is an exact integer comparison against the type's largest finite value (§3) |
| Q3 shift and bitwise impls | **Out of this lane, and adopted as its own lane**: option B of the question doc, prelude-only, stacked right after this one, in the release this one lands in |
| Q4 two spellings of a `u64` | **Out of this lane; filed with a reproducer.** VERDICTS-124's "K1 unifies" is wrong and the new VERDICTS doc says so (§3) |
| Q5 no `u64` fast path | **Agreed for the fold.** The literal reader tries `parse_raw_int` first (A4) |

## 2. Facts checked by reading

1. The fold's two entry points are the only arithmetic on a `comptime_int`: `_comptime_int_unary_fold` and `_comptime_int_binary_fold` (`src/evaluator/builtins/comptime-numeric-fns.yo:342`, `:392`), reached from `:744` and `:1021` before any pattern path. The typed path below them is untouched by this design.
2. `check_literal_fits` and `comptime_int_value_misfit` (`src/evaluator/values/integer.yo:43`, `:78`) both end in `.None => ()` / `.None => Option(String).None` when `parse_raw_int` cannot read the text. Today that arm is dead because E0952 stops the literal first. The moment a literal above `u64.MAX` is accepted it becomes "fits every type". The note's §4 closes it; it is the lane's one S1-shaped hazard.
3. `comptime_numeric_slot_type` (`integer.yo:106`) returns only a TYPE. For a float slot it returns the slot type and leaves the `IntLit` as it is (`:118`). That is why `generate_comptime_value` (`src/codegen/exprs/comptime-value.yo:228`) receives an `IntLit` at a float type, and why the note's codegen probe emitted `double … = 18446744073709551615;`. The float folds read only a `FloatLit` operand (`comptime-numeric-fns.yo:906–917`: `.Some(_) => Option(f64).None`), so a compile-time `f64` filled from an integer constant is probably an unknown value to them **[probe]**.
4. `_float_raw_to_int_raw` (`src/evaluator/calls/numeric-type.yo:144`) reads through `atof` and bounds the value to `[-2^63-1, 2^64)` for every target, `comptime_int` included.
5. `BigNat.shl` returns zero for a zero receiver before it allocates (`std/big-nat.yo:251`), and `shr` returns zero once the limb shift passes the length (`:273`). `bits()`, `cmp`, `div_rem`, `try_into(u64)` exist. Nothing recurses.
6. `plans/DECISIONS.tsv`: the status of a replaced row is `superseded-by <id>` and its check is `-`; the check column is comma-separated (`scripts/check-decisions.sh:9–20`). The note's §9 writes `superseded` and separates with `;`.
7. `plans/verdicts/` ends at VERDICTS-125 on develop and on every `v0291/`–`v0292/` branch on origin.
8. `.github/workflows/test.yml:640–656`: the docs job checks examples with the SEED when stage 1 is not in the build cache (a docs-only PR after a cache eviction).
9. The note's bitwise identities are correct. I re-derived all nine from `x < 0 ⇔ x = ~(|x| - 1)`: both negative, `&` is `-((A'|B')+1)`, `|` is `-((A'&B')+1)`, `^` is `A'^B'`; one negative, `a & ~B' = a ^ (a & B')`, `a | ~B' = -((B' ^ (B' & a)) + 1)`, `a ^ ~B' = -((a ^ B') + 1)`; `~x = -(x+1)`; the floor shift `-(((mag-1) >> n) + 1)`.
10. The four literal digit thresholds are right as "certainly over the cap" tests: `2^65536` has 19,729 decimal digits, 16,385 hex digits, 21,846 octal digits and 65,537 binary digits. A decimal literal of exactly 19,729 digits or an octal one of exactly 21,846 may be under the cap, so those are parsed and post-checked, as the note has it.

## 3. The decisions, with reasons

**Q1 — the cap is `2^65536`, E0952.**

- A cap is needed. Without one `__yo_comptime_int_shl(1, 4000000000)` is a 500 MB allocation and a squaring loop passes any size in 40 turns, well inside the loop budget. The cap is also what makes the text representation acceptable: every text conversion is O(d²), and the cap bounds d at 19,729 digits.
- 65,536 bits is the right size: eight times an RSA-8192 modulus, sixteen times what K1 sized `BigNat` for, and one fold at the cap is about 10^8 limb steps (two decodes and an encode at 4·10^7 each, K1 brief §5).
- It is a fixed constant, with no environment variable and no flag. The loop budget has one because a legitimate program can need more turns; no program in sight needs a 20,000-digit constant.
- The manual keeps "unbounded" and names the compiler's limit beside it, as it names the loop budget.
- Not 8,192: it would refuse `2^8192` itself, a constant a crypto test writes. Not "none": a hang is a worse diagnostic than E0952.

**Q2 — an integer beyond a float's range is E1102.**

- An integer has no infinity. A constant that silently becomes `inf` is a wrong value by the same standard VERDICTS-124 applied to a wrap.
- The rule, exact and total: the conversion is refused when the magnitude is greater than the type's largest finite value, which is an integer: `(2^53 - 1) << 971` for `f64` and `comptime_float` (the compiler holds a `comptime_float` as an `f64`), `(2^24 - 1) << 104` for `f32`. Build both from `u64` pieces (`BigNat.from(u64(9007199254740991)).shl(u32(971))`): the seed cannot read a wider literal. An integer inside the range converts by round-to-nearest as today and can never round to `inf`. The half-ulp band above `MAX`, which IEEE would round down to `MAX`, is refused too: the range reads `-MAX..=MAX`, the same shape as every integer E1102.
- It applies in three places with one helper: the `T(x)` cast, the float arm of `comptime_numeric_slot_type` (`integer.yo:118`, when the value is an `IntLit`), and a `comptime_float` target.
- A float literal is unchanged: `f64(1.0e400)` stays `inf`, and it stays the spelling of infinity (`comptime-value.yo:253` says it is the only one). The asymmetry is the point: `inf` is a value of the float domain and not of the integers.
- Exactness is not required of an in-range integer (`f64(9007199254740993)` rounds). That is today's rule and this lane does not change it.

**Q3 — the six `comptime_int` operator impls are their own lane.** Option B of `issues/questions/2026-12-21-should-comptime-int-implement-the-shift-and-bitwise-operators.md` is adopted. It is prelude-only after this lane, it changes the meaning of existing untyped constants (`F :: (1 << 31)`), and it owes its count, so it does not ride in this PR. It is stacked directly on this lane and ships in the same release (v0.2.92, or v0.2.93 with it). Two consequences for THIS lane: its bitwise and shift rows go through the `__yo_comptime_int_*` builtins, as the note plans; and the manual says, until that lane lands, that `<<`, `>>`, `&`, `|`, `^` and `~` on untyped constants are still `i32`'s (one sentence, which that lane deletes). That lane carries its own seed note: `src/` and `std/` rely on no untyped shift or bitwise fold outside `i64` until `SEED_VERSION` moves.

**Q4 — the two spellings stay out, and are filed.** This lane never puts a value above `u64.MAX` into a typed slot, so it neither widens nor narrows the gap. But the gap is not K1's to close and VERDICTS-124's "K1 unifies" was wrong: the two spellings are both inside 64 bits. File it in this lane with a reproducer, a generic value argument reached both ways (`X :: 18446744073709551615;` then `Foo(X)` against `Foo(u64(18446744073709551615))`) **[probe]**. Severity by what the probe shows: S2 if a valid program is rejected or one type has two instances, S3 if nothing is observable. Fix shape, for the lane that takes it: the slot coercion re-encodes the value into the slot type's convention, as the cast does, through one helper beside `comptime_numeric_slot_type` (pattern text for an integer slot, a `FloatLit` for a float slot). That is also the root fix for fact 3.

**Q5 — one fold path.** Agreed, and for a better reason than simplicity: with no fast path, every constant in `src/`, `std/` and `tests/` goes through the `BigNat` fold, so the whole existing corpus tests the new code (A7 turns that into a gate). A `u64` fast path would hide the new path from the corpus. It stays a named follow-up.

## 4. Amendments (each is required)

- **A1. The cap message is off by one.** The rule is "a magnitude of `2^65536` or more", so a 65,536-bit value (`2^65535`) is legal and the note's own row folds it. The note's message says "refuses a compile-time integer of 65536 bits or more". Write "of more than 65536 bits", and assert that text in the test.
- **A2. The post-check runs on EVERY result.** The note says `*` is refused "when `bits(a) + bits(b) - 1 > cap`" and "every other result after it is built". A product has `bits(a) + bits(b) - 1` or `bits(a) + bits(b)` bits, so when the sum minus one equals the cap the product can be one bit over and the note's wording lets it through. Rule: one `bits() > COMPTIME_INT_MAX_BITS` check on the result of every operator, unconditionally; the pre-checks for `*`, `<<` and a literal exist only to skip the work. Row: `(2^32769 - 1) * (2^32768 - 1)` is E0952, `2^32768 * 2^32767` folds.
- **A3. The literal pre-check counts significant digits.** Strip `_` and leading zeros before comparing the digit count with the threshold, or a 20,000-digit spelling of `1` is refused. The cap is on the magnitude, so it is symmetric: `-(2^65536)` is E0952, `-(2^65536 - 1)` folds.
- **A4. The literal reader tries `parse_raw_int` first.** `.Some(bits)` is today's path, byte for byte (the pattern text for a typed context, `u64(bits)` as text for a `comptime_int`). `.None` means "wider than 64 bits": in a typed context that is E1102 at once, with no `BigNat` parse and no cap check (no fixed-width type holds it); for a `comptime_int` it is `int_literal_magnitude`. This is one parse where the note has two, and the typed literal path does not change at all. Say so in the report if the code gives a reason against it.
- **A5. One display helper for a long value, used by E0952 and E1102 alike.** A value of more than 40 digits prints as its sign, its first 12 digits, `…` and `(<d> digits)`. The note elides in E0952 and asks about E1102: elide there too. A 19,729-digit diagnostic line helps nobody, and no existing golden moves because no value under the old window has more than 20 digits.
- **A6. The float fix is at the one emitter, and the lane proves it is the only one.** Accepted as written (an `IntLit` at a float type emits `raw` + `.0`, plus `f` for `f32`), in `generate_comptime_value`. Grep `_int_suffix`'s callers and every place codegen prints an `IntLit`'s text, and name each in the report. Run fact 3's probe (`(comptime(f) : f64) = 3; g :: (f * 2.0);`); if it is an unknown value, file it and point it at Q4's fix shape. Do not fix it here.
- **A7. A differential-emission gate.** Build stage 1 at the lane's base (`885d1d2e35`) once, then emit C for the lane's final tree with both binaries (`compile src/main.yo --emit-c --skip-c-compiler --std-path ./std`, each under the heavy lock) and diff. The lane's `src/` is seed-compatible, so the base binary compiles it. Expected diff: nothing but float-typed literals gaining `.0`. Every other hunk is a constant the new fold computes differently, and the lane explains or fixes each. Reason: a stacked draft PR runs no CI, so the fixpoint job will not see this change until the stack retargets, and the stage 1 that folds the compiler's own constants is a `BigNat` compiled by the seed. This is a correctness gate, not a measurement.
- **A8. Each new `ensures` is O(1).** After K0 a clause that can run is asserted in every build, the compiler's included. The helpers in `src/utils.yo` sit on the path of every constant: `ensures(r.starts_with("-") == (negative && !mag.is_zero()))` is fine; a clause that re-parses or re-renders the value is not.
- **A9. The records, corrected** (§6).

## 5. The other judgments

**Representation — approved.** Canonical decimal text, no new `EvalValue` variant, decode to `(sign, BigNat)`, fold, re-encode. Text identity stays exact for generic value arguments, 38 files keep matching `IntLit`, and the typed domain is not touched. Decode with `BigNat.from_str_radix(digits, u32(10))` after one leading `-`: it already refuses `_`, a prefix and a second sign, so a producer that writes non-canonical text becomes an unknown value, which is loud, and not a second key. The cost is O(d²) per fold per operand; A7 and the cap are what make that acceptable now. Named follow-ups, neither to be built or measured in this lane: F1, a `u64` fast path in the fold; F2, limbs carried beside the text.

**The seed constraint — approved, with three additions.**

- Write it where the next lane will look: a seed-gated follow-up entry in `plans/backlog/SEED_VERSION_AUTOMATION.md` ("`src/` and `std/` may spell a literal above `u64.MAX`, or rely on a fold outside -2^63..=2^64-1, once `SEED_VERSION` carries v0.2.92").
- `src/utils.yo` importing `std/big-nat` makes this the first `src/` module the seed's bundled std cannot satisfy: `yo check ./src` without `--std-path ./std` fails under the seed. `AGENTS.md` already calls the flag load-bearing; add the reason to `testing.instructions.md` in one line.
- Fact 8: until the seed moves, a docs-only PR that edits `SYNTAX.md` after a stage-1 cache eviction checks the big-literal example with the seed and fails. Accepted; the remedy is a rerun once develop's stage 1 is cached. Do not fence the examples `yo ignore` to avoid it: they are the manual's evidence.

The evidence that the seed compiles `BigNat` correctly (the oracle 17/17 under the seed) is the right evidence, and A7 adds the compiler's own constants to it.

**The test plan — approved, with these rows added.** All in `tests/comptime-overflow.test.yo`.

- *Anchors from a second implementation.* For each of the twelve binary operators and both unary ones, and each sign case, at three sizes (a little over 64 bits, about 200 bits, about 2,000 bits): operands and the expected value as pasted digits from CPython. `/` and `%` truncate in Yo and floor in Python, so compute them on magnitudes and apply the sign. Record the generating command in the lane note. No generator script and no new file.
- *Identities that need no oracle,* over about ten operands with every sign combination: `((a / b) * b) + (a % b) == a` with `a % b` taking `a`'s sign; `(a & b) + (a | b) == a + b`; `(a ^ b) == (a | b) - (a & b)`; `~a == (-a) - 1`; `((a >> n) << n) + (a & ((1 << n) - 1)) == a` for a negative `a` (through the builtins).
- *Aliasing.* Values whose low 64 bits are a small number must not behave as that number: `18446744073709551616 != 0`, `(18446744073709551616 + 5) != 5`, a `match` on `18446744073709551617` does not take the arm `1`, an index or slice start of `2^64 + 3` is out of range and not 3.
- *The cap's edges:* A2's two products; `((__yo_comptime_int_shl(1, 65535) - 1) * 2) + 1` folds and one more `+ 1` is E0952 (the post-check on `+`); `-(2^65536)`; a hex literal of 16,385 significant digits refused, the same value written with 100 leading zeros refused, `1` written with 20,000 leading zeros accepted; `0 << 4294967296` is `0`; a shift count above `u32` on a non-zero value is E0952.
- *The float edges:* the integer `(2^53 - 1) << 971` converts and equals `f64(1.7976931348623157e308)`, that integer plus one is E1102, both signs; `2^128` into `f32` is E1102 by cast and by slot; `comptime_int(f64(1.7976931348623157e308))` equals the 309-digit integer; `(f : f64) = 18446744073709551617` equals `18446744073709551616.0` at run time and at compile time.
- *Typed slots:* a 25-digit literal into `u8`, `i32`, `usize`, `u64`, `i64` and its negative into `i64`, each E1102 with A5's elided text where the value is longer than 40 digits.
- **[probe], file if real, not a gate:** `f32(1152921573326323713)` (2^60 + 2^36 + 1) compared at compile time and at run time. The compile-time path reads the text as an `f64` and narrows; C rounds the decimal once. If they differ it is an old defect in the 64-bit domain, with its own issue.

The reader audit in the note's §4 is the right list. Report it as VERDICTS-124 did: every file that matches `IntLit`, classed "reads the 64-bit pattern", "errors", "declines" or "fixed here", with a row for each one that changed.

Tier 1 as the note lists it, plus A7, plus `tests/big-nat-oracle.test.yo` on the lane's stage 1.

## 6. Records

- **This needs its own VERDICTS doc.** It replaces a VERDICTS row, sets two rules a user meets (the cap, and an integer into a float), and corrects a sentence of VERDICTS-124. The number is the next free one when the lane lands (126 today). VERDICTS-124 itself is a record and is not edited.
- **`plans/DECISIONS.tsv`**, three lines:
  - `VERDICTS-124.comptime-int-interim-window`: status `superseded-by VERDICTS-126.comptime-int-unbounded`, check `-`.
  - `VERDICTS-126.comptime-int-unbounded`, `decided`, tags `comptime,integers,diagnostics`: "A `comptime_int` folds exactly at any size on `BigNat`: its `IntLit` text is the canonical decimal of the true value; a magnitude of 2^65536 or more is E0952; a value with no 64-bit reading fits no fixed-width type (E1102)", anchor the new doc, check `tests/comptime-overflow.test.yo, E0952, E1102`.
  - `VERDICTS-126.comptime-int-float-range`, `decided`, tags `comptime,integers,floats`: "A `comptime_int` above a float type's largest finite value does not convert to it, by cast or by slot (E1102); a float literal out of range is still `inf`", same anchor, check `tests/comptime-overflow.test.yo, E1102`.
  - `plans/DECISIONS.none-baseline` does not move. Run `scripts/check-decisions.sh`.
- The question doc for Q3 gets its verdict (B, its own lane) in the same PR or in that lane's.
- The rest of the note's §9 stands: `SYNTAX.md` in both languages (with Q3's sentence), `yo-syntax.instructions.md`, the test file's header, the E0952 registry entry in both languages, the three cli-cases, the issue to `issues/fixed/`, `ROADMAP.md`'s row, `PROOF_KERNEL.md` §5's sentence.

## 7. The other side

- The cap is a new way for a correct program to fail. It is loud, it names the size, and the manual states it.
- Text in and text out on every fold is the slowest correct design. It is chosen because it is the smallest change and the directive is not to optimize now; F1 and F2 are named, and CI's `memory-ratchet` may move (re-baseline it, per the standing rule).
- Q2 refuses the half-ulp band IEEE would accept. A range that reads `-MAX..=MAX` is worth more than those values.
- Q3 leaves the manual saying "unbounded" while `1 << 70` on untyped constants is still refused, for as long as the two lanes are apart. They ship in one release, and the sentence in the manual covers the gap.

## 8. Fallback

The lane lands whole or not at all. If K1 or this lane misses v0.2.92 it moves to v0.2.93 unchanged, and the VERDICTS-124 window stays in between: a loud refusal, already triaged S2. No partial landing (a fold on `BigNat` with the old literal reader, or the reverse) is acceptable, because fact 2's dead arm opens in either half.
