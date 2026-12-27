# A field that elides its origin is taken for the argument of its type

**Severity:** S3: the loans pass refuses a right program (E0923, rule N4). The tree checker accepts it, so nothing a user
runs is refused before B4.

Found on 2026-12-26 by lane loans-solve, reading the second entry of `unsound/instance-field-own-elided` on a8a5ce41d6.

## Reproducer

```yo
{ println } :: import("std/fmt");
{ ArrayList } :: import("std/collections/array-list");
H :: (fn(comptime(T) : Type) -> comptime(Type))(struct(v : T, r : &ArrayList(i32)));
main :: (fn() -> unit)({
  n := ArrayList(i32).new();
  m := ArrayList(i32).new();
  w := H(&(ArrayList(i32), n))(v : &n, r : &m);
  println(w.r.len() + w.v.len());
});
export(main);
```

Under `YO_BORROW_FACTS=1 YO_YIR=survey`, `yo check` prints `checker=ACCEPT pass=E0923@…:7:8:N4`. With `r : &i32` in the
definition, or with `H(i32)`, the pass accepts the program.

## Root cause

`r` elides its origin, and its type is the one that `T` stands for here. The walk from a type to its positions
(`src/evaluator/loans/relate.yo`, `_link_of`) knows an argument's origin in a field by its mark, by its name or by the
shape of the type around it. `r` has no mark and no name, so its shape decides, and that is `T`'s: `w` has one position
for both fields, bound to `n`, and `&m` may not be there. An elided origin without a mark can also have come with the type
that replaced a type variable, so "no mark" does not say that the definition elides it.

## Fix

Fixed on 2026-12-27, without rule O2-d. A constructor marks every field that names one of its parameters with the origins of
the argument (`#a.k`, `t_origin_of_argument`). So when the marks of a type's application cover every origin of an argument,
an elided `&` with no mark whose shape is that argument's cannot have come with it: the definition wrote it, and it is the
field's own position. `_mark_told` and `_is_own_elision` (`src/evaluator/loans/relate.yo`) say so where a type is walked to
its positions and where two types are related.

A function that makes such a type from a type variable (`_make(v : T, r : &X) -> H(T)`) is accepted now: the position `r` is
its own there too, and a caller reads a position that a signature does not name as one that holds every reference
parameter.

Tests, in `tests/origins/facts/review/`: `own-elided-field-beside-its-argument-pos` (this program, accepted), and wrong ones
that stay refused: `own-elided-field-beside-its-argument-kept` and `own-elided-field-lent-mutably` (E0911),
`own-elided-field-in-a-generic-body` (its `main`, E0911), `own-elided-field-stored-by-a-function` (E0923) and
`own-elided-field-read-under-its-arguments-origin` (E0923; the tree checker accepts that function, and AddressSanitizer
reports a stack-use-after-scope).
