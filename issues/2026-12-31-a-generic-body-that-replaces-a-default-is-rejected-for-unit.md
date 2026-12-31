# A generic body that forwards `T`'s default to another generic is rejected for `unit`

**Severity:** S2

**Status:** open. Present in v0.2.97 and in the tree of v0.2.99.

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

Not looked into. The message is reported at the definition-time check of `reset`, and `T = unit` does not resolve it.
[2026-10-24](fixed/2026-10-24-a-generic-tail-call-forwarding-t-fails-to-transpile-for-unit.md) was the same shape
without the `where` and the trait call.

## Effect on std

`take` (`std/mem.yo`) moves with the two builtins and does not call `replace`.
