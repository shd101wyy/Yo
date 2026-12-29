# Bodies that need no verdict are counted as bodies without one

**Severity:** S3

Three kinds of body are reported as `no verdict` though none of their code goes unjudged:

- the trial of a generic definition whose lowering stops before the walk knows that it is one (a closure typed over `T`, `N` of
  `generic(N : usize)` read as a value). Each instance has its verdict: the pass refuses the hole there;
- a body that is left out, `{ ... }` (`fault atom: the atom `...` names no variable`);
- the body of an instance made for an argument that the call is refused for (`apply_cb(i32(5))` with `f : &Impl(Fn(...))`, E0606).

## Reproducer

`tests/origins/unsound/no-verdict-closure-in-a-generic-body.yo` (the right program of the shape is `no-verdict-closure-in-a-generic-body-pos.yo`),
`tests/origins/unsound/no-verdict-recur-over-a-value-binder.yo`

```yo
{ println } :: import("std/fmt");
{ ArrayList } :: import("std/collections/array-list");
_g :: (fn(generic(T : Type), x : T, b : bool, where(T <: Copy)) -> Impl(Fn() -> T))({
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
  (f : Impl(Fn() -> T)) = ({ x }() => x);
  match(b, true => f, false => f)
});
main :: (fn() -> unit)({
  println(&_g(i32(7), true)());
});
export(main);
```

`YO_YIR=survey yo check <file>` prints:

```text
[yir] unlowered (variable of an enclosing body): body <file>:3:61
[loan-facts] no verdict on <file>: pass=skip:unlowered
```

## Root cause

`_lower_and_count` (`src/evaluator/yir-build/build.yo`) asks whether a body is a trial (`_trial_by_argument`, `_open_reason`) of
the BUILT body, and one that stops on the way is none. A count that is to be 0 has to leave these out by what they are, not by
their place.

## Fix (v0.2.97)

- What a generic definition's trial raises is swallowed by the evaluator, and the record of the tree checker's rejections knows
  such a body since v0.2.96 (`loan_errors_swallowed`). `_lower_and_count` asks it (`loan_body_is_swallowed`) for a body whose
  lowering stops: a trial is counted "skipped: abstract trial", as one whose lowering ends.
- A body that is left out is lowered: `...` is `()`, as the evaluator has it.
- The third kind is left as it is. The call is refused, so no program of that kind compiles, and its body has no verdict to
  miss. When a body without a verdict becomes an error of its own, that error must be raised only in a compile that has no other.
