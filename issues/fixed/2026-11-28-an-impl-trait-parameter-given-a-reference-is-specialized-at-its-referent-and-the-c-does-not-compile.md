# An `Impl(Trait)` parameter given a reference is specialized at its referent, and the C does not compile

**Severity:** S2 — a valid program is rejected by the C compiler. `show :: (fn(v : Impl(Display)) -> usize)(...)`
called with a reference (`r := &s; show(r)`, or `show(&s)` once a lend solves the binder) checks clean, but the
specialization's C signature takes the referent by value while its body reads the parameter as a reference.

**Status:** FIXED in v0.2.99.

- Filed: 2026-11-28 by the `v81-infer-first` lane, found by a VERDICTS-90 PR B test row (`bs_show(&i)` with
  `v : Impl(Display)`).
- Reproduces with the v0.2.80 seed under its `ToString` spelling, and under `Display` (develop `cd1d85ea4`,
  `ToString` deleted) with a tree binary from `wip/v0281-infer-first-b`: `check` is clean and `compile` fails with the same two C errors. The same call through a written binder,
  `(fn(generic(T : Type), v : T, where(T <: Display)) -> usize)`, compiles and runs.

## Reproducer

```yo
{ String } :: import("std/string");
{ Display } :: import("std/fmt");
{ println } :: import("std/fmt");
show :: (fn(v : Impl(Display)) -> usize)(v.to_string().len());
main :: (fn() -> unit)({
  s := String.from("abc");
  r := &s;
  println(show(r).to_string());
  ()
});
export(main);
```

`yo check` is clean. `yo compile` (tree binary at develop `cd1d85ea4` plus PR B):

```text
error: passing '__yo_t_12747928618961430783 *' (aka 'struct __yo_t_2313561582940777310_struct *') to parameter of incompatible type '__yo_t_12747928618961430783' (aka 'struct __yo_t_2313561582940777310_struct'); dereference with *
error: indirection requires pointer operand ('__yo_t_12747928618961430783' (aka 'struct __yo_t_2313561582940777310_struct') invalid)
```

With `i := i32(12); show(&i)` (or `r := &i; show(r)`) the specialization is
`yo_id_…_rtparam0__i32_ret_usize(int32_t __yo_v_v)`, called with `(int32_t)(&__yo_v_i)`, and its body calls
`Display(&T)`'s `to_string` on `(*__yo_v_v)`.

## Root cause

Not located yet. The specialization's body is evaluated with `v` bound at `&i32` (it dispatches the blanket
`Display(&T)` and dereferences `v`), but the runtime parameter type that keys and declares the specialization
(`compute_compile_time_signature`'s `rtparam0`, `src/evaluator/calls/helper.yo`) is the referent `i32`. The
written-binder form binds the binder from the argument's type and keys both the same way, so the disagreement is
in how the anonymous binder of an `Impl(Trait)` parameter is resolved for the specialization's runtime parameter.

## Fixed

The tree emitter lost the reference: it printed a field, an element or a parameter that holds a reference as the place it refers to, and each consumer had to take the address again. A body that is lowered to YIR states each read as the reference, a loan of its slot or its referent, and the printer writes that. With one compiler (e298e7ce56) the reproducer fails through the tree emitter (`YO_EMIT_VIA=tree`) and runs, with the right value, through the default printer and with `--backend llvm`.

Test: `tests/reference-type-arguments.test.yo`, "the text of a value that holds a reference, and of an Impl(Display) given one".
