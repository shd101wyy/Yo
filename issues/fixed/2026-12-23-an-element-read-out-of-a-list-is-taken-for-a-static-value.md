# An element read out of a list is taken for a static value

**Severity:** S1: `yo check` accepts `h = l(usize(0))` for `h : Option(&(T, static))` when the list holds a local's reference. The value outlives the local in safe code.

**Found:** 2026-12-23, by lane `array-origins`, while closing `issues/fixed/2026-12-23-a-reference-to-a-holder-over-static-accepts-a-holder-of-local-references.md`. v0.2.92 accepts it.

**Fixed:** 2026-12-23.

## Reproducer

```yo ignore
// in main, `h : Option(&(T, static))`
{
  xs := T(n : i32(7), m : i32(0));
  mut(l) := ArrayList(Option(&T)).new();
  l.push(.Some(&xs));
  h = l(usize(0));
};
match(h, .Some(v) => _see(v), .None => ());
```

Passing `l(usize(0))` to a by-value parameter `s : Option(&(T, static))`, and lending it (`&l(usize(0))` at `s : &Option(&(T, static))`), were accepted as well.

## Root cause

`_static_value_roots` (`src/evaluator/utils.yo`) asks `origin_of` for what a value holds. For a subscript that gave no root, and no root meant static. `projection_call_mode_of` leaves a subscript out, so the lent form had none either.

## Fix

A subscript holds what the indexed place holds: `_static_value_roots` and `_lent_part_offense` go on with the callee of `l(i)`. A list declared over `static` holds nothing, so its elements stay static values.

Rows: `tests/origins/unsound/static-element-read{,-pos}.yo`, `static-below-reference-element{,-pos}.yo`.
