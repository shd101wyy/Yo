# Should a `yields` clause on a function that forwards an iterator be an error? (OPEN-DESIGN)

**Kind:** design question: an open decision, not a defect. Filed 2026-12-22 from the table in [`2026-12-22-an-arrow-literal-member-does-not-check-an-inherited-yields-clause.md`](../fixed/2026-12-22-an-arrow-literal-member-does-not-check-an-inherited-yields-clause.md).

## What happens today

A per-step clause is checked at the steps of the `gen` or `coro` expression the function's body ends in. A body that ends in anything else has no such steps:

```yo
{ println } :: import("std/fmt");
zeros :: (fn(n : i32) -> Impl(Iterator(Item := i32)))(
  gen({ n }() => {
    yield(n);
  })
);
/// The clause is false of every item, and nothing says so at run time.
above :: (fn(d : i32, ensures(yields(g, v => (v > d)))) -> (g : Impl(Iterator(Item := i32))))(zeros(d));
main :: (fn() -> unit)({
  mut(it) := above(i32(0));
  println(`${match(it.next(), .Some(v) => v, .None => i32(-1))}`);
});
export(main);
```

It prints `0` and exits 0. On a coroutine the same shape is E0948: a coroutine clause needs a body that ends in `coro`. On an iterator VERDICTS-118 kept the clause, as documentation the verifier reports outside its subset and no consumer assumes (`docs/en-US/FORMAL_VERIFICATION.md`). An `impl` member that inherits the clause and forwards an iterator is the same case.

## Options

1. Leave it: the clause is documented as unchecked.
2. E0948 for an iterator too, as for a coroutine: the clause states a fact about each `yield` of the body, so the body has them.
3. Check it: wrap the forwarded iterator in one that asserts the clause on each item. The result is then another type, and the function costs a frame the author did not write.

## Recommendation

Option 2. VERDICTS-118's third amendment says that no clause is accepted and then checked by nothing, and this is the one per-step clause left that is. The exception was made when a consumer's proof was what a clause was for; without a solver in the product a clause that does not run checks nothing at all. The repair is short: `gen({ d }() => { for(zeros(d), v => { yield(v); }); })`, whose `yield`s run the check. `std/` and `src/` state no `yields` clause; `tests/spec/fixtures/negative/yields-hand-written-consumer.yo` pins today's behaviour and would become an E0948 row.
