# A function that returns a `&unit` emits no `return`

**Severity:** S2 — a program that passes `yo check` fails in the C compiler, on generated code. `for(xs.iter(), …)`,
`xs(i)` and `xs.clone()` on an `ArrayList(unit)` are such programs.

**Status:** fixed.

**Found by:** lane emitter-s1 (2026-12-25), writing `tests/zero-sized-pointee.test.yo`.

## Reproducer

```yo
{ println } :: import("std/fmt");
P :: struct(v : i32, u : unit);
part :: (fn(p : &P) -> &unit)(&p.u);
main :: (fn() -> unit)({
  p := P(v : 1, u : ());
  _r := part(&p);
  println("ok");
});
export(main);
```

## Observed

`yo compile` of a develop build (0.2.94-dev), Linux x86-64:

```text
error: non-void function does not return a value [-Werror,-Wreturn-type]
```

## Cause

`src/codegen/functions/generation.yo` decides that a function has no value to return from the type behind its result's
reference (`result_is_unit`, `is_unit_type(… t_slot_pointee(&r.*))`). The signature declares the reference, `void*`, so
the body is emitted as a statement and the C function ends without a `return`. The stub path (`is_unit_type(…
t_slot_pointee(&stub_r))`) asks the same question.

## Fix

A result that is a reference is never a unit result, in both places and in the empty-tail closer of
`src/codegen/exprs/return.yo`. Test: `tests/unit-as-value-type.test.yo`.
