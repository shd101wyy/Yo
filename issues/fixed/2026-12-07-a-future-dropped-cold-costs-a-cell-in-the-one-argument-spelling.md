# A future dropped cold costs a cell in the one-argument spelling

**Severity:** S2 — a program written in the one-argument forms (`Future(T)`, `io.await(f)`) allocates a cell for every future it awaits outside `io.async`, where the two-argument spelling allocates none, so the AFA-3b guarantee of `plans/backlog/ALLOCATION_FREE_ASYNC.md` (an await outside `io.async` keeps its future's cell on the C stack) holds only in the two-argument spelling; since ERRORS_AS_VALUES E-6b the whole tree and `std` use the one-argument spelling, and the four cli cases that pin the property are red with it. The title and the first reading of the stats line below blame the futures that are dropped; that reading is wrong (see "Root cause"): they cost no cell in either spelling. The file keeps the name it was filed under.

Filed 2026-12-07 by lane v85-e6b (ERRORS_AS_VALUES E-6b), while reading
golden diffs before re-recording them. **Status: FIXED** the same day by lane
v85-afa6 (`v0285/fix-cold-future-cell`), round A's row 12. Until the fix
lands, the round-A union keeps the four fixtures named below in the
two-argument spelling (they still compile in v0.2.85), so the battery stays
green and the four tests keep guarding the spelling that works; the fix is
what lets the sweep take them.

E-6a (`plans/reference/ERRORS_AS_VALUES.md` §3) says both spellings are
accepted and mean the same thing: `Future(T)` is the row `Io`, and
`io.await(f)` takes the receiver as its bundle. They did not behave the same.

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
two, and drops the other two without starting them (`_cold_machine`, a state
machine, and `_cold_plain`, a future with no await). Filed as: "the two it
drops each cost a cell in the one-argument spelling". They do not: the two
cells are the two it awaits (`_cold_machine` and `_cold_plain` are the capture
structs by value on `main`'s C stack in both spellings, dropped in place).

### The two mixed spellings

Same fixture, same binary, one kind of spelling changed at a time. The row
is the awaited future's declared type; the await is how `io.await` is spelled.

| The rows | The awaits | `sm_cells` / `sync_cells` |
| --- | --- | --- |
| `Future(usize)` | one-argument | 1 / 1 |
| `Future(usize, Io)` | two-argument | 0 / 0 |
| `Future(usize)` | two-argument, `io.await(f(io), io)` | 1 / 1 |
| `Future(usize, Io)` | one-argument | 0 / 0 |

The last row was filed as 1 / 1; measured by the coordinator and by the
fixing lane it is 0 / 0, the same as the second. The declared row alone
decides.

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

Here the row spelling alone decides. The program with only the cold future
(`_cold := machine(io);`, nothing awaited) reports `sm_cells=0 sync_cells=0`
in both spellings, and the program with only the await reports the first
table's counts. The cell is the awaited future's.

## The four cases

| Case | Golden | Before the fix, with the swept fixture |
| --- | --- | --- |
| `a-future-dropped-cold-costs-no-cell` | `sm_cells=0 sync_cells=0 io_cells=1 ... cells_per_task=0.50` | `sm_cells=1 sync_cells=1 io_cells=1 ... cells_per_task=1.50` |
| `a-scoped-child-costs-no-cell` | `sm_cells=1 sync_cells=0 io_cells=5 ... cells_per_task=1.20` | `sm_cells=2 sync_cells=0 io_cells=5 ... cells_per_task=1.40` |
| `a-static-await-starts-its-child-in-the-parents-frame` | `sm_cells=2 sync_cells=0 io_cells=2 ... cells_per_task=2.00` | `sm_cells=4 sync_cells=0 io_cells=2 ... cells_per_task=3.00` |
| `async-stats-line-under-the-env-var` | `sm_cells=1 sync_cells=0 io_cells=1 ... cells_per_task=0.67` | `sm_cells=3 sync_cells=0 io_cells=1 ... cells_per_task=1.33` |

Their goldens are the correct expectation. Recording the higher counts would
hide this behind a green battery, so they were not re-recorded.

## Root cause

The emitted C of each case, in both spellings, shows it. The futures dropped
cold cost no cell in either spelling: `_cold_machine` and `_cold_plain` are
the `io.async` value (`<block>_fut_t`, the captures by value) on `main`'s C
stack, and their drop is a drop of the captures in place. What differs between
the spellings is the two awaits.

1. **An await outside `io.async` keeps its cell on the C stack only for a
   future whose row is `Io`.** `generate_await` (`src/codegen/exprs/await.yo`)
   lowers an `io.await` outside a state machine: the awaited future's value
   starts in a cell that `run_until` drives (AFA-3b). The cell is a C local
   (`__yo_stack_cell_...`, `<cell>_init`, `__yo_sm_stack_release`) when the
   future's row is `Io`, the call's bundle is a prelude `Io` and embedding is
   on; otherwise it is the constructor's heap cell (`__yo_new_<block>(...)`),
   which is what `sm_cells` and `sync_cells` count. The row test was an
   inline copy of the row predicate: exactly one effect, the prelude's `Io`.
2. **A one-argument `Future(T)` carries no effect.** `evaluate_future_type`
   (`src/evaluator/types/future-trait.yo`) builds the trait's effect lists
   from the arguments after the first, and the one-argument spelling has
   none. A future's declared type is what the await reads, so a call of a
   function declared `-> Impl(Future(usize))` failed the test whichever way
   the await was spelled, and its cell went to the heap. The start counters
   did not move: the cell is started either way.
3. **Every extra cell of the four cases is such an await.** The first case:
   two, in `main`. The scoped case: one, `main`'s await of `pair`. The static
   case: two, `main`'s awaits of `outer` and `count`. The stats case: two,
   `main`'s await of `two` and its await of `Channel.send`, whose declaration
   the E-6b sweep also made one-argument (so the two-argument spelling of that
   case's own rows still costs one cell). A diff of the emitted C per case,
   between the spellings, changes only those lines; the embedded frames and
   the scoped children are the same in both.

This is the one place the lowering reads a future type's row to place a cell.
The E-6a step taught the ruling to the two readers beside it and not to this
one: `emit_view_io_injection` (`src/codegen/async/state-machine.yo`) gives a
future whose trait names no effect the call's `Io`, and the type checker
accepts a bundle-less view only over a row that is the prelude's `Io`
(`future_view_drops_only_io`, `src/types/compatibility.yo`). The other two
callers of `frame_row_is_io` (the `embeddable` of an `io.async` block in
`src/codegen/exprs/async.yo`) read the builtin's own type, which always names
its `E`.

## Fix

`frame_row_is_io` (`src/types/guards.yo`) is true for a row that names no
bundle as well as for a row naming exactly the prelude's `Io`: E-6a rules
that `Future(T)` means the row `Io`. `generate_await` calls it where it had
its own copy. The stack cell's other conditions are unchanged: the operand is
an `io.async` future's value and the call's bundle is a prelude `Io`.

Such a future comes from a block whose row is `Io` (the checker's rule above),
so the cell it starts is the one the two-argument spelling starts, and the
injection that follows, `emit_view_io_injection`, writes the call's `Io` at
the cell's `io_offset`, which is that block's parameter slot.

## Test

The four cases above on the swept fixtures, against their recorded goldens.
Before the fix, on the stage 1 built from `802d043eb`, they read
`PASS 0 GOLDEN-DIFF 4`.

A fifth case isolates the property from everything else the four measure:
`tests/cli-cases/a-sync-await-costs-the-same-in-both-future-spellings`. One
state machine and one no-await future per row spelling, each row awaited both
ways, no I/O:

```yo
{ println } :: import("std/fmt");

machine :: (fn(n : i32, io : Io) -> Impl(Future(i32)))(
  io.async({ n }(io : Io) => {
    _ := io.await(io.async((io : Io) => i32(0)));
    n
  })
);
machine_io :: (fn(n : i32, io : Io) -> Impl(Future(i32, Io)))(
  io.async({ n }(io : Io) => {
    _ := io.await(io.async((io : Io) => i32(0)));
    n
  })
);
plain :: (fn(n : i32, io : Io) -> Impl(Future(i32)))(io.async({ n }(io : Io) => n));
plain_io :: (fn(n : i32, io : Io) -> Impl(Future(i32, Io)))(io.async({ n }(io : Io) => n));

main :: (fn(io : Io) -> unit)({
  a := io.await(machine(i32(1), io));
  b := io.await(machine_io(i32(2), io), io);
  c := io.await(plain(i32(3), io), io);
  d := io.await(plain_io(i32(4), io));
  println(`result: ${a + b + c + d}`);
});
export(main);
```

Before the fix (the same stage 1) the two one-argument rows cost a cell each:

```text
yo: async-stats sm_cells=1 sync_cells=1 io_cells=0 cell_starts=4 embedded_starts=2 fused_awaits=0 spawns=0 roots=4 cells_per_task=0.50
result: 10
```

The golden counts none:

```text
yo: async-stats sm_cells=0 sync_cells=0 io_cells=0 cell_starts=4 embedded_starts=2 fused_awaits=0 spawns=0 roots=4 cells_per_task=0.00
result: 10
```

## Verification

The gate results of the fixing branch are in its PR body until this section
is completed with them: the seed's `yo check ./src --std-path ./std` on the
final tip, the stage 1 built from it, and with that stage 1 the five cases
above, the async language files (`tests/async-await.test.yo` and the six
under `tests/async/` and `tests/io/`), `yo fmt --check`,
`scripts/check-issue-refs.sh`, `scripts/check-docs.py` and
`scripts/check-embedded-yo.sh`.
