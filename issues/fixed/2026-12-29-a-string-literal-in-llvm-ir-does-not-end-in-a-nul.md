# A string literal in LLVM IR does not end in a NUL

**Severity:** S2, behind `YO_BACKEND=auto` or `llvm` only. The default backend writes C literals, which end in one.

**Found:** 2026-12-29, by the first run of an IR program on Windows: `tests/cli-cases/backend-auto-links-ir-with-the-c-chunks` printed another `month` than on Linux. v0.2.96 has it. **Status:** fixed (v0.2.97).

## Reproducer

`docs/en-US/FFI.md` says that a string literal is static and NUL-terminated. With `YO_BACKEND=auto`, a C function that reads the literal through `"…".ptr()` reads on into the constant behind it:

```yo
{ println } :: import("std/fmt");
{ strlen } :: import("std/libc/string");
main :: (fn() -> unit)({
  println(`${unsafe(strlen((*char)("%m".ptr())))}`);
});
export(main);
```

C prints 2. The IR's answer depends on the constant that the linker puts behind `%m`.

## Root cause

`Printer.text` (`src/codegen/llvm/places.yo`) made an object of the bytes alone. Only a literal at a `*char` parameter had a NUL, which the printer of that constant added.

## Fix

`Printer.text` adds the NUL to every text it makes an object of: a literal in a body, one in a static or in a table, an empty one, and the text of a panic. No other constant holds a text, so no other has less than its C has. Tests: the CLI case `backend-auto-ends-a-literal-in-a-nul`, where C's `strlen` read 34 bytes of an empty literal before the fix, and the golden `tests/llvm/bodies.ll`.
