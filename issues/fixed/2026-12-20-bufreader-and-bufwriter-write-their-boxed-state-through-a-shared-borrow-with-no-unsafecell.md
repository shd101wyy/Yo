# BufReader and BufWriter write their boxed state through a shared borrow with no UnsafeCell

**Severity:** S2 — shipped std code breaks decision `unsafe-cell` (a write through `&T` is defined only inside an `UnsafeCell`): eleven `&Self` methods of `BufReader(R)` and `BufWriter(W)` write the reader's cursor and the writer's buffer through `self : &Self`; no output is wrong today only because the state happens to sit behind a `Box`.

- Filed: 2026-12-20 by lane `v91-k1-census`, from the first run of the std interior-mutability census gate (`tests/internal/std-interior-mutability-census.test.yo`); fixed in the same PR.
- Status: fixed. The state is `Box(UnsafeCell(_BufReaderState))` / `Box(UnsafeCell(_BufWriterState))`.

## Reproducer

The census gate itself, on the tree before the fix (`std/io/bufio.yo` as of develop `de08004c15`):

```bash
YO_TEST_LEAK_VERDICT=0 yo test tests/internal/std-interior-mutability-census.test.yo --parallel 1 --std-path ./std
```

It printed eleven findings and failed, and the two writer controls for these types failed their "holds the primitive" half (census run 1, verbatim; the module path shortened to the repository-relative one):

```text
CENSUS-FINDING: BufReader(R : (Read))._fill (std/io/bufio.yo) | recv=&Self pattern | write=[W3 __yo_imm(...)] | cell=false origin=true
CENSUS-FINDING: BufWriter(W : (Write))._flush_buf (std/io/bufio.yo) | recv=&Self pattern | write=[W3 __yo_imm(...)] | cell=false origin=true
CENSUS-FINDING: BufReader(R : (Read)).read_until (std/io/bufio.yo) | recv=&Self pattern | write=[W3 __yo_imm(...)] | cell=false origin=true
CENSUS-FINDING: BufReader(R : (Read)).read_line (std/io/bufio.yo) | recv=&Self pattern | write=[W3 __yo_imm(...)] | cell=false origin=true
CENSUS-FINDING: BufReader(R : (Read)).read (std/io/bufio.yo) | recv=&Self pattern | write=[W3 __yo_imm(...)] | cell=false origin=true
CENSUS-FINDING: BufReader(R : (Read)).read_to_end (std/io/bufio.yo) | recv=&Self pattern | write=[W3 __yo_imm(...)] | cell=false origin=true
CENSUS-FINDING: BufReader(R : (Read)).read_to_string (std/io/bufio.yo) | recv=&Self pattern | write=[W3 __yo_imm(...)] | cell=false origin=true
CENSUS-FINDING: BufReader(R : (Read)).read_exact (std/io/bufio.yo) | recv=&Self pattern | write=[W3 __yo_imm(...)] | cell=false origin=true
CENSUS-FINDING: BufWriter(W : (Write)).write (std/io/bufio.yo) | recv=&Self pattern | write=[W3 __yo_imm(...)] | cell=false origin=true
CENSUS-FINDING: BufWriter(W : (Write)).flush (std/io/bufio.yo) | recv=&Self pattern | write=[W3 __yo_imm(...)] | cell=false origin=true
CENSUS-FINDING: BufWriter(W : (Write)).write_all (std/io/bufio.yo) | recv=&Self pattern | write=[W3 __yo_imm(...)] | cell=false origin=true
CONTROL FAILED: BufReader/1._fill (io/bufio.yo) wants cell: writer_free=false cell=false origin=true
CONTROL FAILED: BufWriter/1._flush_buf (io/bufio.yo) wants cell: writer_free=false cell=false origin=true
```

Each row's `write=[…]` column names the FIRST write form the certificate met, here the capture-list borrow
`__yo_imm(…)` of `io.async({ self : &self.* } …)`, a compiler form run 1's reviewed heads did not list yet (it is
listed now). Each body also writes the state for real (`unsafe(consume(st.*._pos = scan))`, `st.*._buf.push(…)`,
`st.*._buf.clear()`), which is why the rows stay after the form is listed and leave only with the fix.

## Root cause

`BufReader(R) :: struct(_inner : R, _st : Box(_BufReaderState))` and `BufWriter(W)` alike. `_state` handed out
`addr_of(self._st.*)` and the methods wrote through it: `_fill` (the buffer, `_pos`, `_filled`), `read_until` and
`read` (`_pos`), `_flush_buf` (`_buf.clear()`), `write` (`_buf.push`), and the provided `read_line`,
`read_to_end`, `read_to_string`, `read_exact`, `write_all` and `flush`, which call them. Decision `unsafe-cell`
(`std/prelude.yo`, the `UnsafeCell` doc) makes such a write undefined: only the primitive's interior may be
written through a shared borrow. Both of the gate's disjuncts fail honestly: no `UnsafeCell`, and `_inner : R` is
inline, so the nominal carries `R`'s origins.

Why S2 and not S1: no memory is unsafe and no output is wrong at this head. The only consumers of the primitive are
the by-value `&T` ABI and the E0909 wall; a by-value `&Self` copies the `Box` pointer, so every write still lands in
the one heap state, which holds bytes and counters (no reference); both types are `!Sync`. Why not S3: the
correctness rests on one accident the compiler does not check — the state is boxed. Inline it without the cell
(the natural cleanup once K1 gives `Cell` an inline form) and every write through `&Self` lands in a by-value copy
and is silently lost; it becomes S1 that day.

## Fix

`std/io/bufio.yo`: the state is `Box(UnsafeCell(_BufReaderState))` / `Box(UnsafeCell(_BufWriterState))`, the
spelling `Cell`, `RefCell` and the async `Mutex` use; `_state` is
`UnsafeCell(_BufReaderState).raw_get(addr_of(self._st.*))`; every read of the state goes through `st :=
self._state()` inside `unsafe(…)`; `into_parts` unwraps the cell. No ABI change (the cell is behind the box) and no
API change; the explicit `!Sync()` impls stay.

## Verification

- Census run 2 (after the fix): no finding; the controls `BufReader/1._fill` and `BufWriter/1._flush_buf` pass as
  writers on a nominal that holds the primitive.
- `tests/io/bufio.test.yo`, `tests/io/async-traits.test.yo` (one file per `yo test` call): green, counts in the PR.
