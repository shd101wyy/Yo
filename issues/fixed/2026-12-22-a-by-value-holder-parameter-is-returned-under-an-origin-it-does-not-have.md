# A by-value holder parameter is returned under an origin it does not have

**Severity:** S1 — a function may return the references a by-value parameter holds under another parameter's origin, or under `static`; the caller then keeps no loan on what they point at: a heap-use-after-free in safe code.

**Status:** Fixed in v0.2.96: the loan-facts pass decides (`plans/backlog/LOAN_FACTS_PASS.md` §8.5, item 2) and refuses it. Tests: `tests/origins/facts/review/by-value-holder-returned-under-another-origin.yo` (E0923).

**Found:** 2026-12-22, by lane `v92-binding-ranges`, while probing the origin walks at depth 0. Reproduces with the released v0.2.91 and with develop `0416648ea3`'s checker.

## Reproducer

`issues/repros/2026-12-22-a-by-value-holder-parameter-is-returned-under-an-origin-it-does-not-have.yo`:

```yo ignore
pick :: (fn(a : &i32, b : Option(&i32)) -> Option(&(i32, a)))(b);
strip :: (fn(b : Option(&i32)) -> Option(&(i32, static)))(b);

o := pick(&zs, Option(&i32).Some(ys.index(usize(0))));
grow(&mut ys);
match(o, .Some(v) => println(v), .None => ());
```

`yo check` exits 0. Compiled with `--sanitize address` and run: `AddressSanitizer: heap-use-after-free`.

Accepted in every form tried: with named origins (`generic(p : Origin, q : Origin), a : Option(&(i32, p)), b : Option(&(i32, q))` returned as `Option(&(i32, p))`), as a block's tail, through `return(b)`, through a local copy, and rebuilt in a `match` arm. The same function over reference parameters (`b : &(i32, q)` returned as `&(i32, p)`) is E0923, as it should be.

## Root cause

`return_check` (`src/evaluator/utils.yo`) judges the roots of the returned value (`origin_of`) against the names the result spells. A by-value parameter that holds references has no root of its own: its references point into the caller's storage, so `origin_of(b)` is empty and there is nothing to judge. The origin NAMES such a value carries are `byvalue_param_origin_names`, which the store checks read (`_bind_join_subset_check`) and `return_check` does not.

## Fix direction

In `return_check`, when the result spells its origins (or spells `static`), each name of `byvalue_param_origin_names(value)` must be one of them, else E0923, as at a store.

## Test

The two functions become rows of `tests/origins/unsound/` (`// expect: E0923`), with twins that return the value under its own origin.
