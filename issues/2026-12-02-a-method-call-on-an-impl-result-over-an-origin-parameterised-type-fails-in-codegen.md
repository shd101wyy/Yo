# A method call on an `Impl(Trait)` result over an origin-parameterised type fails in codegen

**Severity:** S2 — a valid program passes `yo check` and is refused by `yo compile` with an internal compiler error
(E1301); no wrong code is emitted.

Filed 2026-12-02 by lane v83-coro-s1 (GitHub #2215), seen while running the audit's `probe2` under ASan: the
program checks clean, and its compile stops in codegen. Reproduced with the v0.2.82 seed and with a stage 1 of this
lane's branch (develop `1feca2a50` plus #2215's fixes), so it predates that work.

## Reproducer

`tmp/fixme.yo`:

```yo
{ println } :: import("std/fmt");
Get :: trait(get : (fn(self : &Self) -> i64));
Config :: struct(scale : i64);
Scaler :: (fn(comptime(p) : Origin) -> comptime(Type))(struct(cfg : &(Config, p)));
impl(generic(p : Origin), Scaler(p), Get(get : (fn(self : &Self) -> i64)(self.cfg.scale)));
make :: (fn(generic(p : Origin), cfg : &(Config, p)) -> Impl(Get))(Scaler(p)(cfg : cfg));
main :: (fn() -> unit)({
  cfg := Config(scale : i64(3));
  c := make(&cfg);
  println(`scale ${c.get()}`);
});
export(main);
```

## The verbatim error

`yo check tmp/fixme.yo` says `evaluator OK`. `yo compile tmp/fixme.yo --skip-c-compiler`:

```text
error[E1301]: internal compiler error: Failed to transpile part of main's body — the emitted C for "__yo_user_main" contains an untranspiled expression, so the program would run without it
```

With `YO_DEBUG_SWALLOW=1` the marker is the method call:

```text
[ftt-marker] __yo_user_main:     yo_id_6805110048837405961000000(// Failed to transpile (c.get)(), (&(__yo_tpl_221248)));
```

## Root cause (localised, not yet fixed)

`generate_other_function_call` (`src/codegen/exprs/generation.yo`, the call/method/trait dispatcher) returns `.None`
for `c.get()` when `c`'s type is the `Impl(Get)` a function returns and the hidden type is an instance of a type
constructor over an origin (`Scaler(p)`, at the call `Scaler(origin(cfg))`). Narrowing:

- the same program with `Scaler :: struct(scale : i64)` (no origin parameter) compiles and runs;
- `make` returning `Scaler(p)` instead of `Impl(Get)` compiles;
- passing the value to `drive :: (fn(c : &mut Impl(Get)) -> unit)` and calling `c.get()` there compiles;
- the trait's argument does not matter (`Resume(&World)` and `Resume(World)` both fail).

So the method resolution codegen does for an `Impl(...)` local whose hidden type carries an origin argument finds no
callee; the evaluator's own resolution (which `yo check` runs) succeeds. Where the two diverge (an impl lookup keyed
on the instance with its origin argument, against the impl registered over `p`) is the next step.

## Test

None yet: when fixed, the reproducer goes into `tests/` as a compiled test, and
`tests/origins/unsound/o7b-borrowing-impl-param-pos.yo` can take back the audit's returned-`Impl` form.
