# The generic-bounds census lists copies and the type variables of built receivers in bounded code as `missing`

**Severity:** S3 — `YO_DEBUG_GENERIC_BOUNDS=census` (a developer instrument) still prints `verdict=missing` for six shapes of correctly bounded code; warning E0634 does not fire for any of them (a copy is the census's alone, and a receiver built from a type variable is not judged in GCM-2), but GCM-3 cannot make the `copy` class an error, nor judge built receivers, until the census is exact for them.

**Found:** 2026-12-08, lane v86-gcm2c, with the stage 1 of `v0286/gcm2-compiler` (the GCM-2 warning). **Status:** OPEN. Split from `issues/fixed/2026-12-07-the-generic-bounds-census-reports-bounded-sites-as-missing.md`, whose shapes (d), (f) and (g) GCM-2 fixed.

## Reproducer

`issues/repros/2026-12-07-gcm2-census-false-positives.yo` checks clean (rc 0) and warns nothing:

```bash
YO_DEBUG_GENERIC_BOUNDS=census yo check issues/repros/2026-12-07-gcm2-census-false-positives.yo --std-path ./std 2>&1 \
  | grep -a 'site=issues/' | grep missing
```

```text
[gb] class=copy verdict=missing member=param recv=A bounds=- via=- resolved=0 direct=1 site=…:21:11
[gb] class=copy verdict=missing member=argument recv=A bounds=- via=- resolved=0 direct=1 site=…:21:11
[gb] class=copy verdict=missing member=argument recv=K bounds=Hash via=- resolved=0 direct=1 site=…:55:22
[gb] class=copy verdict=missing member=argument recv=T bounds={==,!=} via=- resolved=0 direct=1 site=…:71:47
[gb] class=method verdict=missing member=xs recv=_L(K,V:(Clone)) bounds=- via=- resolved=0 direct=0 site=…:89:113
[gb] class=method verdict=missing member=clone recv=V bounds=- via=- resolved=0 direct=0 site=…:89:121
[gb] class=copy verdict=missing member=dup recv=Impl bounds=Future(T) via=- resolved=0 direct=1 site=…:93:39
[gb] class=copy verdict=missing member=argument recv=Impl bounds=Future(T) via=- resolved=0 direct=1 site=…:93:39
```

Over std: 180 `copy` `missing` lines, and `std/collections/hash-map.yo:890`'s `field 0 recv=Item`.

## The shapes

The original issue's table, by its letters:

- (a) a lent operand (`self._hash(&key)`), (b) a `.*` operand of a borrowing operator (`a.* == b.*`),
  (c) a moved-and-reassigned accumulator or a value moved in two disjoint `cond` arms, (h) a future
  captured by an `io.async` closure and awaited once: the copy audit's census arm judges a pending
  copy by byte offset ("read again later in the module") and sees neither borrows, reassignment,
  disjoint paths nor a closure body's read of its own capture.
- (e) a type variable reached through the receiver's own field type (`self.xs(i).1.clone()` under
  `where(V <: Clone)`): the `V` is the struct constructor's binder, whose bounds are empty; the
  census lists it with `direct=0`.
- (i) an associated-type binder a `where` binds (`e.0` on `Item := Tuple(K, V)`): read as a type
  variable with no bounds, `direct=0`.

## Where the fix goes

`src/evaluator/utils.yo`, "The generic-bounds census": (a)–(c) and (h) in `audit_record_copy_trait`'s
census arm (a lent operand, a borrowing parameter, a reassigned local and a closure body's read of
its own capture are not copies); (e) in `gbc_declared_bounds` (map a struct constructor's binder to
the trial's binder of the same position); (i) where the census reads a receiver's type (resolve an
associated-type binder a `where` binds before judging it). A test asserting each line's absence goes
in `tests/internal/generic-bounds-census.test.yo`.
