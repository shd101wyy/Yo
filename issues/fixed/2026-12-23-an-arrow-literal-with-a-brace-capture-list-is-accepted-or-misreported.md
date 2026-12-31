# A `->` literal with a capture list, `{ z }(x) -> x`, is accepted and its list ignored

**Severity:** S3 — an invalid spelling is accepted with no effect (nothing is captured), or gets a message that does not name the cause.

Found 2026-12-23 by lane `v93-lent-closure-captures`, on develop `26f8220839`.

**Status:** fixed 2026-12-30 (v0.2.99): all four are the intended error. Test: `tests/closure-capture-list.test.yo`.

## Reproducer

```yo
{ println } :: import("std/fmt");
call :: (fn(f : Impl(Fn(x : i32) -> i32), x : i32) -> i32)(f(x));
main :: (fn() -> unit)({
  z := i32(4);
  r := call({ z }(x) -> x, i32(1));
  println(&r);
});
export(main);
```

| Literal | Today |
| --- | --- |
| `{ z }(x) -> x` | accepted, prints 1; the list is dropped |
| `{ z }(x) -> (x + z)` | E0408, "A regular function (using ->) cannot capture outer runtime variables: z" |
| `{ z }() -> i32(3)` | "Anonymous function: expected 0 regular parameters, got 1" |
| `.{ z }() -> i32(3)` | the intended error: "A `->` function literal captures nothing, so it takes no capture list" |

The same four at a `&Impl(Fn(…))` slot, under `&(…)`.

## Cause

Read, not traced. `{ z }` before a parameter list is read as the closure's capture list (`ast_expr_is_capture_list_params`, `src/expr.yo`: a record literal as the callee) only when the arrow is `=>`; before `->` it stays a block. The rejection in `src/evaluator/values/anonymous-function.yo` ("takes no capture list") therefore sees only the record spelling `.{ z }`, which `tests/closure-capture-list.test.yo` pins.
