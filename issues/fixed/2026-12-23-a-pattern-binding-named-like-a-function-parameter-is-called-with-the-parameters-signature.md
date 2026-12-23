# A pattern binding named like a function parameter is called with the parameter's signature

**Severity:** S2. A valid program fails in the C compiler. v0.2.92 has it.

Found 2026-12-23 while testing `issues/fixed/2026-12-23-a-call-through-a-function-value-in-a-generic-body-passes-its-argument-by-the-generic-signature.md`.

## Reproducer

```yo
{ println } :: import("std/fmt");
Pair :: struct(a : i32, b : i32);
second :: (fn(x : &Pair) -> i32)(x.b);
inc :: (fn(x : i32) -> i32)(x + i32(1));
ap :: (fn(f : (fn(x : &Pair) -> i32), g : Option(fn(x : i32) -> i32)) -> i32)(
  match(g, .Some(f) => f(i32(3)), .None => i32(0))
);
main :: (fn() -> unit)(println(ap(second, .Some(inc))));
export(main);
```

It must print 4. clang stops with `used type 'struct …' where arithmetic or pointer type is required`: the call casts `3` to `Pair`.

## Root cause

`_callee_param_fn_type` (`src/codegen/exprs/other-fn-call.yo`) looks for the callee's name among the current function's parameters, to spell the C cast as the prototype does. It did not ask whether the name still means the parameter.

## Fix

The name is resolved first, and a binding that is no parameter keeps its own type. Test: `tests/generic-callback-reference-param.test.yo`, "a pattern binding named like a function parameter".
