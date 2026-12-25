# A function cannot return a reference to a refined type

**Severity:** S2 — a correct program is rejected, and no spelling of the body is accepted.

**Status:** FIXED (v0.2.95). Test: `tests/refined-types.test.yo`, "a function returns a reference to a refined type".

## Reproducer

```yo
R :: refine(i32, logic((fn(x : i32) -> bool)(x > i32(0))));
id :: (fn(p : &R) -> &R)(p);
main :: (fn() -> unit)({});
export(main);
```

`yo check`, v0.2.93:

```
error: This function returns `&refine(i32, @27000000)`, a projection: its result is a reference: a place of type `refine(i32, @27000000)` written `&place`, or a reference binding (`x` for `x : &refine(i32, @27000000)`), and this body has type `*(i32)`.
```

`&p.*` gives the same error.

## Cause

A parameter `p : &R` is bound with the type `&i32` (`src/env.yo`: a binding erases the refinement of its type and of the type it refers to). The body of a function that returns a reference is compared as an address, `*(i32)` with `*(R)`. The comparison erases the outermost refinement only, and here it stands under the pointer.

## Fix

`projection_body_fits` (`src/evaluator/utils.yo`) also accepts the address of the plain type. That is the rule a value result already has: a body of type `i32` fits `-> R`. The three places that judge such a body use it: a concrete function, an instance of a generic one and a function value.
