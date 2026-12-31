# A capture of a `&mut Impl(FnMut(...))` parameter filled by a named fn calls the function's code as data

**Severity:** S1 (fixed 2026-12-28) — a crash (SIGSEGV) in safe code, in released versions (v0.2.95 included).

## Reproducer

```yo
inc :: (fn(x : i32) -> i32)(x + i32(1));
w :: (fn(f : &mut Impl(FnMut(x : i32) -> i32)) -> i32)({
  (h : Impl(FnMut() -> i32)) = ({ g : &mut f.* }() => g(i32(5)));
  mut(k) := h;
  k()
});
main :: (fn() -> unit)({
  _r := w(inc);
});
export(main);
```

ASan: SEGV in the closure's body. The same with a `->` literal, and with an `io.async` body. Calling `f` directly and
forwarding it to another slot work.

## Root cause

A named fn or a `->` literal fills the slot with a function pointer, which C passes by value whatever the slot's mode
(`_fn_pointee`, `src/types/utils.yo`). The parameter is bound as a `&mut` reference, a pointer to a function pointer, so
the capture stores `&(*f)`, the address of the function's code, and the body loads a function pointer from there. The
`&` form had the same fault and is fixed
(`issues/fixed/2026-12-28-a-returned-closure-over-a-named-function-parameter-calls-its-code-as-data.md`): its capture
stores the function pointer, under a binding that is a shared reference by its flags and a value in C. A `&mut` binding had no such
form: `is_ref` meant both "exclusive" and "a pointer in C".

## Fix

`reference_is_function_pointer` (`src/evaluator/utils.yo`) says it of both modes: a parameter over a function, or a
capture of one. A capture of either stores the function pointer, and codegen's reads ask it before they dereference a
by-ref binding (`_is_c_pointer`, `src/codegen/exprs/atom.yo`). The rules about exclusive references read the same flags
as before.

## Test

`tests/fn-mut.test.yo`: "FnMut: a capture of a `&mut Impl(FnMut)` parameter that a function fills".
