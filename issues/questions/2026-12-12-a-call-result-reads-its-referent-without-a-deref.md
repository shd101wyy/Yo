# A call that returns a reference reads its referent without `.*`; a binding may not

**Kind:** design question. It is an open decision, not a defect. Filed 2026-12-12 by the v0.2.89 `coro` lane at the coordinator's request ([VERDICTS-117](../../plans/verdicts/VERDICTS-117-coro-yield-rebind.md), "E0926 and the rule for `=`", last paragraph; probes `d1`–`d4`).

## The difference

Decision 24 reads a call of a `-> &T` function in two ways, depending on what its position expects. Where a reference is expected (a `&T` parameter, an unannotated `:=`, a reference field or payload), the call is the reference value. Everywhere else it reads as the place it refers to, with no `.*`. A reference binding has only the first reading: reading the value it refers to is spelled `r.*`, and a bare `r` in a value position is E0926.

```yo ignore
get :: (fn(a : &i64) -> &i64)(a);
x := i64(5);
(t : i64) = get(&x);     // accepted: reads the referent
u := (get(&x) + i64(1)); // accepted: reads the referent
r := get(&x);
v := (r + i64(1));       // E0926: write `r.*`
```

Since C-1, a coroutine's `yield` at a reference resume type is a call of this kind (COROUTINES C3). So `yield(v) + i64(1)` at `R = &i64` reads the next argument's referent, while `w := yield(v); w + i64(1)` is E0926.

The place reading also changes how many stars reach a payload (added 2026-12-23). With `lend : fn(r : &Rc(S)) -> &(Rc(S), r)`, the payload's field is `lend(&r).*.n`, and `lend(&r).*.*.n` is E0621. Bound (`q := lend(&r)`), or returned by a call whose result is a reference value (`o.unwrap()` on an `Option(&Rc(S))`), it is `q.*.*.n`, and one star is E0623.

## Why it matters

`.*` is documented as the only way to read through a reference (decision 43, VERDICTS-73/74 "`.*` only"). A call result is the one exception left. A model that learns one spelling from a call result will write it on a binding and get E0926, or the reverse. The difference also changes which programs type-check, so it has to be decided before the 0.3 freeze.

## Options

- **(a) Keep it.** A call result is a place (decision 24) and reads as one. Document the exception next to "`.*` only".
- **(b) Require `.*` on a call result in a value position too** (`get(&x).* + i64(1)`). One rule for every reference. Every value-position read of a `-> &T` call in `std/`, `src/` and the example repositories needs a `.*`, and `yo fix` can apply it mechanically.
- **(c) Drop E0926's read case for bindings.** Rejected: it reverses decision 43's step 2.

## Recommendation

(b), decided after a census: count the value-position reads of `-> &T` calls in `std/`, `src/` and the example repositories, and ship a `yo fix` migration with the rule. It is the only option where "`.*` reads through a reference" has no exception, and the cost is the census and a mechanical rewrite. If the census finds the rewrite touches most projection reads in std (`xs.index(i)` read by value everywhere), take (a) and document the exception in the manual and the pack instead.
