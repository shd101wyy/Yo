# YIR lowers a construction with an unknown part to a constant

**Severity:** S3 — internal: YIR is off by default (`YO_YIR`), and no backend reads it yet. A printer would have lost the code of the part.

**Status:** fixed with the constant data of YIR (`v0295/const-data`).

## Reproducer

```yo
{ String } :: import("std/string");
P :: struct(s : String, n : usize);
_parse :: (fn(n : usize) -> Result(P, i32))(.Ok(P(s : String.from("a"), n : n)));
try_it :: (fn(n : usize) -> Option(P))({
  Option(P).Some(match(_parse(n), .Ok(v) => v, .Err(_err) => return(Option(P).None)))
});
```

The body of `try_it` was the constant `.Some(<unknown: P>)`: the `match` and its `return` were gone. Nothing reported it until the validator asked every constant for its data:

```
[yir] fault V1: body f2.yo:4:40#183059: constant 0 (.Some(<unknown: P>)) of type Option(P) has no data at the body
```

Three functions of the compiler have this shape: `_try_parse_expression` (src/parser.yo), and one each in src/lsp/diagnostics.yo and src/cli.yo.

## Cause

`node_is_constant` (`src/evaluator/yir-build/build.yo`) asked whether the value of the node is unknown, not whether a part of it is. A construction with run-time arguments has a known shell with an unknown payload, and its record of those arguments tells it from a constant. A block has the value of its last expression, and where the two are different nodes the block's own record has no arguments: the block was the constant (read in `src/evaluator/exprs/begin.yo`, not traced). It takes a call in the payload (`match(_parse(n), …)`), or a statement before the construction; with a parameter in place of the call the body is lowered correctly.

## Fix

A value with an unknown part (`value_contains_unknown`) is no constant, so the block is lowered as a block and its construction as one.

Tests: `tests/yir/dump/roots/const-data.yo` (`first`) and `tests/yir/dump/roots/object-instances.yo`.
