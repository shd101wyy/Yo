# A generator or coroutine with 128 or more `yield`s in the arms of a `cond` or `match` loses its state

**Severity:** S1 (a wrong result without a diagnostic; v0.2.96 and v0.2.97; older releases not checked)

**Found:** 2026-12-30, while the tree emitter's removal was prepared. Fixed the same day.

## Reproducer

```yo ignore
pick :: (fn(k : i32) -> Impl(Iterator(Item := i32)))(
  gen({ k }() => {
    cond(
      (k == i32(0)) => yield(i32(0)),
      (k == i32(1)) => yield(i32(3)),
      // ... 150 arms, each with a `yield`
      true => yield(i32(-1))
    );
    yield(k);
  })
);
```

Each of the 150 generators has to yield two values. With v0.2.96, 23 of them stop after the first
one: those that suspend in state 128 and above. The C compiles without an error. Measured, with a
`yield` in each arm and one after the arms (so N arms are N + 1 `yield`s):

| arms | generators that are wrong | coroutines that are wrong |
| --- | --- | --- |
| 126 | not measured | 0 |
| 127 | 0 | 127, all of them |
| 128 | 1 | 128, all of them |
| 150 | 23 | 150, all of them |

A coroutine is worse off: its last `yield` is state 128, every run goes through it, and the
`resume` after it does not get the coroutine's result. A generator that loses that state says that it
is done, which is what it would have said.

The two printers of C, the tree emitter and the one from the lowered body, gave the same result.

## Root cause

The frame's `state` field gets the narrowest integer that holds every state
(`_state_type`, src/codegen/exprs/gen.yo). The bound came from the number of points of the `yield`
analysis, and that analysis merges the arms of a `cond` or a `match`: one point stands for the
`yield`s at one depth of every arm. The step gives each `yield` a number of its own. So the field
of the generator above was an `int8_t`, a state of 128 or more was stored as a negative number, and the
next step did not find it.

## Fix

`_yield_count` adds up the arms of each point (`cond_branch_suspension_exprs`), and both frames
take their bound from it. Tests: tests/generators.test.yo and tests/coroutines.test.yo, "… that
yields in 130 arms goes on after each of them".
