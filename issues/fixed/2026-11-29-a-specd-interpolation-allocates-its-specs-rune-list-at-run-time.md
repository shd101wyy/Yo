# A spec'd interpolation allocates its spec's rune list at run time: 7 heap allocations per `${n:>8}`, 5 on v0.2.80

**Severity:** S3 — a performance observation: every `${x:spec}` part of a template allocates one `ArrayList(rune)` for its spec at run time, on top of what formatting the value costs; one `println` of 40 `${n:>8}` parts makes 291 heap allocations where v0.2.80 made 250.

- Filed: 2026-11-29 by the v0.2.81 coordinator, re-measuring the release notes' "heap allocations 343 → 305" on the release tree. That number is Display PR 2's own branch against v0.2.80 and reproduces there; on the union of the release the saving is gone.
- Status: FIXED (v0.2.82): `_scan_spec` walks the spec's bytes in place (a private `_SpecBytes` trait over `str` and `String`, no rune list, no copy of the `&str` in `parse`). `validate` reports the same rune index as before: it counts the runes before the stop's byte offset.
- Reproduces on the stage 1 built from `04d71a78f` (the v0.2.81 union). On Display PR 2's branch alone (`4363e0126`): 251. On the v0.2.80 seed: 250.
- No duplicate: no doc under `issues/` names `_spec_runes` or `spec_begin`.

## Reproducer

`issues/repros/2026-11-29-a-specd-interpolation-allocates-its-specs-rune-list-at-run-time.yo`: a `println` of a template with 40 `${n:>8}` parts. The control is
`issues/repros/2026-11-29-a-specd-interpolation-allocates-its-specs-rune-list-at-run-time-unspecd.yo`, the same line with `${n}` 40 times. Build each with `--allocator system` and run each
under valgrind; the line to read is `total heap usage`.

## Output

| build | 40 × `${n}` | 40 × `${n:>8}` |
| --- | --- | --- |
| v0.2.80 seed | 51 allocs | 250 allocs |
| Display PR 2 alone (`4363e0126`) | 11 | 251 |
| the v0.2.81 union (`04d71a78f`) | 11 | 291 |

An unspec'd part went from about one allocation to none (Display PR 1's one formatter per template). A spec'd `${n:>8}`
went from 5 allocations to 6 on Display PR 2 and to 7 on the union: one per part is the rune list below. Display PR 2's own
probe (40 valid spec forms of every kind, `${pi:e}` removed because the union rejects it as E0931) reads
339 → 301 → 341 with byte-identical output.

## Root cause

`std/fmt/spec.yo`. The compile-time check (E0931) made `validate` and `parse` share one grammar walk, `_scan_spec`, and that
walk reads an `ArrayList(rune)`. `_spec_runes` builds the list for every call, so `FormatSpec.parse`, which runs for every
spec'd part of a template, allocates once per part. `validate` runs at compile time and may allocate; `parse` need not.
The sixth allocation of a spec'd part on Display PR 2 was not traced.

## Fix (for the next release)

`_scan_spec` walks the spec `String` in place: its grammar is ASCII except a fill rune, which is one leading rune before an
alignment. `validate` may keep its list. The table above, re-measured, is the test.

## Result

The reproducer on the tree with the fix, `--allocator system`, valgrind `total heap usage` (the `${n}` control is unchanged):

| build | 40 × `${n}` | 40 × `${n:>8}` |
| --- | --- | --- |
| the v0.2.81 union (`0eace61eb` std) | 11 allocs | 291 allocs |
| this fix | 11 allocs | 171 allocs |

Three allocations per spec'd part are gone: the `ArrayList(rune)`, the `String.clone()` that fed its iterator, and the `String.from(spec)` copy `parse` made of its `&str`. Output is byte-identical. The remaining four per part (`spec_end`'s `substring` of the body and the padding writes) are outside `_scan_spec` and untraced here.

The test: `tests/format-specs.test.yo`, "the scan walks the spec's bytes in place" (a multibyte fill decoded whole, `SpecInvalid.at` a rune index after a multibyte fill), which passes on the old and the new std alike; an allocation count has no in-process probe for `String`'s own buffers, so the count above is the measurement.
