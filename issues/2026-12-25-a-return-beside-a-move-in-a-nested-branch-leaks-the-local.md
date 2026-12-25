# A local leaks at a `return` in a nested branch whose sibling arm moves it

**Severity:** S2 — a leak on the early exit of ordinary code; no use after free and no double drop.

- Filed: 2026-12-25, found by the validator of the lowered bodies (rule V8 of `src/yir/validate.yo`) over `src/`.
- Affects: the tree of develop `996e1a06e8`, whose emitted C the lowered bodies do not change (run under ASan). Status: open.
- In the compiler itself: `src/evaluator/values/array.yo:48` (`elem_ty`), and likely `src/evaluator/builtins/build.yo:1006`, `src/evaluator/yir-build/builtins.yo:1189` and `src/evaluator/yir-build/calls.yo:1396`, which V8 names too.

## Reproducer

```yo
{ String } :: import("std/string");
pick :: (fn(n : i32, ensures(r.is_none() || (n >= i32(0)))) -> (r : Option(String)))({
  e := `a long enough text to be on the heap ${n}`;
  got := cond(
    (n > i32(9)) => Option(String).None,
    true => cond(
      (n > i32(5)) => Option(String).Some(e),
      true => return(.None)
    )
  );
  got
});
main :: (fn() -> unit)({
  _a := pick(i32(3));
});
export(main);
```

`yo compile --optimize 0 --sanitize address`, then the program:

```
==1183206==ERROR: LeakSanitizer: detected memory leaks
Direct leak of 74 byte(s) in 1 object(s) allocated from:
SUMMARY: AddressSanitizer: 74 byte(s) leaked in 1 allocation(s).
```

`YO_YIR=survey yo check` says the same of the body: `V8 leak: … _3 may still hold a value with drop glue at s38, where its storage ends`.

| Shape of the value of `got` | `e` is dropped at the `return` |
| --- | --- |
| the inner `cond` alone (no outer branch) | yes |
| the inner `cond` in a block | yes |
| a `match` with one arm that moves `e` and one that returns | yes |
| the inner `cond` in an arm, another outer arm leaves `e` (above) | no |
| the same, and the other outer arm moves `e` as well | no |

## Root cause

Not traced to a line. The drop is missing from what the evaluator schedules for the `return`, so the emitted C and the lowered body lack it alike. Whether an exit still owns a local is asked by position (`variable_moved_at_cleanup_point`, `src/env.yo`): an undone move counts for every point after it and inside its arm. The outer arm holds both the move and the `return`, and the `return` stands after the move, so a move undone for the outer arm at its join answers yes for the inner sibling arm, which never made it. With no outer branch no such span exists.

## Fix

Ask the question of the innermost arm that made the move. The test is the table above as rows of `tests/return-operand-exit-drops.test.yo`.
