# A `recur(...)` call is not checked for its loans

**Severity:** S1: safe code that `yo check` accepts reads freed memory (heap-use-after-free).

**Found:** 2026-12-23, by lane `dyn-call-origins`, while going through the call routes. v0.2.92 and develop `68023fd5f9` accept it.

## Reproducer

```yo
{ String } :: import("std/string");
{ System } :: import("std/heap/system");
global_allocator :: System;
go :: (fn(n : i32, x : &(str, static)) -> Option(&(str, static)))({
  if(n == i32(0), {
    return(.Some(x));
  });
  s := String.from("abcdefghijklmnopqrstuvwxyz0123456789");
  recur(n - i32(1), s.as_str())
});
main :: (fn() -> unit)({
  h := go(i32(1), "lit");
  match(
    h,
    .Some(r) => if(r != "abcdefghijklmnopqrstuvwxyz0123456789", {
      __yo_panic("dead");
    }),
    .None => __yo_panic("none")
  );
});
export(main);
```

`yo check` exits 0. Compiled with `--optimize 0 --sanitize address` and run: `AddressSanitizer: heap-use-after-free`. Written `go(n - i32(1), s.as_str())` it is E0923.

One place lent twice is accepted too: `recur(n - i32(1), b, b)` in a function that takes `(a : &ArrayList(i32), b : &mut ArrayList(i32))`. By the function's name it is E0910.

## Root cause

`evaluate_recur` (`src/evaluator/exprs/recur.yo`) evaluates the call itself while the body is only being validated, which for a function that is not generic is its one evaluation. The checks of a call's lends, and `lend_through`, sit in `evaluate_function_call`, which that path does not reach.

## Fix

Those checks are one function, `check_call_loans` (`src/evaluator/calls/function.yo`), and both paths run it. The parameter slots come from the function type that `recur` records under the call's id.

One call in `src/` was refused: the parser's `recur(self, Rc.new(… self.alloc_id() …), rhs_end)` lends `self` and takes it again in a later argument. By name that is E0910 in every spelling, so the argument is now computed first.

## Test

`tests/origins/unsound/recur-*.yo`.
