# clang 17 refuses the C that reads a header's `const` object in an LLVM build

**Severity:** S2: a program that builds with a newer clang, or with `--backend c`, does not build with clang 17, the oldest that the LLVM backend takes once it is the default.

- Filed: 2027-01-01, found by the `clangs 17.0.6` jobs of `backend-llvm.yml` on both Windows chips (run 53152531474). The target does not matter: the same C is refused for Linux.
- Status: fixed in v0.2.100. No release has the fault: until the flip of the default (v0.2.100) the LLVM backend asks for clang 18, and the C was the same.

## Reproducer

`text.h`:

```c
static const char *text = "abc";
```

```yo
{ assert } :: import("std/assert");
c_include("\"text.h\"", text : *u8);
main :: (fn() -> unit)({
  first := unsafe(text.*);
  assert(first == u8(97), "the first byte");
});
export(main);
```

```
$ yo compile text.yo --backend llvm --cc clang    # clang 17.0.6
error: assigning to 'uint8_t *' (aka 'unsigned char *') from 'const char *' discards qualifiers [-Werror,-Wincompatible-pointer-types-discards-qualifiers]
   *(uint8_t**)a0 = text;
```

## Cause

A header's object is read by a function of the C unit (`_copy_from_c`, `src/codegen/llvm/places.yo`), which assigned it without a cast. Yo compiles C with `-Werror=incompatible-pointer-types`. In clang 17 the warning about a lost `const` belongs to that group, so it is an error there; for `const char *` to `uint8_t *` newer versions report the sign of the character alone, a warning. The result of a header's function (`_returning`) and the C backend had the cast.

## Fix

A pointer is cast to its Yo type, as the result of a function is. The declared type of the object is still checked by the functions `__yo_ffi_chk_…`, which allow a lost `const` and nothing else.

Test: `tests/c-include-yo-types.test.yo` ("a macro that is a place") with clang 17; an array of `const char` is new in it.
