# A capture of a `&mut Impl(FnMut(...))` parameter filled by a named fn calls the function's code as data

**Severity:** S1 — a crash (SIGSEGV) in safe code, in released versions (v0.2.95 included).

## Reproducer

`issues/repros/2026-12-28-a-capture-of-a-mutable-function-parameter-filled-by-a-named-fn-calls-its-code-as-data.yo`:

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
stores the function pointer, under a binding that is a shared reference by its flags and a value in C. A `&mut` binding
has no such form (`is_ref` is both "exclusive" and "a pointer in C").

## Direction

Give a `&mut` reference to a function a binding that codegen reads as the value (`_is_function_reference` in
`src/evaluator/values/anonymous-function.yo` is where the `&` form decides it).
