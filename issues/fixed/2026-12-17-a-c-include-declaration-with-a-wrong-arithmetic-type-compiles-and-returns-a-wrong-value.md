# A `c_include` declaration with a wrong arithmetic type compiles and returns a wrong value (a function, and the fields of an adopted struct)

**Severity:** S2 — a wrong number from a line an agent writes from memory: the declaration is accepted by `yo check` and by the C compiler, and the program computes with converted values; at `--optimize 2` the build prints no warning at all.

- Filed: 2026-12-17 from the Mojo study (`plans/backlog/MOJO_ADOPTION_CANDIDATES.md` §5.5, §8 F7, MJ42) and the ruling [VERDICTS-121](../../plans/verdicts/VERDICTS-121.md) Q4, which decides the fix: the C compiler checks every used declaration against its header through a per-declaration checker, a failure is E0638 at the Yo declaration, slot census v0.2.92 and rule on v0.2.93. The design question that preceded it is `issues/fixed/2026-12-17-who-checks-a-c-include-declaration-against-the-c-header.md`.
- Status: fixed 2026-12-24 (v0.2.94): both reproducers are E0638. Reproduced on `yo 0.2.89` (a stage 1 of `92858b5c8`) with this tree's `std`.

## Reproducers

Function (probe `m3.yo`, default `-O0`): `abs` declared over `f64`.

```yo
pragma(Pragma.AllowUnsafe);
{ println } :: import("std/fmt");
{ abs : c_abs } :: c_include("<stdlib.h>", abs : (fn(x : f64) -> f64));
main :: (fn() -> unit)({
  r := unsafe(c_abs(f64(-2.5)));
  println(&r);
});
export(main);
```

`yo compile` succeeds and the program prints `2` (the true answer is `2.5`); clang's `-Wabsolute-value` and `-Wliteral-conversion` warnings exist only because the argument is a literal. A wrong arity (`strlen` declared with two parameters, probe `m3b.yo`) is a C error against the generated file: `too many arguments to function call, expected single argument '__s', have 2 arguments`.

Adopted struct field (probe `st.yo` with `pt.h`, `--optimize 2`, new in the ruling). `pt.h`:

```c
#ifndef PT_H
#define PT_H
struct IPoint { int x; int y; };
typedef struct IPoint IPoint;
static inline IPoint ipoint_make(int x, int y) { IPoint p = { x, y }; return p; }
static inline int ipoint_sum(IPoint p) { return p.x + p.y; }
#endif
```

`st.yo`:

```yo
pragma(Pragma.AllowUnsafe);
{ println } :: import("std/fmt");
IPoint :: struct(x : f64, y : f64);
derive(IPoint, Copy, Clone);
c_include(
  "\"pt.h\"",
  IPoint : Type,
  ipoint_sum : (fn(p : IPoint) -> int)
);
main :: (fn() -> unit)({
  p := IPoint(x : f64(1.75), y : f64(2.5));
  s := unsafe(ipoint_sum(p));
  println(&s);
  x := p.x;
  println(&x);
});
export(main);
```

`yo compile st.yo --std-path ./std --optimize 2 -o st && ./st` (the C compiler prints no warning about the fields):

```text
3
1
rc=0
```

The header's layout wins, and C converts at each field store: `1.75` and `2.5` become `1` and `2`, so the sum is `3` and `p.x` reads back `1`.

## Root cause

Release builds pass `-Wno-everything` (`src/cli.yo:6056`), and only `-Werror=incompatible-pointer-types` survives in both flag sets (`src/cli.yo:6057`, `:6073`), so C's own arithmetic conversions between the declared and the header's types are silent. `docs/en-US/FFI.md` (lines 115 to 118) promises the check for pointers only. Nothing compares the Yo declaration with the header for numbers, in either direction.

## Fix direction

VERDICTS-121 Q4: a never-called `static inline` checker per used declaration under the Yo declaration's `#line`, compiled with `-Wconversion`, `-Wsign-conversion`, `-Wfloat-conversion` and `-Wincompatible-pointer-types` as errors (pointee-qualifier diagnostics ignored); the driver maps a failure to E0638 at the declaration.

## Fix

Codegen emits one never-called `static inline` checker per declaration the program uses, under the declaration's `#line` (`emit_ffi_header_checkers`, `src/codegen/functions/ffi-checkers.yo`; the uses are recorded by `_check_ffi_callee`, `_register_extern_global_header` and `_add_ffi_field_checks`). The driver captures the C compiler's stderr, finds the checker a C error names, and reports that declaration's E0638 with the C sentence as a note (`_ffi_check_failures`, `src/cli.yo`).

## Test

`tests/cli-cases/compile-a-c-include-declaration-that-disagrees-with-its-header-is-e0638`: the wrong declarations (`m3`'s `abs` over `f64`, `m3b`'s arity, `st`'s field, an array field of another length, a narrowed result, a changed signedness, a wrong global, a function used as a value, a constant operand not declared `comptime`), each at its own line, and the accepted set, compiled and run.
