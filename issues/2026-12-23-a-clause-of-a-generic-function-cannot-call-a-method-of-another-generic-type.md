# A contract clause of a generic function cannot call a method of another generic type at its own `T`

**Severity:** S3 — nothing is unsound: the clause is still asserted at run time in every instance. But it is never
proved, the function is classed `unspecified`, and a package's `yo verify` fails for it unless its baseline names it, so
the natural contract of a function that takes or returns an `ArrayList(T)` does not count as one.

- Filed: 2026-12-23, writing `[T]`'s `to_owned` (`std/collections/array-list.yo`).
- Status: open.

## Reproducer

```yo
{ ArrayList } :: import("std/collections/array-list");

cnt :: (fn(generic(T : Type), xs : &ArrayList(T), ensures(r == xs.len())) -> (r : usize))(xs.len());
```

`yo verify` (v0.2.91, and a stage 1 of develop a35f16c908):

```text
checked  fn@cnt.yo:3 [verify+] — its contract is asserted at run time; the body is outside the verifiable subset: a contract clause does not evaluate at the function's own types, so it cannot be proved: error[E0610]: No method "len" on ArrayList(T): the type has no field or method with that name.
Receiver slot types probed: ArrayList(T), &ArrayList(T), &mut ArrayList(T), &&ArrayList(T).
```

The same clause on a result (`-> (r : ArrayList(T))`, `r.len() == ...`), under `where(T <: Clone)`, and spelled
`ArrayList(T).len(&r)` fail alike. A clause of `ArrayList`'s own methods (`Self`) evaluates.

## Root cause

Not isolated. The clauses are evaluated once at the function's abstract type parameters; the method lookup for the
receiver `ArrayList(T)` finds no `impl(generic(T : Type), ArrayList(T), ...)` whose binder is matched by the caller's
unresolved `T`. The body is not affected, because a generic body is evaluated at each instance.

## Workaround

Inside `std/collections/array-list.yo`, `to_owned` states `r._length == __yo_slice_len(self)`: a field read needs no
lookup. It becomes `r.len()` with the fix.
