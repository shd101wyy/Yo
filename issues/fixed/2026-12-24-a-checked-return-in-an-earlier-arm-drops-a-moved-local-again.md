# A checked `return` in an earlier arm makes a later arm's exit drop a moved local again

**Severity:** S1 (a double free in safe code)
**Status:** fixed on `v0294/ensures-exit-drops` (v0.2.94)
**Found:** 2026-12-24, in the compiler's own source under a run-time `ensures`

## Reproducer

```yo
{ println } :: import("std/fmt");
{ String } :: import("std/string");
_w :: (fn(s : &String) -> String)(`<${s}>`);
pick :: (fn(made : bool, through : Option(bool), ensures(r < usize(1000))) -> (r : usize))({
  written := String.from("a string long enough to be on the heap, for the sanitizer");
  named := if(made, _w(&written), written);
  match(through, .Some(_) => return(named.len()), .None => return(usize(2)))
});
main :: (fn() -> unit)({
  n := pick(runtime(false), Option(bool).None);
  println(&n);
});
export(main);
```

Under `--sanitize address`:

```
ERROR: AddressSanitizer: attempting double-free
```

`named` owns the text on this path; the second arm's `return` drops `named`, and drops `written` too. Without the `ensures`
the program is right.

It takes a move in one branch, then a branch in which an earlier arm holds a checked exit and a later arm leaves. The
per-step clauses of a coroutine (`accepts`, `yields`, `completes`) did the same.

## Cause

An `ensures` is spliced into each exit of the body (`_checked_exit`, `src/evaluator/builtins/contracts.yo`):
`return({ (__yo_contract_ret_K : T) = v; <check>; __yo_contract_ret_K })`. The check and the type `T` are copies of the
signature's nodes and kept its token positions. The rules for moves and drops order code by position and read the extent of
a tree off its tokens. So the arm with the checked `return` reached from the signature to the arm, and seemed to hold every
move in between: `_m3_consumed_for_arm` (`src/evaluator/exprs/begin.yo`) took the move of `written` for a move inside that
arm, which is not on the path through the later arm, and gave the later exit a drop. The same reading of an extent is in
`_unrolled_copies_before`, `ast_comparable_token_bounds`, `_span_holds` and `_last_token_of`.

## Fix

The parts of a signature spliced at an exit (an `ensures` check, the result type, a coroutine's step check) are no part of the
body's own source: their tokens are marked (`TokenData.spliced`, `signature_part`), and the rules that read an extent compare
only tokens of one side (`tokens_of_one_source`). The positions stay, so a message still shows the clause.

Ordering the check at the exit instead, with the exit's position, also stops the double free, but puts the check inside every
loan that is live there: `p := &mut a.*; p.* = i32(3); return(p.*)` under `ensures(a.* > i32(0))` became E0911.

Test: `tests/contracts-exit-drops.test.yo`.
