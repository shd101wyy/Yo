# The origin totality audit reports a store through a raw pointer

**Severity:** S2: develop's `test.yml` job "Origins corpus, unsound programs, origin totality (G-A, G-B, G-E)" fails (run 50838178965), so develop is red. It is a false finding of the audit, not a hole in the checker.

Found 2026-12-22 on develop `056aeee4c2` (#2601, C1 opens `ArrayList`).

## Symptom

`YO=/tmp/yo-stage1 bash scripts/check-origin-sinks.sh --totality`:

```text
  tests/origins/corpus: rc=1, 4 line(s)
  [origin-totality] sink place-write file:///…/std/collections/array-list.yo:354:36 value
  [origin-totality] sink place-write file:///…/std/collections/array-list.yo:367:36 value
origin totality: 2 distinct finding(s); the gate is 0
```

The two lines are `consume(target_ptr.* = value)` in `ArrayList.push`.
Seventeen corpus rows produce them, each of which pushes a reference into a
list (`words`, `push-inside-union`, `list-mut-two-pushes`, …). A minimal
reproducer needs no collection:

```yo
pragma(Pragma.AllowUnsafe);
_put :: (fn(p : *(&i32), v : &i32) -> unit)({
  p.* = v;
});
main :: (fn() -> unit)({
  ()
});
export(main);
```

`YO_AUDIT_ORIGIN_TOTALITY=1 yo check` prints:

```text
[origin-totality] sink place-write tmp/tot-raw.yo:3:9 v
```

## Root cause

The place-write sink in `src/evaluator/exprs/assignment.yo` audits every
origin-carrying value it stores. A place reached through a raw-pointer
dereference has no root binding: decision `raw-pointer-no-origin` (R0) makes
the pointee the unsafe boundary. So neither `store_through_mut_join` nor
`place_write_join` runs there, `origin_of` is never asked, and the audit
finds no memo. `origin_of` already treats such a place as rooted nowhere
(`_origin_push_lend` returns nothing behind a raw pointer). The audit was
the one sink that did not.

The origin is accounted for. `push(self : &mut Self, value : T)` stores into the buffer that
`self`'s type argument types. The caller's argument join records
the value's origin in the list's flow set, which is what C1
(`N2c-arraylist`) relies on. The rows' verdicts (corpus today, 152/152) are
unchanged. Before C1, no audited target stored an origin-carrying value through
a raw pointer, so the false finding was latent since R0.

## Fix

The place-write audit skips a place whose chain dereferences a raw pointer
(`_lend_crosses_raw_pointer`, the test `origin_of` already uses). The
totality run is the gate: 2 findings before, 0 after.
