# A `static` reference to a global is E0911 when it is live across a call

**Severity:** S3: a false rejection with a workaround.

**Found:** 2026-12-23, by lane `array-origins`. v0.2.91 has it, and so has the build of develop's v0.2.92 candidate `b34d5976b`.

## Reproducer

```yo
X :: struct(n : i32);
G := X(n : i32(7));
_n :: (fn() -> unit)(());
main :: (fn() -> unit)({
  (r : &(X, static)) = &G;
  _n();
  if(r.n != i32(7), {
    __yo_panic("x");
  });
});
export(main);
```

```text
error[E0911]: Cannot call `_n` while `r` is live: `r` borrows `G`, a module-level place, which has no run-time borrow flag, and a callee can reach a module-level place by name.
```

`G` is not `mut(G)`, so no callee can write it, and `r` is declared over `static`: nothing can end what it points at. A holder over `static` alone (`Option(&(X, static)).Some(&G)`) is accepted across the same call, and so is a `for` over an unmarked global.

A holder that mixes `static` with another origin is refused as `r` is: `m := Mix(y)(k : &G, r : &y)`, live across a call.

## Cause (read, not traced)

`local_borrow_note_call` (`src/evaluator/utils.yo`) refuses every entry rooted at a module-level place. `_lb_for_iterator_lends_mut_global` already asks whether the global is a `mut(G)` binding, but only for the iterator of a `for`.

## Workaround

Take the reference as a `static` parameter, `f :: (fn(g : &(X, static)) -> unit)(…)`, and call `f(&G)`.

## Fix

Fixed in v0.2.100. The refusal was the tree borrow checker's, which is deleted; the loan-facts pass accepts the program, and it runs clean under the address sanitizer.

Test: `tests/origins/accepted/a-static-reference-to-a-global-is-e0911-when-it-is-live-across-a-call.yo` (`scripts/origins-unsound.sh`).
