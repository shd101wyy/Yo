# A local leaks at a `return` in a nested branch whose sibling arm moves it

**Severity:** S2 — a leak on the early exit of ordinary code; no use after free and no double drop.

- Filed: 2026-12-25, found by the validator of the lowered bodies (rule V8 of `src/yir/validate.yo`) over `src/`.
- Affects: the tree of develop `996e1a06e8`, whose emitted C the lowered bodies do not change (run under ASan). Status: fixed on `v0294/nested-return-leak`.
- In the compiler itself, by the C of `src/main.yo` before and after the fix: `evaluate_array_value` (`src/evaluator/values/array.yo`), `_lower_type_constant` and the function-reference lowering of `src/evaluator/yir-build/` (`builtins.yo`, `calls.yo`), and the compile-time `bool` and `string` builtins. V8 also names `src/evaluator/builtins/build.yo:1006`: that is another leak, `issues/fixed/2026-12-09-a-try-argument-leaks-when-a-later-argument-returns.md`, still open.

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

The same leak: `match` in place of `cond`, an exit by `break` or `continue`, a `try` inside the `return` of the last arm, an owned parameter, a `match` arm's payload, and the bodies of closures and of `io.async`.

## Root cause

Where the arms of a branch meet, a local that some of them moved is marked moved at the branch's last token (`merge_and_check_envs`, `src/evaluator/utils.yo`). The early-return pass (`_attach_if_cleanup_needs_drop`, `src/evaluator/exprs/begin.yo`) gives an exit the drop when its last token is before that mark. A `return` that ends the last arm ends at that very token, so it did not count as before the mark, and got no drop. With no outer branch the only arm that continues is the one that moved the local, so the mark is that move itself, in an earlier arm, and the drop was there.

`break` and `continue` have the same comparison in codegen (`src/codegen/exprs/atom.yo`), where it also left out the drop of an arm that keeps the local and ends in the jump.

The `return` of a `try(e)` is placed at the end of `e`'s last token. Its offset was taken from the token's length in bytes, while positions count runes: after a non-ASCII string the `return` counted as after a move in the next statement, and leaked the local.

## Fix

An exit and a branch are ordered by both ends (`SourceExtent`, `ends_after` in `src/env.yo`): of two nested nodes that end together, the one that starts first is the outer one and ends last. The join records the branch's extent beside its mark, an undone move records the extent of the arm it is in effect in and of the branch it took effect after, and the evaluator's pass and codegen's exits ask the one question, `variable_moved_before_exit` and `variable_moved_at_cleanup_point`. A `try`'s `return` starts where the `try` does (`exit_first_token`).

Test: `tests/nested-branch-exit-drops.test.yo`.
