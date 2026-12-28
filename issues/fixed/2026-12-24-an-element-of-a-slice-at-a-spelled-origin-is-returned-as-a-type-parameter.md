# An element of a slice at a spelled origin is returned, or stored, as a type parameter

**Severity:** S1 — a generic function may hand out an element of `&[&(i32, p)]` as its `T`; the caller relates the result to another argument and reads freed memory.

**Status:** Fixed in v0.2.96: the loan-facts pass decides (`plans/backlog/LOAN_FACTS_PASS.md` §8.5, item 2) and refuses it. Tests: `tests/origins/facts/review/f05-slice-element-as-t.yo` (E0923).

- Filed: 2026-12-24. Found by an independent review of the borrow rules (the review's hole H5); the
  programs are the reviewer's, kept as written.

## Reproducer

`tests/origins/facts/review/f05-slice-element-as-t.yo`.

```yo ignore
get :: (fn(generic(T : Type, p : Origin), d : T, xs : &[&(i32, p)]) -> Option(T))(.Some(xs(usize(0))));
```

## What happens

develop accepts the program and it is a `heap-use-after-free` under `--sanitize address` (the reviewer's run with
a develop build; v0.2.92 has no slice index and refuses the program for that). The store into `&mut Option(T)` is
the same hole.

## Root cause

As for a value of another type parameter (`2026-12-24-a-value-of-one-type-parameter-is-returned-as-another`): an
entry for a read the checker could not follow (`[]` or `?` in its steps) is accepted at a type variable. The
earlier fix closed the hole at spelled destinations only.

## Where it closes

The facts pass rejects `get`'s body under rule N1 (E0923, `f05-slice-element-as-t.yo:7`): the element's origin
`'p` flows into the result's `'T.0`. Closed by the facts pass at B4.

## Test

The unit `review/f05-slice-element-as-t` of `scripts/yir-facts-gate.sh --only review` expects E0923 of the pass; its
`hole` row in `tests/origins/facts/DISAGREEMENTS.tsv` names this file.
