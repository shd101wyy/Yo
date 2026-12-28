# A generic struct's `Option(T)` field has no methods when `T` is an `io.async` future

**Severity:** S3 — a valid program is rejected (E0610), with a workaround: destructure the holder, or `match` the field.

- Filed: 2026-12-23, rewriting two async tests that read such a field with `io.state`.
- Status: open. Same on the v0.2.91 seed and on a stage 1 of develop 3be6d4400d.
- Neighbour: `issues/fixed/2026-12-03-a-binder-under-the-future-result-of-a-closure-parameter-stays-abstract.md` (the binder
  is under a closure's future there; here it is the future).

## Reproducer

```yo
{ println } :: import("std/fmt");

Holder :: (fn(comptime(T) : Type) -> comptime(Type))(struct(r : Option(T)));
hold :: (fn(generic(T : Type), x : T) -> Holder(T))(Holder(T)(r : .Some(x)));

main :: (fn(io : Io) -> unit)({
  h := hold(io.async((io2 : Io) => i32(8)));
  println(&h.r.is_some());
});
export(main);
```

```text
error[E0610]: No method "is_some" on Option(T): the type has no field or method with that name.
Receiver slot types probed: Option(T), &Option(T), &mut Option(T), &&Option(T).
```

`h.r.take()` fails alike, and so does a generic function over `&mut Holder(T)` that calls it. `match(&h.r, ...)` works,
and so does `{ r } := h; match(r, .Some(task) => io.await(task), .None => ...)`.

## Root cause

Not isolated. `T` is solved to the future's `Impl(Future(...))` type, and the field's type keeps the binder `T` with
that solution attached; the method lookup compares the receiver `Option(T)` with the impls without reading it.
