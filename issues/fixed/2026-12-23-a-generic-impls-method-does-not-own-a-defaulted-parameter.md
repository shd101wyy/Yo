# A method of a generic `impl` does not own a by-value parameter that took its default

**Status:** fixed (v0.2.93).
**Severity:** S1: a silent missing destructor. The default's value is never dropped.

Found 2026-12-23 by lane v93-self-in-default.

## Reproducer

```yo
{ println } :: import("std/fmt");
G :: (fn(comptime(U) : Type) -> comptime(Type))(struct(v : U));
P :: struct(b : usize);
impl(
  P,
  Drop(
    drop : (fn(self : &mut Self) -> unit)({
      println(`drop ${self.b}`);
    })
  )
);
impl(
  generic(U : Type),
  G(U),
  d : (fn(self : &Self, (n : P) ?= P(b : usize(4))) -> usize)({
    self;
    n.b
  })
);
main :: (fn() -> unit)({
  g := G(u64)(v : u64(1));
  println(`${g.d()}`);
});
export(main);
```

It prints `4`; `drop 4` before it is missing. With the argument written out, `g.d(P(b : usize(4)))`, both lines appear.

A body that moves the parameter (`m := n;`) did not compile:

```
error[E0901]: use of moved value: cannot copy `n`, whose type `P` is move-only, and it cannot be moved either: it is borrowed (a `&T` parameter or a `
```

The destructor ran how often, for a parameter that took its default (`c`) and one is right:

| Where | Before |
| --- | --- |
| a method of a generic `impl` | 0 |
| a trait's member as a generic `impl` writes it | 0 |
| a trait's default that a generic `impl` takes | 0 |
| a static member of a generic `impl` | 1 |
| a free generic function | 1 |
| a method, a static member and a trait's member of a plain `impl` | 1 |

The published v0.2.89 does the same.

## Root cause

`try_to_call_function_with_arguments` (`src/evaluator/calls/helper.yo`) binds a defaulted parameter with
`param_is_owning : false`, because a default moves nothing out of the caller. `bind_parameter` reads the same flag as
"this parameter is a borrow". A body that is evaluated against that binding, as a generic `impl`'s method is, then saw a
reference: no drop, and no move.

## Fix

The two questions are two parameters of `check_if_function_parameter_matches_argument`: a default still transfers
nothing, and the parameter owns the value it binds (`param_owns_default`).

Test: `tests/defaulted-parameter-ownership.test.yo`.
