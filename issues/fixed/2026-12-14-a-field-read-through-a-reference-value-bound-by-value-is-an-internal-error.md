# A field read through a `&T` value bound by `:=` from a deref or a call is an evaluator internal error

**Severity:** S1. A compiler internal error on valid input. `c := pp.*` with `pp : &&_Foo` binds the `&_Foo` that
`pp` refers to, and `c.n` then fails with the evaluator internal
"check_if_function_parameter_matches_argument: arg has no ExprInfo" instead of reading the field. The same read
compiles when the `&_Foo` comes from a reference binding (`c := p`) or from a function's `-> &_Foo` result.

**Target:** v0.2.90, with the read rule (decision 43, `plans/reference/VALUES_AND_OWNERSHIP.md`); v0.2.89 ships F1 with this open (coordinator ruling 2026-12-14 on the Fable model's advice).

**Cut blocker for v0.2.90** (coordinator ruling 2026-12-15 on the Fable model's advice, lane `v0290/p1b1b`): v0.2.90 is
not cut while this is open, because BORROW_CHECKER_COMPLETENESS P1b-1b makes the bare `a := s.r` bind such a value
(it was E0926). The fallback, if this is not fixed in time: keep the bare `a := s.r` as E0926 (revert P1b-1b's `:=`
field-read leaf, `field_read_binds_reference` in `evaluate_initialization_assignment`) and cut with it. The fix below
(`v0290/s1-fieldread`) landed beside P1b-1b in the v0.2.90 union, so the fallback was not taken.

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

## Fix

Fixed 2026-12-15 on `v0290/s1-fieldread` (lane `v90-s1-fieldread`, base develop `239c917dc`). The bug reproduced on
develop's own stage 1 (`yo-f06953731`), so it is not P1b-1b's.

**Root cause.** The binding is right: the read rule copies the reference (`t := a.*` on `a : &mut &i32` copies the
reference `a.*` holds, `src/evaluator/utils.yo` `_ref_chain_collect`), so `c` is a value of type `&_Foo`, not a
reference binding. The read is what was missing. `plans/reference/VALUES_AND_OWNERSHIP.md` §4 says `r.x` reads
through a `&`/`&mut` reference, which has no members of its own. A reference BINDING is read at its pointee's type,
so `p.n` meets a struct. A reference VALUE is typed `&_Foo`, and the runtime field access in
`src/evaluator/exprs/property-access.yo` peeled raw pointers only: a `Reference` object matched no struct, tuple or
union arm. It fell to the "could not be resolved" fallback, which records no `ExprInfo`, so the consumer reported
the internal error (`arg has no ExprInfo`, `arg not evaluated`, `Failed to evaluate, got (c.n)`). A method call
worked because R-PROBE has a deref step for a reference-valued receiver. A field read had no such step.

The same gap failed every shape whose object is typed `&T` (each was an internal error on develop):

- `pp.*.n` (the rewrite of `pp.*` keeps the `&_Foo` type);
- `pp.n` on `pp : & &_Foo` (the bare read is the `&_Foo`);
- a `& &T` parameter's `pp.*` and `pp.n`;
- `c.1` on a `&(A, B)` value, `c.f.n` on a nested struct;
- `rr_idg(&p).n` and `rr_idg(&p).*.n` (a generic projection's result at `U := &_Foo`);
- `pp.n = v` on `pp : &mut &mut _Foo` ("Failed to evaluate left-hand side of assignment").

**The change** (`src/evaluator/exprs/property-access.yo`):

- `_read_through_reference_value`: when the evaluated object of `x.m` is typed `&T` and `m` is a member name (not
  `*`), the node is recorded rewritten (`note_rewritten_node`, same id) to `x.*.m`, with the star synthesized
  (`make_deref_expr`, as R-PROBE's deref step builds it). It is then evaluated as that chain, with the object reused
  (`mark_node_preevaluated`), one reference layer per star. In callee position a method stays the call's to resolve
  (R-PROBE reads through the receiver itself), so only a field is read through there.
- The `.*` arm for a place whose type is a reference now takes a synthesized star on an object of any shape. It
  already took R-PROBE's synthesized outer star of `r.*.*`. A written star keeps the atom-or-field shape gate, so
  `f(x).*` stays the projection call's deref.
- E0623 names the written object's own type (`_written_object_type`). `bxc.n` on `bxc : &Box(_Foo)` reads
  "`bxc` has type `&Box(_RrFoo)` … write `bxc.*.*.n`" and not the type below the synthesized star.

A member the referent lacks is the referent's own diagnostic (E0406, E0623). A write through a `&` reference value is
E0908 ("Cannot write `c.*.n`: `c` is a `&` borrow").

**Test.** `tests/ref-of-ref.test.yo` has four tests:

- "a field read on a reference value reads through it": the table's rows;
- "the siblings: a deref, a & &T name, a tuple, a nested field, a call, a parameter";
- "a member a reference value's referent lacks is the referent's error": E0406, E0623 and E0908;
- "a field write through a &mut &mut T writes the referent".

On develop's stage 1 the file fails to compile (`E0610: No matching call found for operator "+" with receiver type
"unit"` at `rr_param_read`, 0 of 14 ran). On the fix's stage 1 all 14 pass.

**Not covered by the test: P1b-1b's two spellings.** `c := h.r` and `c := ident(&f)` (the table under "Test") bind
the same `&_Foo` value, so `c.n` should take the same read; `tests/ref-of-ref.test.yo` has no row for either, and
neither was run on the union.

**Not covered: the element read.** `c(i)` on `c : &ArrayList(T)` bound the same way is E0606. It goes through the
call path, which this fix does not touch. It is filed as `issues/fixed/2026-12-15-an-element-read-on-a-reference-value-is-e0606.md`
(fixed since).
