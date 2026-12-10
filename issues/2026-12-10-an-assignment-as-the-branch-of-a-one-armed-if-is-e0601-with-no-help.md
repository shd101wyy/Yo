# `if(c, x = v)` is E0601 "Previous: i32, Current: unit" with no help: an assignment has its value's type, the missing else arm is `unit`

**Severity:** S3 — a misleading diagnostic with no repair on the form a model writes most often for a conditional store. In the TD-1 surface audit it cost `sonnet` one repair round in 4 of its 10 pack and fix arm samples (18 items: `min_max`, `primes_below`, `count_pairs`, `word_count`, `first_over`, `find_even`), and `yo fix` did not help because the diagnostic carries no repair.

- Filed: 2026-12-10 by lane `v87-td1` from the surface audit (`plans/backlog/AGENT_ONLY_A1_RESULTS.md` §3, forms table, `control_flow:if_assignment`).
- Status: open. Reproduces on v0.2.86.
- No duplicate: no doc under `issues/` names an assignment in the branch of `if`.

## Reproducer

`tmp/fixme.yo`:

```yo
main :: (fn() -> unit)({
  mut(lo) := i32(5);
  x := i32(3);
  if(x < lo, lo = x);
  y := lo;
});
export(main);
```

## Output

```text
error[E0601]: Incompatible types:
- Previous: i32
- Current : unit
  --> tmp/fixme.yo:4:3
  |
4 |   if(x < lo, lo = x);
  |   ^^^^^
help: run `yo explain E0601` for more information
```

The braced form `if(x < lo, { lo = x; });` checks. An assignment is an expression of its value's type, so `z := cond(true => (lo = i32(4)), true => i32(1))` also checks; a one-armed `if` fills its missing arm with `unit`, and the two arms disagree.

## Expected

Either the one-armed `if` accepts a branch that is an assignment (the value is dropped, as a `;` statement drops it), or the diagnostic names the form: the span on the branch, not on `if`, and a unique repair that wraps the assignment, `{ lo = x; }`, which `yo fix` applies.

## Root cause

Not investigated. The observation above fixes the facts: the branch's type is `i32`, the implicit else is `unit`, and E0601's text is the generic mismatch with no help. `yo explain E0601` does not mention it.
