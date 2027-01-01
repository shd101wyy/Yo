# YIR refuses a call whose result type is computed from a compile-time value parameter

**Severity:** S3 — only behind the `YO_YIR` knob; the body has no lowered form, and the default backend compiles it.

**Fixed (2026-12-31):** the fault the v0.2.96 release reports for it is gone with yo-b1c (961fe83f18); the repairing commit was not identified. Pinned by the CLI case `yir-survey-finds-no-fault-in-global-asm-or-a-computed-result-type`.

**Found:** 2026-12-27, by the YIR survey over the subdirectories of `tests/`: three bodies of `tests/spec/refine-types.test.yo` (52:55, 133:80, 152:59).

## Reproducer

`YO_YIR=survey yo check fixme.yo`:

```yo
{ assert } :: import("std/assert");
{ unchecked } :: import("std/spec/refine");
main :: (fn() -> unit)({
  non_zero_i32 :: logic((fn(x : &i32) -> bool)(x.* != i32(0)));
  v := i32(9);
  blind := unsafe(unchecked(non_zero_i32, &v, addr_of(v)));
  assert(blind == i32(9), "cast");
});
export(main);
```

```text
[yir] fault type-argument: body fixme.yo:3:24#183034: nothing binds `ctfe_result_0` of `unchecked` at this call at fixme.yo:6:19
```

`check_bounded(x, lo, hi) -> Option(Bounded(T, lo, hi))` is refused the same way.

## Root cause

`unchecked` returns `Refine(T, p)`, where `p` is a compile-time parameter that is no type. When the definition is evaluated, `p` has no value, so the type constructor `Refine` cannot run: `_ctfe_unknown` (`src/evaluator/calls/comptime-fn.yo`) gives a type variable with the made-up name `ctfe_result_<n>`. The signature of the definition keeps it. `_binders_of` (`src/evaluator/yir-build/calls.yo`) takes every open type variable of that signature for a binder, and nothing at the call binds this one.

It is no binder: it stands for a type that follows from the arguments, as an associated type does (`_is_associated` in the same function). The fix is to know the placeholder for what it is, by a mark of its own and not by its name, and to give it no entry. The validator's `_is_instance` agrees with a variable that has no entry already.
