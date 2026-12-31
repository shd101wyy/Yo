# A `Dyn` method with a `unit` parameter emits a `void` C parameter

**Severity:** S2 — a program that passes `yo check` fails in the C compiler.

**Status:** FIXED (v0.2.95). Test: `tests/unit-as-value-type.test.yo`, "a `Dyn` method and a `Dyn` closure take a unit".

## Reproducer

```yo
M :: trait(m : (fn(self : &Self, a : i32, u : unit) -> i32));
S :: struct(n : i32);
impl(S, M(m : ((self, a, u) -> (self.n + a))));
main :: (fn() -> unit)({
  s := S(n : i32(3));
  (d : &Dyn(M)) = dyn(&s);
  consume(d.m(i32(1), ()));
});
export(main);
```

`yo compile`, v0.2.93:

```
error: 'void' must be the first and only parameter if specified
   int32_t (*__yo_v_m)(void* self, int32_t __yo_v_a, void __yo_v_u); // Method pointer for m
error: expected expression
```

A closure behind `Dyn(Fn(a : i32, u : unit) -> i32)` fails the same way.

## Cause

C has no `void` parameter, so a function takes a `unit` as one placeholder byte (`get_storage_type_string`) and a call passes `0`. The vtable slot and the wrapper spelled the parameter's own C type instead (`dyn_slot_param_abi_string`, `src/codegen/utils/index.yo`), and the call through the slot left the argument empty: `m(d.data, 1, )`.

## Fix

The slot and the wrapper use the placeholder type, and the call passes `0`.
