# An or-pattern inside an alternative of another one ends the outer one when it fails

**Severity:** S1 (silent miscompile): the program compiles and runs, and the wrong arm is taken.

**Status:** fixed in v0.2.98, before any release had it: only the C printed from the lowered body and the LLVM IR were wrong, and v0.2.98 is the first
release where the lowered body is the default.

Found 2026-12-31 with a generator of nested patterns whose answers are computed outside the compiler.

```yo
{ println } :: import("std/fmt");
f :: (fn(e : Tuple(u8, bool)) -> i32)(match(e, ((u8(1) | u8(3), false) | (_, true)) => i32(1), _ => i32(0)));
main :: (fn() -> unit)({
  println(f((u8(2), true)));
});
export(main);
```

It prints 0 instead of 1. The inner or-pattern may stand anywhere inside the alternative: in a tuple, a struct, a payload, or two deep. In the last
arm of a `match` the jump leaves the `match` without a value.

## Root cause

`_or_tests` (`src/evaluator/yir-build/match.yo`) tries each alternative and, when none matches, jumps to `t.fail`, the statement after the arm. For an
or-pattern inside an alternative of another one that is wrong: control must go on with the outer one's next alternative. Other tests do so, since they fall out
of the region they opened.

## Repair

Such an alternative stands in a region of its own. While it is tested, `t.fail` and `t.depth` are the ones of the label after that region, where the
next alternative starts.

Tests: `tests/match-or-variants.test.yo`.
