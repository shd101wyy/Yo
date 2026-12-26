# One borrowing instance of a generic function makes its other `Impl(...)` results borrow

**Severity:** S3: a valid program is refused. It needs one generic function whose `Impl(...)` result hides the same type at two instances, one of them over a reference.

Found 2026-12-25 by lane opaque-last. v0.2.93 accepts the program, because a bound was not checked on an opaque value there ([2026-12-25-a-send-bound-is-not-checked-on-an-opaque-value.md](fixed/2026-12-25-a-send-bound-is-not-checked-on-an-opaque-value.md)).

## Reproducer

```yo
{ assert } :: import("std/assert");
Num :: trait(get : (fn(self : &Self) -> i32));
C :: struct(n : i32);
impl(C, Num(get : (fn(self : &Self) -> i32)(self.n)));
any :: (fn(generic(T : Type), v : T) -> Impl(Num))(C(n : i32(size_of(T))));
main :: (fn() -> unit)({
  x := i32(9);
  b := any(&x);
  a := Rc.new(any(true));
  assert((a.*.get() + b.get()) == i32(9), "both");
});
export(main);
```

```text
error[E0909]: The bound `where(V <: Escapable)` requires an `Escapable` type, and `Impl(Num)` carries an origin
```

Without the line `b := any(&x);` it compiles. `any(true)` borrows nothing.

## Cause

The result of a function that takes a reference is recorded as borrowing (`note_opaque_result_origins`, `src/types/utils.yo`). For a parameter `v : T` that depends on the instance, and the record is kept per hidden type (`_opaque_instance`), because the opaque type itself does not name the instance. Two instances that hide one type share the record. A `gen` body makes a type for each instance, so the usual case, a generic function that returns a generator, is not affected.

## Fix, when it is taken

The opaque type of a call names the type arguments of its function, as `Impl` types do in Rust.
