# A contract clause of a generic function cannot be proved when it calls a method of another generic type

**Severity:** S3 — nothing is unsound and nothing a user runs is affected since PROOF_KERNEL K0: the clause is asserted
at run time in every instance. It cannot be proved, by CI's Z3 oracle today or by the kernel later.

- Filed: 2026-12-23, writing `[T]`'s `to_owned` (`std/collections/array-list.yo`).
- Status: open.

## Reproducer

```yo
{ ArrayList } :: import("std/collections/array-list");

cnt :: (fn(generic(T : Type), xs : &ArrayList(T), ensures(r == xs.len())) -> (r : usize))(xs.len());
```

`yo verify` (v0.2.91, and a stage 1 of develop a35f16c908, before K0 deleted the command):

```text
checked  fn@cnt.yo:3 [verify+] — its contract is asserted at run time; the body is outside the verifiable subset: a contract clause does not evaluate at the function's own types, so it cannot be proved: error[E0610]: No method "len" on ArrayList(T): the type has no field or method with that name.
Receiver slot types probed: ArrayList(T), &ArrayList(T), &mut ArrayList(T), &&ArrayList(T).
```

The same clause on a result (`-> (r : ArrayList(T))`, `r.len() == ...`), under `where(T <: Clone)`, and spelled
`ArrayList(T).len(&r)` fail alike. A clause of `ArrayList`'s own methods (`Self`) evaluates.

On a compiler with K0 the program compiles, and an instance whose body breaks the clause stops with
`ensures failed: r == (xs.len)()`.

## Root cause

Not isolated. The clauses are evaluated once at the function's abstract type parameters; the method lookup for the
receiver `ArrayList(T)` finds no `impl(generic(T : Type), ArrayList(T), ...)` whose binder is matched by the caller's
unresolved `T`. The body is not affected, because a generic body is evaluated at each instance.

## Workaround in the tree

The v0.2.91 seed also counts such a function as one with no written spec, and `check ./std` fails for it. So
`to_owned` states `r._length == __yo_slice_len(self)`: a field read needs no lookup. A compiler with K0 accepts
`r.len()` there; write it once `SEED_VERSION` is v0.2.92 or later.
