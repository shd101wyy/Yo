# A closure bound to a name gives its lent parameter back

**Severity:** S1 — safe code that reads freed memory passes `yo check`, with both borrow checkers on.

Found 2026-12-31 by the `given` family of `scripts/origins-gen.py`, which this file's PR adds. Released v0.2.98 has it.

## Reproducer

```yo
{ println } :: import("std/fmt");
{ String } :: import("std/string");
{ RefCell } :: import("std/sync/refcell");
main :: (fn() -> unit)({
  c := RefCell(String).new(String.from("a value of the cell, long enough for a block of the heap"));
  (mut(f) : Impl(FnMut(v : &String) -> Option(&str))) = (v => Option(&str).Some(v.as_str()));
  r := c.with(&mut f);
  consume(c.replace(String.from("another value, long enough for a block of the heap too")));
  match(r, .Some(s) => println(s), .None => ());
});
export(main);
```

`yo compile --optimize 1 --sanitize address` accepts it, and the program ends with

```text
ERROR: AddressSanitizer: heap-use-after-free on address 0x728f85fe3020
READ of size 56 at 0x728f85fe3020 thread T1
```

`with` is `(fn(generic(R : Type), self : &Self, body : &mut Impl(FnMut(v : &T) -> R)) -> R)`: it lends the value to `body` for one call, and `R` stands for a type that knows nothing of `v`. The same closure written as a literal in the call is refused (E0912, the tree checker).

## Root cause

Two, both in the loan-facts pass.

1. A literal given to a slot that borrows, `&mut Impl(FnMut(v : &T) -> R)`, `&Impl(Fn(...))` or `&mut F`, was not judged by its slot. `_trait_of_slot` (`src/evaluator/yir-build/calls.yo`) left out a slot that borrows, so the body of the literal was judged as a function whose result may hold its parameter. The tree checker refused each program of this kind that was tried.
2. The call that the callee makes of its function (`bound_calls`, `src/evaluator/loans/relate.yo`) was not looked at when the function is a closure and the slot an `Impl(...)`, or a variable of a method. The instance of the callee has the closure's capture record there, which is no function type, so the call was left out: no fact said that the closure is lent `v`, or what it gives back. The tree checker refuses the place that the call is given, where it can: `RefCell.with` borrows the cell with `&`, and `replace` takes `&self`.

## Fix

v0.2.99. A literal that is lent is judged by the slot it fills. A closure whose instance is a capture record is called by the slot's own trait, and what it gives back is read from the type that it has in the caller (`_own_function`, `src/evaluator/loans/derive.yo`); where no type says it, the result holds all that the closure is given. The names in such a trait are its own parameters', then the signature's, then the caller's.

## Tests

`tests/origins/unsound/one-call-lend-*.yo` and `once-lock-*.yo`, and the `given` family of `scripts/origins-gen.py`.
