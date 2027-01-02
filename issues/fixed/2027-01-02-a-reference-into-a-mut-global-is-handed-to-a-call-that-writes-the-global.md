# A reference into a `mut` global is handed to a call that writes the global

**Severity:** S1 (use after free in a program that `yo check` accepts)
**Status:** FIXED

## Reproducer

```yo
{ println } :: import("std/fmt");
{ String } :: import("std/string");
(mut(Shared) : String) = String.from("the text of a module-level place, on the heap");
show :: (fn(text : &String) -> unit)({
  Shared = String.from("x");
  println(text);
});
main :: (fn() -> unit)({
  r := &Shared;
  show(r);
});
export(main);
```

`show` frees the text and then reads it. AddressSanitizer: `heap-use-after-free`. `show(&Shared)` is
E0916 and a call between `r := &Shared` and a later use of `r` is E0911; the program above was accepted.

## Cause

Rule 3 of the loans pass (`_judge_after`, `src/evaluator/loans/solve.yo`) asked for the loans of a `mut`
global that are live after the call. Here the call is the last use of `r`, so its loan is not live after it,
and the code that holds the reference is the call itself.

The same way in: a receiver, an `Option` or a struct that holds the reference, what a closure, a generator or a coroutine
captured (its call and its resume), an `await` of a task that captured it, a trait object, a call through a function
value, and a `Drop` that reads it.

## Fix

Rule 3 also judges what a statement hands over (`_judge_handed_over`): each loan of a `mut` global that an
operand of a call holds, its callee's captures among them, and that a value holds whose `drop` runs a user's
`Drop`. At an `await` of a task it is rule 4. The lend that a call makes of a global for its own operand stays
with the evaluator, which refuses it with E0916 or lets it through (`G.clone()`, the closure doors).

## Tests

`tests/origins/unsound/mut-global-reference-into-*.yo`, each with a right twin; "rule 3, a loan of a mutable
global is not handed to a call or a user's drop" in `tests/internal/loans-solve.test.yo`.
