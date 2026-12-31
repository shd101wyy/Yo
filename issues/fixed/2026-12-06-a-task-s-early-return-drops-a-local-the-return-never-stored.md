# A task's early return drops a local the return never stored

**Status:** fixed (in v0.2.92 or earlier; the commit was not looked for). Test: `tests/move-only.test.yo`, "a task's early return drops no local it never stored".

**Severity:** S2 — inside an `io.async` body, a `return` taken through `try`'s failure arm (or the `match` it expands to) releases the slot of the local that arm was initializing, although nothing was ever stored there: the local's `Drop` runs on a zeroed value. The same body in a plain function releases nothing. A `Drop` that acts on a field (a descriptor, an address) acts on zero.

- Filed: 2026-12-06 by lane v85-e6b (ERRORS_AS_VALUES E-6b), converting
  `tests/move-only.test.yo`'s "an aborted task does not drop a local it never stored" from a throw to `try`:
  its counter read one dispose where no value was made.
- Reproducer: `issues/repros/2026-12-06-a-task-s-early-return-drops-a-local-the-return-never-stored.yo`.
- Compiler: v0.2.84 (the seed) and a v0.2.85 tree built from it print the same.

## Symptom

```text
$ yo compile issues/repros/2026-12-06-a-task-s-early-return-drops-a-local-the-return-never-stored.yo --std-path ./std --optimize 2 -o /tmp/er && /tmp/er
sync try: drops 0 (expected 0)
task try: drops 1 (expected 0)
task match: drops 1 (expected 0)
```

## Reproducer

```yo
_fail :: (fn() -> Result(_MoFd, i32))(Result(_MoFd, i32).Err(i32(-1)));
_by_try :: (fn(io : Io) -> Impl(Future(Result(i32, i32))))(
  io.async((io : Io) => {
    r := try(_fail());
    io.await(yield_now(io));
    .Ok(r.n)
  })
);
```

`_MoFd` is a struct of one `i32` with a `Drop` that counts its runs. `try`'s failure arm returns from the
body before `r` is bound. `_by_try_sync` (the same body in a plain function) disposes nothing; the task
disposes once. A struct holding an `Rc` behaves the same (one `drop`, no crash): an `Rc` or `Box` field of a
zeroed slot is empty, a plain field is zero.

## Root cause

Not read to the bottom. What is established:

- In a plain function the early-exit drops skip the local (its declaration is not reached), and the abort
  path of a state machine skips a slot it never stored
  (`issues/fixed/2026-10-23-an-aborted-task-runs-a-user-drop-on-a-local-it-never-stored.md`): the sweep drops
  a slot with a move flag only while the flag says it holds a value (`_unless_moved_out`,
  `src/codegen/exprs/async.yo`), and a `Drop` struct of plain fields has no move flag.
- A `return` inside the body takes another path: the drops pending at the `return`. They include `r`'s slot,
  because the slot is a local of the state segment the `return` is evaluated in; that the `return` is part
  of the slot's own initializer is not seen.

The shape is the one `yo fix --errors-as-values` writes for every converted call
(`match(.., .Ok(v) => v, .Err(c) => return(.Err(c)))`), so a converted async function whose bound local has a
`Drop` runs it once per failure.

## Fix direction

A slot's drop at a `return` is owed only once the slot is stored: the release list of a `return` evaluated
inside the initializer of a slot local must not carry that slot (as the plain function's does not), or the
slot must start marked empty until its store, as the abort sweep's is. A test with the reproducer's three
cases goes with the fix.
