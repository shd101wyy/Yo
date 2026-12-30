# An impl-level `where` on `Option(&A)` is not checked at the call (`.copied()` on a non-`Copy` element)

**Severity:** S3 — the call is still rejected, but by an error raised inside the impl's body (E0901 for `.copied()`, "No method `clone`" for `.cloned()`) instead of an unmet bound at the user's call.

**Status:** fixed 2026-12-30 (v0.2.98) with `issues/fixed/2026-11-13-a-method-call-ignores-a-generic-impls-where-clause.md`: the call is E0610, names the impl and the bound, and its help is the one below: `.cloned()` where the element has `Clone`, else the `derive`. The CLI case `check-handle-element-get-is-e0901` is `check-handle-element-get-names-cloned` now.

Found 2026-12-08 by lane v86-p1p4 while sweeping STD_RUST_ALIGNMENT P-1 (the getters lend, and a copy out is spelled `xs.get(i).copied()` or `.cloned()`).

## Reproducer

`issues/repros/2026-12-08-copied-on-a-non-copy-element.yo` (needs the P-1 std):

```yo
{ ArrayList } :: import("std/collections/array-list");
{ assert } :: import("std/assert");
Holder :: struct(h : Rc(i32));
main :: (fn() -> unit)({
  mut(holders) := ArrayList(Holder).new();
  holders.push(Holder(h : Rc.new(i32(4))));
  first := holders.get(usize(0)).copied();
  assert(first.is_some(), "an element");
});
export(main);
```

```
error[E0901]: use of moved value: cannot copy what `Option(&T).copied` copies (its element), whose type `Holder` ...
note: raised here, inside the standard library
     --> std/prelude.yo:8846:36
     |
8846 |       .Some(r) => Option(A).Some(r.*),
```

`xs.get(i).cloned()` on an element without `Clone` fails the same way, as "No method `clone`" inside the body
(`tests/move-only.test.yo`, the `comptime_expect_error(xs.get(usize(0)).cloned(), "No method \"clone\"")` row).

## Root cause

`std/prelude.yo` registers both methods on a generic impl whose bound is on the impl, not on the method:

```yo ignore
impl(generic(A : Type), where(A <: Copy), Option(&A), copied : ...);
impl(generic(A : Type), where(A <: Clone), Option(&A), cloned : ...);
```

Method lookup on `Option(&Holder)` matches the impl's head (`Option(&A)` with `A := Holder`) and never asks the impl's `where`, so the body is specialized at an `A` that does not satisfy it.
A `where` written on the method itself is checked at the call: `xs.iter().copied()` on an `ArrayList(Rc(i32))` is `E0602: Type Rc(i32) does not implement required trait Copy` at the user's `.copied()`, and moving the bound onto `Option(&A).copied` (`copied : (fn(self : Self, where(A <: Copy)) -> Option(A))`) does the same (checked with the P-1 stage-1 binary).

## Mitigation in the P-1 PR

The E0901 is reported at the user's call (`_reported_at_user_call`), its subject is the place the dereference copies (no longer "a `&mut` borrow"), and its help names `.cloned()` when the element has `Clone` (`_copying_accessor_info` maps `copied` to its `cloned` sibling) or the `derive` when it does not.
`tests/cli-cases/check-accessor-copy-no-clone-names-derive` and `check-handle-element-get-is-e0901` pin that.

## Fix direction

Ask a generic impl's `where` when a method lookup selects one of its methods, and report an unmet bound at the call as the method-level `where` does.
The P-1 PR keeps the bound on the impl: moving it onto the method today trades the E0901 above, whose help names `.cloned()`, for a bare E0602 with no help.
The fix should carry the decision-20 help (`_accessor_help_sentence`) onto the E0602, so `xs.get(i).copied()` on a `Clone` element still says to write `.cloned()`.
A test: `comptime_expect_error(holders.get(usize(0)).copied(), "does not implement required trait Copy")` in `tests/option-result-combinators.test.yo` fails today (the message is the body's E0901) and passes after.
