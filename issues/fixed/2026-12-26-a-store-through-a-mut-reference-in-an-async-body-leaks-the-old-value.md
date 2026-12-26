# A store in a body that suspends drops a zeroed value in place of the old one

**Severity:** S1: the old value is leaked at every such store, and its `Drop` runs on a value of all zeros, which holds a null reference or handle. A valid program crashes.

**Status:** fixed (v0.2.95).

Found on 2026-12-26 by lane loans-solve, with an ASan run of a program about `Rc.make_mut` in a task. v0.2.94 has it.

## Reproducer

```yo
{ println } :: import("std/fmt");
{ yield_now } :: import("std/async/waker");
C :: struct(at : &mut i32);
impl(
  C,
  Drop(
    drop : (fn(self : &mut Self) -> unit)({
      self.at.* = (self.at.* + i32(1));
    })
  )
);
P :: struct(c : C);
main :: (fn(io : Io) -> unit)({
  io.await(
    io.async((io : Io) => {
      mut(n) := i32(0);
      mut(k) := i32(0);
      mut(a) := P(c : C(at : &mut n));
      m := &mut a;
      m.c = C(at : &mut k);
      io.await(yield_now(io));
      println("end");
    })
  );
});
export(main);
```

```text
AddressSanitizer: SEGV on unknown address 0x000000000000
```

With a `String` in place of the reference, the string is leaked.

## Which stores

A store whose place is not spelled as a slot of the task's frame, in an `io.async`, `gen` or `coro` body that suspends:

| Store | v0.2.94 |
| --- | --- |
| `a.f = v`, `a = v` of a local | right |
| `m.f = v`, `m` a reference that is not live at a suspension | wrong |
| `m.f = v`, `m` a reference that is live at a suspension or a capture | right |
| `xs(i) = v`, `arr(i) = v`, `xs(i).f = v` | wrong, with no reference in the program |
| `b.*.f = v`, `b` a `Box` | wrong |
| `was := (xs(i) = v)`, the old value used | right |

No double free was found. The slot is written by nothing, and the drop zeroes it again, in a loop too. Yo has no compound assignment.

## Root cause

`generate_assignment` (`src/codegen/exprs/assignment.yo`) saved the old value in the slot of its temporary when the C of the *place* began with `sm->` or `(*sm->`, and in a C local otherwise. The drop reads the temporary's slot whenever it has one:

```c
String tmp; memcpy(&tmp, &((*m).s), sizeof(tmp)); // Save old value by bytes
(*m).s = new_value;
drop(&(sm->var_tmp));
memset(&(sm->var_tmp), 0, sizeof(sm->var_tmp));
```

`issues/fixed/a-mut-match-place-binding-cannot-live-across-an-await.md` added the spelling `(*sm->`, one of the cases.

## Fix

The temporary's own storage decides (`sm_temp_slot_of`): its slot when it has one, else a C local. The spelling of the place is not asked.

Tests: `tests/async/old-value-of-a-store.test.yo`.
