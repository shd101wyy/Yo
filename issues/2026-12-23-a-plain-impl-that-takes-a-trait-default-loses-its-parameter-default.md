# A parameter default of a trait's default is lost when a plain `impl` takes it

**Severity:** S3: a compile error at the call; writing the argument works.

Found 2026-12-23 by lane v93-self-in-default. The published v0.2.89 does the same.

## Reproducer

```yo
{ println } :: import("std/fmt");
S :: struct(k : u8);
Tr :: trait(
  (d : (fn(self : &Self, n : usize) -> usize)) ?= (fn(self : &Self, (n : usize) ?= usize(4)) -> usize)({
    self;
    n
  })
);
impl(S, Tr());
main :: (fn() -> unit)({
  s := S(k : u8(1));
  println(`${s.d()}`);
});
export(main);
```

```
error[E0603]: Argument count mismatch: expected 2 arguments, got 1
```

`s.d(usize(5))` works, and so does `s.d()` when a generic `impl` takes the default (`impl(generic(U : Type), G(U), Tr());`).
A default on the requirement itself is E1107.

## Cause

Not found yet. The defaults of a function are recorded under its id (`register_func_param_default_exprs`,
`src/evaluator/types/function.yo`); probably the copy that the plain `impl` makes of the trait's default has an id
without that record.
