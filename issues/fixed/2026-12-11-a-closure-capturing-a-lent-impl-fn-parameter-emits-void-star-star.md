# A closure whose capture list names a bare `&Impl(Fn(...))` parameter emits `void **`

**Severity:** S2 — a valid program passes `yo check` and fails the C compiler.
A closure capture listed as the bare name of an `&Impl(Fn(...))` parameter (a
capture list entry with no `name : expr` value) is emitted as a `void **` slot,
while the function it captures is a typed pointer. Any higher-order helper that
threads a procedure through a closure hits it — the SICP-in-Yo book hit it in
§3.5's `stream_ref`, where the promise must close over the stream's generator.

- Filed: 2026-12-12, found writing SICP-in-Yo chapter 3 (`sicp-yo`).
- No duplicate: the nearest docs are
  [`2026-11-10-a-fn-value-lent-to-a-projections-impl-fn-slot-emits-a-void-pointer-argument`](../2026-11-10-a-fn-value-lent-to-a-projections-impl-fn-slot-emits-a-void-pointer-argument.md)
  (passing a lent `fn` value into an `Impl(Fn)` slot, a call site) and
  [`2026-10-17-a-declared-send-binding-of-a-named-function-is-rejected`](../2026-10-17-a-declared-send-binding-of-a-named-function-is-rejected.md).
  This one is a **capture** the type checker accepts: the closure's stored
  field, not a call argument.

## Reproducer

`issues/repros/2026-12-11-a-closure-capturing-a-lent-impl-fn-parameter-emits-void-star-star.yo`:

```yo
{ println } :: import("std/fmt");
{ RefCell } :: import("std/sync/refcell");

S :: struct(head : i64, tail : Rc(RefCell(Option(Rc(Self)))));
derive(S, Clone);

g :: (fn(n : i64) -> Rc(S))(Rc.new(S(head : n, tail : Rc.new(RefCell(Option(Rc(S))).new(.None)))));

// The promise names the generator `next` directly in its capture list.
ref_ :: (fn(s : &S, n : usize, next : &Impl(Fn(n : i64) -> Rc(S))) -> i64)({
  mut(cur) := s.clone();
  mut(k) := n;
  while(k > usize(0), {
    (th : Impl(Fn() -> Rc(S))) = ({ next, head : cur.head }() => next(head));
    k = (k - usize(1));
  });
  cur.head
});

main :: (fn() -> unit)({
  println(`${ref_(&g(i64(5)).*, usize(0), &g)}`);
});
export(main);
```

`yo check` accepts it. `yo compile … --optimize 0`:

```text
warning: unused variable `th`
   --> m13.yo:12:6
   |
12 |     (th : Impl(Fn() -> Rc(S))) = ({ next, head : cur.head }( ) => next(head));
   |      ^^

/tmp/m13.c:3870:172: error: incompatible pointer types initializing 'void **' with an expression of type '__yo_t_10106062784236470803 (**)(int64_t)' (aka '__yo_t_10106062784236470803_struct *(**)(long long)')
```

The emitted C declares the capture slot as `void **`, but the captured thing is
a pointer to a closure *type* (whose C spelling is a `(*)(int64_t)` function
pointer type). The two are not the same C type, and C rejects the
initialization.

## What is NOT the trigger

These all compile and run, so the defect is specific to the bare-name capture
of a lent `&Impl(Fn(...))` parameter:

- capturing a `i64` local in a capture list (`{ head : i64(5) }`) — fine;
- capturing a field of a local (`{ head : cur.head }`) — fine;
- capturing an `&Impl(Fn(...))` expression as `name : expr` where the value is
  borrowed from a local that outlives the closure — fine when the borrow is
  legal, and E0909 when it is not;
- using a `&Impl(Fn(...))` parameter directly in a call (not captured) — fine.

## Root cause (not yet traced)

The capture-list lowering (`src/codegen/functions/` / the closure capture
struct builder) types a by-value capture from the *parameter's outer* type. For
a `&Impl(Fn(...))` parameter the outer type is a reference, whose generic
erasure is `void *`; the `&` makes it `void **`. `Impl(Fn(...))` itself has no
single C type (each closure has its own capture struct), so `Impl(Fn(...))`
parameters and captures are specialized per call site — the same mechanism that
makes an `=>` literal unable to specialize an `Impl` parameter
(`issues/…-a-arrow-closure-cannot-take-an-impl-fn-parameter`). A capture list
is a different path and misses the specialization.

## Workaround

Copy the procedure into a `Dyn(Fn(...))` handle first and capture that. `Dyn`
has ONE boxed calling convention, so its capture is a plain payload:

```yo
(dyn_next : Rc(Dyn(Fn(n : i64) -> Rc(S)))) = ?? ?;
```

In the book, `stream_ref` takes the generator as `Rc(Dyn(Fn(n : i64) -> Rc(Stream)))`
instead of `&Impl(Fn(...))` and captures the handle. That is the spelling
chapter 3 uses, and it costs one indirect call per element.

## Fix

Fixed 2026-12-12 (v0.2.88, branch `v0288/sicpfix`).

**Root cause.** `ref_` takes an `Impl` parameter, so it is specialized per
argument. With a named function (`&g`) the specialization's `next` is a
`fn(n : i64) -> Rc(S)`, and the capture of a lent parameter holds its
address: the field's type is `*(fn(n : i64) -> Rc(S))`. A function value in
a data slot is the erased `void*` (`get_type_string`'s `Func` arm; a call
through the slot casts back to the function type), so the field is
`void **`. The parameter itself is emitted as a typed function pointer
(the prototype generator), so `&next` is `R (**)(int64_t)`, and C does not
convert that to `void **` implicitly. The capture-list lowering stored the
address as is. With a closure argument the field is a pointer to the
closure's capture struct and the address matched, which is why only a
named function failed.

**Change.** A borrow capture's address is cast to its field's C type when
the field points at a function type (`_capture_address_as_field`,
`src/codegen/exprs/closures.yo`). The spelling of the field is the design's
erasure; the read through the field already cast `*field` back to the
function type.

The reproducer prints `5`.

**Test.** `tests/closure-capture-list.test.yo`, "a capture list names a lent
`&Impl(Fn(...))` parameter": a named function (fails the C compiler with the
error above before the change) and a capturing closure (the control) lent to
the same parameter.
