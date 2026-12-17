# A `&T` reference field bound bare (`a := s.r`) is E0926 instead of a copy

**Severity:** S3 — `a := s.r` with `r : &T` is rejected although `&T` is `Copy`; the annotated `(a : &T) = s.r` is accepted, so the bare and annotated forms disagree.

Found while implementing VERDICTS-76 Q1 (the Fable review's edge-case row 14, left to the VERDICTS-75 §8
PR).

```yo ignore
S :: struct(r : &i32, n : i32);
main :: (fn() -> unit)({
  x := i32(1);
  s := S(r : &x, n : i32(0));
  a := s.r; // E0926
  _v := a.*;
});
export(main);
```

```
error[E0926]: `s.r` is a reference (`&i32`): reading the value it refers to is spelled `s.r.*`
  --> r14.yo:5:10
  |
5 |   a := s.r;
  |          ^
help: write `s.r.*`; `s.r.field`, `s.r.method()` and `s.r(i)` read through it, and `f(s.r)` passes it to a reference parameter
```

## Root cause

A reference field read (decision 43 step 2 N1e-2) reads as the place it refers to at every position that
is not a reference slot; a bare `:=` initializer is not one (the R-TAIL chain only admits reference
bindings, lends and projection calls as leaves), so the read is E0926.

## Required behaviour

`a := s.r` copies the `&T` (both spellings), with `a`'s origin the field's; a `&mut` field stays a
partial move (E0901, decision 19).

## Fix (2026-12-15, lane `v0290/p1b1b`, BORROW_CHECKER_COMPLETENESS P1b-1b)

A bare field read in a `:=` initializer (and on the right of R-ASSIGN's `r = e`) is registered as a reference-reading
leaf for its evaluation (`field_read_binds_reference`, `chain_ref_leaf_register_node`), so a reference field reads as
the reference it holds, `&T` with the field's origin: `a := s.r` binds the copy, as `(a : &T) = s.r` does. Codegen
takes the field's pointer (`is_reference_read_init`). A field of any other type reads as before. A `&mut` field stays a
partial move (E0901, "it is a field of another value"). Tests: `tests/borrow-spelling.test.yo` ("`r = h.r` re-points to
the reference a field holds, and `a := h.r` copies it"), `tests/origins/unsound/p1b-repoint-field-read-pos-two-stmt.yo`
(`t := h.r; r = t;`, runs under ASan). `bs_reference_field_read` now spells the E0926 with an operator
(`v.at + i32(1)`). A read through the copied binding with `.` (`a.n`) was the S1
`issues/fixed/2026-12-14-a-field-read-through-a-reference-value-bound-by-value-is-an-internal-error.md`, fixed beside
P1b-1b in v0.2.90 (`v0290/s1-fieldread`); `a.*.n` reads.
