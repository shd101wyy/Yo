# A callee that is itself a call runs after the call's arguments

**Severity:** S1 — side effects run in the wrong order in safe code, with no diagnostic.

**Status:** fixed (v0.2.94). **Found:** 2026-12-23 by the `emitter-s1` lane; run on v0.2.92 and on a compiler built from
develop, both under AddressSanitizer.

## Reproducer

```yo
{ println } :: import("std/fmt");
F :: (fn(n : i32) -> i32);
add :: (fn(n : i32) -> i32)({
  println("body");
  n + i32(1)
});
get :: (fn() -> F)({
  println("callee");
  add
});
arg :: (fn(n : i32) -> i32)({
  println("arg");
  n
});
main :: (fn() -> unit)({
  println(`${get()(arg(i32(1)))}`);
});
export(main);
```

Expected `callee`, `arg`, `body`, `2`. Actual: `arg`, `callee`, `body`, `2`. The order is also wrong when the callee
returns an `Impl(Fn(...))` closure, when it is a `&Dyn(Fn(...))`, and when it is read through an index (`fs(next())(arg())`).

A function variable has the same fault: with `(mut(f) : F) = one`, `f({ f = two; i32(10) })` called `two`.

Workaround, run on v0.2.92 for the function and the `Impl(Fn(...))` closure: bind the callee first, `f := get(); f(arg(i32(1)))`.

## The right order

The callee, then the arguments from left to right, then the body: a call's callee is its first operand, as a method call's
receiver is. A lowered form of calls (the evaluator's records, the `calls` family of the IR) must have this order and not the
one the C emitter had.

## Cause

`generate_other_function_call` (`src/codegen/exprs/other-fn-call.yo`) generated the arguments first, then, once it knew that
the callee names no C function, the callee (`func_code`).

## Fix

`_callee_value_before_args` generates such a callee, or a function variable that can be assigned, before the arguments and sequences it against them (`sequence_operand`).
In a task, an owning callee is read in its own slot, and any other one that an argument's `await` separates from the call is
held in a slot that `_collect_operand_holds_walk` lays out. Test: `tests/callee-before-args.test.yo`.
