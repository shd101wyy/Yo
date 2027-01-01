# A C signature accepts a `&T` parameter, and C receives the value

**Severity:** S2: for a C function that takes a pointer, an `extern` with `&T` compiles and passes an integer as the address; `c_include` is stopped by the header check.

- Filed: 2027-01-01, found by the docs sweep while checking the examples of `docs/en-US/FFI.md`.
- Status: open. Reproduced on the base of the v0.3.0 docs sweep (`5cfecd1a64`), both backends.

```yo
{ println } :: import("std/fmt");
{ abs } :: c_include("<stdlib.h>", abs : (fn(x : &i32) -> i32));
main :: (fn() -> unit)({
  n := i32(-3);
  println(`${unsafe(abs(&n))}`);
});
export(main);
```

It prints `3`: `&n` is passed by value, as a small `&T` is between Yo functions. Each of these is accepted as well:

- `c_include(…, abs : (fn(x : Option(&i32)) -> i32))`. In an `extern("c", …)` the same parameter is E0909, "a foreign function cannot honour a borrow, so FFI takes raw pointers".
- `extern("c", foo : (fn(x : i32) -> &i32))`, a result that is a reference.

`yo explain E0909` and `docs/en-US/FUNCTIONS.md` say that an `extern` signature takes no reference.

## Root cause

The `Escapable` check looks at the type of a parameter, and a `&` there is a mode of the slot and not part of its type. `c_include` does not run the check.

## Fix direction

Refuse `&T`, `&mut T` and a type that holds a reference in every C signature, parameter and result, in both forms, with E0909 and the spelling `*T`. `extern("Yo", …)` stays as it is.
