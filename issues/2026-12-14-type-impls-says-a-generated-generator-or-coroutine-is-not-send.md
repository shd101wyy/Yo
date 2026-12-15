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

## Root cause (partial)

`Type.impls` (`evaluate_yo_type_impls`, `src/evaluator/builtins/type-fns.yo`) answers through `type_implements_trait_bool` on the value's type. The bound check reaches the auto-trait judgment over the generated frame (captures and crossing locals, C7/G7); the reflection path does not. Whether `type_of(g)` yields the opaque `Impl(Iterator(...))` or the generated struct was not established.

## Tests

The CV-1a test in `tests/coroutines.test.yo` ("a coroutine whose clauses read a borrowed argument stays Send") asserts through a `where(T <: Send)` bound until this is fixed; the fix adds the `Type.impls` form beside it.
