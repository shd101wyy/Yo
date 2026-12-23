# An assignment whose right side assigns the same place frees the old value twice

**Severity:** S1 — a double free and a leak in safe code, with no diagnostic.

**Status:** open. **Found:** 2026-12-23 by the `ir-decisions` lane, reading `src/codegen/exprs/assignment.yo`
at `177afb9393`; run on a stage 1 of the same day (`coord-logs/v93/s1/k2-b`).

## Reproducer

```yo
{ String } :: import("std/string");
{ println } :: import("std/fmt");
main :: (fn() -> unit)({
  (mut(s) : String) = String.from("one-one-one-one-one-one-one");
  s = {
    s = String.from("two-two-two-two-two-two-two");
    String.from("three-three-three-three")
  };
  println(&s);
});
export(main);
```

`yo check` accepts it. Built with `--sanitize address`:

```text
ERROR: AddressSanitizer: attempting double-free on 0x7c2ff65e1870 in thread T1:
```

With a `Drop` type that prints, value 1 is dropped twice and value 2 is never dropped.

## Cause

`generate_assignment` copies the old value's bytes into a temporary **before** it generates the right side, for a
place that is neither in a task slot nor evaluated by a call. The inner assignment saves and drops the same old
value and stores a new one; the outer one then stores over that new value (never dropped) and drops the bytes it
saved first (dropped already). `_place_evaluation_runs_a_call` and the state-machine branch already save after the
right side, right before the store, which is the order that is right for every place.

## Fix direction

Save after the right side for every place. Then the comment about an escape inside the right side
(`current_assignment_save_temp`) has no case left. `LOAN_FACTS_PASS.md` §4.1's row `p = e` lists the save first and
changes with it.
