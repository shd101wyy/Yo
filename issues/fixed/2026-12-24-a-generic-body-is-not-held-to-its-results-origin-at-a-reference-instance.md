# A generic body is not held to its result's origin at a reference instance

**Severity:** S1 — `yo check` accepts a program whose returned holder points into a scope that has ended.

**Status:** Fixed in v0.2.96: the loan-facts pass decides (`plans/backlog/LOAN_FACTS_PASS.md` §8.5, item 2) and refuses it. Tests: `tests/origins/facts/review/generic-result-origin-at-a-reference-instance.yo` (E0923).

**Found:** 2026-12-24, by lane `deref-store-root`.

## Reproducer

`issues/repros/2026-12-24-a-generic-body-is-not-held-to-its-results-origin-at-a-reference-instance.yo`:

```yo
{ println } :: import("std/fmt");
Foo :: struct(n : i32);
other :: (fn(generic(T : Type), x : &T, y : &T) -> Option(&(T, x)))(.Some(y));
main :: (fn() -> unit)({
  a := Foo(n : i32(1));
  ra := &a;
  w := {
    rb := &a;
    other(&ra, &rb)
  };
  match(w, .Some(r) => println(`${r.*.*.n}`), .None => ());
});
export(main);
```

`other` declares a result over `x` and returns `y`. With `a` and `a` as the arguments (`T := Foo`) the body is E0923: "whose origin does not name `y`". With `&ra, &rb` (`T := &Foo`) `yo check` exits 0, and the caller, which reads the declaration, does not tie the result to `rb`. Compiled with `--sanitize address --optimize 0 --cc clang` and run:

```text
ERROR: AddressSanitizer: stack-use-after-scope on address 0x7bffb36ff050 at pc 0x5555556cca85 bp 0x7bfff3ffec70 sp 0x7bfff3ffec68
READ of size 8 at 0x7bffb36ff050 thread T1
```

## Root cause

`return_check` (`src/evaluator/utils.yo`) takes the names of a composite result from the type of the body being evaluated (`fn_result_composite_origin_names`), which is the instance's type. At `T := &Foo` the instance's result is `Option(&(&Foo, x))`, whose inner reference elides its origin, and a type that elides one answers "names nothing", so the check is skipped.

## Fix

Where the instance names nothing and the definition does, read the definition's signature. A fix of this shape was written on `v0294/two-type-parameters`, which did not merge. Test: the reproducer as a row of `tests/origins/unsound/` (E0923), with an accepted twin.
