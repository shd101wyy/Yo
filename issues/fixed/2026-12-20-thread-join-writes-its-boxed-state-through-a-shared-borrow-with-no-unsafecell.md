# Thread.join writes its boxed state through a shared borrow with no UnsafeCell

**Severity:** S2 — shipped std code breaks decision `unsafe-cell` (a write through `&T` is defined only inside an `UnsafeCell`): `Thread(T).join(self : &Self)` marks the handle joined by writing `_joined` in its boxed `_ThreadState(T)`; it is correct today only because the state happens to sit behind a `Box`.

- Filed: 2026-12-20 by lane `v91-k1-census`, while reading the std interior-mutability census gate's findings (`tests/internal/std-interior-mutability-census.test.yo`); fixed in the same PR.
- Status: fixed. The state is `Box(UnsafeCell(_ThreadState(T)))`.

## Reproducer

`std/thread.yo` before the fix (develop `de08004c15`):

```yo ignore
Thread :: (fn(comptime(T) : Type, where(T <: Send)) -> comptime(Type))(
  struct(_cell : Box(_ThreadState(T)))
);
// …
  join : (fn(self : &Self) -> T)({
    assert(!self._cell.*._joined, "Thread.join: this thread was already joined");
    st := addr_of(self._cell.*);
    unsafe(consume(st.*._joined = true));
    // …
```

The census gate names the write as the body of a `&Self` method that writes `self` (pre-correction run of
2026-12-20: `Thread(T : (Send))/1.join`). After the gate's walk reads the prelude's `Arc` as a counted handle, it no
longer NAMES `Thread`: its `T` is stored only behind the `Channel(T)`'s `Arc`, so the nominal passes by the second
disjunct (it carries no origin). The gate's writer control `Thread/1.join` is the regression test instead: it
requires the body to be a writer AND the nominal to hold the primitive, and it failed before the fix
(census run 1, verbatim):

```text
CONTROL FAILED: Thread/1.join (thread.yo) wants cell: writer_free=false cell=false origin=false
```

## Root cause

The same defect as `BufReader`/`BufWriter`
(`issues/fixed/2026-12-20-bufreader-and-bufwriter-write-their-boxed-state-through-a-shared-borrow-with-no-unsafecell.md`):
a `&Self` method writes state that is not under the primitive. Decision `unsafe-cell` makes such a write
undefined. S2, not S1: a by-value `&Self` copies the `Box` pointer, so the write lands in the one heap state, which
holds a thread handle, a `bool` and a channel (no reference); `Thread` is `!Sync`. Not S3: unbox the state without
the cell and the `_joined` mark is lost, so a second `join` would join a joined thread (undefined in
`pthread_join`).

## Fix

`std/thread.yo`: `struct(_cell : Box(UnsafeCell(_ThreadState(T))))`; a `_state` member returns
`UnsafeCell(_ThreadState(T)).raw_get(addr_of(self._cell.*))`; `join` and `is_joined` read and write through it
inside `unsafe(…)`. No ABI or API change; the explicit `!Sync()` impl stays.

## Verification

- Census run 2 (after the fix): the writer control `Thread/1.join` passes (a writer on a nominal that holds the
  primitive).
- The thread tests (one file per `yo test` call) are green; files and counts in the PR.
