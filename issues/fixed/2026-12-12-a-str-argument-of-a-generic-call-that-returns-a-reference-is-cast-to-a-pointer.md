# A `&str` argument of a generic call that returns a reference is cast to a pointer, and the C compiler rejects it

**Severity:** S2. A correct program does not compile. A generic function whose result is a reference
(`-> &mut H`), called with a `&str` argument (a literal or a `&(str, static)` binding), emits that argument as
`(__yo_str*)(…)`. That is a cast of a fat `str` value to a pointer type, and clang rejects it. The same call through a non-generic function compiles and runs, and so does a generic one whose
result is not a reference.

Found 2026-12-12 by the v0.2.89 lane `rf1b`. EXTENSIBLE_DERIVE RF-1b's `Hash` and `Debug` shapes thread
the hasher or the formatter through a fold as the accumulator, so their helper has this exact signature:
`(fn(generic(F : Type, H : Type), h : &mut H, name : &str, x : &F, where(…)) -> &mut H)`. The form passes
each field's name as a literal. It reproduces with the v0.2.87 seed and with a develop build at
`6cb0c906f`.

## Reproducer

`issues/repros/2026-12-12-a-str-argument-of-a-generic-call-that-returns-a-reference-is-cast-to-a-pointer.yo`:

```yo
{ println } :: import("std/fmt");
pick :: (fn(generic(H : Type), h : &mut H, name : &str) -> &mut H)(h);
main :: (fn() -> unit)({
  mut(x) := i32(1);
  r := pick(&mut x, "a");
  r.* = i32(5);
  println(&x);
});
export(main);
```

`yo check` passes. `yo compile`:

```text
tmp/h4.c:2446:149: error: operand of type '__yo_str' where arithmetic or pointer type is required
  int32_t* __yo_v_r = yo_id_…_rtparam0_i32_rtparam1_comptime_str_ret_5027((int32_t*)((&(__yo_v_x))), (__yo_str*)((__yo_str){ .ptr = (const uint8_t*)"a", .len = 1 }));
```

| Form | Result |
| --- | --- |
| `pick :: (fn(h : &mut i32, name : &str) -> &mut i32)(h)` (not generic) | compiles, prints `5` |
| `pick :: (fn(generic(H : Type), h : &mut H, name : &str) -> i32)(…)` (result not a reference) | compiles |
| `pick :: (fn(generic(H : Type), h : &mut H, name : &str) -> &mut H)(h)` | the C error above |
| `pick :: (fn(generic(H : Type), name : &str, h : &mut H) -> &mut H)(h)` (parameters swapped) | the same C error |
| the generic `pick` with the name bound first, `(n : &(str, static)) = "a"; pick(&mut x, n)` | the same C error |
| the generic `pick` with a spelled result origin, `-> &mut(H, h)` | the same C error |

## Root cause

It is not about the literal. Binding the name first, `(n : &(str, static)) = "a"; pick(&mut x, n)`, gives
the same C error. The instance is then declared
`int32_t* yo_id_…_rtparam1__str_ret_5027(int32_t* __yo_v_h, __yo_str* __yo_v_name)`, and the argument is
emitted as `(__yo_str*)(__yo_v_n)`.

A function whose result may point into its parameters has the pointer ABI for its `&T` parameters
(`fn_param_is_ptr_borrow`, `src/types/utils.yo`). For a `&str` slot that pointer is the fat pair itself:
`pointer_c_type_string(str)` is `__yo_str`. A non-generic `pick` is declared that way and compiles.

A generic function's instance takes each run-time parameter's type from its argument
(`spec_param_types`, `src/evaluator/calls/helper.yo`) and puts it in the declared slot's mode. A `&mut x` argument's
type is the lent place's, `i32`. A `&str` view (a binding read, or a string literal's `comptime_str`) is a reference
VALUE, and its type is the reference itself. The `&str` slot then became `&&str`, one reference deeper than
declared. Its pointee `&str` is spelled `__yo_str*` under the pointer ABI, and the call site casts the argument to
it (`_per_arg_cast`, `src/codegen/exprs/other-fn-call.yo`). A generic function whose result is not a reference
passes the `&&str` by value as `__yo_str`, so the extra level never showed there.

## Fix

A borrow slot whose declared pointee names no binder (`name : &str`) takes the declared pointee as the instance's
parameter type when the argument is a reference value or a string literal. The argument is the reference itself,
not a place lent to the slot, and the instance's parameter is the `str` view, as a non-generic function's is. A
slot whose pointee names a binder (`f : &F`) still takes the argument's type.

## Test

`tests/unsized-places.test.yo`, "a generic call returning a reference takes a &str argument as the view". It passes a
literal and a bound `&(str, static)` to a generic `-> &mut H` function, which writes `name.len()` through a
`&mut usize`. The batch fails to compile before the fix and passes after it.
