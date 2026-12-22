# A borrow capture of the referent of a `&(&str)` initializes a pointer with the pair

**Severity:** S2 — a program `yo check` accepts does not compile: the C compiler rejects the capture.

Found 2026-12-22 by lane `v92-reflend-spill`, on v0.2.91.

## Reproducer

```yo
{ println } :: import("std/fmt");
{ yield_now } :: import("std/async/waker");
frs :: (fn(x : &(&str), io : Io) -> Impl(Future(usize)))(
  io.async({ x : &x.* }(io : Io) => {
    io.await(yield_now(io));
    x.*.len()
  })
);
main :: (fn(io : Io) -> unit)({
  (r : &str) = "abc";
  println(io.await(frs(&r, io)));
});
export(main);
```

```text
error: initializing '__yo_str *' with an expression of incompatible type '__yo_str'; take the address with &
```

on the wrapper's capture, `.__capture = (...){.__yo_v_x = ((*__yo_v_x))}`. The same capture over a `&(&Foo)` is right, and so is the copy capture `{ y : x.* }`.

## Root cause

Read, not traced. `borrow_capture_place_is_fat` (`src/codegen/utils/index.yo`) answers true for a place typed as a reference to an unsized pointee, which is the case of a `&str` BINDING read as its `str`. Here the captured place `x.*` is a `&str` stored behind a thin pointer, so the capture's field is a `__yo_str*` and takes that pointer; the place's code `((*x))` is `thin_deref_code`'s spelling of it, which `thin_place_pointer_code` reads back as `x`. Every capture-struct builder asks the same function, so a closure's and a `gen`'s borrow capture of the same place have the question too (not probed).
