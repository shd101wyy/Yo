# A default written for an associated type or a constant of a trait is accepted and ignored

**Severity:** S3 — A wrong diagnostic on a form the trait accepts; nothing wrong is compiled.

**Status:** FIXED in v0.2.99. Found 2026-12-30 with the released v0.2.97, in an audit of every use of `::` and `:=`; the code at the sites named is the same at `253790f0e2`.

**Program:**

```yo
{ println } :: import("std/fmt");
Tr :: trait((Item : Type) ?= i32, get : (fn(self : &Self) -> i32));
P :: struct(a : i32);
impl(P, Tr(get : (fn(self : &Self) -> i32)(self.a)));
main :: (fn() -> unit)({
  p := P(a : i32(3));
  println(`${p.get()}`);
});
export(main);
```

**Output:**

```text
error[E0602]: Type "P" does not implement required trait "Tr": member "Item" is not provided and has no default
```

The same for the untyped `Item ?= i32` (a form the trait accepts and a struct refuses, "Expected label for struct
field"), and for `(LIMIT : usize) ?= usize(3)`, where the impl is accepted and `Self.LIMIT` is E0406.

**Expected:** the default is used (`P.Item` is `i32`, `P.LIMIT` is 3), or the trait refuses the default where it is
written.

**Cause, as far as known:** in `src/evaluator/types/trait.yo` (about `:1540`–`:1550`) a default is registered
with `register_trait_default`, but only a default of function type is pushed to the lists the impl's completeness
check and the member lookup use (`if(field_result.has_default && is_function_type(&field_result.ty), …)`).

**Planned repair:** use the default, or refuse it where it is written. Using it is what `?=` says; refusing it is the smaller change.

## Repair

A constant's default is used, by a concrete and by a generic impl. The default of an associated type is refused where
it is written (E0646): the types of the members beside it are written over it, so each impl gives its own. So is a
default without a type (`Item ?= i32`), as in a struct, and a constant's default that names `Self`, which would be
evaluated once for every type.

Test: `tests/trait-member-forms.test.yo`.
