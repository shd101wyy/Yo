# The C names a type nobody declares when `RefCell`'s slot accessor calls `get()` on the cell

**Severity:** S2 (a valid program does not compile; v0.2.97 too, every printer)

With `RefCell._slot_ptr` (`std/sync/refcell.yo`) written as

```yo ignore
_slot_ptr : (fn(self : &Self, ensures(r == self._slot.get())) -> (r : *_RefCellSlot(T)))(self._slot.get()),
```

instead of `unsafe(UnsafeCell(_RefCellSlot(T)).raw_get(addr_of(self._slot)))`, `yo check ./std` passes and
`yo test ./tests/sync/refcell.test.yo` does not compile:

```
error: unknown type name '__yo_t_17117567968522421933'
yo: error: test: tests/sync/refcell.test.yo — 0 of 16 tests in this batch ran: the batch failed to compile (exit != 0).
```

- The released v0.2.97 gives the same error with that std, and so does a compiler of batch 2 of v0.2.98 with
  `YO_EMIT_VIA=yir`, with `tree` and with the default.
- The other four accessors that were changed the same way (`Cell`, `Mutex`, `RwLock`, async `Mutex`) were not tried alone.
- A small struct of one's own with `_slot : UnsafeCell(_Slot(T))` and a method `-> *_Slot(T)` that returns
  `self._slot.get()`, used at `i32` and at `String`, compiles and runs. So more is needed than that shape.

The cause is not known. The change of std (082f06f5a7) is reverted; see
`plans/backlog/SEED_VERSION_AUTOMATION.md`, "the std cell accessors".
