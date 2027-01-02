# A bare `yield` of a reference at an open type parameter is an internal compiler error

**Severity:** S3: a program ends in E1301, and the same shape with a call is E0926 with two ways to write it.

**Fixed:** v0.2.100, with `tests/coroutines.test.yo`.

```yo ignore
same :: (fn(generic(T : Type), x : T) -> T)(x);
c := coro((first : &String) => {
  k := same(yield(i32(1)));
});
```

```text
error[E1301]: internal compiler error: the borrow checker has no verdict on `mk.coro` (refused: V4, s3: operand 0 has type String, and the parameter has type (&String))
```

v0.2.99 accepts it.

## Root cause

At a by-value parameter typed by an open type parameter, the call marks its argument (`binder_read_mark`), and a reference that is read there is the reference. For a call's result that is no answer: it is E0926 (`reject_ambiguous_reference`), since the argument could be the reference or a copy. A call lost the mark by accident, when its own arguments were evaluated. A `yield` kept it, so it was typed `&String` and the question was never asked, while the lowering gave the place that the `yield` refers to.

## Fix

`_projection_result_as_reference` (`src/evaluator/exprs/dispatch.yo`) does not take the mark for a `yield`, and the call asks. At a `&str` resume type the answer is E0619, as for `same(s.as_str())`.
