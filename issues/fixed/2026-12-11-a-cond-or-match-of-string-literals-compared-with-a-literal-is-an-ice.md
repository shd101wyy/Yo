# A `cond` or `match` whose arms are string literals, compared with `==` to a string literal, is an internal compiler error

**Severity:** S1 — a compiler ICE (E1301) on a valid program: `yo check` accepts it and `yo compile` stops with "Failed to transpile part of main's body".

Found 2026-12-11 by the v0.2.88 lane `rf1a` (EXTENSIBLE_DERIVE RF-1a): `Type.variant_name(&s) == "Seg"` lowers to
such a `match`, so `Type.variant_name` bound its `match` to a `&(str, static)` local first to work around it.

## Reproducer

`tmp/fixme.yo`:

```yo
Color :: enum(Red, Blue);
main :: (fn() -> unit)({
  c := Color.Blue;
  b := (match(&c, .Red => "R", .Blue => "B") == "B");
});
export(main);
```

`yo compile tmp/fixme.yo --skip-c-compiler` (yo 0.2.86, and a develop-built binary at `0b5130276`):

```text
error[E1301]: internal compiler error: Failed to transpile part of main's body — the emitted C for "__yo_user_main" contains an untranspiled expression, so the program would run without it
```

With `YO_DEBUG_SWALLOW=1` the marker reads
`bool _file____home_temp_… = // Failed to transpile match(&c, .Red => "R", .Blue => "B") == "B";`.
`yo check` reports nothing. The same happens with `cond((n == i32(1)) => "R", true => "B") == "B"`.

These compile and run:

- `s := match(&c, …); b := (s == "B");` (the binding gives the value its runtime type);
- `match(&c, …) == s` with `s` a `&(str, static)` local.

The same holds for every literal type: `match(&c, .Red => 1, .Blue => 2) == 2`,
`cond(…) + 2` over integer arms, `cond((n == i32(1)) => 1.5, true => 2.5) == 2.5`, and a `match` on a
known scrutinee whose arm hangs on a run-time guard (`match(i32(1), (k && (k == n)) => "a", _ => "b") == "b"`)
stop with the same E1301.

## Root cause

A `cond`/`match` whose arms are all literals joins at the literals' type, `comptime_int`,
`comptime_float` or `comptime_str`, and kept that type when its condition or scrutinee is known only at
run time (value `None`, or a run-time-only `UnknownVal`; for a `match` on a known scrutinee whose
arm hangs on a run-time guard, a compile-time placeholder `UnknownVal`, which is wrong as well). A value of a compile-time-only type is
compile-time by construction everywhere else in the evaluator: `runtime_value_for_comptime_param`
(`src/evaluator/calls/helper.yo`) lets any value of such a type fill a `comptime(x)` parameter, and an
operator dispatches on its left operand's type. So `==` on the `comptime_str` result resolved to
`ComptimeEq(comptime_str)`, whose `comptime(lhs)`/`comptime(rhs)` parameters accepted the run-time
`match`; the call has no run-time lowering and its value was never known, so codegen had nothing to emit.
A binding (`s := match(…)`) worked because the binding gives the value its run-time type.

## Fix

A `cond` or `match` decided at run time gives its value the literals' run-time type, the type a binding
would give it (`convert_comptime_type_to_runtime_type`: `i32`, `f64`, `&(str, static)`), when no
concrete expected type applies (`src/evaluator/exprs/cond.yo` `evaluate_cond`,
`src/evaluator/exprs/match.yo` the join's result type), and a `match` whose arm hangs on a run-time
guard is a run-time value (a run-time-only `UnknownVal`) like one on a run-time scrutinee. An expected type still wins, so
`x == cond(…)` with `x : u8` and `(y : u8) = cond(…)` keep typing the arms at `u8`. A CTFE-capability
analysis keeps the comptime type (it binds parameters to placeholders whose run-time-ness means nothing).

Regression test: `tests/type-soundness.test.yo`, "soundness: a run-time cond or match of literals has a
run-time type" (string, integer and float arms; `match` and `cond`; literal on either side).
