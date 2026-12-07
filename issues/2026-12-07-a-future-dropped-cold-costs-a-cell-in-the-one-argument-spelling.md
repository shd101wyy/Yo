# A future dropped cold costs a cell in the one-argument spelling

**Severity:** S2 — a future made and dropped before it starts allocates its cell when it is spelled in the one-argument forms (`Future(T)`, `io.await(f)`), so AFA-2's "a future is its captures until it starts" (`plans/backlog/ALLOCATION_FREE_ASYNC.md`) holds only in the two-argument spelling; since ERRORS_AS_VALUES E-6b the whole tree and `std` use the one-argument spelling, and the four cli cases that pin the property are red with it.

Filed 2026-12-07 by lane v85-e6b (ERRORS_AS_VALUES E-6b), while reading
golden diffs before re-recording them. **Status: OPEN.** The coordinator
assigned the fix to the AFA-6 lane (round B), which built the cell accounting
and the cold-drop optimisation. Until it lands, the round-A union keeps the
four fixtures named below in the two-argument spelling (they still compile in
v0.2.85), so the battery stays green and the four tests keep guarding the
spelling that works; the fix re-sweeps them as its regression test.

E-6a (`plans/backlog/ERRORS_AS_VALUES.md` §3) says both spellings are
accepted and mean the same thing: `Future(T)` is the row `Io`, and
`io.await(f)` takes the receiver as its bundle. They do not behave the same.

## Reproducer

One binary (the stage 1 built from `802d043eb`), one program:
`tests/cli-cases/a-future-dropped-cold-costs-no-cell`, whose fixture the E-6b
sweep rewrote to the one-argument forms.

```bash
cp -r tests/cli-cases/a-future-dropped-cold-costs-no-cell/fixture <scratch>
cd <scratch> && YO_STD=<tree>/std YO_ASYNC_STATS=1 yo build run
```

```text
yo: async-stats sm_cells=1 sync_cells=1 io_cells=1 cell_starts=2 embedded_starts=0 fused_awaits=1 spawns=0 roots=2 cells_per_task=1.50
result: 9
```

The same binary, the same program with the fixture as it was before the
sweep (`git show ea751b0da:tests/cli-cases/a-future-dropped-cold-costs-no-cell/fixture/src/main.yo`:
`Impl(Future(usize, Io))` and `io.await(f(io), io)`):

```text
yo: async-stats sm_cells=0 sync_cells=0 io_cells=1 cell_starts=2 embedded_starts=0 fused_awaits=1 spawns=0 roots=2 cells_per_task=0.50
result: 9
```

That line is the recorded golden. The program makes four futures and awaits
two; the two it drops without starting (`_cold_machine`, a state machine, and
`_cold_plain`, a future with no await) each cost a cell in the one-argument
spelling.

### The two mixed spellings

Same fixture, same binary, one kind of spelling changed at a time:

| The rows | The awaits | `sm_cells` / `sync_cells` |
| --- | --- | --- |
| `Future(usize)` | one-argument | 1 / 1 |
| `Future(usize, Io)` | two-argument | 0 / 0 |
| `Future(usize)` | two-argument, `io.await(f(io), io)` | 1 / 1 |
| `Future(usize, Io)` | one-argument | 1 / 1 |

### A minimal program

`src/main.yo` with the case's `build.yo`:

```yo
{ println } :: import("std/fmt");
{ yield_now } :: import("std/async/waker");
machine :: (fn(io : Io) -> Impl(Future(usize)))(
  io.async((io : Io) => {
    io.await(yield_now(io));
    usize(1)
  })
);
main :: (fn(io : Io) -> unit)({
  _cold := machine(io);
  a := io.await(machine(io));
  println(`result: ${a}`);
});
export(main);
```

| `machine`'s row | The awaits | `yo: async-stats` |
| --- | --- | --- |
| `Future(usize)` | one-argument | `sm_cells=1 sync_cells=0 io_cells=1 cell_starts=1 embedded_starts=0 fused_awaits=1 spawns=0 roots=1 cells_per_task=2.00` |
| `Future(usize, Io)` | two-argument | `sm_cells=0 sync_cells=0 io_cells=1 cell_starts=1 embedded_starts=0 fused_awaits=1 spawns=0 roots=1 cells_per_task=1.00` |
| `Future(usize, Io)` | one-argument | `sm_cells=0 sync_cells=0 io_cells=1 cell_starts=1 embedded_starts=0 fused_awaits=1 spawns=0 roots=1 cells_per_task=1.00` |
| `Future(usize)` | two-argument | `sm_cells=1 sync_cells=0 io_cells=1 cell_starts=1 embedded_starts=0 fused_awaits=1 spawns=0 roots=1 cells_per_task=2.00` |

Here the row spelling alone decides: the cold `machine` costs a cell when its
type is `Impl(Future(usize))` and none when it is `Impl(Future(usize, Io))`,
whichever way the awaits are spelled. In the four-future fixture each mixed
spelling still costs.

## The four cases

| Case | Golden | Run with the swept fixture |
| --- | --- | --- |
| `a-future-dropped-cold-costs-no-cell` | `sm_cells=0 sync_cells=0 io_cells=1 ... cells_per_task=0.50` | `sm_cells=1 sync_cells=1 io_cells=1 ... cells_per_task=1.50` |
| `a-scoped-child-costs-no-cell` | `sm_cells=1 sync_cells=0 io_cells=5 ... cells_per_task=1.20` | `sm_cells=2 sync_cells=0 io_cells=5 ... cells_per_task=1.40` |
| `a-static-await-starts-its-child-in-the-parents-frame` | `sm_cells=2 sync_cells=0 io_cells=2 ... cells_per_task=2.00` | `sm_cells=4 sync_cells=0 io_cells=2 ... cells_per_task=3.00` |
| `async-stats-line-under-the-env-var` | `sm_cells=1 sync_cells=0 io_cells=1 ... cells_per_task=0.67` | `sm_cells=3 sync_cells=0 io_cells=1 ... cells_per_task=1.33` |

Their goldens are the correct expectation. Recording the higher counts would
hide this behind a green battery, so they are not re-recorded.

## Root cause

Not located. What the two tables show: the cold-drop path that releases a
dropped future's captures without allocating its cell is taken for a future
typed `Impl(Future(T, Io))` and not for one typed `Impl(Future(T))`, and in a
program with several producers the one-argument await costs as well. The
cell accounting and the await analysis (`src/evaluator/async/await-analysis.yo`,
`src/codegen/async/`) read the future type and the await call by their shape;
`io.await(f)` reaches them as a rewrite of `io.await(f, io)` (`ast_has_rewrite`).

## Test

The four cases with their fixtures in the one-argument spelling, as the E-6b
branch has them (`git show 8510e467d:tests/cli-cases/a-future-dropped-cold-costs-no-cell/fixture/src/main.yo`):
they pass once the fix lands, and the minimal program above reports
`sm_cells=0` in all four spellings.
