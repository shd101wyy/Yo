# A generic body that forwards `T`'s default to another generic is rejected for `unit`

**Severity:** S2

**Status:** fixed (v0.2.99). Present in v0.2.97. Test: `tests/unit-as-value-type.test.yo`.

`check` passes the program and `compile` rejects it: a valid program that does not build.

## Reproducer

```yo
{ replace } :: import("std/mem");
reset :: (fn(generic(T : Type), dst : &mut T, where(T <: Default)) -> T)(
  replace(dst, (T <: Default).default())
);
main :: (fn() -> unit)({
  mut(u) := ();
  _ := reset(&mut u);
});
export(main);
```

```text
error[E0605]: Type mismatch for parameter "ptr":
- Expected: *(Self)
- Got     : *(T : (Default))
```

With `mut(u) := i32(3);` it builds.

## Root cause

A call takes the result its caller's environment resolves only when that is no `unit`
(`_adopt_deep_resolution`, `src/evaluator/calls/function.yo`): a `unit` there may stand for a type not known yet. In the
specialization at `T = unit` it is `T`, so the call to `default` kept the abstract result and the specialization that
took it as an argument was never emitted.

## Fix

Outside a definition-time trial a bare type variable that resolves to `unit` takes `unit`.

`take` (`std/mem.yo`) calls `replace` again. A seed without the fix builds it, because nothing in the compiler takes a
`unit`.
