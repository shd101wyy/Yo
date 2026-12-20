# A specialized closure parameter passed by pointer is read as its value

**Severity:** S1 — miscompilation: calling a `&Impl(Fn(...))` parameter of a function whose result may point
into its parameters (`-> &T`) passes the address of the pointer as the closure's capture record, so the closure
silently computes from garbage (the reproducer prints `f() = -1283461071` for `42`); copying it (`f.*`) emits C
that does not compile.

- Filed: 2026-12-20, by the `v91-closures` lane, found while gating P4-1 (`v0291/closures-p41`).
- Component: `src/evaluator/calls/helper.yo` (`create_specialized_function_inline`, the parameter re-binds).
- Status: FIXED on `fix/closure-param-loan-result` (`abf3b42bdc`): the stage 1 built from `a926c6eaf8` prints
  `f() = 42` for the reproducer at `--optimize 0` and `1` under ASan, and the `f.*` variant compiles and runs.
- Reach: develop. It reproduces on the v0.2.90 release and on a develop stage 1 (`v0.2.90-65-g8568f354d4`).
  P4-1 widens it: there a `&T` parameter of a function returning `Impl(Fn(...))` is pointer-passed too (its
  fix for a returned closure over a `&T` parameter that read the callee's dead frame), so
  `tests/closure-capture-list.test.yo`'s `_cl_ret_imm :: (fn(f : &Impl(Fn() -> i32)) -> Impl(Fn() -> i32))(f.*)` stops
  compiling.

## Reproducer

`issues/repros/2026-12-20-a-specialized-closure-parameter-passed-by-pointer-is-read-as-its-value.yo`:

```yo
{ println } :: import("std/fmt");
pick :: (fn(f : &Impl(Fn() -> i32), x : &i32) -> &i32)({
  println(`f() = ${f().to_string()}`);
  x
});
main :: (fn() -> unit)({
  y := i32(41);
  (g : Impl(Fn() -> i32)) = ({ y }() => (y + i32(1)));
  r := pick(&g, &y);
  println(`r = ${r.*.to_string()}`);
});
export(main);
```

`yo compile <repro> --optimize 0 --sanitize address --cc clang -o pick && ./pick` (v0.2.90 and the develop stage 1),
verbatim:

```text
f() = -1283461071
r = 41
```

The emitted C passes the pointer's own address as the closure's context:

```text
static inline int32_t* yo_id_..._rtparam0_capture_..._i32_rtparam1_i32_ret_i32(__yo_t_5119281569139913999* __yo_v_f, int32_t* __yo_v_x) {
    int32_t ... = closure_yo_id_12120405716878277605000000(&(__yo_v_f));
```

With `h := f.*; _ := h();` in place of the call, clang rejects the C:

```text
/tmp/s1-pick3dev.c:2140:29: error: initializing '__yo_t_130936511864090433' (aka 'struct __yo_t_130936511864090433_struct') with an expression of incompatible type '__yo_t_130936511864090433 *' (aka 'struct __yo_t_130936511864090433_struct *'); dereference with *
yo: error: compile: C compiler failed (exit 1) on /tmp/s1-pick3dev.c
```

## Root cause

Decision 34 passes a `&T` parameter by pointer when it may outlive the call (`fn_param_is_ptr_borrow`: here the
`-> &i32` result may point into it). The call-time binder honours it (`bind_parameter(…, param_is_ptr_borrow, …)`,
from `fn_param_is_ptr_borrow(&norm_func_type2, pi)`), and the specialization's prototype takes `T*`. But
`create_specialized_function_inline` RE-BINDS a closure parameter (to its declared `Impl(Fn(...))` SomeT, so the
body's `f()` stays a closure call), a future-wrapper parameter and a parameter whose argument folded to a
constant, and each re-bind SHADOWS the parameter binding with `is_ptr_borrow` left at its default `false`. The
body then reads `f` as a by-value capture record: the call takes `&(f)` (a pointer to the pointer) and `f.*` is
the pointer itself. The same function already carries the declared `&mut` flag onto these re-binds
(`decl_param_is_ref`) for the same reason; the shared-borrow pointer flag was never carried.

## Fix

Each re-bind passes `fn_param_is_ptr_borrow(func_type, i)` and the declared slot's shared-borrow flag to
`bind_parameter`, as the call-time binder does. Test: `tests/closure-param-forwarding.test.yo`, "a closure
parameter passed by pointer is called through the caller's closure" (the batch fails to compile on develop:
`initializing '__yo_t_…' with an expression of incompatible type '__yo_t_… *'`).
