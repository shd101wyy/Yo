# `unsafe.cast(r, *X)` of a reference `r : &X` passes `yo check` and emits C that does not compile

**Severity:** S3 — a loud failure in the C compiler, after a check that accepts the program.

Found 2026-12-26 by lane `loans-solve` on `a8a5ce41d6`; the v0.2.94 seed does the same.

## Reproducer

```yo
X :: struct(n : i32);
to_ptr :: (fn(r : &X) -> *X)(unsafe(unsafe.cast(r, *X)));
main :: (fn() -> unit)({
  x := X(n : i32(1));
  _p := to_ptr(&x);
});
export(main);
```

`yo check`: evaluator OK. `yo compile`:

```text
uf.c:2215:41: error: operand of type '__yo_t_13750217827902981021' (aka 'struct __yo_t_13750217827902981021_struct') where arithmetic or pointer type is required
 2215 |   return ((__yo_t_13750217827902981021*)(__yo_seq_0));
```

`(*X)(r)`, the same cast in its other spelling, is E0926 ("`r` is a reference (`&X`): reading the value it refers to is
spelled `r.*`").

## Root cause (to confirm)

The operand is read as the `X` that `r` refers to, and a struct has no cast to a pointer. The spelling `(*X)(r)` has the
E0926 check and `unsafe.cast` does not reach it. `unsafe.cast` of a `&Rc(T)` is another case, which `std/prelude.yo` uses.

The lowering is right not to lower the body: `YO_YIR=survey` counts it `unlowered (call)`, and the loans pass says
`skip:unlowered`. A cast to `&(X, static)` is counted the same way.

## Fix (v0.2.99)

`unsafe.cast` takes `self : &_Self` and gives the referent's bits as another scalar, so `unsafe.cast(r, *X)` asks a struct for a
pointer. A struct, a tuple or an array that is no pointer in C has no cast: E0601 names the type, and the help is `addr_of(r.*)`
(`_reject_cast_of_an_aggregate`, `src/evaluator/calls/function.yo`). Test: `tests/unsafe.test.yo`.
