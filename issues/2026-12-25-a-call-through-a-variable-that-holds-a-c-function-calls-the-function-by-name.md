# A call through a variable that holds a C function calls the function by name

**Severity:** S1 — a program compiles without a diagnostic and calls the wrong C function.

- Filed: 2026-12-25, found while giving the YIR form the linkage of an extern callee. Reproduced on v0.2.93.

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

## Fix

A call is by name only when the callee names the extern itself: a compile-time binding, or a member of a module value. Any other callee of such a type is read as a value, and a local that holds one is declared. The YIR builder has the same rule in `_names_extern` (`src/evaluator/yir-build/calls.yo`); it had the same fault before. Test: the program above, and the `:=` form.
