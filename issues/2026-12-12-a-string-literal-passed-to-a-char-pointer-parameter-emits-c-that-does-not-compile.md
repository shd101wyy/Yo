# A string literal passed to a `*char` parameter emits C that does not compile

**Severity:** S2. A program that `yo check` accepts fails in the C compiler.

Found 2026-12-12 while building `heap.Tlsf`'s exit report (VERDICTS-115), on seed `yo 0.2.87` and on a tree build of
branch `v0289/c0end`. Not fixed: `std/heap/tlsf.yo` and `std/heap/debug.yo` write the report's label into a local buffer with
`snprintf` (a literal format) and pass the buffer.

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

## Test

When fixed: a `tests/` case that calls a Yo function taking `*char` with a literal and reads the string back
(compiles and prints it), or expects the E0601 if the coercion is narrowed.
