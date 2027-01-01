# A coroutine cannot return a reference it captured

**Severity:** S2 — a valid program is rejected. A `coro` whose `Return` is `&W` (or a struct that holds one) cannot end with a reference it captured, although [`COROUTINES`](../../plans/reference/COROUTINES.md) C2 lets `Return` name every origin the coroutine carries. The program can `yield` the reference instead.

Found 2026-12-26 while the loans pass was compared with the checker over `tests/generators/corpus`. The seed `yo 0.2.93` gives the same error.

## Reproducer

`tests/origins/facts/review/coro-captured-reference-returned-pos.yo`:

```yo
{ println } :: import("std/fmt");
W :: struct(n : i32);
last :: (fn(r : &W) -> Impl(Coroutine(unit)(Yield := i32, Return := &W)))(
  coro({ r }() => {
    yield(i32(1));
    r
  })
);
main :: (fn() -> unit)({
  w := W(n : i32(4));
  mut(c) := last(&w);
  c.resume(());
  match(c.resume(()), .Complete(x) => println(&x.n), .Yielded(_) => ());
});
export(main);
```

```text
error[E0912]: A projection yields a place reached from one of its `&`/`&mut` parameters, and `r` is a local: its storage ends with the call.
  --> g1.yo:6:5
  |
6 |     r
  |     ^
```

`return(r)` gives the same error, and `Of(r : r)` for an `Of :: struct(r : &W)` gives "Cannot return a value holding `r`" (`coro-captured-reference-returned-holder-pos.yo`).

## Root cause

Two rules refuse it, the second hidden by the first.

1. The tree checker judges the `coro` closure's result as the result of a function, and a capture is a local there. The rule is in the checker the loans pass replaces ([`LOAN_FACTS_PASS`](../../plans/backlog/LOAN_FACTS_PASS.md) B4), and it is not changed.
2. `evaluate_coro` (`src/evaluator/builtins/gen.yo`) compares the type of the body with `Return`. The body of a closure whose result is a reference ends in the address of a place, typed `*(W)`, so the comparison was E0601 for every `coro` that returns a reference: "This `coro` body ends in a value of type `*(W)`; the coroutine's `Return` is `&W`." Under `YO_BORROW_FACTS`, which records the first error and goes on, no such body got a verdict from the pass.

## State

The second is fixed: where every result position names a reference (`_ends_in_references`), its address is read as the reference it is. A raw pointer the program holds is still E0601 (`tests/origins/facts/review/coro-raw-pointer-returned.yo`). The first stays open until B4. Close this when `coro-captured-reference-returned-pos.yo` compiles and prints `4`.

## Fix

Fixed in v0.2.100. The refusal was the tree borrow checker's, which is deleted; the loan-facts pass accepts the program, and it runs clean under the address sanitizer.

Test: `tests/origins/accepted/a-coroutine-cannot-return-a-reference-it-captured.yo` (`scripts/origins-unsound.sh`).
