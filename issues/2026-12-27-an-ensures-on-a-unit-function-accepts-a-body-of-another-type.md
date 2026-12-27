# A `unit` function with an `ensures` accepts a body of another type

**Severity:** S3 (a wrong program is accepted; the value is dropped, and nothing unsafe follows)

**Status:** open. Found 2026-12-27 on develop `4b7d538657` while removing the clauses of a copy of `src/` to measure
what they cost ([`COMPILE_TIME`](../plans/backlog/COMPILE_TIME.md)): the copy did not check, because a clause had
hidden the error.

## Reproducer

```yo ignore
{ println } :: import("std/fmt");
f :: (fn(x : i32, ensures(x == x)) -> unit)(
  Option(i32).Some(x)
);
main :: (fn(io : Io) -> unit)({
  f(i32(1));
  println("ok");
});
export(main);
```

`yo check` accepts it, and the compiled program prints `ok`. Without the clause the same body is refused:

```
error[E0604]: Function body has type `Option(i32)`, but the declared result type is `unit`.
 --> tmp/b.yo:3:14
  |
3 |   Option(i32).Some(x)
  |              ^
```

Two neighbours are right: a `requires` in place of the `ensures` keeps E0604, and an `ensures` on a function whose
result is `bool` keeps E0601. So only the result type `unit` under a run-time `ensures` is affected.

## In the tree

`note_bound_member_sig` in `src/evaluator/values/type-trait-methods.yo` is such a function: its result is `unit` and
its body is the `Option` that `HashMap.insert` returns. The sweep of the fix must check `src/` and `std/`.

## Cause

Not traced. The likely place is the rewrite of a body under a run-time `ensures`, which binds the result before the
clause: for `unit` it has to discard a statement's value only when the body is a block, as the plain path does.
