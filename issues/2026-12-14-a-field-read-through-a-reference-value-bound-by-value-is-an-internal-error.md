# A field read through a `&T` value bound by `:=` from a deref or a call is an evaluator internal error

**Severity:** S1. A compiler internal error on valid input. `c := pp.*` with `pp : &&_Foo` binds the `&_Foo` that
`pp` refers to, and `c.n` then fails with the evaluator internal
"check_if_function_parameter_matches_argument: arg has no ExprInfo" instead of reading the field. The same read
compiles when the `&_Foo` comes from a reference binding (`c := p`) or from a function's `-> &_Foo` result.

**Target:** v0.2.90, with the read rule (decision 43, `plans/reference/VALUES_AND_OWNERSHIP.md`); v0.2.89 ships F1 with this open (coordinator ruling 2026-12-14 on the Fable model's advice).

**Cut blocker for v0.2.90** (coordinator ruling 2026-12-15 on the Fable model's advice, lane `v0290/p1b1b`): v0.2.90 is
not cut while this is open, because BORROW_CHECKER_COMPLETENESS P1b-1b makes the bare `a := s.r` bind such a value
(it was E0926). The fallback, if this is not fixed in time: keep the bare `a := s.r` as E0926 (revert P1b-1b's `:=`
field-read leaf, `field_read_binds_reference` in `evaluate_initialization_assignment`) and cut with it.

Found 2026-12-14 by the `v0289/rf1bfix` lane while checking that `rr.clone()` on a `&&T` receiver resolves the same
way for every `T` (VERDICTS-116 F1). It reproduces on the v0.2.88 seed and on the `rf1bfix` stage 1 at `d375467cb`.
Since F1's fix, `c := pp.clone()` gives the same `&_Foo` value and the same error. Before F1, `pp.clone()` on a `&&T` was E0610 (measured on the v0.2.88 seed for `&&i32` and `&&_Foo`: `No method "clone" on &_Foo`), so no program that compiled on v0.2.88 fails for this on v0.2.89: F1 adds a second way to make the value, not the defect.

## Reproducer

`issues/repros/2026-12-14-a-field-read-through-a-reference-value-bound-by-value-is-an-internal-error.yo`:

```yo
{ assert } :: import("std/assert");
_Foo :: struct(n : i32);
main :: (fn() -> unit)({
  f := _Foo(n : i32(1));
  p := &f;
  pp := &p;
  c := pp.*;
  assert(c.n == i32(1), "a field read through the copied reference");
});
export(main);
```

```text
error: check_if_function_parameter_matches_argument: arg has no ExprInfo
  --> issues/repros/2026-12-14-a-field-read-through-a-reference-value-bound-by-value-is-an-internal-error.yo:8:11
  |
8 |   assert(c.n == i32(1), "a field read through the copied reference");
  |           ^
```

| Binding of the `&_Foo` | `c.n` |
| --- | --- |
| `c := p` (a reference binding) | compiles, runs |
| `c := idf(p)`, `idf :: (fn(x : &_Foo) -> &_Foo)(x)` | compiles, runs |
| `c := pp.*` | the internal error above |
| `c := pp.clone()` (E0610 at `.clone()` before F1's fix) | the same internal error |
| `c := pp.clone(); d := c; d.n` | the same internal error |
| `c := pp.clone(); c.*.n` | compiles, runs |
| `(c : &_Foo) = pp.clone(); c.*.n` | compiles, runs |

On an `i32` or a `String` referent, `c.*` and a method call `c.len()` compile and run.

*2026-12-15:* since BORROW_CHECKER_COMPLETENESS P1b-1b (lane `v0290/p1b1b`) two more spellings bind such a value and
reach the same internal error at a later `.` read: a reference field copied bare (`c := h.r`, which was E0926 before)
and a generic call's reference result (`c := ident(&f)`, as before). `c.*.n` reads in both; a re-point `r = c` takes
the value.

## Root cause (partial)

A binding made from a reference binding or from a reference-returning call is marked as a reference binding
(`variable_set_is_ref`, `src/evaluator/exprs/initialization-assignment.yo`), and `c.n` reads through it. A `&T`
value from a deref (`pp.*`) or from the clone lowering is bound as a plain value whose type is `&_Foo`. The field
read on it then leaves the argument without an `ExprInfo`; `src/evaluator/exprs/property-access.yo` and the
diagnostics registry record the same internal error for a `.*` on a value that is not a reference. Not traced
further in `rf1bfix`: whether such a binding should be a reference binding or the read should go through the value
is the read rule's decision (decision 43), and the fix belongs with it.

## Test

When fixed: a run test with the table's rows in a `tests/` file, each reading `c.n`; it fails to compile before the
fix. Beside the reproducer table's rows, two more spellings bind the value since P1b-1b and get the same rows:

| Binding of the `&_Foo` | `c.n` |
| --- | --- |
| `c := h.r`, `h.r : &_Foo` a reference field | the internal error (E0926 at the binding before P1b-1b) |
| `c := ident(&f)`, `ident :: (fn(generic(T : Type), x : T) -> T)(x)` | the internal error |
