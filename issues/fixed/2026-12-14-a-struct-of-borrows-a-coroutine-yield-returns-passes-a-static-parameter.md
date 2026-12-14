# A struct of borrows a coroutine's `yield` returns passes a `static` parameter

**Severity:** S1 — memory unsafety in a program `yo check` accepts: a field of the resume argument, a struct of borrows, is stored where a `static` reference is required and read after the consumer freed the place.

**Status: FIXED** on `v0289/coro` (the review fixes of 2026-12-14), before C-1 merged.

Found while settling review question Q1 on `v0289/coro` at `824cfc4e3` (VERDICTS-117, "Required in C-1", item 4).

## Symptom

`tmp/fixme.yo`:

```yo
World :: struct(load : i64);
Feed :: struct(world : &World, n : i64);
(mut(G) : Option(&(World, static))) = .None;
keep_static :: (fn(r : &(World, static)) -> unit)({
  G = .Some(r);
});
c_feed :: (fn() -> Impl(Coroutine(Feed)(Yield := i64, Return := unit)))(
  coro((first : Feed) => {
    f := yield(i64(0));
    keep_static(f.world);
  })
);
```

```text
$ yo check tmp/fixme.yo   # 824cfc4e3's stage 1
check: tmp/fixme.yo — evaluator OK
```

The parameter's twin, `keep_static(first.world)`, is E0923 ("the value holds `first#v1`"), and so is a store `G = .Some(f.world)` (by a path that reads the field's type).

## Root cause

A `yield` at a reference resume type carries the rigid origin `yield#<id>` (VERDICTS-117), but only that case: `yield_reference_mode` is `.None` at a struct-of-borrows `R`, so `_origin_of_into` (`src/evaluator/utils.yo`) has no arm for the `yield`, its value's origin is empty, and the empty origin is `static`. `f := yield(…)` therefore bound `f` with no root, and the call rule's `static` check accepted `f.world`.

## Fix

A `yield` whose resume type carries an origin without being a reference records its origin's declaration (`note_yield_origin`, `src/expr-info.yo`), and `_origin_of_into` gives its value the same rigid root `yield#<id>`, never the empty origin.

## Tests

`tests/coroutines.test.yo`, "a struct of borrows a yield returns is never static (C16, O10, E0923)" (accepted before the fix) and its parameter twin.
