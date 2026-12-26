# A store through a `&mut` binding in an `io.async` body that awaits leaks the old value

**Severity:** S2: a leak at every such store. Nothing is freed twice or read after it is freed.

Found on 2026-12-26 by lane loans-solve, with an ASan run of a program about `Rc.make_mut` in a task. v0.2.94 has it.

## Reproducer

```yo
{ String } :: import("std/string");
{ yield_now } :: import("std/async/waker");
P :: struct(s : String);
main :: (fn(io : Io) -> unit)({
  io.await(
    io.async((io : Io) => {
      mut(a) := P(s : String.from("first, long enough to be a string of the heap"));
      m := &mut a;
      m.s = String.from("written into a cell of its own, and long as well");
      io.await(yield_now(io));
      ()
    })
  );
});
export(main);
```

With `--sanitize address --optimize 0`: `45 byte(s) leaked in 1 allocation(s)`, the first string. Two near forms are
clean: `a.s = …` with no reference between, and the same body with no `await`.

## Root cause

The emitted C saves the old value in one place and drops another:

```c
String tmp; memcpy(&tmp, &((*m).s), sizeof(tmp)); // Save old value for deferred drop
(*m).s = new_value;
drop(&(sm->var_tmp));
memset(&(sm->var_tmp), 0, sizeof(sm->var_tmp));
```

The temporary has a slot in the task's frame, and the drop reads that slot, which is still zero. For a target that is a
place of the frame (`a.s = …`) the save writes the slot. For a target reached through a pointer it declares a C local of
the same name. Read from the C alone; the emitter's branch was not looked up.
