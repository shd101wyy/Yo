# An `Arena` that holds an `Rc` may move to another thread

**Severity:** S1: a data race on a reference count in a program without `unsafe`. In v0.2.99 as well.

**Status: FIXED** in v0.2.100 (2027-01-02). Found 2027-01-02 in the audit of std's safe functions over `unsafe` bodies.

```yo ignore
rc := Rc.new(String.from("shared"));
a := Arena.new(Allocator.global());
_ := a.alloc_dropping(Rc.clone(rc));
t := Thread(unit).spawn({ a }(io : Io) => { _b := a; }); // drops the handle there
_c := Rc.clone(rc); // while this thread counts here
t.join();
```

```text
WARNING: ThreadSanitizer: data race
  Write of size 4 at ... by thread T1
  Previous write of size 4 at ... by thread T2
```

## Root cause

`alloc_dropping` takes a value of any type and the arena drops it later. The type `Arena` does not name what it holds, and its fields (an `Allocator` and a cell of numbers) are `Send`, so the compiler let the arena move.

## Fix

`impl(Arena, !Send())`. A bound on `alloc_dropping` was the other way; it would take `Rc` values from every arena, and an arena is meant for one thread. The program is E0602; each thread makes its own arena.

Test: `std/heap/bump.test.yo` ("an Arena stays on its thread").
