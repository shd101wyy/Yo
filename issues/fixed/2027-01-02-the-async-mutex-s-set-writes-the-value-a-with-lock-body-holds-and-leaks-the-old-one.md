# The async `Mutex.set` writes the value that a `with_lock` body holds, and leaks the old one

**Severity:** S1: a program without `unsafe` reads through a reference into a value that was replaced (one thread), and two threads reach the value at once (`Mutex` is `Sync`). The leak is S2. In v0.2.99 as well.

**Status: FIXED** in v0.2.100 (2027-01-02). Found 2027-01-01 by the independent reader of the borrow checker (programs S20 to S24).

```yo
{ println } :: import("std/fmt");
{ String } :: import("std/string");
{ Mutex } :: import("std/async/mutex");
U :: enum(A(s : String), B(x : usize, y : usize, z : usize));
main :: (fn(io : Io) -> unit)({
  m := Mutex(U).new(U.A(String.from("a heap string, which is long enough")));
  io.await(
    m.with_lock(
      &mut ({ m : &m }(v) => {
        match(
          &v.*,
          .A(s) => {
            m.set(U.B(usize(4096), usize(4096), usize(4096)));
            println(s);
          },
          .B(_, _, _) => ()
        );
      }),
      io
    )
  );
});
export(main);
```

```text
ERROR: AddressSanitizer: SEGV on unknown address
```

## Root cause

- `with_lock` runs its body under the async lock alone, so that a long body does not block another thread's loop. `get` and `set` took only the short guard. Nothing kept them away from the `&mut T` that the body holds, on the same thread or on another one.
- `unlock` was open to the body too: it released the lock that the body runs under, and a second task could enter a section of its own with a second `&mut T`.
- `set` stored with `consume(vp.* = value)`, a raw store, which does not drop what it replaces. Repaired alone, that makes the first fault a use after free, so the three are one repair.

## Fix

The lock state has a mark, `_lent`, read and written under the guard. `with_lock` sets it before its body runs and takes it back when the frame is left; `get`, `set` and any other release of the lock panic while it is set, as `RefCell` does for a conflicting access. The mark is exclusive by itself, so a lock that somebody released without holding it cannot give two bodies the value either.

`set` moves the old value out under the guard and drops it after the guard is released: its `Drop` is the user's code and may use the mutex.

`std/sync`'s `Mutex`, `RwLock`, `OnceLock`, `Cell` and `RefCell` and both channels were read for the same two faults. None has them: no method beside the scoped ones reaches the value, a `Cell`'s value is `Copy`, and `RefCell` has its marks. `Condvar.wait_with` is another way out of a `with_lock` body, with an issue of its own.

Tests: `tests/async/mutex.test.yo` ("set drops the value it replaces, once", "set runs the old value's Drop outside the guard", "a mutex over unit") and the CLI cases `async-mutex-set-inside-with-lock-panics` and `async-mutex-unlock-inside-with-lock-panics`.
