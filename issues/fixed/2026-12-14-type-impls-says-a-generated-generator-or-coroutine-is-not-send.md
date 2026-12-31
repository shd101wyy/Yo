# `Type.impls(type_of(x), Send)` is false for every generated generator and coroutine

**Severity:** S3. A reflection query disagrees with the bound check on the same value: `Type.impls(type_of(g), Send)` is `false` for a generator or coroutine whose captures and crossing locals are all `Send`, while a `where(T <: Send)` bound accepts the same value (COROUTINES C7, GENERATORS G7). No program is miscompiled; a `comptime_assert` written with `Type.impls` fails.

Found 2026-12-14 on `v0289/coro3` (`7f219c11b`, stage 1 sha256 `758a6a1b…`) when `tests/coroutines.test.yo`'s CV-1a `Send` test stopped the batch from compiling.

## Reproducer

`tmp/fixme.yo`:

```yo
nums :: (fn(n : i64) -> (g : Impl(Iterator(Item := i64))))(
  gen({ n }() => {
    mut(i) := i64(0);
    while(i < n, {
      yield(i);
      i = (i + i64(1));
    });
  })
);
needs_send :: (fn(generic(T : Type), x : &T, where(T <: Send)) -> unit)(());
main :: (fn() -> unit)({
  g := nums(i64(3));
  needs_send(&g);
  comptime_assert(Type.impls(type_of(g), Send), "gen Send");
});
export(main);
```

```text
error: gen Send
   --> tmp/fixme.yo:14:3
   |
14 |   comptime_assert(Type.impls(type_of(g), Send), "gen Send");
   |   ^^^^^^^^^^^^^^^
```

`needs_send(&g)` checks clean. A `coro` at `R = i64` with an `i64` capture behaves the same.

## Root cause

The two answers came from two different questions, and the bound's was the wrong
one. `type_of(g)` is the opaque `Impl(Iterator(...))`. `Type.impls` asked the
opaque type itself, which lists `Iterator` alone, so `Send` was `false`. The
bound check skipped every type that is a `SomeT`, an opaque value type included,
so `needs_send` accepted any generator
([a `Send` bound is not checked on an opaque value](2026-12-25-a-send-bound-is-not-checked-on-an-opaque-value.md)).

## Fix

A marker trait of an opaque value type is answered by the hidden type, for the
query and for the bound (`src/evaluator/trait-checking.yo`).

## Tests

`tests/coroutines.test.yo`, "the checks of a coroutine's clauses add no frame
field: it stays Send (CV-1a)", asks both ways and gets one answer. The coroutine
the test used before holds a `&World` across its `yield`, which is not `Send`
(COROUTINES C7); that passed only because the bound was not checked.
