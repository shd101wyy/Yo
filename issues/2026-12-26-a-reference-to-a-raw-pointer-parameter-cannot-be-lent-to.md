# A parameter `&(*T)` cannot be lent to: `&p` is refused with E0914 for a raw pointer

**Severity:** S3 (a right program is refused; the message names the wrong parameter type)

Found on 2026-12-26 while writing the capture rows of `tests/origins/facts/review/`.

```yo
{ println } :: import("std/fmt");
read :: (fn(p : &(*i32)) -> i32)(unsafe(p.*.*));
main :: (fn() -> unit)({
  k := i32(4);
  t := unsafe(addr_of(k));
  println(&unsafe(read(&t)));
});
export(main);
```

```text
error[E0914]: Parameter "p" is a raw pointer (`*(i32)`): take the address with `addr_of(t)`. `&t` lends a borrow to a `&T` parameter and never makes a pointer.
 --> ptrref.yo:6:24
```

The parameter is `&(*i32)`, so `&t` is the right argument. The same is refused through a parameter
`by : (fn(t : &T) -> i32)` of a generic function in its instance at `T = *i32`.

## Root cause

The marker check of `src/evaluator/calls/helper.yo` ("A raw-pointer parameter receives an address, whatever its
mode") asks `is_pointer_type(&p_ty)`, where `p_ty` is the slot's pointee: it does not tell a by-value parameter
`p : *i32` from a `&` parameter whose pointee is `*i32`. The arm should ask for a by-value parameter
(`p_is_owning`), as the arm of the by-value mismatch above it does.
