# A returned closure or generator over a function parameter calls the function's code as data

**Severity:** S1 (fixed 2026-12-28): a crash in safe code, in released versions (v0.2.95 included).

## Reproducer

```yo
inc :: (fn(x : i32) -> i32)(x + i32(1));
C :: struct(n : i32);
impl(
  C,
  w : (fn(self : &Self, f : &Impl(Fn(x : i32) -> i32)) -> Impl(Fn() -> i32))({ f }() => f(i32(5)))
);
main :: (fn() -> unit)({
  c := C(n : i32(3));
  h := c.w(inc);
  _r := h();
});
export(main);
```

SIGSEGV in `h()`. A generator over `f` did not compile: the C compiler refused `void **` from a function pointer. A free
function that returns such a closure is refused at the call (E0909).

## Root cause

A `&Impl(Fn(...))` parameter that a named fn or a `->` literal fills is a function pointer by value in C, and its binding
said pointer when the result may hold it
(`issues/fixed/2026-12-28-a-future-that-captures-a-named-function-parameter-calls-its-code-as-data.md`). With the binding
corrected, the capture would be the address of the parameter, a place in the frame that returns.

## Fix

A function pointer needs no address: a capture of such a reference stores the function pointer itself
(`_is_function_reference` in `src/evaluator/values/anonymous-function.yo`). For every rule of the evaluator its binding
stays a shared reference.

## Test

`tests/impl-method-closure-param-future-return.test.yo`: "a returned closure and a generator capture a function
parameter".
