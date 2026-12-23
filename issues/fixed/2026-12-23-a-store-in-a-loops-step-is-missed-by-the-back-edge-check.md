# A store in a loop's step is missed by the back-edge check

**Severity:** S1: safe code that `yo check` accepts reads freed memory (heap-use-after-free).

**Found:** 2026-12-23, by lane `array-origins`, by the row `static-loop-while-step` of `issues/fixed/2026-12-23-a-static-holder-in-a-loop-takes-what-its-source-is-given-later-in-the-loop.md`. v0.2.92 accepts it.

**Fixed:** 2026-12-23.

## Reproducer

`tests/origins/unsound/loop-step-store.yo`, in short:

```yo ignore
while(i < i32(2), {
  i = (i + i32(1));
  last = .Some(ys.index(usize(0)));
}, {
  grow(&mut ys);
  match(last, .Some(v) => {
    sum = (sum + v.*);
  }, .None => ());
});
```

`yo check` exits 0. Compiled with `--optimize 0 --sanitize address` and run: `AddressSanitizer: heap-use-after-free`. With the store as the last statement of the body, the same program is E0911.

## Root cause

`src/evaluator/exprs/while.yo` called `local_borrow_loop_end` and closed the loop's flow region right after the body. The step is evaluated later, so what it stored was no entry of the loop. The check also asks whether a store comes after an access by their order in the text, and the step stands before the body.

## Fix

`_end_loop_borrows` runs after the step on every path that has one. `_lb_made_later` counts a store in the step as later than what the body did, by the flow sequence that both record.

Rows: `tests/origins/unsound/loop-step-store{,-pos}.yo`, `loop-step-store-holder{,-pos}.yo`, `loop-step-advance-pos.yo`, `static-loop-while-step{,-pos}.yo`.
