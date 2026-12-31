# Two variants of an enum may have one discriminant, and a `match` takes one for the other

**Severity:** S1: a wrong result without a diagnostic, in safe code, where the `match` has a `_` arm.

- Filed and fixed: 2026-12-30 (v0.2.99). Found while the tag of an enum on the MSVC ABI was repaired. v0.2.97 has it.

## Reproducer

```yo
{ println } :: import("std/fmt");
E :: enum(A = 1, B = 0, C);
name :: (fn(e : E) -> i32)(match(e, .A => i32(1), _ => i32(2)));
main :: (fn() -> unit)({
  println(name(E.C));
});
export(main);
```

It printed 1: `C` has no value of its own, so it takes `B`'s plus one, which is `A`'s. With an arm for each variant the C
compiler refused the program (`duplicate case value`), and `yo check` said nothing.

A variant after one with the discriminant `i64.MAX`, and even the end of the enum there, stopped the compiler: `integer
addition overflow (at src/evaluator/types/enum.yo:543:35)`.

## Repair

`_discriminant_of_variant` (`src/evaluator/types/enum.yo`) gives a variant its discriminant and refuses one that another
variant has, as Rust does (E0081).

## Test

`tests/enum-wide-discriminant.test.yo`.
