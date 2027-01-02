# The `&T`-is-`Copy` read rule is complete only for `&str`

**Severity:** S2 — a shared reference read in a value position (a tuple element, a field read, a nested block's tail) is E0926 for every `&T` except `&str`, so code that copies a `&i32` or a `&Point` must spell around a rule the language already has

**2026-12-31, yo-b1d, C backend and `--backend llvm`:** narrowed. `field-read.yo`, `nested-block-tail.yo` and `nested-block-tail-str.yo` compile and run; `tuple-destructure.yo` is still E0926.

Filed 2026-11-30 by S3b-`str` PR B (lane s3b-b), per V0282-VERDICTS Q-A2.

## The rule and where it is implemented

VERDICTS-23 R1 and VERDICTS-76 decide that a shared reference `&T` is `Copy`: a reference binding or a reference
field read in a value position copies the reference. Today only `&str` gets that read everywhere, through three
str-only sites that the value-`str` alias introduced (decision 49 S2, "arm A2"), which PR B keeps and rewords:

- `src/evaluator/exprs/identifer-and-operator.yo` (`reads_reference`): a `&str` binding reads as the reference in
  every value position.
- `src/evaluator/exprs/property-access.yo` (`_reference_field_read_type`): a `&str` field reads as the reference.
- `src/evaluator/utils.yo` (`_lb_places_are_str_parameter_referents`): the E0912 exemption for a copy of a `&str`
  parameter returned as the result.

Every other `&T` falls back to the reference-binding rule (`r.*` for a whole-value read, E0926 otherwise).

## Reproducers (seed v0.2.81 and the PR B stage 1 agree)

`issues/repros/2026-11-30-reference-copy-read-rule/`:

1. `tuple-destructure.yo`: `(a, b) := (r, i32(2))` with `r : &i32`:

   ```text
   error[E0926]: `r` is a reference (`&i32`): reading the value it refers to is spelled `r.*`
   ```

   The `&str` twin (`(a, b) := (r, usize(2))` with `r : &str`) checks.
2. `field-read.yo`: `t := h.r` with `H :: struct(r : &i32)`:

   ```text
   error[E0926]: `h.r` is a reference (`&i32`): reading the value it refers to is spelled `h.r.*`
   ```

   The `&str` field twin checks.
3. `nested-block-tail.yo`: `t := { u := r; u }` with `r : &i32`:

   ```text
   error[E0926]: `u` is a reference (`&i32`): reading the value it refers to is spelled `u.*`
   ```

4. `nested-block-tail-str.yo`: the same with `r : &str`. Here A2 copies `u`, but the block's local-borrow
   bookkeeping still treats `u` as a borrow of a block local:

   ```text
   error[E0911]: Cannot end this block while its result borrows `u`: `u` is a local of the block and is dropped here, and `t` would read through it afterwards (decision 43; Rust's E0597).
   ```

A direct copy (`t := r; t`) and a `cond` over two reference parameters already check for `&i32`.

*2026-12-15:* reproducer 2 checks since BORROW_CHECKER_COMPLETENESS P1b-1b (lane `v0290/p1b1b`): a bare field read in a
`:=` initializer reads a reference field as the reference it holds
(`issues/fixed/2026-11-22-a-shared-reference-field-read-bare-is-e0926-instead-of-a-copy.md`). Rows 1, 3 and 4 stand.

## Fix

Generalize the three sites from `is_str_reference_type` to every shared reference type, so that one R1 read rule
serves `&str` and `&T` alike, and make a block's result that copies a reference out of a block local (row 4) carry
the referent's places, not the local's. Each reproducer becomes a row of `tests/`. The generalization is not part
of PR B (Q-A2: "do NOT generalize A2 in PR B").

## Related

- `issues/fixed/2026-11-10-a-reference-binding-initialised-from-another-is-e0926.md`
- `issues/fixed/2026-11-16-a-reference-payload-copied-to-a-local-in-its-arm-is-rejected.md`
- `issues/fixed/2026-11-22-a-shared-reference-field-read-bare-is-e0926-instead-of-a-copy.md`
- `issues/fixed/2026-11-27-a-bound-combinator-result-over-option-of-a-reference-is-rooted-in-the-lent-callback.md`
