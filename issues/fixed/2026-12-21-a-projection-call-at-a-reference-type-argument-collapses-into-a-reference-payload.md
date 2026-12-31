# A projection call at `T := &U` passed into a `&T` payload collapses to `&U` (E0601 "Expected `&&str`, Given `&str`")

**Severity:** S2 — the read walk over any list of references (`for(&xs, …)`, `xs.iter()` over an `ArrayList(&str)`) failed to compile inside `std`, and so did any generic body that wraps a reference-returning call at a reference type argument (`.Some(self.cell.get())`).

- Found 2026-12-21 by lane `v91-strings-collect` (STD_RUST_ALIGNMENT P-3, `collect(ArrayList(&str))`) once C1's allow-list opened `ArrayList(&str)`; the user-type reproducer below fails on develop `d24d007546` as well.

## Reproducer

```yo
{ println } :: import("std/fmt");
Cell1 :: (fn(comptime(T) : Type) -> comptime(Type))(struct(x : T));
impl(generic(T : Type), Cell1(T), get : (fn(self : &Self) -> &T)(&self.x));
main :: (fn() -> unit)({
  c := Cell1(&(str, static))(x : "hi");
  o := Option(& &(str, static)).Some(c.get());
  _ := o;
});
export(main);
```

```
error[E0601]: Incompatible types for field "value":
- Expected: &&str
- Given  : &str
```

`y := c.get()` binds `y : &&str` correctly (compiling this `Cell1` reproducer then meets a separate codegen bug, `issues/fixed/2026-12-21-a-generic-field-lend-at-a-str-reference-type-argument-returns-the-field-value-in-c.md`); only a projection call in a position that wants a reference (a payload, a field, a `&T` parameter) collapsed. In `std`, `ArrayListIter.next`'s `.Some(self._list.index(at))` is this shape, so `for(&xs, …)` over an `ArrayList(&str)` reported the error at `std/collections/array-list.yo`.

## Root cause

The read rule for a projection's result (`_projection_result_as_reference`, `src/evaluator/exprs/dispatch.yo`): where the position wants a reference, the call is retyped from the place it names (`U`) to the reference value it returns (`&U`). The retyping was skipped when the place's type was already a borrow (`!t_slot_is_borrow(&pr_info.ty())`), a guard meant for a node an inner evaluation had already retyped (a one-expression block shares its tail's id). At `T := &U` the place itself is typed `&U`, so the guard took the fresh place for an already-retyped value and the call stayed `&U`.

## Fix

The guard reads whether the node was retyped in this evaluation: `_projection_result_as_reference` takes the node's reference-read mark before it clears it, and skips only a node that is both marked and borrow-typed. `_evaluate_expression_raw_wrapper` clears the mark of the node it is about to evaluate, so a mark left by an earlier evaluation (another specialization of a generic body) is not read as this one's.

Test: `tests/collections/getters-lend.test.yo`, "a projection call fills a reference payload at T := &str" (`Option(& &str).Some(xs.index(i))` and `xs.iter().next()` over an `ArrayList(&str)`: E0601 before, passes after); the read walks of `tests/string/collect-views.test.yo`.
