# A name of an or-pattern over a known value has the first alternative's part

**Severity:** S1 (silent miscompile): the program compiles and runs with a wrong value. Every release that has or-patterns that bind.

**Found:** 2026-12-31, by `scripts/match-fuzz.py` (seed 11). **Status:** fixed (v0.2.98).

## Reproducer

```yo
{ println } :: import("std/fmt");
main :: (fn() -> unit)({
  println(match((u8(5), u8(0)), ((u8(1), b) | (b, _)) => b));
});
export(main);
```

It prints 0 and has to print 5. With the tuple in a variable or a parameter it prints 5.

## Root cause

A scrutinee that is known when the program is compiled gives the names of the arm their values (`BindInfo.value`). `compile_pattern`
(`src/evaluator/exprs/pattern-compile.yo`) compiles each alternative against the value and kept the names of the first, with the parts that the
first one looks at, whichever alternative takes the value.

## Fix

The names have the values of the first alternative that takes the value (`match_value`). When an alternative cannot be decided, they have none
that is known.
