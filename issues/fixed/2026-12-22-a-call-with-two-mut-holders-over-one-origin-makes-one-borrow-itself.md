# A call with two `&mut` holders over one origin makes one of them borrow itself

**Severity:** S2 — a valid program is refused (E0911): after the call, the first holder cannot be read at all.

**Found:** 2026-12-22, by lane `v91-fix-k1-origins` while probing `issues/fixed/2026-12-22-a-reference-read-out-of-a-parameters-referent-is-stored-under-another-origin.md`. The v0.2.90 seed and H2's stage 1 (`66bf555783`) both refuse it.

## Reproducer

```yo ignore
_put :: (fn(generic(p : Origin), a : &mut(Option(&mut(i32, p))), b : &mut&mut(i32, p)) -> unit)({
  a.* = .None;
});
main :: (fn() -> unit)({
  mut(x) := i32(1);
  mut(r) := &mut x;
  mut(o) := Option(&mut i32).None;
  _put(&mut o, &mut r);
  match(&mut o, .Some(v) => { v.*.* = i32(5); }, .None => ());
});
```

```text
error[E0911]: Cannot read `o` here: `o` borrows `o` with `&mut` and is still live, and a `&mut` borrow is exclusive: while it is live, `o`, the places inside it and the places containing it are reached only through `o`.
```

The same program with shared references (`Option(&(i32, p))`, `&mut &(i32, p)`) is accepted.

## Root cause

`lend_through` (`src/evaluator/calls/function.yo`) joins into each `&mut` holder what the other arguments may carry over the same origin. For the holder `r` it takes the whole origin of the argument `&mut o`, which is the place `o`. But `p` occurs only under `a`'s outer `&mut`, so what the callee can store into `r` is what `o` HOLDS, never a borrow of `o`. The trace (`YO_DEBUG_N2B=1`) shows the wrong root spreading back to `o`:

```text
[n2b] lend-through solve &mut(o): roots=[o(mut)]
[n2b] write-back r (chain depth 0): roots=[o(mut)]
[n2b] write-back through r -> x: roots=[o(mut)]
[n2b] write-back through r -> o: roots=[o(mut)]
```

## Fix direction

When the name being solved occurs only below the argument's outer reference, contribute the roots the lent holder holds, not the holder's own place.

## Fix

Fixed in v0.2.100. The refusal was the tree borrow checker's, which is deleted; the loan-facts pass accepts the program, and it runs clean under the address sanitizer.

Test: `tests/origins/accepted/a-call-with-two-mut-holders-over-one-origin-makes-one-borrow-itself.yo` (`scripts/origins-unsound.sh`).
