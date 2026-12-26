# The future of a closure value does not hold what the closure borrows

**Severity:** S1: the tree checker accepts a program that reads a local after its block ended (ASan:
stack-use-after-scope). Not in a release: v0.2.94 cannot compile `io.async` of a closure value (E1301, "no closure
FUNCTION for io.async sync path"). 2fe26d4175 ("`io.async` takes … a closure held in a value") made it compile, and
develop has that change.

**Status:** fixed (v0.2.95).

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

`_register_borrowing_future` (`src/evaluator/calls/function.yo`) gives the future of `io.async` its origin. It read the
operand's borrows off the capture struct of a compile-time function value, which only a literal has. For any other
operand it returned "borrows nothing", so the future had no origin and no rule judged it.

## Fix

`_register_closure_value_future` gives the future of a closure value the places that the value holds (`origin_of`), so
the rules for the future of a literal judge it: E0909 when it leaves the block or is spawned, E0911 when the place is
written, E0912 when a function returns the future of a by-value parameter that borrows.

- A closure that a by-value parameter holds borrows places of the caller, which have no root in the function: the
  parameter stands for them.
- The future copies a `&T` parameter that C passes by value only when the closure's own capture list borrows it whole.
  Reached through a captured closure, a field entry (`{ x : &t.b }`) or a call, the parameter is in the frame that
  returns, so the future cannot be returned (E0909).
- A closure that borrows places which nothing names is refused (E0909).

The pass's rule (E0911, `_aggregate` in `src/evaluator/loans/derive.yo`) replaces this one with B4.

Tests: `tests/origins/unsound/closure-value-future-*.yo`.
