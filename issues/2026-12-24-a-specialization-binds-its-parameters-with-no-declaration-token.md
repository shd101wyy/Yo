# A specialization binds its parameters with no declaration token

**Severity:** S3 — a listing that prints where a parameter of a generic function's instance is declared prints
`1:1` of the module; no diagnostic of today reads that position, the YIR dump is the first reader.

**Status:** OPEN. Found 2026-12-24 by the `ir-spine` lane, whose dump prints each local's declaration.

## Reproducer

```yo
Pair :: struct(a : i32, b : i32);
pick :: (fn(generic(T : Type), t : &T, n : i32) -> i32)({
  n
});
use_pick :: (fn(p : &Pair) -> i32)({
  pick(p, i32(1))
});
```

`YO_YIR=dump yo check tmp/fixme.yo`, the instance `pick` with `T = Pair`:

```text
  _0 result   : i32    r0  tmp/fixme.yo:2:57
  _1 param  t : &Pair  r0  tmp/fixme.yo:1:1
  _2 param  n : i32    r0  tmp/fixme.yo:1:1
```

A function that is not generic prints `2:32` and `2:40` for the same two parameters.

## Root cause

A parameter is bound in three places. The definition-time binder (`_build_def_time_body_env`,
`src/evaluator/calls/function-type.yo`) hands `bind_parameter` the parameter's own token
(`_param_decl_token` over `_fn_literal_param_tokens`). The call-time binder of a function value (inside
`_evaluate_function_call_unanchored`, `src/evaluator/calls/function.yo`), which is the one a `generic(...)`
function's instance goes through, hands it `synthetic_token(&pname, &env.module_path().*)`: a token with the
parameter's name at line 1, column 1 of the module the call's environment names. So the `Variable` of an
instance's parameter names no declaration.

## Fix

The function value keeps its literal: the call-time binder reads `_fn_literal_param_tokens` of it once and
passes `_param_decl_token(...)` as the definition-time binder does. The test is a YIR dump golden of an
instance (`tests/yir/dump/`), which then holds the parameters' own lines.
