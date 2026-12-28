# `yo check --report` does not prove an equality that goes through two calls

**Severity:** S3 — a lost proof, sound: the check stays in the program. The same fact written as two comparisons is proved.

**Found:** 2026-12-28, on `develop` `164ec72da7`, while writing `tests/prove-yir/errors.yo`.

## Reproducer

`tmp/fixme.yo`:

```yo
E :: enum(X);
f :: (fn(n : i32, ensures(match(&r, .Ok(v) => (v.* == n), .Err(_) => true))) -> (r : Result(i32, E)))(
  cond((n < i32(0)) => .Err(.X), true => .Ok(n))
);
equal :: (fn(n : i32, ensures(match(&r, .Ok(v) => (v.* == n), .Err(_) => true))) -> (r : Result(i32, E)))({
  a := try(f(n));
  b := try(f(a));
  .Ok(b)
});
between :: (fn(n : i32, ensures(match(&r, .Ok(v) => ((v.* <= n) && (v.* >= n)), .Err(_) => true))) -> (r : Result(i32, E)))({
  a := try(f(n));
  b := try(f(a));
  .Ok(b)
});
main :: (fn() -> unit)({});
export(main);
```

`yo check --report tmp/fixme.yo`, the rows of the last way out of the two functions:

```text
tmp/fixme.yo:5:31: equal: ensures: runs (no proof was found)
tmp/fixme.yo:10:33: between: ensures: proved
```

With one call in place of two, `equal` is proved. The conversion of the error plays no part: the same failure comes with
`From`, without it, and with each `try` written out as a `match`.

## Root cause

Not found. What is known: the generator (`src/verifier/yir/gen.yo`) has the facts, because `between` follows from them.
So the place to look is the search, `src/verifier/lean/search.yo`: a goal that is an equality is refuted through
`Cert.Ne` (`_differ`), in the one view that `_view_of_ne` picks, and `between` goes through two signed comparisons
instead.

## Fix direction

Find which of the two orders in `_differ` stays open for `equal`. The test is `equal` in `tests/prove-yir/calls.yo`, with
its row in `tests/spec/report-fixtures.golden`.
