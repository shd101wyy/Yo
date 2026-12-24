# An element reference read out of a local list escapes the list's loans

**Severity:** S1 — `o = l(usize(0))`, with `l : ArrayList(&T)` holding a loan of a block's local, is accepted for an `o` that outlives the block: a stack-use-after-scope in safe code. Returning such an element is a stack-use-after-return.

**Status:** OPEN on develop (checked 2026-12-24 with a compiler that has #2723: accepted, and AddressSanitizer reports the read). The parked branch `v0292/deref-store-root` refuses it; the loan-facts pass (`plans/backlog/LOAN_FACTS_PASS.md`, v0.2.96) replaces this checker and is to judge it.

**Found:** 2026-12-22, by lane `deref-store-root` while auditing the sources of an empty root set for `issues/2026-12-22-a-reference-read-out-of-a-parameters-referent-is-stored-under-another-origin.md`. The released v0.2.91 accepts both forms.

## Reproducer

`issues/repros/element-read-escapes.yo` (the store) and `issues/repros/element-read-result.yo` (the result), in short:

```yo ignore
mut(o) := &base;
{
  mut(xs) := T.new();
  mut(l) := ArrayList(&T).new();
  l.push(&xs);
  o = l(usize(0));
};
println(&o.index(usize(0)).*);
```

`yo check` exits 0. Compiled with `--sanitize address` and run: `AddressSanitizer: stack-use-after-scope`; the result form: `stack-use-after-return`.

## Root cause

`_origin_of_into` (`src/evaluator/utils.yo`) had no rule for an element read by value. `l(usize(0))` is a call whose callee is a value and no function, so R-CALL found no result origin and the walk pushed nothing. An empty set reads as "borrows nothing". `l.get(...)` and a `match` on it were judged correctly, because they are calls of a method with a declared result.

`issues/2026-12-23-an-element-read-out-of-a-list-is-taken-for-a-static-value.md` is the same missing root, met at a slot over `static`.
