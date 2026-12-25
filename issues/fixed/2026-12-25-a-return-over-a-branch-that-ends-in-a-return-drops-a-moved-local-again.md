# A failed `try` at the end of an arm drops a local again that the arm gave away; so does a `return` over a branch that ends in a `return`

**Severity:** S1 (a double free in safe code)
**Status:** fixed on `v0294/nested-return-leak`
**Found:** 2026-12-25, beside `2026-12-25-a-return-beside-a-move-in-a-nested-branch-leaks-the-local.md`

## Reproducer

An arm that is not the last ends in a `try` whose operand takes a local. When the call fails, the exit drops the local again:

```yo
{ String } :: import("std/string");
{ println } :: import("std/fmt");
parse :: (fn(s : String, limit : usize) -> Result(usize, usize))(cond((s.len() > limit) => .Err(limit), true => .Ok(s.len())));
f :: (fn(k : i32, limit : usize) -> Result(usize, usize))({
  e := `a long enough text to be on the heap ${k}`;
  n := cond((k > i32(0)) => try(parse(e, limit)), true => usize(0));
  .Ok(n)
});
main :: (fn() -> unit)({
  match(f(i32(1), usize(5)), .Ok(n) => println(`ok: ${n}`), .Err(l) => println(`too long: ${l}`));
});
export(main);
```

The arm can be one of an `if`, a `cond` or a `match` whose condition is known only at run time, in a function, a `gen` or an `io.async` body, and the local can be moved earlier in the arm.

The second shape is a `return` over a branch that ends in a `return`:

```yo
{ String } :: import("std/string");
{ println } :: import("std/fmt");
take :: (fn(s : String) -> usize)(s.len());
f :: (fn(k : i32) -> usize)({
  e := `a long enough text to be on the heap ${k}`;
  if(k > i32(0), {
    return(cond((k == i32(1)) => take(e), true => return(usize(3))));
  });
  e.len()
});
main :: (fn() -> unit)({
  println(f(i32(1)));
});
export(main);
```

`yo compile --optimize 0 --sanitize address` with v0.2.93, then either program:

```
ERROR: AddressSanitizer: attempting double-free
```

The second shape needs all of these: a `return` whose operand is a `cond`, `match` or `if`; an arm of it that moves the local; a last arm that ends in another `return`; and a branch around the outer `return`. No code in `src/`, `std/` or `tests/` had this shape.

The compiler had the first shape in four functions, each on an error path: `evaluate_expression` (`et_ty`), `Lower.deliver_rvalue` (`p` and `rv`), the evaluation of a call's arguments in `src/evaluator/calls/function.yo` (`evaled_arg0`), and `yo build`'s evaluation of the build files of dependencies (`registry`).

On v0.2.93, bind the branch's result first, then return it or `try` it:

```yo ignore
r := cond((k == i32(1)) => take(e), true => return(usize(3)));
return(r);
```

```yo ignore
r := cond((k > i32(0)) => parse(e, limit), true => Result(usize, usize).Ok(usize(0)));
n := try(r);
```

## Root cause

The move is kept for the outer `return` as "in effect after the inner branch's last token" (`UndoneMove.after`). The inner `return`, the branch and the outer `return` all end at that token (`3` above), so the outer `return` did not count as after the branch, and the local's drop was attached to it.

The `return` of a `try(e)` is placed just past `e`'s last token, so where the `try` ends an arm that `return` lay past the arm's last token, outside the span in which the arm's move counts.

## Fix

The one of the leak beside it: an exit and a branch are ordered by both ends (`ends_after`, `src/env.yo`).

Test: `tests/nested-branch-exit-drops.test.yo`, the rows whose operand is a branch that ends in a `return`, and those of a failed `try` that ends an arm.
