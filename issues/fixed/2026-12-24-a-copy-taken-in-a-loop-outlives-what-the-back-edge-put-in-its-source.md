# A copy taken in a loop outlives what the back edge put in its source

**Severity:** S1: safe code reads freed memory, with no origin written.

**Found:** 2026-12-24, by lane `named-origins`, while writing rows for an element read out of a list. v0.2.92 and train A of v0.2.94 (`99febe3420`) accept it.

## Reproducer

```yo
{ println } :: import("std/fmt");
{ String } :: import("std/string");
main :: (fn() -> unit)({
  mut(out) := Option(&str).None;
  {
    y := String.from("y, long enough to be on the heap");
    mut(o) := Option(&str).None;
    mut(i) := usize(0);
    while(i < usize(2), i = (i + usize(1)), {
      out = o;
      o = .Some(y.as_str());
    });
  };
  match(out, .Some(r) => println(r), .None => println("none"));
});
export(main);
```

`yo check` accepts it. Built with v0.2.92 it prints bytes of the freed string. Written without the loop, still inside the block, (`o = .Some(y.as_str()); out = o;`) it is E0911: `y`'s scope ends while `out` is live.

## Root cause

`out` takes what `o` holds, and on the first turn that is nothing. `_lb_loop_check_copies` (`src/evaluator/utils.yo`) finds at the loop's end that the copy holds the loan of `y` from the second turn on, and `_lb_loop_keep_copy` registers it as a join of `out` that lives past the loop. An access of `y` while `out` is live is then judged against it. The end of `y`'s scope is no access: a join is judged against the scopes of its places where it is registered (`bind_join_roots_for`, the scope check), and `_lb_loop_keep_copy` registers its entry without that check.

## Fix

`_lb_loop_keep_copy` judges the scope of each kept place as `bind_join_roots_for` does (`_lb_loop_judge_scope`) and raises E0911 at the copy. A whole assignment of the holder after the loop, before the place's block ends, ends the loan there.

## Tests

`tests/origins/unsound/loop-copy-scope*.yo`: the program above, a loan that reaches the holder over two copies, and three accepted twins.
