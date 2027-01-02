# An origin named after a parameter, in the type of another parameter, is not tied at the call

**Severity:** S1 (use after free in a program that `yo check` accepts)
**Status:** FIXED

## Reproducer

```yo
{ println } :: import("std/fmt");
{ String } :: import("std/string");
{ ArrayList } :: import("std/collections/array-list");
keep :: (fn(a : &String, l : &mut ArrayList(&(String, a))) -> unit)(l.push(a));
main :: (fn() -> unit)({
  mut(l) := ArrayList(&String).new();
  {
    t := String.from("a text that is long enough to be on the heap");
    keep(&t, &mut l);
  };
  for(&l, x => println(x.*));
});
export(main);
```

`l` keeps a reference to `t`, which is gone at the `for`. AddressSanitizer: `heap-use-after-free`. The same
signature with `generic(o : Origin)` in place of the parameter's name is refused (E0912).

## Cause

`_named` (`src/evaluator/loans/derive.yo`) looked a name up among the parameters for a result and in the bound
of a function parameter only. In a parameter's own type the name of an earlier parameter became a fresh variable
of the call, into which nothing flows (`_foreign_var`), so the loan of `&t` did not reach `l`. A result of
that origin also missed what the other parameters hold of it: `fn(a : &String, h : Holder(a)) -> &(String, a)`.

## Fix

The name of an earlier parameter is one origin of the call, the same in every slot and in the result, as one
that `generic(o : Origin)` declares; what the named parameter holds is in it.

## Tests

`tests/origins/unsound/parameter-named-origin-*.yo`, each with a right twin.
