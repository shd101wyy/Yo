# A view field of a call's result is read from a dead C local after an await

**Severity:** S1 (a wrong value or an address of anything, no diagnostic). Fixed in v0.2.95; v0.2.94 has it.

```yo ignore
H :: struct(f : &(str, static), z : i32);
make :: (fn() -> H)(H(f : "abcd", z : i32(1)));
len_and :: (fn(s : &str, k : usize) -> usize)(s.len() + k);
// in a task
len_and(make().f, io.await(one_later(io)))   // 1 or a random number; 5 is right
```

## Cause

The result of `make()` is a temporary of the task, and a later operand's `await`
separates it from its use, so it is stored in the task's frame as well as in a C
local. `_apply_ref_amp` (`src/codegen/exprs/other-fn-call.yo`) reads such a
temporary from the frame when it passes a value or an address. The third branch,
for a view (`&str`, `&[T]`, `&Dyn(T)`: a pointer and a length or a table), named
the C local. After the resume nobody has set it.

## Fix

That branch asks `_sm_lent_temp_slot` too.

Test: `tests/task-array-places.test.yo`. Found by a grid of operand programs
compared with v0.2.94.
