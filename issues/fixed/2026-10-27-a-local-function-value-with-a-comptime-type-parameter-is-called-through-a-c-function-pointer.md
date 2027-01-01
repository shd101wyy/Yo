# A local function value with a `comptime(V) : Type` parameter is called through a C function pointer

**Severity:** S2 — a valid program fails the C compile: a generic function that binds a local `fn(comptime(V) : Type, …)` value and calls it gets C code that passes the `Type` as a runtime argument (`// Unknown type: Type`) and names an undeclared function.

**Status:** open. Found 2026-10-27 while probing codegen's emittability guards for decision 43
step 1 (`vbd/d43-step1-reference-type`). The v0.2.70 seed, develop 476cfb700 and the branch emit
byte-identical C, so the bug predates the branch.

## Evidence

Reproducer: `issues/repros/2026-10-27-local-fn-value-with-comptime-type-param.yo`.

```
yo compile issues/repros/2026-10-27-local-fn-value-with-comptime-type-param.yo -o h.out
h.out.c:1980:25: error: use of undeclared identifier 'yo_id_2761206107488437310000002'
h.out.c:1983:3: error: expected parameter declarator
```

The call site is lowered as an indirect call through the local:

```
size_t … = (((size_t (*)(// Unknown type: Type, size_t))__yo_v_helper)((// Unknown type: Type)(bool), (size_t)(1ULL)));
```

## The same with an `Impl(Fn(...))` parameter (added 2026-12-23)

A parameter typed `Impl(Fn(...))` makes a local function value generic in the same way, and its call fails the same way:

```yo
{ println } :: import("std/fmt");
main :: (fn() -> unit)({
  f := (fn(g : Impl(Fn(n : i32) -> i32)) -> i32)(g(i32(1)));
  k := i32(2);
  r := f(n => (n + k));
  println(`${r}`);
});
export(main);
```

```
error: use of undeclared identifier 'yo_id_4506764023203929692000000'
error: operand of type '__yo_t_10626792031528009816' (aka 'struct __yo_t_10626792031528009816_struct') where arithmetic or pointer type is required
```

Written as a module-level `f :: …` the program compiles and prints `3`.

## Root cause

A call makes an instance of a function with a `comptime(...)` parameter. A run-time binding holds a C function pointer, and there is none for such a
function. A generic function at such a binding was E0613 already; the check asked only for type parameters.

## Fix

E0613 for a function with a `comptime(...)` parameter too (`fn_item_comptime_parameter`, `src/evaluator/utils.yo`). `f :: ...` keeps it. The form with an
`Impl(Fn(...))` parameter has been E0613 since v0.2.98.

## Test

`tests/type-soundness.test.yo`.
