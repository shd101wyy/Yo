# A run-time value written for a value binder is refused inside the callee, with a wrong reason

**Severity:** S3 (a wrong program, refused with an error that does not say why)

**Found:** 2026-12-31, next to
[the bodies without a verdict](fixed/2026-12-31-the-loan-pass-has-no-verdict-on-three-kinds-of-right-bodies.md).

## Reproducer

```yo
{ println } :: import("std/fmt");
up :: (fn(generic(N : usize), acc : usize) -> usize)((N + acc));
main :: (fn() -> unit)({
  (n : usize) = usize(4);
  println(&up(generic(n), usize(5)));
});
export(main);
```

```text
error[E0610]: No matching call found for operator "+" with receiver type "Type"
 2 | up :: (fn(generic(N : usize), acc : usize) -> usize)((N + acc));
   |                                                         ^
note: in `up`, instantiated here
```

## Cause

`evaluate_written_type_args` (`src/evaluator/calls/helper.yo`) keeps a written argument only when it has a value, and
drops `n`, which has none, without a word. `N` is then a binder that nothing fixed, a type variable.

## Wanted

An error at `n`: a value binder takes a value known at compile time.
