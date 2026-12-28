# A `Box(Dyn(Iterator(...)))` over a generic iterator that owns data is rejected with E0908 on a synthesized binding

**Severity:** S2 — a valid program is rejected: a std iterator that owns its
list (`ArrayList(T).into_iter()`) cannot be erased behind `Dyn(Iterator)`,
and the error points at line 1 and a compiler-made name.

**Status:** fixed for v0.2.96: the receiver is an owned local, as the other arguments are.
A struct that borrows a local is still refused behind a `Dyn` that names no origin, with E0912 at its construction. Test: `tests/dyn.test.yo`, "a dyn over a generic impl whose receiver holds data
writes the value itself".

Found 2026-12-09 while writing the `yo effects` fixtures of LH-5a
(`plans/backlog/LEXICAL_HANDLERS.md`).

## Reproducer

```yo
{ ArrayList } :: import("std/collections/array-list");
{ println } :: import("std/fmt");
main :: (fn() -> unit)({
  mut(xs) := ArrayList(i64).new();
  xs.push(i64(4));
  (it : Box(Dyn(Iterator(Item := i64)))) = dyn(Box.new(xs.into_iter()));
  println(`made`);
});
export(main);
```

```text
error[E0908]: Cannot pass `__yo_dyn_receiver_next` as the `self : &mut Self` receiver: `__yo_dyn_receiver_next` is a `match` or `for` binding, which borrows its value, and holds data (ArrayListIntoIter(i64)) that its owner still holds. The callee writes it, and the write would land in the borrowed copy alone. To change it, copy it into a local first (`q := __yo_dyn_receiver_next.*;`) and write the copy; to write a `for` element in place, loop with `for(&mut xs, __yo_dyn_receiver_next => ...)`.
  --> tmp/fixme-dyniter.yo:1:1
```

A user iterator whose fields own nothing (`Count :: struct(i : i64)`, as in
`tests/dyn.test.yo`'s "a Box(Dyn(Iterator(Item := T))) steps by next") is
accepted, and so is a non-generic impl: the error needs a GENERIC impl
(`ArrayListIntoIter(T)`'s `Iterator`) and a receiver that holds owned data
(its `_list : ArrayList(T)`).

## Cause

`_generic_impl_method_for_dyn` (`src/evaluator/values/dyn.yo`) specializes
the generic impl's method by evaluating a synthetic call on a synthetic
receiver variable, `__yo_dyn_receiver_<m>`. The parameters after the
receiver are added as owning locals (`add_variable_to_env(..., false, true,
true, false, ...)`, with the comment "a non-owning binding reads as a
`match`/`for` binding, which may not be lent `&mut` (E0908)"), but the
receiver itself is added non-owning (`..., false, true, false, false, ...`).
A `self : &mut Self` method on a receiver type that owns data then trips the
very E0908 that comment describes.

## Expected

The program compiles: add the receiver as an owning local, as the other
synthetic arguments are. A test in `tests/dyn.test.yo` erases
`ArrayList(i64).into_iter()` behind `Box(Dyn(Iterator(Item := i64)))` and
steps it.
