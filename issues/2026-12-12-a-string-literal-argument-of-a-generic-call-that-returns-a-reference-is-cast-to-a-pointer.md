# A string-literal argument of a generic call that returns a reference is cast to a pointer, and the C compiler rejects it

**Severity:** S2. A correct program does not compile. A generic function whose result is a reference
(`-> &mut H`), called with a string literal at a `&str` parameter, emits that argument as
`(__yo_str*)((__yo_str){ … })`. That is a cast of a fat `str` value to a pointer type, and clang rejects
it. The same call through a non-generic function compiles and runs, and so does a generic one whose
result is not a reference.

Found 2026-12-12 by the v0.2.89 lane `rf1b`. EXTENSIBLE_DERIVE RF-1b's `Hash` and `Debug` shapes thread
the hasher or the formatter through a fold as the accumulator, so their helper has this exact signature:
`(fn(generic(F : Type, H : Type), h : &mut H, name : &str, x : &F, where(…)) -> &mut H)`. The form passes
each field's name as a literal. It reproduces with the v0.2.87 seed and with a develop build at
`6cb0c906f`.

## Reproducer

`issues/repros/2026-12-12-a-string-literal-argument-of-a-generic-call-that-returns-a-reference-is-cast-to-a-pointer.yo`:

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

## Root cause (partial)

The literal specializes the `&str` parameter at `comptime_str`, as the instance's name shows
(`…_rtparam1_comptime_str_…`). `src/evaluator/calls/function.yo` (the inline FuncVal arm) lowers only a
`comptime_int`/`comptime_float` argument type to its run-time type, and its comment calls `comptime_str`
specializations established behavior. The instance is declared with
`int32_t* …(int32_t* __yo_v_h, __yo_str* __yo_v_name)`, which is a pointer to the fat pair, not the pair
itself. A call whose result is not a reference passes the literal in a form that fits that declaration. A
call whose result is a reference emits each argument as a cast to the parameter's C type instead, and the
cast `(__yo_str*)` of a `__yo_str` value is the C error. The emitter of that cast has not been located.

## Test

None yet. The fix lands with a case in `tests/unsized-places.test.yo` (a generic reference-returning call
with a literal `&str` argument), which fails before the fix.
