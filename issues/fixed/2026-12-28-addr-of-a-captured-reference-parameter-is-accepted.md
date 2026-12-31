# `addr_of` of a captured `&T` parameter is accepted, and the pointer dangles

**Severity:** S3 (fixed 2026-12-28): `unsafe` code that should be refused returns a pointer into a dead frame. The
implicit capture is a regression of #2829, in no release.

## Reproducer

```yo
S :: struct(n : usize);
where_is :: (fn(x : &S) -> *S)({
  (f : Impl(Fn() -> *S)) = (() => unsafe(addr_of(x.*)));
  f()
});
main :: (fn() -> unit)({
  s := S(n : usize(1));
  _p := where_is(&s);
});
export(main);
```

ASan reports stack-use-after-return when `_p` is read. The same with `{ x }`, `{ y : x }`, `{ y : &x.* }`, `{ y : &x.f }`, a
field or a fixed-array element of the capture, nested closures, a closure written from its type, and an `io.async` or
`gen` body that the function runs itself. `tests/addr-of.test.yo` had the implicit capture as a refusal, and turned red.

## Root cause

E0921 asks whether the variable at the root of the place is a `&T` parameter that C receives by value
(`_by_value_borrow_param_root`). Since #2829 an implicit capture copies the reference, so the name in the body is a
binding of the capture frame and no parameter. The entries of a capture list always had such a binding.

## Fix

A capture remembers the binding it was made from (`captured_reference_source`, `borrow_capture_outer`), and
`_by_value_borrow_param_of` follows it outward to the parameter.

## Where the address is the caller's

A function whose result may hold its `&T` parameter receives it as a pointer (`fn_param_is_ptr_borrow`). Since #2829 that
includes a function that returns a future. `addr_of` in the closure, future or generator that it returns is therefore the
caller's place, and is accepted. The test that refused it for a returned future now asserts the address.

## Test

`tests/addr-of.test.yo`: "E0921 follows a capture to the parameter it refers to", and "a capture gives the caller's
address: a handle's field, `&mut`, a local, a returned closure, future or generator".
