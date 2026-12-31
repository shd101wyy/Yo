# The C names a type nobody declares when `RefCell`'s slot accessor calls `get()` on the cell

**Severity:** S2 (a valid program does not compile; v0.2.97 too, every printer)
**Status:** fixed in v0.2.99. The change of std waits for a seed with this repair.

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

## Cause

The one test of the file that fails is "a closure in a generic method reached from another generic impl first". `Sender(T).attach`
calls `Channel(T).add`, whose body passes `s => { … }` to `with_mut`. While `attach` is tried over its own `T`, `add` is minted
at that `T`, and the closure with a parameter `s : &mut State(T)`. The instance of `add` has no C and is skipped; the closure was
not: `should_skip_function_codegen` (`src/codegen/functions/declarations.yo`) asked a closure's capture struct for type
variables, and this one captures nothing. Its prototype then named `State(T)`, a struct with a field of type `Option(T)`.

With `raw_get` in place of `get()` the closure is not minted at `T` at all; why was not looked for.

## Fix

A closure with a parameter that holds an unresolved type variable, without being one, is skipped as well.

## Test

`tests/closure-of-a-trial.test.yo`.
