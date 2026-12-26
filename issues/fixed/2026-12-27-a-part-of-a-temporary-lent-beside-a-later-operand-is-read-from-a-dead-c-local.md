# A part of a temporary lent beside a later operand is read from a dead C local

**Severity:** S1 (stack use after return; invalid free). Never released: it came with
`2026-12-26-operands-that-are-calls-returning-a-reference-run-out-of-order.md`.

```yo ignore
len_k(&texts(&s)(usize(0)), io.await(one_later(io)))   // stack-use-after-return
grow(&mut named()(usize(1)).name, bump(&mut n))         // invalid free, in a task
```

## Cause

`_address_before_later_operands` takes the address of a computed place before
the later operands run. For a part of a call's result in a task, the place was
spelled on the C local that received the result. That local ends at the
suspension; and when the result owns something, its owner is the frame's slot, so
a write through the local's address left the slot with a freed buffer.

## Fix

The address is that of the slot (`_sm_lent_temp_slot`). With no slot and a
suspension ahead, the code is left to `lent_operand`, which stores the part in
the frame (`_lent_code_is_step_local`), as before that change.

Tests: `tests/task-array-places.test.yo`, and
`tests/origins/reference-read-rule.test.yo` ("before an await"), which found it.
