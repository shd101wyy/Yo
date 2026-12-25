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

Behind a pointer or a reference the refinement is erased, as it is at a binding (`_compat_impl`, `src/types/compatibility.yo`; `issues/fixed/2026-12-25-a-refinement-inside-another-type-is-not-equal-to-itself.md`). So the address of a plain place fits, as a value of the plain type already fitted a result `-> R`.
