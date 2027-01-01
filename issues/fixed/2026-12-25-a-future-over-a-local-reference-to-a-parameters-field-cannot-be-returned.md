# A future made over a local reference to a parameter's field cannot be returned

**Severity:** S2 — a valid program is refused (E0912). Passing the lend at the call compiles.

**Found:** 2026-12-25, by lane `future-holds-arguments`, while testing `issues/fixed/2026-12-23-a-future-made-from-a-reference-a-parameter-holds-borrows-nothing.md`. A compiler built before that fix refuses it too.

## Reproducer

```yo
{ println } :: import("std/fmt");
{ String } :: import("std/string");
P :: struct(name : String, n : i32);
_work :: (fn(r : &String, io : Io) -> Impl(Future(unit)))(
  io.async({ r }(io : Io) => {
    println(`${r.*}`);
  })
);
_fwd :: (fn(x : &P, io : Io) -> Impl(Future(unit)))({
  r := &x.name;
  _work(r, io)
});
main :: (fn(io : Io) -> unit)({
  p := P(name : String.from("p"), n : i32(1));
  io.await(_fwd(&p, io));
});
export(main);
```

```text
error[E0912]: Cannot return a value holding `r`: the origin names a local of this function, and a result may name only origin parameters or reference-typed parameters' places.
```

The future holds `x.name`, which the caller lent. The same body over a plain function (`_id(r)` with `-> &i32`) is accepted. `r := cond(c => &h.r.*, true => k)` is refused the same way.

## Root cause

`_future_call_lends_into` (`src/evaluator/calls/function.yo`) gives a reference binding passed bare (`_work(r, io)`) the binding's own place, `r`. That is right for a parameter `w : &W`, whose place stands for the caller's. For a local it should be the places that `r` refers to, which `origin_of` reads off its registered loans.

## What to write until then

`_work(&x.name, io)`.

## Checked again (2027-01-01, v0.2.99 batch)

Still refused (E0912), by the tree checker alone: under `YO_BORROW_FACTS=pass`
the reproducer checks, so the loan-facts pass accepts it. Both checkers must
accept a body while both are here (`plans/backlog/LOAN_FACTS_PASS.md` §8.5,
2a), so this goes with the tree checker's removal. Not fixed in the checker
that is leaving. Under `pass` the program was checked, not compiled or run.

## Fix

Fixed in v0.2.100. The refusal was the tree borrow checker's, which is deleted; the loan-facts pass accepts the program, and it runs clean under the address sanitizer.

Test: `tests/origins/accepted/a-future-over-a-local-reference-to-a-parameters-field-cannot-be-returned.yo` (`scripts/origins-unsound.sh`).
