# `recur` in the closure of an `io.async` has no verdict

**Severity:** S1

The closure of an `io.async` that calls itself by `recur`.

The body then has no verdict of the loan-facts pass, and the tree checker alone judges it, with the holes it had in
v0.2.95. The program below is accepted by both checkers and is a use after free (ASan: stack-use-after-scope); the same
statements in a body that has a verdict are refused (E0911). v0.2.95 accepts it too.

## Reproducer

`tests/origins/unsound/no-verdict-recur-of-a-future.yo` (the right program of the shape is `no-verdict-recur-of-a-future-pos.yo`)

```yo
{ println } :: import("std/fmt");
{ ArrayList } :: import("std/collections/array-list");
(mut(g_left) : i32) = i32(1);
_l :: (fn(io : Io, n : i32) -> Impl(Future(i32)))(
  io.async((e : Io) => {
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
    cond(
      (g_left <= i32(0)) => n,
      true => {
        g_left = (g_left - i32(1));
        i32(1) + recur(e)
      }
    )
  })
);
main :: (fn(io : Io) -> unit)({
  println(&io.await(_l(io, i32(3))));
});
export(main);
```

`YO_YIR=survey yo check <file>` prints:

```text
[yir] unlowered recur of a future or a generator: body <file>:5:24
[loan-facts] no verdict on <file>: pass=skip:unlowered
```

## Root cause

`_call_own_closure` (`src/evaluator/yir-build/calls.yo`) lowers `recur` in the body of a closure alone. The body of a future
gives up on it by name: LOWERED_IR has no form for a plain call of a body that is a future's. The evaluator allows the call
only where the body never suspends (`reject_recur_of_suspending_body`).

## Fix (v0.2.97)

It has one: a body that never suspends is a function, and its `recur` is the call of a closure whose record the body is lent, as in
any other closure (`Callee.Closure`). `_call_own_closure` lowers it so for the body of a future too. A body that suspends never comes there,
and a literal with a capture list, whose body owns the record, is refused (E0913).
