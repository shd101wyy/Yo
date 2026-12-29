# A `cond`, a `match` or an array literal of function values keeps the first one's result origin: a use after free from safe code

**Severity:** S1 — safe code, accepted by `yo check`, reads freed memory.

**Found:** 2026-12-29, by an independent test of the borrow rules. Released versions accept it too. **Status:** FIXED (v0.2.96).

## Reproducer

```yo
{ println } :: import("std/fmt");
{ String } :: import("std/string");
ss :: (fn(a : &str) -> String)(String.from(a));
first :: (fn(a : &String, b : &String) -> &(str, a))({
  _ := b.len();
  a.as_str()
});
second :: (fn(a : &String, b : &String) -> &(str, b))({
  _ := a.len();
  b.as_str()
});
main :: (fn() -> unit)({
  a := ss("aaaa");
  mut(x) := ss("hello heap string");
  g := cond((a.len() > usize(100)) => first, true => second);
  r := g(&a, &x);
  x = ss("z");
  println(r);
});
export(main);
```

`yo check` passed; AddressSanitizer reports a heap use after free. `match` and `[first, second]` did the same.

## Root cause

A function value may stand in a slot only when its result points into no parameter the slot's result origin leaves out (E0923, `raise_function_value_origin_mismatch`). The rule ran where a value is written into a slot whose type is written: an argument, a field, a variable write, a result. A branch and an array literal with no written type take the type of the first value, and the others were compared by `are_types_compatible`, which reads no origins. A call through the joined value then freed every argument but the one the first function names.

## Fix

The joins go through the same function, with the joined type as the slot (`_judge_joined_functions`, `src/evaluator/exprs/dispatch.yo`): each arm of a `cond` (an `if` is one) and of a `match`, and each element of an array literal. To join functions of different origins, write the type, one that covers both.

Test: `tests/function-value-join.test.yo`.
