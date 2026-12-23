# An assignment whose right side assigns the same place, as `s = f(&mut s)` can, frees the old value twice

**Severity:** S1 — a double free and a leak in safe code, with no diagnostic.

**Status:** fixed. **Found:** 2026-12-23 by the `ir-decisions` lane, reading `src/codegen/exprs/assignment.yo`
at `177afb9393`; run on a stage 1 of the same day (`coord-logs/v93/s1/k2-b`).

## Reproducer

```yo
{ String } :: import("std/string");
{ println } :: import("std/fmt");
step :: (fn(s : &mut String) -> String)({
  s.* = String.from("two-two-two-two-two-two-two");
  String.from("three-three-three-three-three")
});
main :: (fn() -> unit)({
  mut(s) := String.from("one-one-one-one-one-one-one");
  s = step(&mut s);
  println(&s);
});
export(main);
```

`yo check` accepts it. v0.2.92 built it into a program that ends with `free(): double free detected in tcache 2` at
`--optimize 2`, and with `--sanitize address`:

```text
ERROR: AddressSanitizer: attempting double-free on 0x6d039d1e1870 in thread T1:
```

It happens whenever the right side of an assignment replaces the assigned place: through `&mut`, by a `&mut self`
method (`s = s.next()`), in a closure that borrows it, or by an assignment in a block, a `cond` or a `match` arm; for a
local, a field, a `Box`'s content and a place behind a reference. With a `Drop` type that logs, value 1 is dropped twice
and value 2 never. The value of such an assignment (`p := (s = …)`) was value 1, already dropped. A target that a call
evaluates (`xs(i) = …`) and a target in a task's or a generator's frame were right.

On v0.2.92, bind the right side first: `t := step(&mut s); s = t;`.

## Cause

`generate_assignment` copies the old value's bytes into a temporary **before** it generates the right side, for a
place that is neither in a task slot nor evaluated by a call. The inner assignment saves and drops the same old
value and stores a new one; the outer one then stores over that new value (never dropped) and drops the bytes it
saved first (dropped already). `_place_evaluation_runs_a_call` and the state-machine branch already save after the
right side, right before the store, which is the order that is right for every place.

## Fix

The old value is saved after the right side for every place, right before the store. Most calls are statements of their
own, whose result is a temporary when the store reads it. An `extern` call and a read through a projection
(`h.slot().*`) or a by-name index are spliced into the store, so they are put in a temporary first when there is an old
value to save. `tests/assignment-old-value-order.test.yo` checks the order of the drops for each form.

`LOAN_FACTS_PASS.md` §4.1's row `p = e` listed the save first; it follows this order.
