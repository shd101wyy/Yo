# The std trait matrix has holes: `Eq`, `Ord`, `Hash` and `Default` are missing for containers, `bool` and `Range`

**Severity:** S2 — a std container cannot be compared, ordered or hashed, so it cannot be a `HashMap` key, a `HashSet` element or a field of a struct that derives `Eq`, `Ord` or `Hash`; `true > false` does not type-check.

- Filed: 2026-12-16 from the language-feature gap audit (G2, N5). Measured with `Type.impls`, cross-checked by direct probes.
- Status: fixed 2026-12-17 (`v0291/std-filler`, v0.2.91).
- No duplicate: a grep of `issues/` for `Eq`, `Ord` and `Hash` impl gaps on std containers finds nothing.
- Split from G2 on purpose: tuples need a compiler builtin (`issues/fixed/2026-12-16-tuples-implement-no-eq-ord-hash-default-or-debug.md`), and the `Debug` column is `issues/fixed/2026-12-16-derive-debug-fails-for-a-field-of-option-result-array-slice-or-collection-type.md`. What is left here is plain std impls, one PR per module.

## The matrix

`yes` and `no` are `Type.impls` answers at `92858b5c8`; the tuple row and the `Debug` column are filed separately and shown for context.

| Type | Eq | Ord | Hash | Clone | Default | Debug | Display |
| --- | --- | --- | --- | --- | --- | --- | --- |
| `Option(i32)` | yes | yes | yes | yes | yes | **no** | yes |
| `Result(i32, String)` | yes | yes | yes | yes | **no** | **no** | yes |
| `Tuple(i32, i32)` | **no** | **no** | **no** | yes | **no** | **no** | no |
| `Array(i32, 2)` | yes | yes | yes | yes | yes | **no** | yes |
| `&[i32]` | yes | yes | yes | yes | no | **no** | no |
| `ArrayList(i32)` | yes | **no** | **no** | yes | yes | **no** | yes |
| `HashMap`, `HashSet`, `Deque`, `BTreeMap`, `PriorityQueue`, `OrderedMap` | **no** | no | no | yes | yes | **no** | no |
| `bool` | yes | **no** | yes | yes | yes | yes | yes |
| `Range(i32)` | **no** | no | no | yes | no | no | no |

Some `no` cells are by design (a `HashMap` has no `Ord`; a `Default` for `Result` has no natural value; `Display` of a container has no canonical text). The holes this doc asks for are: `Ord` and `Hash` for `ArrayList` (lexicographic, as for `Array`), `Eq` for the containers with an element-wise meaning (`HashMap`, `HashSet`, `Deque`, `BTreeMap`, `OrderedMap`; a `PriorityQueue` has none worth having), `Ord` for `bool`, `Eq` and `Hash` for `Range`. The maintainer rules on the borderline cells; the table is the evidence.

## Reproducers

`tmp/fixme.yo`, one program per symptom, `yo check tmp/fixme.yo --std-path ./std`, tree binary `yo 0.2.89` (`75fb98bd8`) over the std of `92858b5c8`, 2026-12-16.

```yo
{ assert } :: import("std/assert");
main :: (fn() -> unit)({
  assert(true > false, "bool ord");
});
export(main);
```

```text
error[E0610]: No matching call found for operator ">" with receiver type "bool"
  --> tmp/fixme.yo:9:15
  |
9 |   assert(true > false, "bool ord");
  |               ^
help: run `yo explain E0610` for more information
```

```yo
{ assert } :: import("std/assert");
{ String } :: import("std/string");
{ HashMap } :: import("std/collections/hash-map");
main :: (fn() -> unit)({
  mut(m) := HashMap(String, i32).new();
  m.insert(`a`, i32(1));
  mut(n) := HashMap(String, i32).new();
  n.insert(`a`, i32(1));
  assert(m == n, "map eq");
});
export(main);
```

```text
error[E0610]: No matching call found for operator "==" with receiver type "HashMap(String, i32)"
   --> tmp/fixme.yo:13:12
   |
13 |   assert(m == n, "map eq");
   |            ^^
help: run `yo explain E0610` for more information
```

```yo
{ assert } :: import("std/assert");
{ ArrayList } :: import("std/collections/array-list");
main :: (fn() -> unit)({
  xs := ArrayList(i32).new();
  ys := ArrayList(i32).new();
  assert(xs < ys, "list ord");
});
export(main);
```

```text
error[E0610]: No matching call found for operator "<" with receiver type "ArrayList(i32)"
   --> tmp/fixme.yo:11:13
   |
11 |   assert(xs < ys, "list ord");
   |             ^
help: run `yo explain E0610` for more information
```

## Root cause

Not a defect in the evaluator: the impls do not exist. `docs/en-US/DERIVE_TRAITS.md` records the `ArrayList` row (`Eq` and `Clone` yes, `Hash`, `Ord` and `Debug` no, "`Hash` is accepted at the `derive` line and fails at the first `hash` call"), the only place the gap is written down. The expected fix is one PR per container module, in the style of RUST S2's container sweep.

## Test

Lands with each impl, in that container's test file (`tests/collections/array-list.test.yo`, `hash-map.test.yo`, `hash-set.test.yo`, `deque.test.yo`, `btree-map.test.yo`, `ordered-map.test.yo`, `priority-queue.test.yo`; `bool` and `Range` in the test file that owns them): a comparison row per trait, and a `derive(T, Eq)` row over a struct holding the container. The `DERIVE_TRAITS.md` paragraph above is updated in both languages in the same PR.

## Fix

Fixed 2026-12-17 by `v0291/std-filler` (v0.2.91), every hole this doc asks for: `ArrayList` `Ord` (lexicographic)
and `Hash`; `Eq` for `HashMap`, `HashSet`, `Deque`, `BTreeMap` and `OrderedMap` (unordered maps and sets compare by
entries; `OrderedMap` ignores insertion order, as `IndexMap` does); `BTreeMap` also `Ord` and `Hash`; `bool` `Ord`;
`Range` and `RangeInclusive` `Eq` and `Hash`. The by-design `no` cells stay. `docs/{en-US,zh-CN}/DERIVE_TRAITS.md`
replace the `ArrayList` row with a coverage table.

Tests: the comparison and hashing rows in `tests/collections/array-list.test.yo`, `hash-map.test.yo`,
`hash-set.test.yo`, `deque.test.yo`, `btree-map.test.yo` and `ordered-map.test.yo`; `bool` and `Range` in
`tests/prelude.test.yo`.
