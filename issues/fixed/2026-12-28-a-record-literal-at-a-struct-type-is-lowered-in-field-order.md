# A record literal at a struct type is lowered in field order

**Severity:** S2 — wrong code under `YO_EMIT_VIA=auto|yir` only: the entries of `.{ y : f(), x : g() }` at a slot of a struct type run in the struct's order. The default emitter runs them as written.

**Status:** fixed (v0.2.97). Found 2026-12-28 by the starts-and-waits piece of the frames step (`plans/backlog/LOWERED_IR.md` §14.4, F3): the test that holds the case, `tests/constructor-argument-order.test.yo`, is one C function with an `await` in it, so until then the tree emitter wrote it.

## Reproducer

```yo ignore
P :: struct(x : i32, y : i32);
(r : P) = .{ y : say(i64(1), i32(3)), x : say(i64(2), i32(4)) };
```

`say(d, n)` appends the digit `d` to a log and returns `n`. The log is `12` with the default emitter and was `21` with `YO_EMIT_VIA=auto`.

## Cause

The evaluator records a record's entries in the order of the struct's fields. `_lower_record` (`src/evaluator/yir-build/aggregates.yo`) took them as they are; `_lower_ctor`, for `P(y : …, x : …)`, puts them back into the written order with `_ctor_parts`.

## Fix

`_lower_record` calls `_ctor_parts` at a struct type.

## Tests

`record` in `tests/yir/dump/aggregates/constructors.yo` (its lowered body), and `tests/constructor-argument-order.test.yo` under `YO_EMIT_VIA=auto`.
