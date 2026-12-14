# A consumer assumes a hand-written iterator's `yields` clause, which nothing proves

**Severity:** S1. A false proof: `yo verify` reports `ok` for a function whose
`ensures` is false at run time.

**Status: FIXED** (`v0289/g15b`): a `for` over, or a `next()` on, the result of
a function whose body does not end in a `gen` expression is a `subset-error`.

Found by the second reader of G15b (`v0289/g15b` at `630789675`, finding S1-b).

## Symptom

`count`'s body is a struct literal, not a `gen` expression, so no `yield` owes
its `yields` clause: G15a's run-time splice leaves the body alone, and the
verifier reports `count` itself as a `subset-error`. The clause is false (the
first item is -5), yet its consumers prove (`tmp/fixme.yo`, now
`tests/spec/fixtures/negative/yields-hand-written-consumer.yo`):

```yo
pragma(Pragma.Verify);
Count :: struct(i : i32, n : i32);
impl(
  Count,
  Iterator(
    Item : i32,
    next : (fn(self : &mut Self) -> Option(i32))(
      cond(
        (self.i < self.n) => {
          v := self.i;
          self.i = (self.i + i32(1));
          .Some(v)
        },
        true => .None
      )
    )
  )
);
count :: (fn(n : i32, ensures(yields(g, v => (v >= i32(0))))) -> (g : Count))(
  Count(i : i32(-5), n : n)
);
first :: (fn(n : i32, ensures(r >= i32(0))) -> (r : i32))(
  match(
    count(n).next(),
    .Some(x) => x,
    .None => i32(0)
  )
);
all_nonneg :: (fn(n : i32, ensures(r)) -> (r : bool))({
  mut(ok) := true;
  for(count(n), v => {
    invariant(ok);
    if(v < i32(0), {
      ok = false;
    });
  });
  ok
});
```

```text
$ yo verify tests/spec/fixtures/negative/yields-hand-written-consumer.yo --std-path ./std   # head 630789675
  n/a      fn@tests/spec/fixtures/negative/yields-hand-written-consumer.yo:11 [verify] — no contracts; body outside the verifiable subset: parameter outside the integer/bool/array subset
  subset   fn@tests/spec/fixtures/negative/yields-hand-written-consumer.yo:23 [verify] — cannot verify: a `yields` clause on a function whose body does not end in a `gen` expression (a hand-written iterator's result)
  ok       fn@tests/spec/fixtures/negative/yields-hand-written-consumer.yo:26 [verify] — 1 obligation(s) proved
  ok       fn@tests/spec/fixtures/negative/yields-hand-written-consumer.yo:33 [verify] — 3 obligation(s) proved
```

`first(i32(1))` returns -5 and `all_nonneg(i32(1))` returns `false`.

## Root cause

The consumer side of G15b (`_gen_call_fid`, `_for_gen_term`, `_gen_next_term`
and the `GenSource` that `_callee_call_term` records) recognised a generator by
its function's `yields` clause alone. The producer side proves a clause only at
the `yield`s of the `gen` expression a body ends in (`own_gen`,
`yields_body_gen_call`); a hand-written iterator's body has none, so its clause
was assumed by every consumer and owed by nothing. A callee's unproved
`ensures` is still assumed in modular verification, but only because its own
task, or its run-time assert, answers for it; here neither does.

## Fix

`GenSource.made_by_gen` records whether the callee's body, as written, ends in
a `gen` expression (`_callee_body_is_gen`: the producer's own predicate,
`yields_body_ends_in_gen`, recorded at the function's definition by
`register_func_gen_body`, since the body a FuncVal carries may be the contract
wrapper around it), and `_for_gen_term`
and `_gen_next_term` report `a `for` over` / `` `next()` on `` `a hand-written
iterator's result (its function's body does not end in a `gen` expression, so
nothing proves its `yields` clauses)` as a `subset-error` instead of assuming
the clause. A subset error rather than a plain unknown item: with nothing known
of the item, a correct consumer of a correct hand-written iterator would be
reported `refuted`, a claim about the code that is not true; the subset error
says what the verifier cannot use.

Test: `tests/internal/verifier-negative.test.yo` ("a consumer of a hand-written
iterator's result assumes nothing of its `yields` clause") over the fixture.
