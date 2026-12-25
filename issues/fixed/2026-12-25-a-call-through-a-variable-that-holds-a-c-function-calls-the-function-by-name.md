# A call through a variable that holds a C function calls the function by name

**Severity:** S1 — a program compiles without a diagnostic and calls the wrong C function.

- Filed: 2026-12-25, found while giving the YIR form the linkage of an extern callee. Reproduced on v0.2.93.
- Fixed: 2026-12-25, v0.2.94. Test: `tests/c-function-value.test.yo`.

## Reproducer

```yo
pragma(Pragma.AllowUnsafe);
{ println } :: import("std/fmt");
C :: c_include("<ctype.h>", toupper : (fn(c : i32) -> i32), tolower : (fn(c : i32) -> i32));
pick :: (fn(up : bool, n : i32) -> i32)({
  (mut(f) : (fn(c : i32) -> i32)) = C.toupper;
  if(!up, {
    f = C.tolower;
  });
  unsafe(f(n))
});
main :: (fn(io : Io) -> unit)({
  a := pick(true, i32(97));
  b := pick(false, i32(66));
  println(&a);
  println(&b);
});
export(main);
```

It should print `65` and `98`. It prints `97` and `98`: `pick(true, …)` runs `tolower`. The emitted C:

```text
  void* f = toupper;
  if ((!(__yo_v_up))) {
    …
    f = tolower;
  }
  …
  return tolower(__yo_v_n);
```

With `mut(f) := C.toupper;` in place of the annotated binding and an assignment `f = C.tolower;`, the C does not compile instead:

```text
m2.bin.c:8505:101: error: use of undeclared identifier 'f'
```

## Cause

The C name of an extern function is on its type (`FuncMeta.extern_name`), and the variable takes that type from what is stored in it. `_callee_is_read_as_value` in `src/codegen/exprs/other-fn-call.yo` answers `false` for every callee whose type has an extern name, so the call is emitted by that name and the variable is never read. The type is the one of the last assignment the evaluator met, whichever branch ran.

## Where else

Measured with one program per holder, each choosing `toupper` or `tolower` at run time:

- Wrong function called: a variable (typed, a second one, one that holds a Yo function in the other branch, one written in a
  loop), a global, a reference to it, a closure's capture, the value of `cond` and of `match`, `cond` as the callee itself, an
  element of `[C.toupper, C.tolower]`, a field of a record literal.
- C that does not compile: `mut(f) := C.toupper` with a later store, a second variable bound from the first, a variable
  bound from a generic function's result, a variable spelled like the C function.
- Right already, because the declared type of the holder is a plain `fn(...)`: a parameter, a struct field, an element of
  `ArrayList(F)` and of a typed `Array(F, 2)`, a function's result, an `Option(F)`.
- Right already, and by name on purpose (a macro has no address): `C.f(...)`, a destructured or imported name, a `::`
  constant, a member of a type, a compile-time record's field.

## Fix

`callee_names_extern` (`src/expr-info.yo`) says whether the callee names the C function itself: a compile-time binding, a
member of a module, of a type or of a compile-time value, or a method. Only then is the call emitted by the C name
(`src/codegen/exprs/other-fn-call.yo`). Every other callee is read as a function pointer and called through its signature,
with `...` in it for a variadic function. The compiler's own runtime symbols (`extern("Yo")`, `__yo_…`) are always by name.

A variable's C name had the same fault: `_codegen_name_of_variables` (`src/codegen/utils/index.yo`) took any variable of
such a type for the C symbol, so its declaration and its uses could be spelled differently. Only a compile-time name is
one, and it is emitted as the C function's name.
