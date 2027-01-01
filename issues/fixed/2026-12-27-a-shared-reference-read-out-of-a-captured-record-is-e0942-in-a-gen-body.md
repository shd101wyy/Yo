# A shared reference read out of a captured record is E0942 in a `gen` body

**Severity:** S3: a right program is refused, and there is another way to write it.

Found on 2026-12-27 while testing the same binding in an `io.async` body
([`2026-12-25-a-local-bound-to-a-captured-holders-reference-field-is-invalid-c-when-it-crosses-an-await`](fixed/2026-12-25-a-local-bound-to-a-captured-holders-reference-field-is-invalid-c-when-it-crosses-an-await.md)).

## Reproducer

```yo
{ println } :: import("std/fmt");
H :: struct(n : &i32);
walks :: (fn(h : H) -> Impl(Iterator(Item := i32)))(
  gen({ h }() => {
    n := h.n;
    yield(n.*);
    yield(n.* + i32(1));
  })
);
main :: (fn() -> unit)({
  k := i32(3);
  for(walks(H(n : &k)), v => println(`${v}`));
});
export(main);
```

```text
error[E0942]: `h` is borrowed across this `yield`: `n` borrows it and is used after the `yield`, and a suspended generator is a value that can move, so it cannot hold a borrow of its own local.
```

`n` is a copy of the `&i32` that `h` holds. It points at `k`, outside the frame.

## Cause

The checker over the tree gives `n := h.n` a borrow rooted at `h`. The loans pass does not: with `YO_BORROW_FACTS=1` it reports the
difference (`checker=E0942 … pass=-`). Nothing is to be done in the old rule. Close this when the pass decides
([`LOAN_FACTS_PASS`](../../plans/backlog/LOAN_FACTS_PASS.md) B4) and the program prints `3` and `4`.

## What to write until then

Read `h.n.*` where the value is used.

## Fix

Fixed in v0.2.100. The refusal was the tree borrow checker's, which is deleted; the loan-facts pass accepts the program, and it runs clean under the address sanitizer.

Test: `tests/origins/accepted/a-shared-reference-read-out-of-a-captured-record-is-e0942-in-a-gen-body.yo` (`scripts/origins-unsound.sh`).
