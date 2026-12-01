# A generic binder solved only by a where clause takes the argument binder's type when it is declared first: `generic(A, I)` with `sink(it) : I, where(I <: Iterator(Item := _RefTo(A)))` reads `A` as `I`

**Severity:** S3: a correct generic function is rejected (E0601) or its body is typed with the wrong binder. Declaring the binders in the other order, `generic(I : Type, A : Type)`, works.

- Filed: 2026-12-02 by lane `v83-coro-audit` while writing the test for `issues/fixed/2026-11-28-an-associated-type-binding-to-a-reference-type-is-read-as-a-local-borrow.md`.
- Status: open.
- Reproduces on v0.2.82 with the tree std and on a stage 1 of `v0283/coro-audit-2215`, with `Item := &A` and with the prelude's `Item := _RefTo(A)` alike, so it is not the local-borrow fix.
- No duplicate found under `issues/`.

## Reproducer

`issues/repros/2026-12-02-a-generic-binder-solved-only-by-a-where-clause-takes-the-argument-binder-type-when-declared-first.yo`:

```yo
{ ArrayList } :: import("std/collections/array-list");
first_ref :: (fn(generic(A : Type, I : Type), sink(it) : I, where(I <: Iterator(Item := _RefTo(A)), A <: Copy)) -> Option(A))({
  mut(i) := it;
  match(i.next(), .Some(r) => Option(A).Some(r.*), .None => Option(A).None)
});
main :: (fn() -> unit)({
  mut(xs) := ArrayList(i64).new();
  xs.push(i64(7));
  x := first_ref(xs.iter());
});
export(main);
```

`yo compile issues/repros/2026-12-02-a-generic-binder-solved-only-by-a-where-clause-takes-the-argument-binder-type-when-declared-first.yo --skip-c-compiler`:

```text
error[E0601]: Incompatible types for field "value":
- Expected: ArrayListIter(i64, origin(_))
- Given  : i64
  --> issues/repros/2026-12-02-a-generic-binder-solved-only-by-a-where-clause-takes-the-argument-binder-type-when-declared-first.yo:4:47
```

The instantiation note reads `with I = ArrayListIter(i64, origin(_)), A = i64`, yet `Option(A)` in the body is `Option(ArrayListIter(i64, origin(_)))`. With `generic(I : Type, A : Type)` the file compiles.

## Root cause (suspected, not traced)

`A` occurs in no parameter, so the call solves it from the where clause after `I` is solved from the argument. The body's specialization appears to bind the binders by position against the solved list in another order (argument-solved first), so the first declared binder, `A`, receives `I`'s type. The trace starts at the call-time body binding of a `generic(...)` function (`_evaluate_funcval_runtime_call`, AGENTS.md "A parameter is bound in three places").

## Test

Once fixed, the reproducer as a `tests/` case with `generic(A : Type, I : Type)`. `tests/borrow-spelling.test.yo`'s `_bs_first_ref` declares `generic(I : Type, A : Type)` until then.
