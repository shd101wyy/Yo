# A typed array binding in a task or generator reads as zeros

**Severity:** S1 (wrong value, no diagnostic). Fixed in v0.2.95; v0.2.94 has it.

```yo ignore
f := io.async((io : Io) => {
  (a : Array(i32, usize(2))) = [i32(4), i32(5)];
  io.await(yield_now(io));
  println(`${a(usize(0))} ${a(usize(1))}`);   // printed `0 0`
});
```

`a := [...]` was right. An array of owned values bound this way leaked as well.

## Cause

`generate_assignment` (`src/codegen/exprs/assignment.yo`) has one arm for arrays
and one for every other type. Only the second knew that a local of a task is a
field of its frame (`sm->var_a`). The array arm always wrote a C declaration for
a first store, with the field's spelling made into a C name
(`__yo_v_sm_u45__u62_var_a`): the value went to a local nobody reads. The arm
did not clear the field's moved-out flag either, so nothing dropped the array.

## Fix

Both arms ask `is_sm_var` and clear the flag through `_clear_flag_of_stored_slot`.

Test: `tests/task-array-places.test.yo`.
