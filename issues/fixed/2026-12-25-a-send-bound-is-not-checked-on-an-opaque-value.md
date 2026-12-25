# A `Send` bound is not checked on an opaque value

**Severity:** S1: safe code hands a value that is not `Send` to code that asked for one. An `Rc` inside a generator can then be counted from two threads. v0.2.93 is affected.

Found 2026-12-25 by lane opaque-last, making an opaque value a type of its own.

## Reproducer

```yo
rcs :: (fn(r : Rc(i64)) -> (g : Impl(Iterator(Item := i64))))(
  gen({ r }() => {
    yield(r.*);
    yield(r.*);
  })
);
needs_send :: (fn(generic(T : Type), x : &T, where(T <: Send)) -> unit)(());
main :: (fn() -> unit)({
  g := rcs(Rc.new(i64(1)));
  needs_send(&g);
});
export(main);
```

`yo check` accepted it. Expected: E0602, as for a struct that holds an `Rc`.

## Root cause

The check of a call's `where` bounds (`src/evaluator/calls/helper.yo`) passes
over an argument whose type is a type variable, because the caller's own bound
answers for it. It asked `is_some_type`, which is also true of an opaque value
type, an `Impl(...)` result with a known hidden type.

## Fix

The check passes over type variables only (`is_type_variable`). A marker trait of
an opaque type is answered by its hidden type, unless a bound denies it
(`src/evaluator/trait-checking.yo`), so a generator is `Send` when what it holds
is.

## Tests

- `tests/opaque-generic-method.test.yo`, "a marker trait is judged on the hidden type".
- `tests/coroutines.test.yo`, the two CV-1a tests that name `Send`.
