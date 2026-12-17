# A string literal passed to a `*char` parameter emits C that does not compile

**Severity:** S2. A program that `yo check` accepts fails in the C compiler.

Found 2026-12-12 while building `heap.Tlsf`'s exit report (VERDICTS-115), on seed `yo 0.2.87` and on a tree build of
branch `v0289/c0end`. Not fixed: `std/heap/tlsf.yo` and `std/heap/debug.yo` write the report's label into a local buffer with
`snprintf` (a literal format) and pass the buffer.

Fixed 2026-12-15 by lane v90-cgen-s2 (branch `v0290/cgen-s2`); see "Fix". The std workaround stays until
`SEED_VERSION` carries the fix (`yo build` compiles std with the seed's codegen).

## Reproducer

`issues/repros/2026-12-12-a-string-literal-passed-to-a-char-pointer-parameter-emits-c-that-does-not-compile/main.yo`:

```yo
pragma(Pragma.AllowUnsafe);
{ fprintf, stderr } :: import("std/libc/stdio");
_say :: (fn(label : *char) -> unit)({
  _ := unsafe(fprintf(stderr, "%s\n", label));
});
main :: (fn() -> unit)({
  _say("live at exit");
});
export(main);
```

```text
$ yo check main.yo
check: main.yo — evaluator OK
$ yo compile main.yo -o main
main.c:2132:42: error: operand of type '__yo_str' where arithmetic or pointer type is required
yo: error: compile: C compiler failed (exit 1) on main.c
```

The emitted call:

```c
yo_id_6735968865178326919000000((char*)((__yo_str){ .ptr = (const uint8_t*)"live at exit", .len = 12 }));
```

The same literal passed straight to an extern's `*char` parameter (`fprintf`'s format, or a `%s` argument) compiles.
A literal that is not itself the argument passes the fat value instead: `fprintf(stderr, "%s %zu\n", cond(c =>
"a", true => "b"), n)` compiles, but the C receives a 16-byte `__yo_str` where `%s` reads a pointer, so the label
prints as `(null)` and every later argument is shifted.

## Root cause

The evaluator accepts a `str` literal where a Yo function's parameter is `*char` (the coercion C interop uses for
extern calls), but codegen lowers the argument as a cast of the `__yo_str` fat value to `char*` instead of taking its
`.ptr`. Either the coercion is limited to extern calls (and this call is E0601), or codegen emits
`(char*)(<str>).ptr` for it; the extern path's lowering is the one to share.

## Fix

The coercion is the language's (a `comptime_str` literal fills `*u8`/`*char`, `are_types_compatible`), so it stays;
the call path lost the lowered type. A call has two argument checkers that share `check_argument_for_parameter`:
`check_if_function_parameter_matches_argument` (`src/evaluator/calls/helper.yo`, method and extern calls) records the
runtime type a comptime literal lowered to (`expr_info_set_converted_runtime_type`), which `generate_atom` renders the
literal in (`*char` → the C string `"..."`); `_evaluate_function_call_unanchored` (`src/evaluator/calls/function.yo`,
a plain call of a function value) computed the same lowered type and dropped it. Codegen then rendered the literal at
its own type (the `__yo_str` pair) and the call's per-argument cast made it `(char*)(<pair>)`. The plain call now
records the lowered type exactly as the helper does (comptime int, float and string, runtime parameter).

A generic function's specialization was the second half: `_evaluate_funcval_runtime_call` keyed a literal argument's
parameter as `comptime_str`, so `_gsay(generic(T), x : T, label : *char)` called with a literal took `label` as a
`__yo_str` in C and handed the pair to `fprintf`'s `%s`. A literal at a declared raw pointer parameter now lowers
with the parameter as the expected type (`convert_comptime_type_to_runtime_type_with_expected`), so the
specialization's parameter is the `*char`. At a `str`/`&str` parameter the pair is the C form either way, and the
established `comptime_str` specialization is unchanged.

The `fprintf(stderr, "%s %zu\n", cond(...), n)` form above is a different root cause (a C variadic slot has no
declared type); a literal straight at a variadic slot passed the pair too. Both are
[`2026-12-15-a-str-at-a-c-variadic-argument-passes-the-fat-pair.md`](2026-12-15-a-str-at-a-c-variadic-argument-passes-the-fat-pair.md).

## Test

`tests/extern-unsafe-wrap.test.yo`, "a string literal at a Yo function's *char parameter is the C string": the
literal as a first and a later argument, at a generic function's concrete `*char` parameter, and the empty literal,
each read back with `strlen`. It failed in the C compiler before the fix and passes after.
