# A field read trusts the origin in a local's inferred type, though the value joined two instances

**Severity:** S1 — a holder that is one of two instances (`cond`, `swap`, `replace`, a generic `pick`, a trait member over two `Self` values) gives up its reference field with one instance's origin; the other's storage ends and the reference is read.

**Status:** Fixed in v0.2.96: the loan-facts pass decides (`plans/backlog/LOAN_FACTS_PASS.md` §8.5, item 2) and refuses it. Tests: `tests/origins/facts/review/extra-aa-a9.yo` (E0911), `tests/origins/facts/review/f08-cond-of-two-instances.yo` (E0911).

- Filed: 2026-12-24. Found by an independent review of the borrow rules (the review's hole H8 and H9); the
  programs are the reviewer's, kept as written.

## Reproducer

`tests/origins/facts/review/f08-cond-of-two-instances.yo`, `f08b-generic-pick-field.yo` (through a generic
`pick`), `extra-aa-a9.yo` (a trait member `merge : (fn(self : Self, other : Self) -> Self)` called through a bound).

```yo ignore
k := V(a)(r : &a.*);
j := V(b)(r : &b.*);
m := cond((b.* == i32(1)) => k, true => j);
o = .Some(m.r);
// `b` ends, `o` is read
```

## What happens

`yo check` accepts `f08-cond-of-two-instances.yo` and `extra-aa-a9.yo` (v0.2.92 and develop), and each built with
`--optimize 2 --sanitize address` reads freed memory:

```text
ERROR: AddressSanitizer: heap-use-after-free on address 0x… at pc 0x… bp 0x… sp 0x…
READ of size 4 at 0x… thread T1
freed by thread T1 here:
previously allocated by thread T1 here:
```

`f08b-generic-pick-field.yo` is E0911 on v0.2.92 and on develop.

## Root cause

`_origin_field_into` (`src/evaluator/utils.yo`) takes `_field_read_instance_names` as the whole answer: the origin
argument written in the local's inferred type (`V(a)` for `m`), and not what the holder was registered with at the
join (`a` and `b`).

## Where it closes

The facts pass gives `m`'s position one variable that both instances flow into, so the loan of `b` reaches `o`:
all three programs are rejected under rule C1 (E0911, at the loan `&b.*`, whose storage ends while `o` is live).
Closed by the facts pass at B4; the tree checker gets no fix of its own.

## Test

The units `review/f08-cond-of-two-instances`, `review/f08b-generic-pick-field` and `review/extra-aa-a9` of
`scripts/yir-facts-gate.sh --only review` expect E0911 of the pass; the `hole` rows of `f08` and `extra-aa-a9` in
`tests/origins/facts/DISAGREEMENTS.tsv` name this file.
