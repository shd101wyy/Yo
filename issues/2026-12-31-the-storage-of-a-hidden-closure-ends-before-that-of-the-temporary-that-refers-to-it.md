# The storage of a hidden closure ends before that of the temporary that refers to it

**Severity:** S3: an order in the lowered body that no program can see today. Nothing reads the reference after its call, so
the loan pass accepts it, and both printers of the C are right.

**Found:** 2026-12-31, by reading the goldens of the lowered bodies after the temporaries were made to end with their
statement.

## Where

`tests/yir/dump/calls/values.yir`, body `applied`: a function gives a closure (`_6`), which is lent to its own call (`_7`).

```text
s6   _7 = ref(&, _6)
s7   _3 = call closure(Fn, copy _7)(const i32 3)
s8   storage_dead _6      [drop-stmt]
s9   storage_dead _4      [drop-stmt]
s10  storage_dead _5      [drop-stmt]
s11  storage_dead _7      [drop-stmt]
```

## Cause

`statement_end` (`src/evaluator/yir-build/drops.yo`) first goes through the drops that the evaluator listed and ends the storage of
each target, also when the drop itself is empty (`_6` has a type that may need one, and does not). The temporaries that no
list names follow in the order of creation.

## Fix

End the storage of all temporaries of the statement in one pass, in the reverse order of creation, with the listed drops at their
places. It changes most goldens of the lowered bodies.
