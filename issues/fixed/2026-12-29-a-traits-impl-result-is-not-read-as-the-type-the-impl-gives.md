# An `Impl(...)` that a trait's member returns is not read as the type the impl gives

**Severity:** S1

A call of a trait's member that returns `Impl(Iterator(...))` from a `gen`, through a bound or on the type itself.

The body then had no verdict of the loan-facts pass, and the tree checker alone judged it, with the holes it had in
v0.2.95. The program below was accepted by both checkers and is a use after free (ASan: stack-use-after-scope); the same
statements in a body that has a verdict are refused (E0911). v0.2.95 accepts it too.

## Reproducer

`tests/origins/unsound/no-verdict-gen-of-a-member-of-a-trait.yo` (the right program of the shape is `no-verdict-gen-of-a-member-of-a-trait-pos.yo`),
`tests/origins/unsound/no-verdict-gen-of-a-member-through-a-bound.yo`

```yo
{ println } :: import("std/fmt");
{ ArrayList } :: import("std/collections/array-list");
Source :: trait(above : (fn(self : &Self, lo : i32) -> Impl(Iterator(Item := i32))));
Plain :: struct(a : i32);
impl(
  Plain,
  Source(
    above : (
      (self, lo) -> gen({ lo }() => {
        yield(lo + i32(1));
        yield(lo + i32(2));
      })
    )
  )
);
main :: (fn() -> unit)({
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
  c := Plain(a : i32(1));
  mut(g) := c.above(i32(1));
  println(&g.next().unwrap());
});
export(main);
```

`YO_YIR=survey yo check <file>` prints:

```text
[loan-facts] no verdict on <file>: s2: two types of different shapes: `Impl(Iterator)` and `gen@root:/…` differ at `Impl(Iterator)` and `gen@root:/…`
```

## Root cause

The call has two signatures: the trait's, whose result is an `Impl(...)` that hides an unknown type, and the call's own, whose
result is the frame of the impl's `gen`. The pass reads the first, and the local that takes the result has the second's type.
`_rule_of` (`src/evaluator/loans/relate.yo`) lets an `Impl(...)` go where a type is wanted only when it knows the type behind
it (`Reveal`), and nothing gave it the one that the call's own signature says.

`tests/closure.test.yo:719` (`_nim_use`) is the same with a closure: `mk(v)` with `mk : &Impl(Fn(x : i32) -> Impl(Fn() ->
i32))` in the instance for a function whose result is known.

## Fix (v0.2.97)

The signature that a trait, a bound or a definition writes gets what its `Impl(...)` result hides from the call's own
signature (`_opened_at`), for a member of a trait, for a closure's bound and for a function value.
