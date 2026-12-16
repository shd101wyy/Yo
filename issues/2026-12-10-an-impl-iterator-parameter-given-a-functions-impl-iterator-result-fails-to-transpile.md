# An `Impl(Iterator)` parameter given a function's `Impl(Iterator)` result fails to transpile

**Severity:** S2 — a valid call is an internal compiler error (E1301); writing the parameter as `generic(I : Type)` with `where(I <: Iterator(Item := T))` works.

## Symptom

`issues/repros/impl-iterator-param-from-impl-return.yo` (no generators; the
v0.2.86 seed and the G-1b tree agree):

```yo ignore
_collect_i32 :: (fn(sink(it) : Impl(Iterator(Item := i32))) -> ArrayList(i32))({
  mut(out) := ArrayList(i32).new();
  for(it, v => {
    out.push(v);
  });
  out
});
mk :: (fn(sink(xs) : ArrayList(i32)) -> Impl(Iterator(Item := i32)))(xs.into_iter());
main :: (fn() -> unit)({
  xs := ArrayList(i32).from([i32(1), i32(2), i32(3)]);
  got := _collect_i32(mk(xs));
  println(got.len());
});
```

```text
error[E1301]: internal compiler error: Failed to transpile part of main's body — the emitted C for "__yo_user_main" contains an untranspiled expression, so the program would run without it
```

With `YO_DEBUG_SWALLOW=1`, `_collect_i32`'s body fails as it is
specialized for the argument:

```text
[swallow] error[E0609]: Pattern .Some needs an enum value to match against, but this position has type unit
  --> impl_ret.yo:5:3
  |
5 |   for(it, v => {
```

The same happens with `it.next()` in place of the `for`, and when the
result is bound to a local first (`m := mk(xs); _collect_i32(m)`). Passing
`xs.into_iter()` directly (a named iterator type) works, and so does the
generic spelling of the parameter.

## Root cause (not yet traced)

The argument's type is the callee `mk`'s opaque return: a `SomeT` named
`Impl` whose resolution is `ArrayListIntoIter(i32)`. The parameter's type is
another `SomeT` named `Impl` with the same bound. Specializing the body over
the argument, `it.next()` comes out `unit`: the method lookup on the
parameter's `SomeT` does not reach the `Iterator` impl through the
argument's resolution, or the `Item` it reads is not the bound's `i32`. A
`gen` block's `Impl(Iterator)` return (GENERATORS G-1b) hits the same path,
so `tests/generators.test.yo` writes its collector as `generic(I : Type)`.
A `coro` block's `Impl(Coroutine(R))` return hits it too: `c : &mut
Impl(Coroutine(i64)(Yield := i64, Return := i64))` given `&mut c` of a
`running_mean()` result is E1301 (COROUTINES C-1), so
`tests/coroutines.test.yo` writes its consumer as `generic(C : Type)`.

## Fix

Open. The regression test is the reproducer, compiled and run (prints `3`).

## Also (2026-12-16, GENERATORS G-4)

A direct `next()` on a GENERIC function's struct-backed `Impl(Iterator)` result is E1301 the same way, on the
tree of `v0290/g4` (after the fix that gives the call's bound its `Item`,
`issues/fixed/2026-12-16-next-on-a-generic-functions-impl-iterator-result-has-no-item.md`):

```yo ignore
own :: (fn(generic(T : Type), xs : ArrayList(T)) -> Impl(Iterator(Item := T)))(xs.into_iter());
main :: (fn() -> unit)({
  mut(a) := ArrayList(i32).new();
  a.push(i32(1));
  mut(it) := own(a);
  (n : Option(i32)) = it.next();
});
```

A `gen` body in the same position compiles and runs.
