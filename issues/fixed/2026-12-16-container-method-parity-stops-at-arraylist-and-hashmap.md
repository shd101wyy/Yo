# Container method parity stops at `ArrayList` and `HashMap`: `Deque`, `HashSet`, `BTreeMap`, `PriorityQueue`, `OrderedMap` and `Range` lack the common methods

**Severity:** S3 — each gap has a one-line workaround (a loop, or a rebuild of the container), so no program is blocked; the cost is an asymmetry an agent hits by reflex (`d.clear()`, `s.retain(…)`).

- Filed: 2026-12-16 from the language-feature gap audit (G7).
- Status: fixed 2026-12-17 (`v0291/std-filler`, v0.2.91).
- No duplicate for the containers. `Range.contains` is known: `plans/backlog/KOTLIN_ADOPTION_CANDIDATES.md` §3 lists it and it is still open.
- The sweep this belongs to: RUST S2's "one PR per container (`array-list.yo`; `hash-map.yo`)" (`plans/backlog/RUST_ADOPTION_CANDIDATES.md`); only the two named modules were done.

## Missing, by container (read from `std/collections/*.yo` at `92858b5c8`; the first four rows probed)

| Container | Has | Missing |
| --- | --- | --- |
| `Deque` | `new`, `push_back`, `push_front`, `pop_back`, `pop_front`, `front`, `back`, `get`, `iter`, `swap`, `take` | `clear`, `retain`, `extend`, `contains`, `truncate`, `with_capacity` |
| `HashSet` | `clear`, `contains`, `insert`, `remove`, set algebra, `with_capacity`, `FromIterator` | `retain`, `extend` |
| `BTreeMap` | `get`, `insert`, `remove`, `range`, `first_key_value`, `pop_first`, `FromIterator` | `clear`, `retain`, `entry` |
| `PriorityQueue` | `push`, `pop`, `peek`, `iter` | `FromIterator` |
| `OrderedMap` | `get`, `insert`, `remove`, `clear`, `iter` | `FromIterator` |
| `Range(T)` | | `contains` |

## Reproducers

`tmp/fixme.yo`, `yo check tmp/fixme.yo --std-path ./std`, tree binary `yo 0.2.89` (`75fb98bd8`) over the std of `92858b5c8`, 2026-12-16:

```yo
{ assert } :: import("std/assert");
{ Deque } :: import("std/collections/deque");
main :: (fn() -> unit)({
  mut(d) := Deque(i32).new();
  d.push_back(i32(1));
  d.clear();
  assert(d.len() == usize(0), "deque clear");
});
export(main);
```

```text
error[E0610]: No method "clear" on Deque(i32): the type has no field or method with that name.
Receiver slot types probed: Deque(i32), &Deque(i32), &mut Deque(i32), &&Deque(i32).
   --> tmp/fixme.yo:11:4
   |
11 |   d.clear();
   |    ^
help: run `yo explain E0610` for more information
```

`HashSet(i32)` `.retain(x => (x.* > i32(0)))` is `No method "retain" on HashSet(i32)`, and `(i32(1) .. i32(3)).contains(i32(2))` is `No method "contains" on Range(i32)` (same shape, E0610).

## Root cause

Not a defect: the methods were never written. Whether each belongs on each container is a judgement (`BTreeMap.entry` interacts with `issues/questions/hashmap-entry-has-no-sound-post-v2b-shape.md`, so it is left out of this doc's fix; `PriorityQueue.retain` is not requested because it would need a re-heapify).

## Test

Lands with each method, in the container's test file under `tests/collections/` (`deque.test.yo`, `hash-set.test.yo`, `btree-map.test.yo`, `priority-queue.test.yo`, `ordered-map.test.yo`) and, for `Range.contains`, in the file that owns `Range`: one row per method, including the empty and the move-only-element case for `Deque`.

## Fix

Fixed 2026-12-17 by `v0291/std-filler` (v0.2.91): `Deque` `with_capacity`, `clear`, `truncate`, `retain`, `extend`
and `contains`; `HashSet` `retain` and `extend`; `BTreeMap` `clear`, `retain` and `extend`; `PriorityQueue`
`FromIterator`, `clear` and `extend`; `OrderedMap` `FromIterator`; `Range` and `RangeInclusive` `contains`. The same
branch fixed `HashMap.extend` over a move-only value
(`issues/fixed/2026-12-17-hash-map-extend-over-move-only-values-is-e0901.md`).

Tests: the method rows in `tests/collections/deque.test.yo`, `hash-set.test.yo`, `btree-map.test.yo`,
`priority-queue.test.yo` and `ordered-map.test.yo`; drop counts for the new mutators in
`tests/move-only-collections.test.yo`; `Range.contains` in `tests/prelude.test.yo`.

Not in this doc's ask and still absent: `BTreeMap.entry` (its own design question), and `retain` on `PriorityQueue`
and `OrderedMap`.
