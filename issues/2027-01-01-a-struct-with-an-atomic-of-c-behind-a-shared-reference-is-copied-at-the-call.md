# A struct with an atomic of C behind a shared reference is copied at the call

**Severity:** S3 — a loop that waits on `&Flags` for another thread never ends, without a word from the compiler. It needs
`std/libc/stdatomic` (marked unstable) and a raw pointer of the program's own; `std/sync/atomic` is not affected.

Found on 2027-01-01 by `scripts/proved-checks-fuzz.py`, in programs that wait for a thread. v0.2.98 and today's tree do it,
at `-O0` and `-O1`.

```yo
{ atomic_int } :: import("std/libc/stdatomic");
{ println } :: import("std/fmt");
{ Thread } :: import("std/thread");
Flags :: struct(go : atomic_int, done : atomic_int);
Far :: struct(f : *Flags);
unsafe(impl(Far, Send()));
far_to :: (fn(f : &mut Flags) -> Far)(Far(f : unsafe(addr_of(f.*))));
until_done :: (fn(f : &Flags) -> unit)({
  while(i32(f.done) == i32(0), ());
});
main :: (fn() -> unit)({
  mut(flags) := Flags(go : atomic_int(i32(0)), done : atomic_int(i32(0)));
  far := far_to(&mut flags);
  t := Thread(unit).spawn({ far }(io) => {
    while(unsafe(i32(far.f.*.go)) == i32(0), ());
    unsafe({
      far.f.*.done = atomic_int(i32(1));
    });
  });
  flags.go = atomic_int(i32(1));
  until_done(&flags); // never returns
  t.join();
  println("done");
});
export(main);
```

## Cause

`until_done` is emitted as `void until_done(Flags f)`: a `&T` parameter is passed by value unless `fn_param_is_ptr_borrow`
(`src/types/utils.yo`) says otherwise, and it asks `type_holds_unsafe_cell`, for which only the prelude's `UnsafeCell`
makes a type interior-mutable. An `atomic_int` of C is a type like `int` there, so the loop reads the copy. With
`f : &mut Flags`, or with the field in an `UnsafeCell` as `std/sync/atomic` has it, the program ends.

## Direction

The rule "only an `UnsafeCell` is written behind a `&`" is a decision (`REFERENCES_AND_ORIGINS`, `unsafe-cell`), and the
program above breaks it. Nothing tells its author. Either `is_unsafe_cell_type` also holds for the atomic types of
`<stdatomic.h>`, as Rust's atomics hold an `UnsafeCell`, or `std/libc/stdatomic` says in its module text that such a field
belongs in an `UnsafeCell`. The first is the better one: it costs a pointer where there was a copy.
