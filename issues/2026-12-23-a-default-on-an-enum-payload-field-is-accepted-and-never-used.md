# A default on an enum payload field is accepted and never used

**Severity:** S3: `?=` on a payload field is accepted, and the call that relies on it says that there is no default.

Found 2026-12-23 by lane v93-self-in-field-default.

## Reproducer

```yo
{ println } :: import("std/fmt");
E :: enum(A(x : u64, (n : usize) ?= usize(3)), B);
main :: (fn() -> unit)({
  e := E.A(x : u64(1));
  println(match(&e, .A(_, n) => n.*, .B => usize(0)));
});
export(main);
```

```
error[E0603]: Missing field "n" in the call to (E.A): the field has no default value.
```

With `n` given the program prints the given value.

## Root cause

`evaluate_type_field` (`src/evaluator/types/field.yo`) evaluates the default of a payload field too, and the enum's
variant keeps only the field's label and type. The variant call (`src/evaluator/calls/function.yo`) builds its field
list from those. A tuple and a union refuse a default at the declaration. Either the variant keeps it, or the enum
refuses it as they do.
