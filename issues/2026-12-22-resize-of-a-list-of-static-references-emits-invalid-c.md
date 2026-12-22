# `resize` of a list of `static` references emits invalid C

**Severity:** S2: a valid program passes `yo check` and does not compile. `l.resize(n, &r)` over `ArrayList(&(str, static))` or `ArrayList(&(T, static))` fails in the C compiler.

**Found:** 2026-12-22, by lane `array-origins`, in a control program for the `static` store check. v0.2.91 fails too.

## Reproducer

```yo
{ ArrayList } :: import("std/collections/array-list");
main :: (fn() -> unit)({
  mut(l) := ArrayList(&(str, static)).new();
  (r : &(str, static)) = "b";
  l.resize(usize(3), &r);
});
export(main);
```

```text
error: passing '__yo_str *' to parameter of incompatible type '__yo_str'; dereference with *
```

The same program over `ArrayList(&i32)`, with a local `x : i32` and `r := &x`, compiles and runs clean under ASan.

## Root cause

Observed only. `resize` clones the element behind `value : &T` (`self.push(value.clone())`). At `T := &(X, static)` the call's argument and the callee's slot disagree by one level of reference. `issues/2026-11-25-a-by-argument-method-specialization-shares-its-self-slot-across-the-static-and-elided-instances.md` describes specializations shared between a type over `static` and the same type over an elided origin, which may be the cause.

## Workaround

A loop of `l.push(r)`.
