# `x.next()` on an `&mut Impl(Iterator(...))` parameter is E1301

**Severity:** S1: an internal compiler error on valid input. `yo check` accepts it.

Found 2026-12-23 by lane v92-default-instance-key, with the compiler of #2637 (develop `cce9d2756f` and the two instance keys).

## Reproducer

```yo
{ println } :: import("std/fmt");
n :: (fn(x : &mut Impl(Iterator(Item := usize))) -> usize)(x.next().unwrap_or(usize(0)));
f :: (fn(d : usize) -> Impl(Iterator(Item := usize)))(
  gen({ d }() => {
    yield(d);
  })
);
main :: (fn() -> unit)({
  mut(x) := f(usize(3));
  println(`${n(&mut x)}`);
});
export(main);
```

```text
error[E1301]: internal compiler error: Failed to transpile part of main's body — the emitted C for "__yo_user_main" contains an untranspiled expression, so the program would run without it
```

Expected: `3`. Reading the item where the generator is bound, `x.next()`, works.

## Root cause

Not traced.
