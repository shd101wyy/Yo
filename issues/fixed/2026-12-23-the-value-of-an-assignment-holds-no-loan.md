# The value of an assignment holds no loan

**Severity:** S1 — a use after free in safe code that `yo check` accepts.

**Found:** 2026-12-23, by the review of the loan-facts design.

## Reproducer

An assignment used as an expression has the old value of its target (`previous := (x = y)`). When the target holds a borrow, the old value holds it too, and nothing records that:

```yo ignore
mut(a) := L();
b := L();
mut(h) := Option(&str).None;
h = .Some(a.as_str());
prev := (h = .Some(b.as_str()));
a = String.from("q");
match(prev, .Some(r) => println(`OUT: ${r}`), .None => ());
```

`yo check` returns 0 (develop `8d0c1cf222`'s std, a compiler built from develop on 2026-12-23). Under `--sanitize address` the program is a heap-use-after-free: `prev` points into the string that `a` held. The same loan written in `h`'s initializer, `mut(h) := Option(&String).Some(&a)`, is E0911.

## Root cause

`origin_of` (`src/evaluator/utils.yo`) has no rule for `=`. It reads the node as a constructor call and joins the origins of its two sides. It runs when `prev` is bound, and by then the store has replaced the loans of `h` by those of the right side, so the old ones are missing. A loan from the initializer of `h` is an entry of its own that a store does not remove, which is why that form is rejected.

## Fix

A wall (VERDICTS-130 §5): reading the value of an assignment whose target's type can hold a borrow is E0923, wherever the value is read (a binding, an argument, a field, a scrutinee, the last expression of a body). `replace(&mut h, v)` (`std/mem`) gives the old value with its loans. The assignment is noted when it is evaluated (`note_loan_assignment`), and the end of the function, closure, async or test body looks for a noted one whose value is read (`reject_used_assignment_loan`, `src/evaluator/exprs/begin.yo`). Rows: `tests/origins/unsound/assign-value-*.yo`.
