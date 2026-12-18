# A `derive(T, Copy, Clone)` below a function that copies an element of `T` is not forced (E0901)

**Severity:** S2 — a valid program is rejected with E0901 whose help recommends the `derive` that is already there; whether it checks depends on where the `derive` sits in the module.

- Filed: 2026-12-18 by lane v91-gh-eval, from GitHub issue #2528 (found by markdown-yo's crossnote port).
- Status: fixed.

## Reproducer

```yo
{ ArrayList } :: import("std/collections/array-list");

_take :: (fn(xs : &ArrayList(Span)) -> Span)({
  (sp : Span) = xs.*(usize(0));
  sp
});

Span :: struct(
  start : i32,
  len : i32
);
derive(Span, Copy, Clone);

main :: (fn() -> unit)({
  (mut(xs) : ArrayList(Span)) = ArrayList(Span).new();
  _ := xs.push(Span(start : 1, len : 2));
  (a : Span) = _take(&xs);
  _ := a;
});

export(main);
```

```text
error[E0901]: use of moved value: cannot copy `(xs.(*))(usize(0))`, whose type `Span` is move-only (it is neither `Copy` nor `Clone`), and it cannot be moved either: it is borrowed from the value that holds it (an element, or a binding into another value).
  --> ref-before.yo:4:19
help: `Span` is neither `Copy` nor `Clone`, so it is move-only: give it `derive(Span, Copy, Clone)` to copy it implicitly, or move its whole owner.
```

The same file with `_take` below the `derive` checks. A parameter copy (`(b : Span) = a`) above the `derive` passes
only because it is a move.

## Root cause

A `derive` is a pending impl of its type (`plans/reference/LAZY_TOPLEVEL_BINDINGS.md` P7), forced by a method miss
or a trait-satisfaction miss on the type. Whether a copy of a value is implicit asks decision 36's flip,
`type_lacks_copy_for_flip` (`src/evaluator/trait-checking.yo`), which asks the trait registry whether `Span` is
`Copy` and forces nothing. Evaluated before the walk reaches the `derive`, `_take`'s body judged `Span` not `Copy`;
the element cannot be moved out of its owner, so the copy was E0901. The move-only side already forces its `Drop`
impls at the point the question is asked (`force_pending_move_only_impls`); the copy side had no counterpart. In a
large module the same happens to a copying function far below the `derive` when a function above the `derive`
calls it, which forces its body early (the markdown-yo renderer shape in the GitHub issue).

## Fix

`src/evaluator/context.yo`: every pending impl or derive that names `Copy` or `Clone` records its type head
(`g_pending_copy_kind_heads`, beside `g_pending_move_only_heads`), and `force_pending_copy_kind_impls_of(ty)` forces
those of `ty`'s head (through `force_pending_trait_impls_for_type_name`, which keeps its in-flight-impl guard and its
walk scoping) the first time the type's copy kind is asked. `type_lacks_copy_for_flip` calls it before computing an
answer, and `_type_lacks_clone_for_diagnostics` before saying "neither `Copy` nor `Clone`". It does not force while
an impl of the type is being registered (a derive's generated impls among them): `derive(Flags, Eq(Flags), Hash,
Clone); derive(Flags, Copy);` copies a `Flags` inside the first derive's `Eq` impl, before `Clone` is registered, and
forcing the second there failed its `Copy: Clone` check (`tests/derive.test.yo`). The head stays recorded for the
next copy. Derives now nest (a copy inside one forces another), so `derive`'s list of pending `Copy` targets is a
stack (`copy_pending_mark`/`truncate_copy_pending`) instead of being cleared on entry.

Test: `tests/lazy-toplevel-bindings.test.yo`, "an element copy above the derive that makes it Copy" (fails with
E0901 before the fix).
