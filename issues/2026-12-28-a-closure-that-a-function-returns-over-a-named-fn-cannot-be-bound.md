# A closure that a function returns over a named fn cannot be bound to a name

**Severity:** S2 — a valid program is refused, with a message about a move that the program does not make.

`issues/repros/2026-12-28-a-closure-that-a-function-returns-over-a-named-fn-cannot-be-bound.yo`:

```yo
inc :: (fn(x : i32) -> i32)(x + i32(1));
w :: (fn(f : &Impl(Fn(x : i32) -> i32)) -> Impl(Fn() -> i32))({ f }() => f(i32(5)));
main :: (fn() -> unit)({
  h := w(inc);
  _r := h();
});
export(main);
```

```
error[E0901]: use of moved value: cannot copy `w(inc)`, whose type `Impl(Fn() -> i32)` is move-only (it is neither
`Copy` nor `Clone`), and it cannot be moved either: it is borrowed from the value that holds it (an element, or a
binding into another value).
```

The same with `fv := inc; h := w(&fv)`. v0.2.95 refuses `h := w(inc)` with E0909 ("`h` would outlive `f`"), and accepts
`w(&fv)`, which crashed there
(`issues/fixed/2026-12-28-a-returned-closure-over-a-named-function-parameter-calls-its-code-as-data.md`).

Accepted, and right: `w(inc)()` without a name, a `=>` closure in `f`'s place, and the same function written as a
method.

## Root cause

Not found. The three accepted forms say it is neither the capture nor the lifetime: the initializer `w(inc)` is taken for
a place that something else owns, and only in a call of a free function whose argument is a function value.
