# A borrow capture of the referent of a `&(&str)` initializes a pointer with the pair

**Fixed** 2026-12-23 (v0.2.93).

**Severity:** S2 — a program `yo check` accepts does not compile: the C compiler rejects the capture.

Found 2026-12-22 by lane `v92-reflend-spill`, on v0.2.91.

## Reproducer

```yo
{ println } :: import("std/fmt");
{ yield_now } :: import("std/async/waker");
frs :: (fn(x : & &str, io : Io) -> Impl(Future(usize)))(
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

A borrow capture's field is a pointer to the captured place's value type. For a place of an unsized type (`str`, `[T]`) that pointer is the fat pair the place was read through; for a place that HOLDS a `&str` it is a thin pointer to the pair, `__yo_str*`, and takes the place's address. `borrow_capture_place_is_fat` (`src/codegen/utils/index.yo`) decided from the place's type alone, and a `&str`-typed place can be either: a `&str` binding captured whole (`{ s }`, its field is the pair) or a place holding one (`{ x : &x.* }` of `x : & &str`, `{ &r }` of a `(r : &str)` binding).

So the bug was wider than the report: `{ &r }` and `{ &mut r }` of a `&str` or `&[T]` binding failed too, in a closure (bound to a name or lent at the call), a future and a `gen` body. The READ of the capture had the same question, in a closure body and in a state machine: `r.*` was spelled as the pair the field holds, not as the pair it points at.

## Fix

- `borrow_capture_stores_pair(place_ty, field_ty)`: the pair, unless the field's pointee is itself a reference to an unsized value. Asked by the closure's and the future's capture builders.
- `_generate_atom_read` (`src/codegen/exprs/atom.yo`): a borrow capture whose value type is sized reads through the pointer the field holds (`thin_deref_code`).

## Tests

`tests/ref-of-ref.test.yo`, "a borrow capture of a reference to an unsized value": 14 C errors on develop `26f8220839`.
