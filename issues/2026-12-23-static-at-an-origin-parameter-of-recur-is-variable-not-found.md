# `static` at an origin parameter of `recur` is "Variable not found"

**Severity:** S3: the call is refused with a message that does not say what is wrong. A type that holds itself over `static` is refused under its own name too (E0957), so no valid type is lost.

- Filed: 2026-12-23, while writing the rows of E0957. Status: open.

## Reproducer

`issues/repros/2026-12-23-static-at-an-origin-parameter-of-recur-is-variable-not-found.yo`:

```yo
{ println } :: import("std/fmt");
Nd :: (fn(comptime(p) : Origin, comptime(q) : Origin) -> comptime(Type))(struct(a : &(i32, p), b : &(i32, q), next : Option(Box(recur(p, static)))));
main :: (fn() -> unit)({
  x := i32(1);
  y := i32(2);
  n := Nd(x, y)(a : &x, b : &y, next : .None);
  println(&n.a.*);
});
export(main);
```

```
error[E0401]: Variable "static" not found.
```

The same call written `Nd(p, static)` is read as an origin, and is E0957.

## Root cause

An argument at an `Origin` parameter is evaluated by `evaluate_origin_argument`, which knows `static` (`src/evaluator/calls/helper.yo`). The arguments of `recur` reach the evaluator as plain expressions before their parameters are known. Where that happens was not looked into.
