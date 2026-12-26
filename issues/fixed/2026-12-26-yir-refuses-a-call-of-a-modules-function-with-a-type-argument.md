# YIR refuses a call of a module's function with a type argument

**Severity:** S3 — a body has no lowered form: under `YO_YIR=all` a compile of a program with `json.decode(T, s)` ends with a fault. Without the knob nothing changes.

**Status:** fixed (v0.2.95, YIR families-20). Twelve bodies of `tests/encoding/json.test.yo`; the surveys of the language tests read `tests/*.test.yo` alone and did not see them. Older than families-285532730c, the oldest build that was tried.

## Reproducer

```yo
Tools :: impl({
  sized :: (fn(comptime(T) : Type, n : i32) -> usize)(size_of(T));
  export(sized);
});
Wide :: struct(b : u64);
use_module :: (fn(n : i32) -> usize)(Tools.sized(Wide, n));
main :: (fn() -> unit)({
  _a := use_module(i32(1));
});
export(main);
```

`YO_YIR=dump yo check main.yo`:

```
[yir] fault type-argument: body main.yo:6:43#183010: nothing gives the type parameter `T` of `sized` at this call at main.yo:6:43
```

## Root cause

`_written_type` (`src/evaluator/yir-build/calls.yo`) finds the argument written for a compile-time parameter by its position. In `x.f(T)` the receiver `x` is a parameter that no argument writes, so the positions are one off. Everything before the dot that was not a type was taken for such a receiver, a module value too, and `T` was looked for one argument too late.

## Fix

A module value is no receiver. Test: "a function of a module value is given the type written for it" in `tests/internal/yir-build-calls.test.yo`.
