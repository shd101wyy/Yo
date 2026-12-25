# `static` at an origin parameter of `recur` is "Variable not found"

**Severity:** S3: the call is refused with a message that does not say what is wrong. A type that holds itself over `static` is to be refused under its own name too, so no valid type is lost.

- Filed: 2026-12-23, while writing the rows of the fix of `issues/2026-12-23-a-recur-with-swapped-origin-arguments-is-read-as-the-type-itself.md`. Status: open; the same on develop 29e52ed805 (2026-12-25).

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

The same call written `Nd(p, static)` is read as an origin. It holds the type over another origin than its own, which that fix makes an error.

## Root cause

An argument at an `Origin` parameter is evaluated by `evaluate_origin_argument`, which knows `static` (`src/evaluator/calls/helper.yo`). The arguments of `recur` reach the evaluator as plain expressions before their parameters are known. Where that happens was not looked into.
