# `resize` of a list of `static` references emits invalid C

**Severity:** S2 — a valid program passes `yo check` and does not compile.

**Status:** FIXED in v0.2.99. Seen on develop 7c281c71f9.

**Found:** 2026-12-22, by lane `array-origins`, in a control program for the `static` store check.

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

`yo compile --cc clang`:

```text
error: passing '__yo_str *' to parameter of incompatible type '__yo_str'; dereference with *
yo: error: compile: C compiler failed (exit 1)
```

The same program over `ArrayList(&i32)`, with a local `x : i32` and `r := &x`, compiled and ran clean under ASan when the report was filed (not re-run).

## Root cause

Observed only. `resize` clones the element behind `value : &T` (`self.push(value.clone())`). At `T := &(X, static)` the call's argument and the callee's slot disagree by one level of reference. `issues/2026-11-25-a-by-argument-method-specialization-shares-its-self-slot-across-the-static-and-elided-instances.md` describes specializations shared between a type over `static` and the same type over an elided origin, which may be the cause.

## Workaround

A loop of `l.push(r)`.

## Fixed

The tree emitter lost the reference: it printed a field, an element or a parameter that holds a reference as the place it refers to, and each consumer had to take the address again. A body that is lowered to YIR states each read as the reference, a loan of its slot or its referent, and the printer writes that. With one compiler (e298e7ce56) the reproducer fails through the tree emitter (`YO_EMIT_VIA=tree`) and runs, with the right value, through the default printer and with `--backend llvm`.

Test: `tests/reference-type-arguments.test.yo`, "lists of references".
