# A view field of a call's result is read from a dead C local after an await

**Severity:** S1 (a wrong value or an address of anything, no diagnostic). Fixed in v0.2.95; v0.2.94 has it.

```yo ignore
H :: struct(f : &(str, static), z : i32);
make :: (fn() -> H)(H(f : "abcd", z : i32(1)));
len_and :: (fn(s : &str, k : usize) -> usize)(s.len() + k);
// in a task
len_and(make().f, io.await(one_later(io)))   // 1 or a random number; 5 is right
```

A field of another type gets a temporary of its own, and the elements of a
tuple, an array or a constructor are copied first: both were right.

## Cause

An operand that a later one's `await` separates from its use is held in the
task's frame. `sequence_operand` (`src/codegen/exprs/other-fn-call.yo`) did so
for a temporary of the operand (`tmp`) and for a value a later operand can
write. The code of `make().f` is `tmp.f`, neither of the two: it was left in
place, and after the resume `tmp` is a C local that nobody has set.

## Fix

A field path of such a temporary is held as the temporary is
(`_code_is_part_of_c_temp`).

Test: `tests/task-array-places.test.yo`. Found by a grid of operand programs
compared with v0.2.94.
