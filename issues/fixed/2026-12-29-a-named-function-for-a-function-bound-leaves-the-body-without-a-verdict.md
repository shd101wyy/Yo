# A named function given to a generic one leaves the caller without a verdict

**Severity:** S1

`xs.fold(i32(0), add)` with `add` a named function: `A` of `where(Self <: Iterator(Item := A))` has no type in the pass.

The body then has no verdict of the loan-facts pass, and the tree checker alone judges it, with the holes it had in
v0.2.95. The program below is accepted by both checkers and is a use after free (ASan: stack-use-after-scope); the same
statements in a body that has a verdict are refused (E0911). v0.2.95 accepts it too.

## Reproducer

`tests/origins/unsound/no-verdict-named-function-for-a-function-bound.yo` (the right program of the shape is `no-verdict-named-function-for-a-function-bound-pos.yo`),
`tests/origins/unsound/no-verdict-named-function-returning-impl-fn-for-a-bound.yo`

```yo
{ println } :: import("std/fmt");
{ ArrayList } :: import("std/collections/array-list");
MyRange :: struct(_cur : i32, _end : i32);
impl(
  MyRange,
  Iterator(
    Item : i32,
    next : (fn(self : &mut Self) -> Option(i32))(
      cond(
        (self._cur >= self._end) => .None,
        true => {
          v := self._cur;
          self._cur = (self._cur + i32(1));
          .Some(v)
        }
      )
    )
  )
);
add :: (fn(acc : i32, x : i32) -> i32)(acc + x);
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
  println(&MyRange(i32(1), i32(6)).fold(i32(0), add));
});
export(main);
```

`YO_YIR=survey yo check <file>` prints:

```text
[loan-facts] no verdict on <file>: s1: two types of different shapes: `A` and `i32` differ at `A` and `i32`
```

## Root cause

The call's type arguments say `A := i32` (printed by a probe build). `bind_by_name` (`src/evaluator/loans/relate.yo`) binds
only the variables that stand in a SLOT of the signature, and `A` stands in the `where` bounds alone; `_bind_as_named`
looks the variables of a bound up among those same slots. So the entry for `A` is dropped, and `_bound_call`
(`derive.yo`) relates an `A` that stands for nothing with the `i32` of `add`'s own parameter. `G` of
`mk : &Impl(Fn(x : i32) -> G)` is the same: it stands in the bound of the `Impl` alone. A closure literal is judged with
its parameter as an opaque `A`, so it does not meet the comparison.

The fix has to give `A` what `I` holds as well as its type: with the type alone, a named function that keeps its item
where a `static` one is wanted would be accepted.

## Fix (v0.2.97)

- `relate.yo`: the variables of a signature are those of its slots and those that only its bounds write
  (`_variables_of_signature`), so `A` and `G` have the type of the call. What flows into a variable that no slot has
  flows on to what it flows into (`_flow_through`), and the result of a function bound takes what the function was given.
- `derive.yo`: a variable that only a bound writes holds what the bounds say of it (`_hold_by_bounds`), so an item given
  to a function that keeps it is lent as long as the function keeps it.

The rows `item-given-to-a-function-that-keeps-it-static`, `item-stored-through-two-bounds` and
`fold-with-a-named-function-keeps-an-item` hold the second part; each has its `-pos` program. A named function that wants
a `static` item (`for-each-with-a-static-function-pos`) is accepted by the pass and refused by the tree checker (E0923),
which `tests/origins/BOTH-REFUSE.tsv` says.
