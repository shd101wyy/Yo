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

## Fix direction

Rule O2-d (a type definition names every origin it holds) refuses `H` where it is written; it lands with B4
(`tests/origins/facts/README.md`, the entry conditions of O2-d). Until then the row of `instance-field-own-elided` in
`DISAGREEMENTS.tsv` names this entry.
