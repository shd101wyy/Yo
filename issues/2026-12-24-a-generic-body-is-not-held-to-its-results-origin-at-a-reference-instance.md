# A generic body is not held to its result's origin at a reference instance

**Severity:** S1 — `yo check` accepts a program whose returned holder points into a scope that has ended.

**Found:** 2026-12-24, by lane `deref-store-root`. develop `1bd49c6c1b` (with one origins commit of another lane on top) accepts it too.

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

`other` declares a result over `x` and returns `y`. With `a` and `a` as the arguments (`T := Foo`) the body is E0923: "whose origin does not name `y`". With `&ra, &rb` (`T := &Foo`) nothing is reported, and the caller, which reads the declaration, does not tie the result to `rb`. A holder `W(T, p)` over `x : &(T, p)`, `y : &(T, q)` is the same.

## Root cause

`return_check` (`src/evaluator/utils.yo`) takes the names of a composite result from the type of the body being evaluated, `fn_result_composite_origin_names(func_type)`. That is the instance's type. At `T := &Foo` the instance's result is `Option(&(&Foo, x))`, whose inner reference elides its origin, and a type that elides one answers "names nothing", so the check is skipped.

## Fix

`_named_result_signature`: where the instance names nothing and the definition does (`body_definition_type`), the definition's signature is read. E0923 itself is unchanged. Written, with the rows `instance-hides-the-result-origin-in-an-option`, `-in-a-holder` and `-pos` (`tests/origins/unsound/`); not yet run by a binary.
