# A `cond` or `match` whose arms are string literals, compared with `==` to a string literal, is an internal compiler error

**Severity:** S1 — a compiler ICE (E1301) on a valid program: `yo check` accepts it and `yo compile` stops with "Failed to transpile part of main's body".

Found 2026-12-11 by the v0.2.88 lane `rf1a` (EXTENSIBLE_DERIVE RF-1a): `Type.variant_name(&s) == "Seg"` lowers to
such a `match`, so `Type.variant_name` binds its `match` to a `&(str, static)` local first (see Workaround).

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

## Root cause (partial)

A `cond`/`match` whose arms are all string literals keeps the literals' type, `comptime_str`, when nothing
gives it a slot type: `(x : i32) = cond(…)` reports `Actual : comptime_str` at the first arm. With a
literal on the other side, `==` then has two `comptime_str` operands and resolves to the compile-time string
equality, which has no run-time lowering; the arm's value is not known at compile time, so codegen has no
expression to emit. A run-time `cond`/`match` should give its value the run-time type of its arms
(`&(str, static)`) when its scrutinee or condition is a run-time value.

## Workaround

Bind the value with its type first: `{ (k : &(str, static)) = match(&c, …); k } == "B"`.
`Type.variant_name` lowers that way (`_shape_form_code`, `src/evaluator/builtins/derive.yo`).
