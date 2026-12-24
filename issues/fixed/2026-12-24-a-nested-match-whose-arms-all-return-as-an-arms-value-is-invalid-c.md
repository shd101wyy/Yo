# A nested `match` or `cond` whose arms all return, as the value of a `match` arm, is invalid C

**Severity:** S2 — a valid program passes `yo check` and is rejected by the C compiler; no wrong program is built when the two types differ.

**Fixed:** v0.2.94.

Filed 2026-12-24 by the `calls` lane of the YIR builder: the shape was in `lower_call` (`src/evaluator/yir-build/calls.yo`),
whose test file then did not compile. The lane rewrote its code around it.

## Reproducer

```yo
{ String } :: import("std/string");
{ println } :: import("std/fmt");
pick :: (fn(a : Option(i32), b : Option(i32)) -> Result(String, String))({
  v := match(
    a,
    .Some(x) => x,
    .None => match(
      b,
      .Some(_) => return(.Ok(String.from("b"))),
      .None => return(.Err(String.from("neither")))
    )
  );
  .Ok(`${v}`)
});
main :: (fn() -> unit)({
  println(match(pick(.Some(i32(1)), .None), .Ok(s) => s, .Err(e) => e));
  println(match(pick(.None, .Some(i32(2))), .Ok(s) => s, .Err(e) => e));
  println(match(pick(.None, .None), .Ok(s) => s, .Err(e) => e));
});
export(main);
```

`yo check` accepts it. `yo compile … --cc clang` fails, with the v0.2.92 release and with a stage 1 of `7ebe1b4dbc`:

```
error: assigning to 'int32_t' (aka 'int') from incompatible type '__yo_t_9540690575027601769' (aka 'struct __yo_t_9540690575027601769_struct')
 3110 |     _file____tmp__temp_1324576180988221420 = _file____tmp__temp_25929816705362241360;
```

Expected output: `1`, `b`, `neither`.

Which programs, seen on a compiler without the fix with an outer construct whose other arm is an `i32`, in a function and in a
task (after a suspension, with one in the arm, with one in the inner test), the value bound or passed as an argument:

| inner construct, the arm's value | every exit of it is | C |
| --- | --- | --- |
| `match`, `cond`, `if`, two levels of them | `return`, or `return` and `break` | rejected |
| the same | `break`, `continue` or a panic, or `return` and a panic | accepted |
| a bare `return(...)`, or a block around any of the above | any | accepted |

The outer construct (`match` over an enum, over an integer, over a nullable reference; `cond`; `if`) makes no difference. As the
tail of a function the two types are the same, and the C is accepted.

## Cause

Seen in the emitted C: the inner construct has a temporary of the FUNCTION's result type (`Result(String, String)`), and after
it the outer arm stores that temporary in the outer `match`'s own (`i32`). For an inner `match` the store stands after
`__yo_abort();  // unreachable: every arm of this match diverges`, so it never runs, but C still types it.

`generate_match_expression` (`src/codegen/exprs/match.yo`) knows that the inner construct
diverges (`has_any_control_flow(ei.control_flow())`, where it emits the trap) and still returns the name of the temporary as
the construct's code, so the enclosing arm sees a value to store. An arm whose value always exits has none. `generate_cond_expression` does the same.

The arms of `match` and of `cond` store no value whose evaluation always leaves the arm (`always_leaves_block`,
`src/codegen/functions/context.yo`), the test the emitter already made for a statement of a block. `break` and `continue` were
accepted because the evaluator types a construct that only leaves a loop as `()`, and a panic because it types as `never`.

Tests: `tests/diverging-arm-value.test.yo`, `tests/async/diverging-arm-value.test.yo`; neither compiles without the fix.
