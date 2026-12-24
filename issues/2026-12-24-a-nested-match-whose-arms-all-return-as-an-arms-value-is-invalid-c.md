# A nested `match` or `cond` whose arms all return, as the value of a `match` arm, is invalid C

**Severity:** S2 — a valid program passes `yo check` and is rejected by the C compiler; no wrong program is built when the two types differ.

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

The same error comes when an arm of the inner `match` is a block that ends in `return(...)`, and when the inner construct is a
`cond` instead of a `match`. An outer construct other than `match` was not tried.

## Cause

Seen in the emitted C: the inner construct has a temporary of the FUNCTION's result type (`Result(String, String)`), and after
it the outer arm stores that temporary in the outer `match`'s own (`i32`). For an inner `match` the store stands after
`__yo_abort();  // unreachable: every arm of this match diverges`, so it never runs, but C still types it.

By reading, not verified with a fix: `generate_match_expression` (`src/codegen/exprs/match.yo`) knows that the inner construct
diverges (`has_any_control_flow(ei.control_flow())`, where it emits the trap) and still returns the name of the temporary as
the construct's code, so the enclosing arm sees a value to store. An arm whose value always exits has none.

## Fix

The arm's store is left out when the arm's value has a control flow that always exits. When it is fixed, the program above
goes to `tests/` as a language test (it fails to compile before the fix), with its `cond` form.

## Workaround

Test first and return in a statement of its own, then bind with a `match` that has one level.
