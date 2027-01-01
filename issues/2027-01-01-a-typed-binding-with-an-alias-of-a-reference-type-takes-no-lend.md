# A typed binding whose type is an alias of a reference takes no lend

**Severity:** S3 — `R :: &i32; (k : R) = &a;` is refused, while `(k : &i32) = &a` and a parameter `x : R` are accepted; the workaround is to write the type out.

Found 2027-01-01 by the docs sweep for v0.3.0 (the docs base 5cfecd1a64).

## Reproducer

```yo
{ println } :: import("std/fmt");

R :: &i32;
read :: (fn(x : R) -> i32)(x.*); // accepted

main :: (fn() -> unit)({
  a := i32(1);
  println(read(&a)); // accepted
  (k : R) = &a; // refused
  println(k);
});
export(main);
```

```text
error: `&a` lends a borrow: it is written as a call argument to a `&T` parameter, as a `match` scrutinee, as a tuple element, or as a local borrow (`y := &a`), and is not an expression of its own. Take a raw pointer with `addr_of(...)`.
```

## Cause

A local borrow with a type is known by the sigil in front of the written type. The type expression `R` has none, and its value, a reference type, is not asked.

## Tests to add

The program above, in `tests/impl-ref.test.yo` or beside the local borrows.
