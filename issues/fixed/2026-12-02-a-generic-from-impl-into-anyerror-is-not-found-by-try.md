# A generic `From(E)` impl into `AnyError` is not found by `try`, and E0935 renders `AnyError` as `Box(Dyn(Display, , Clone))`

**Status: FIXED** — does not reproduce in the code of v0.2.95 (re-checked 2026-12-27); fixed in v0.2.94 or earlier. Test: `tests/s2-triage.test.yo`.

**Severity:** S2 — a valid program with a generic `From` impl is rejected (E0935), with a diagnostic that misprints the type; a concrete impl per error type works around it.

- Filed: 2026-12-02 by lane v84-e3 (ERRORS_AS_VALUES E-3), while giving std's error enums a way into `AnyError`. Reproduced with a stage 1 of develop `4aed994b4` plus E-2's tool (v0.2.82 + `try`).
- Status when filed: open. E-3 writes one concrete `impl(AnyError, From(X)(...))` per std error enum it returns (`IoError`, `NetError`, `CryptoError`, `EncodingError`, `JsonError`, `UrlError`, …); a fix lets one blanket impl in `std/error.yo` replace them.

## Reproducer

```yo
{ Error, AnyError } :: import("std/error");
{ String } :: import("std/string");
{ println } :: import("std/fmt");
impl(generic(E : Type), where(E <: Error, E <: Clone), AnyError, From(E)(from : (e -> dyn(Box.new(e)))));
s :: (fn(n : i32) -> Result(i32, String))(cond((n < i32(0)) => .Err(`neg`), true => .Ok(n)));
h :: (fn(n : i32) -> Result(i32, AnyError))({
  v := try(s(n));
  .Ok(v + i32(1))
});
main :: (fn() -> unit)({
  match(h(i32(-1)), .Ok(v) => println(`ok ${v}`), .Err(e) => println(`err ${e.*.to_string()}`));
});
export(main);
```

```text
error[E0935]: `try` returns this `.Err` from a body whose error type is `Box(Dyn(Display, , Clone))`, but the operand's error is a `String` and `Box(Dyn(Display, , Clone))` does not implement `From(String)`. Implement it, `impl(Box(Dyn(Display, , Clone)), From(String)(from : (e -> …)))`, or convert at the call: `try(x.map_err(e => …))`.
  --> tmp/fixme.yo:7:8
```

`String` implements `Error` (`std/error.yo`) and `Clone`, so the generic impl covers it. The same program with the concrete `impl(AnyError, From(String)(from : (e -> dyn(Box.new(e)))));` compiles and prints `err neg`.

## Cause

Not yet traced. Two observations:

1. `try`'s conversion is `__yo_try_from`, whose `where(D <: From(S))` is checked through `type_implements_trait_bool` (`src/evaluator/builtins/try.yo`). The concrete impl is found and the generic one is not, so the lookup for a trait whose argument is a type parameter (`From(E)`) on a concrete target (`AnyError`) does not unify `E` with the source type. The same impl written with the target spelled `Box(Dyn(Error, Clone))` fails the same way.
2. The diagnostic renders `AnyError` (`Box(Dyn(Error, Clone))`) as `Box(Dyn(Display, , Clone))`: `Error`'s position prints its supertrait and an empty entry.

## Fix direction

Find where impl lookup handles `impl(generic(...), Target, Trait(Param))` and match the trait argument against the queried one; fix the `Dyn` renderer's trait list. A test in `tests/try.test.yo` with the reproducer's blanket impl (it fails today) goes with the fix.

## Re-check, 2026-12-27

The program in today's syntax. It prints `err neg`: `std/error` now has the blanket `From` impl and `try` finds it.

```yo
{ Error, AnyError } :: import("std/error");
{ String } :: import("std/string");
{ println } :: import("std/fmt");
s :: (fn(n : i32) -> Result(i32, String))(cond((n < i32(0)) => .Err(`neg`), true => .Ok(n)));
h :: (fn(n : i32) -> Result(i32, AnyError))({
  v := try(s(n));
  .Ok(v + i32(1))
});
main :: (fn() -> unit)({
  match(h(i32(-1)), .Ok(v) => println(`ok ${v}`), .Err(e) => println(`err ${e.*.to_string()}`));
});
export(main);
```
