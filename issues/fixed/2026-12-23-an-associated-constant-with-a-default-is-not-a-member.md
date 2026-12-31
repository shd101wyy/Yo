# An associated constant with a `?=` default is not a member of a type that takes the default

**Severity:** S3: the trait is accepted and the default never takes effect; reading the constant is a plain E0406.

Found 2026-12-23 by lane v92-default-instance-key, with the compiler of #2637.

## Reproducer

```yo
{ println } :: import("std/fmt");
T :: trait(tag : (fn(self : &Self) -> i32), N ?= usize(3));
A :: struct(a : u8);
impl(A, T(tag : (fn(self : &Self) -> i32)(i32(1))));
main :: (fn() -> unit)(println(`${A.N}`));
export(main);
```

```text
error[E0406]: No member "N" on the type A: it has no field, constant or method with that name.
```

`(N : usize) ?= usize(3)` does the same.

## Root cause

The `impl` materializes a default only for a member of function type (`d_provided`, `is_function_type(&d_ty)` in
`src/evaluator/values/impl.yo`). Either a constant's default is materialized too, or the trait refuses it where it is
written.

## Repair (v0.2.99)

The default of a constant is materialized like a function's: `(N : usize) ?= usize(3)` gives `A.N`. The untyped
`N ?= usize(3)` is E0646.

Test: `tests/trait-member-forms.test.yo`.
