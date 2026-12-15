# An element read `c(i)` on a reference VALUE is E0606

**Severity:** S2 — a valid program is rejected: `c(i)` with `c : &ArrayList(T)` bound by value (`c := pp.*` on
`pp : & &ArrayList(T)`) is E0606 "c is not callable", while the explicit `c.*(i)` compiles; the help does not name
the `.*`.

Found 2026-12-15 by the `v90-s1-fieldread` lane, as a sibling of
`issues/fixed/2026-12-14-a-field-read-through-a-reference-value-bound-by-value-is-an-internal-error.md`. That fix
made a member read `c.x` on a reference value read through it (`c.*.x`); an element read is the call path's, which
the fix does not touch. Reproduces on develop `239c917dc` (stage 1 `yo-f06953731`) and on `v0290/s1-fieldread`.

## Reproducer

`issues/repros/2026-12-15-an-element-read-on-a-reference-value-is-e0606.yo`:

```yo
{ assert } :: import("std/assert");
{ ArrayList } :: import("std/collections/array-list");
main :: (fn() -> unit)({
  mut(xs) := ArrayList(i32).new();
  xs.push(i32(7));
  p := &xs;
  pp := &p;
  c := pp.*;
  assert(c.*(usize(0)) == i32(7), "the explicit c.*(i)");
  assert(c.len() == usize(1), "a method through the reference value");
  assert(c(usize(0)) == i32(7), "an element read through the reference value");
});
export(main);
```

```text
error[E0606]: c is not callable: it has type &ArrayList(i32).
   --> issues/repros/2026-12-15-an-element-read-on-a-reference-value-is-e0606.yo:11:10
   |
11 |   assert(c(usize(0)) == i32(7), "an element read through the reference value");
   |          ^
```

## Root cause

`plans/reference/VALUES_AND_OWNERSHIP.md` §4: "`r.x`, `r.m()` and `r(i)` read through a `&`/`&mut` reference `r`".
A reference BINDING is read at its pointee's type, so `p(i)` reaches the Index dispatch with `ArrayList(i32)`. A
binding whose VALUE is a reference (`c := pp.*`, the read rule copies the reference) is typed `&ArrayList(i32)`:
the valueless-callee arm of `src/evaluator/calls/function.yo` (`is_array_type(&callee_ty) || has_index_impl(...)`)
finds no `Index` impl on the reference type and falls to `_not_callable_error`. A method call reads through it
(R-PROBE's deref step) and, since the fix above, so does a field read; the element read has no such step.

## Fix direction

At the index dispatch, a callee whose type is a reference reads through it as the field read does: the call is
recorded rewritten (`note_rewritten_node`) to `c.*(i)` with a synthesized star (`make_deref_expr`), which the `.*`
arm reads as the referent, and dispatched as that. A test in `tests/ref-of-ref.test.yo` reads `c(i)` on such a
binding, and its `&mut` twin writes `c(i) = v`.
