# The future of a closure value does not hold what the closure borrows

**Severity:** S1: the tree checker accepts a program that reads a local after its block ended (ASan:
stack-use-after-scope). Not in a release: v0.2.94 cannot compile `io.async` of a closure value (E1301, "no closure
FUNCTION for io.async sync path"). 2fe26d4175 ("`io.async` takes … a closure held in a value") made it compile, and
develop has that change.

Found on 2026-12-27 by lane loans-solve, with the first program that judged the pass's rule for `io.async(f)` over a
value.

## Reproducer

`tests/origins/facts/review/future-of-a-closure-outlives-what-it-borrows.yo`:

```yo
{ println } :: import("std/fmt");
{ String } :: import("std/string");
main :: (fn(io : Io) -> unit)({
  n := {
    t := String.from("abcd");
    (g : Impl(Fn(e : Io) -> usize)) = ({ &t }(_e : Io) => t.len());
    io.async(g)
  };
  println(io.await(n));
});
export(main);
```

`yo check` accepts it. Compiled at 4f80474f0d with `--sanitize address` it ends with
`ERROR: AddressSanitizer: stack-use-after-scope`. Its twin `-pos`, where `t` lives as long as the await, prints 4.

## Root cause

The future that `io.async(g)` makes keeps `g`, and `g` keeps `&t`. The tree checker ties the future of a closure
LITERAL to what the literal borrows; for a value in a local it records no tie, so the end of `t` finds no live loan.
(Which function of the tree checker drops the tie was not looked for: B4 deletes that checker.)

## Fix

The loan-facts pass refuses it (E0911, rule C1, line 8): what the operand of a `future-of` holds is at every position
of the future (`_aggregate` in `src/evaluator/loans/derive.yo`). It closes with B4, when the pass owns the code. Until
then the tree checker accepts the program.
