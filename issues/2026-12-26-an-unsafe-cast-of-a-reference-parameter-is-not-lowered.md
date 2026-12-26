# `unsafe.cast(r, *X)` of a reference `r : &X` is not lowered, so its body has no verdict of the loans pass

**Severity:** S3 — the program checks and compiles; under `YO_YIR=survey` its body is counted `unlowered (call)`, and
the loans pass says `skip:unlowered` of it. No body of `std/` or `src/` has the shape (survey of 2026-12-26).

Found 2026-12-26 by lane `loans-solve` on `a8a5ce41d6`.

## Reproducer

```yo
X :: struct(n : i32);
to_ptr :: (fn(r : &X) -> *X)(unsafe(unsafe.cast(r, *X)));
main :: (fn() -> unit)({
  x := X(n : i32(1));
  _p := to_ptr(&x);
});
export(main);
```

`YO_BORROW_FACTS=1 YO_YIR=survey yo check tmp/fixme.yo --std-path ./std`:

```text
[yir] unlowered (call): body tmp/fixme.yo:2:43#182983 at tmp/fixme.yo:2:43
[loan-facts] tmp/fixme.yo:2:30#182984 instance=- checker=ACCEPT pass=skip:unlowered
```

A cast to `&(X, static)` is unlowered the same way. `unsafe.cast` of a raw pointer and of a `&Rc(T)` is lowered.

## Root cause

Not found. `unsafe.cast` is `__yo_as` by another name and reaches `_lower_as` (`src/evaluator/yir-build/builtins.yo`),
whose last step, `_convert`, counts a pair of types that `_cast_kind` has no row for. `_cast_kind` has a row for a
reference to a pointer and none for a reference to a reference.
