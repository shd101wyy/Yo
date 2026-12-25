# An `extern("c")` function that is only used as a value is emitted without its declaration

**Severity:** S2 — a valid program passes `yo check` and its C does not compile.

- Fixed: 2026-12-25, v0.2.94. Test: `tests/c-function-value.test.yo` ("an extern C function that is only passed is declared").
- Filed: 2026-12-25, found while giving the YIR form the linkage of an extern callee. Reproduced on v0.2.93 and on the families branch (9991360267).
- `issues/fixed/2026-12-06-an-import-renamed-c-function-used-as-a-value-emits-its-alias-in-the-c.md` is another cause: there the name is wrong, here it is right and undeclared.

## Reproducer

```yo
pragma(Pragma.AllowUnsafe);
extern("c", toupper : (fn(c : i32) -> i32));
apply :: (fn(f : (fn(n : i32) -> i32), n : i32) -> i32)(f(n));
main :: (fn(io : Io) -> unit)({
  _b := apply(toupper, i32(97));
});
export(main);
```

`yo compile sv2.yo --cc clang`:

```text
sv2.bin.c:8555:94: error: call to undeclared library function 'toupper' with type 'int (int)'; ISO C99 and later do not support implicit function declarations [-Wimplicit-function-declaration]
```

The program compiles when it also calls the function (`unsafe(toupper(i32(97)))`), and when the function comes from a header (`c_include("<wctype.h>", towupper : …)`).

## Cause

The prototype of an `extern("c")` symbol is written from `context.extern_functions`, and `_register_extern_fn_callee` in `src/codegen/functions/collection.yo` fills that table for the callee of a call only. A use of the symbol as a value registers nothing. The same table was once empty for global objects (`_register_extern_global_header`, in the same file, is that fix).

## Fix

`_find_function_calls_in_node` (`src/codegen/functions/collection.yo`) registers the symbol at every name and member read
whose type is an extern function, as it does for a callee.
