# `undefined` as the argument of a defaulted parameter is E0401 in a method call

**Severity:** S3: a misleading compile error. Writing the default's value works.

Found 2026-12-23 by lane v93-self-in-default. The published v0.2.89 does the same.

## Reproducer

```yo
{ println } :: import("std/fmt");
S :: struct(v : u64);
impl(
  S,
  d : (fn(self : &Self, (n : usize) ?= usize(3), (k : usize) ?= usize(1)) -> usize)({
    self;
    n + k
  })
);
main :: (fn() -> unit)({
  s := S(v : u64(1));
  println(`${s.d(undefined, usize(2))}`);
});
export(main);
```

```
error[E0401]: Variable "undefined" not found.
```

A static member takes the default there: with `d : (fn((n : usize) ?= usize(3), (k : usize) ?= usize(1)) -> usize)`,
`S.d(undefined, usize(2))` is 5.

## Root cause

Only the inline call path replaces an argument written `undefined` by the parameter's default
(`src/evaluator/calls/function.yo`, `ast_expr_is_atom_of(&arg_expr_eff, "undefined")`). The general path, which a method
call takes (`try_to_call_function_with_arguments`, `src/evaluator/calls/helper.yo`), evaluates it as a name.
