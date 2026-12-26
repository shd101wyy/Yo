# A task or a generator that ends early drops a temporary's slot that holds no value of its own

**Severity:** S1: a double free and a null handle followed, in safe code. Filed as S2, when only a spurious `drop` on zeros was known.

**Status:** fixed (v0.2.95).

Found 2026-11-05 while fixing
`issues/fixed/2026-11-05-an-aborted-task-drops-a-local-its-scope-already-dropped.md`, which gave
every named local's slot a liveness flag. A temporary's slot had none: the walk of an aborted task, or of a
suspended generator that is dropped, dropped it whatever it held. Raised to S1 on 2026-12-26. v0.2.94 has
all of it.

## Reproducers

A value taken by value beside an awaited argument is freed twice when the task is aborted at a later `await`:

```yo
{ String } :: import("std/string");
{ println } :: import("std/fmt");
{ yield_now } :: import("std/async/waker");
later :: (fn(io : Io) -> Impl(Future(i32)))(
  io.async((io : Io) => {
    io.await(yield_now(io));
    i32(1)
  })
);
take :: (fn(s : String, n : i32) -> unit)(println(`${s} ${n}`));
main :: (fn(io : Io) -> unit)({
  task := io.spawn(
    io.async((io : Io) => {
      take(String.from("a text long enough to be on the heap"), io.await(later(io)));
      io.await(yield_now(io));
      io.await(yield_now(io));
    })
  );
  io.await(yield_now(io));
  io.await(yield_now(io));
  task.abort();
  io.await(yield_now(io));
});
export(main);
```

An assigned value whose `Drop` reads a handle is dropped as zeros:

```yo
{ println } :: import("std/fmt");
{ yield_now } :: import("std/async/waker");
C :: struct(at : Rc(i32));
impl(
  C,
  Drop(
    drop : (fn(self : &mut Self) -> unit)({
      v := self.at.*;
      println(`drop ${v}`);
    })
  )
);
main :: (fn(io : Io) -> unit)({
  task := io.spawn(
    io.async((io : Io) => {
      mut(a) := C(at : Rc(i32).new(i32(1)));
      a = C(at : Rc(i32).new(i32(2)));
      io.await(yield_now(io));
      io.await(yield_now(io));
    })
  );
  io.await(yield_now(io));
  task.abort();
  io.await(yield_now(io));
});
export(main);
```

`issues/repros/2026-11-05-aborted-task-drops-unstored-temporary-slot.yo` is the first one found, with plain fields.
A generator needs no abort: leaving a `for` over it with `break` is enough.

## Which temporaries

| The temporary at the end of the task or generator | v0.2.94 |
| --- | --- |
| not stored yet | `Drop` runs on zeros |
| dropped by its scope (`see(&mk(), await)`, the old value of a store) | `Drop` runs on zeros |
| taken by value beside an awaited operand: an argument, a field, a tuple's or an array's element | dropped a second time |
| the receiver of a method that takes it by value, while its arguments are awaited | leaked |

## Root cause

1. A temporary's slot was dropped unconditionally, by the convention that zeros are empty. They are not for every type.
2. An operand taken by value beside a later one that suspends was copied from the temporary's slot into an operand
   hold (`__yo_seq_<n>`). The consumer took the copy, and the slot kept the value.
3. The suspension analysis gave the temporaries of written arguments a slot, and not the receiver's.

## Fix

- A temporary that owns something has the move flag a named local has (`note_sm_move_flag_field`): set at first,
  cleared by each store, set by the drop and by a move. The walk skips a flagged slot.
- Such an operand is read in its own slot, with the marker that sets the flag once the line of its consumer has run
  (`_sm_moved_arg_temp`). It is not copied.
- `_by_value_receiver` gives the receiver a slot.
- Slots shared by variables with disjoint live ranges (`compute_overlapping_slots`) are for types with nothing to
  drop. Owning temporaries were let in and never shared one, since only named locals have a range there.

Tests: `tests/async/aborted-temporaries.test.yo`.
