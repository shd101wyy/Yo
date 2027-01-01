# An `invariant` may write a local of the function

**Severity:** S2: an invalid program is accepted by `yo check`. v0.2.98 compiles it, and the clause changes what the program computes.

- Filed: 2027-01-01, found by the prover's third reader.
- Status: fixed (v0.2.100).

```yo
{ println } :: import("std/fmt");
count :: (fn(n : usize) -> usize)({
  mut(i) := usize(0);
  mut(k) := usize(0);
  while(
    i < n,
    i = (i + usize(1)),
    invariant({
      k = usize(7);
      k == usize(7)
    }),
    ()
  );
  k
});
main :: (fn() -> unit)(println(count(usize(3))));
export(main);
```

v0.2.98 prints 7: the clause has written `k`. In v0.2.99 the program ends with an internal error:

```text
error[E1301]: internal compiler error: there is no C for the function yo_id_…: unlowered: refused
```

## Workaround

Write the assignment in the loop's body, and keep the clause to a comparison.

## Fix direction

A clause says something about the program and does not change it: a write in `requires`, `ensures`, `invariant` or `decreases` is refused with a coded error at the assignment.

## Fix

A `requires`, `ensures`, `invariant` or `decreases` that assigns a place bound outside it, or lends it `&mut`, is E0959 (`reject_write_in_clause`, `src/evaluator/utils.yo`). An `assert` is a statement and may write. Test: `tests/cli-cases/a-clause-that-writes-is-e0959`.
