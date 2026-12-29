# A lend of an unsized place in a tuple or a field has no verdict

**Severity:** S1

`(&v.*.*, usize(6))` and `P(v)(r : &v.*.*)` with `v : &ArrayList(i32)`: the lend is made in place in the aggregate.

The body then has no verdict of the loan-facts pass, and the tree checker alone judges it, with the holes it had in
v0.2.95. The program below is accepted by both checkers and is a use after free (ASan: stack-use-after-scope); the same
statements in a body that has a verdict are refused (E0911). v0.2.95 accepts it too.

## Reproducer

`tests/origins/unsound/no-verdict-lend-of-an-unsized-place-in-a-tuple.yo` (the right program of the shape is `no-verdict-lend-of-an-unsized-place-in-a-tuple-pos.yo`),
`tests/origins/unsound/no-verdict-lend-of-an-unsized-place-in-a-field.yo`

```yo
{ println } :: import("std/fmt");
{ ArrayList } :: import("std/collections/array-list");
_t :: (fn(v : &ArrayList(i32)) -> Tuple(&[i32], usize))({
  y_ := i32(1);
  mut(h_) := ArrayList(&i32).new();
  h_.push(&y_);
  {
    x_ := i32(7);
    mut(z_) := ArrayList(&i32).new();
    z_.push(&x_);
    h_.extend_from_slice(z_.as_slice());
  };
  println(&h_(usize(1)).*);
  (&v.*.*, usize(6))
});
main :: (fn() -> unit)({
  mut(v) := ArrayList(i32).new();
  v.push(i32(1));
  println(&_t(&v).1);
});
export(main);
```

`YO_YIR=survey yo check <file>` prints:

```text
[yir] unlowered .: at <file>:4:54
[loan-facts] no verdict on <file>: pass=skip:unlowered
```

## Root cause

The second `.*` is a call of `ArrayList`'s `Deref`, which the evaluator records as the node's rewrite. `lower` reads a node
through that record. `_named_place` (`src/evaluator/yir-build/aggregates.yo`), which finds the place that a component of an
aggregate lends, called `lower_path` with the written node instead; that has no step for `*` in an `ArrayList`, and the
body was counted `unlowered: .`. An `Option`'s payload and an owned `ArrayList` (`(&v.*, usize(6))`) were the same.

## Fix (v0.2.97)

`_named_place` reads the node as rewritten (`ast_rewritten_view`): a call of `deref` is no path, and is lowered as the
call it is.
