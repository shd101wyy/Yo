# `==` on a field typed by a type parameter is E0926 at a reference type

**Severity:** S2. A valid generic body is rejected at one instantiation, and the message asks for `x.v.*`, which is wrong at every other one. The workaround is a binding first: `y := x.v; y == b`.

Found 2026-12-23 by the tables of `VERDICTS-127` rule R. v0.2.92 and develop `8d0c1cf222` do the same.

## Reproducer

`issues/repros/2026-12-23-an-operator-on-a-field-typed-by-a-type-parameter-is-e0926-at-a-reference-type.yo`:

```yo
{ println } :: import("std/fmt");
H :: (fn(comptime(T) : Type) -> comptime(Type))(struct(v : T));
g :: (fn(generic(E : Type), a : E, b : E, where(E <: Eq(E))) -> bool)({
  x := H(E)(v : a);
  x.v == b
});
main :: (fn() -> unit)({
  a := i32(41);
  println(g(&a, &a));
  println(g(a, a));
});
export(main);
```

```text
error[E0926]: `x.v` is a reference (`&i32`): reading the value it refers to is spelled `x.v.*`
```

The same for a nested field, a tuple element, a `match` payload and `(&x.v)`. A parameter, a call result and an element `xs(i)` are right. `VERDICTS-127` rule R lets an operator's operands wait (§5): the operands go through the operator path and not the receiver's, so they are not read as `E` values. The rows are `eq-field`, `eq-nested`, `eq-tuple`, `eq-match` and `eq-expl` of the ruling's table.
