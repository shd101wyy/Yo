# A proved clause that writes a `mut` global may be erased, and the write with it

**Severity:** S2 — no build erases anything yet, so no program is wrong today; the day step KE calls the pass, such a program prints something else (S1).

**Found:** 2026-12-29, while the audit of the proof plan (issue #2910, finding 1) was checked. On develop since #2914.

## Reproducer

`issues/repros/2026-12-29-a-proved-clause-that-writes-a-global-may-be-erased.yo`:

```yo
{ println } :: import("std/fmt");
(mut(calls) : u32) = u32(0);
_counts :: (fn(n : u32) -> bool)({
  calls = u32(7);
  true
});
through_a_call :: (fn(n : u32, ensures(_counts(r) || (r == n))) -> (r : u32))(n);
main :: (fn() -> unit)({
  _a := through_a_call(u32(1));
  a := calls;
  println(`${a}`);
});
export(main);
```

The file in `repros/` has a second function, `directly`, whose clause assigns the global itself. The program prints `7 9`. `yo check --report` says
of both clauses:

```text
g.yo:8:51: through_a_call: ensures: proved
g.yo:12:13: directly: ensures: proved
```

Lowered, proved and asked (`prove_checks`, `erasable_checks`, `erase_checks`, as `tests/internal/prove-erase.test.yo` does it):

```text
through_a_call   check s7: proved true, goes true    erased: 4 of 12 statements left, violations 0
directly         check s3: proved true, goes true    erased: 4 of 8 statements left, violations 0
```

Without the two clauses `calls` stays 0, so the program would print `0 0`.

## Root cause

Three places ask whether a statement writes something outside, and all three look only for a write through a pointer.

- `_Asker.always` (`src/verifier/erasable.yo`): "leaves nothing changed" is `!through_pointer(body, place)`. A `mut` global is a local of
  kind `GlobalMut`, and `_2 = use(const u32 7)` goes through no pointer.
- `Ranges.holds` (`src/yir/erase.yo`), for a write in the clause itself: the same.
- `Ranges.fault`, which rule V13 of the validator uses: `_changes_local` asks that a local that the range changes is used nowhere else *in this
  body*. A global is read by other bodies.

## Fix

One question for all three: does the statement assign a place that goes through a pointer, or whose local is of kind `Global` or `GlobalMut`?
Such a clause stays. In `always` the destination of a call has to be asked too: the arm for a call comes first and does not look at
it (the lowering gives a call a temporary today, so no program was found).

Tests: two functions `stays_for_a_global` and `stays_for_a_global_in_a_call` in `tests/yir/erase/stops.yo`, which
`tests/internal/prove-erase.test.yo` holds to their names. It belongs to step KE and lands before anything calls the pass
(PROOF_KERNEL §11.5, rule 2).
