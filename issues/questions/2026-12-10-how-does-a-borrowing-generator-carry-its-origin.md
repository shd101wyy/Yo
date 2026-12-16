# How does a borrowing generator carry its origin to the caller?

**Kind:** design question — an open decision, not a defect. Filed 2026-12-10
by the G-1b lane (`plans/backlog/GENERATORS.md` G7, §11 Q4).

## The question

G7 says a generator carries the origins of its borrowing captures "by the
rules of a borrowing future", and Q4 says its signature spells them as "a
borrowing future's result spells; elided means every reference parameter".
So `items(&local)` below must name `local`: returning it is E0912, writing
`local` while it lives is E0911, and `Rc.new(...)` or `io.spawn` of it is
E0909.

```yo ignore
items :: (fn(xs : &ArrayList(i32)) -> Impl(Iterator(Item := i32)))(
  gen({ xs }() => {
    for(xs, x => {
      yield(x.*);
    });
  })
);
leak :: (fn() -> Impl(Iterator(Item := i32)))({
  local := ArrayList(i32).new();
  items(&local)
});
```

The rules exist for futures, and every step of them is keyed on the
`Future` bound:

1. The return rule records the parameters a returned borrowing future is
   rooted at, under the function's declared opaque result
   (`_note_fn_future_result_roots`, only when `is_future_value_type`).
2. At a call, `_callee_future_result_origins` reads that record, and
   `_stamp_future_origin` writes the parameter names into the origin field of
   the result's `FutureTraitT`.
3. `collect_type_borrows`, the binding freeze, the E0909 positions and
   `type_carries_origin` read the origin from that field.

An `Impl(Iterator(Item := T))` result is a `SomeT` whose bound is a plain
`TraitT`: it has no origin field, so step 2 has nowhere to write. G-1b gives a
generator whose captures borrow an elided origin argument on its own struct
type, which makes the generator value carry an origin inside the function that
makes it, but a caller sees only the declared `Impl(Iterator)`, so four of the
corpus rows below pass `yo check`, and the fifth misses its G6 error.

The ABI half is settled in G-1b (M1 repair round 2): a function whose result
is an `Impl(...)` bound to neither a `Fn` trait nor `Future` takes its `&T`
parameters by pointer (`_result_may_point_into_params`, `src/types/utils.yo`),
read from the signature, so a generator keeps its borrowed captures' pointers
instead of a copy of each referent. What stays open is the checking half:
carrying the origin to the caller's E0909, E0911 and E0912.

## Options

- **A. One origin for every opaque result.** Move the origin from
  `FutureTraitT` to the opaque `SomeT` itself (the `Impl(...)` result), and
  key steps 1–3 on "an opaque result that borrows" instead of "a future".
  Futures, generators, and C-1's coroutines share one path; the spelling of a
  non-elided origin (`Impl(Iterator(Item := T), p)` or similar) is decided
  with it.
- **B. An origin on the `Iterator` bound.** Give the bound an origin field as
  `FutureTraitT` has, and duplicate steps 1–3 for it. Smaller now, and C-1
  (`Coroutine`) and async generators need a third copy.
- **C. A borrowing generator is second-class** (decision 38 A, as a
  borrowing closure): it cannot be returned, stored or sent. This contradicts
  §1 (`flatten` returns one) and G7, so it is listed only to be rejected.

## Recommendation

A. The future path already treats the origin as a fact about an opaque
result rather than about `Future`; moving it to the `SomeT` makes G7 hold by
construction and gives C-1 the same rules without a third copy. It is an
M-sized change to `src/evaluator/calls/function.yo` and
`src/evaluator/utils.yo` (the readers listed above), landed with G-1b or as
its first follow-up.

## The rows it decides

`tests/generators/corpus/`: `gen-returns-borrow-of-local` (E0912),
`gen-borrowed-place-written` (E0911), `gen-borrowing-at-spawn` and
`gen-borrowing-in-rc` (E0909), and `gen-sub-generator-borrows-local` (G6,
which needs the sub-generator's origin). `gen-yielded-mut-held-across-next`
already holds: its E0911 comes from the `&mut` the first `next()` keeps on
the generator.

## Status (2026-12-16)

The call-site half for an opaque result is built (`v0290/gen-loan`,
`issues/fixed/2026-12-15-a-generator-functions-result-does-not-keep-its-mut-arguments-loan.md`): the origin sits on
the opaque `SomeT` itself, as option A proposes, keyed by its id and read from the signature (every reference
parameter, Q4), and the readers above (`bind`, the E0909 positions, the return rule) take it unchanged. The rows
`gen-returns-borrow-of-local`, `gen-borrowed-place-written`, `gen-borrowing-at-spawn` and
`coro-item-place-written-while-live` hold.

The local half is built too (`v0290/gen-capture`,
`issues/fixed/2026-12-15-a-local-generator-does-not-freeze-the-places-its-capture-list-borrows.md`): a generator's
own type carries the elided origin when its capture struct records a borrow, and the value a `gen` or `coro` makes has
its captures' places as its origin. `gen-borrowing-in-rc` (E0909) and `gen-sub-generator-borrows-local` (E0942)
hold, so every row this question decides holds, by option A. What is left is the spelling of a non-elided origin
on an opaque result (option A's last clause), which no row needs yet.
