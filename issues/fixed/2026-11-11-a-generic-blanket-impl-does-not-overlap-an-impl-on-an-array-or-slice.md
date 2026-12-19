# A blanket impl does not overlap a concrete impl on an array or slice type

**Severity:** S3: a duplicate-coverage impl is accepted silently (dispatch then picks one); no tree code hits it, but it leaves coherence rule 3's `?Sized` half untestable.

**Status:** FIXED 2026-12-19.

## Reproducer

```yo ignore
_CoAll :: trait(co_all : (fn(self : &Self) -> i32));
impl(generic(T : Type), T, _CoAll(co_all : (fn(self : &Self) -> i32)(i32(3))));
impl(Array(i32, 2), _CoAll(co_all : (fn(self : &Self) -> i32)(i32(4))));
main :: (fn() -> unit)(());
export(main);
```

`yo check` passes (v0.2.76 and the tree). The same pair with `impl(i32, ...)` reports E0612 "already implemented ... by the generic impl ... which covers it". With `T : ?Sized` and `impl([i32], ...)` the overlap is likewise not reported, though decision 49 says a `?Sized` blanket takes the unsized types.

## Root cause

Not investigated: `_check_concrete_impl_coherence` (`src/evaluator/values/impl.yo`) reports an overlap for primitive receivers but not for `Array(T, N)` / `Slice(T)` receivers.

## Test

None yet: it must fail before the fix. The row belongs in `tests/sized.test.yo` ("a blanket over a Type binder covers the sized types only") as `comptime_expect_error(impl([i32], _CoAll(...)), "already implemented")` with the `?Sized` blanket.

## Fix

`type_id_or_empty` (`src/types/`) had no `Array` arm, so an `Array(T, N)` receiver carried
an empty registry id: both the concrete coherence registration block
(`src/evaluator/values/impl.yo`, the `if(receiver_type_id != "")`) and the trait-registry
registration were skipped for arrays. `type_head_name_for_impl_forcing`
(`src/evaluator/context.yo`) likewise had no `Array` arm, so the generic impl's coverage
record never named the array head either. The `Array` arm (`[<elem>;<len>]`, and
`[<elem>;<lv>]` for a length-value length) and the `Array => "Array"` head name were added
(commit `451763a502`, on top of `6b5b36f5ec`).

Verified with `yo-base` (base `f40e838006`) vs `yo-wip2` (head `451763a502`): the
reproducer (`tmp/coh.yo`) is accepted on base and reports E0612 "already implemented" on
the fix; a concrete impl alone on an array (`tmp/coh8.yo`, E0610 "No method" on base)
checks clean on the fix; `tmp/coh3.yo` (the `[i32]` pair) keeps reporting E0612 on both.
The regression test "a ?Sized blanket overlaps a concrete impl on [T] or Array(T, N)" in
`tests/sized.test.yo` fails on base (0 of 24 ran: the expected "already implemented" at
`:140` never fired) and passes 24/24 on the fix.
