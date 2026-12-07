# `yo fix --errors-as-values` turns an `unwind` that aborts a task into a `return` that completes it

**Severity:** S2 — the migration tool changes what a program does, and the result still checks and compiles. In `src/build-runner.yo` it made `yo build` hash a vanished or unreadable input as empty bytes instead of disabling the artifact cache.

- Filed: 2026-12-04 by lane v84-e3bc (ERRORS_AS_VALUES E-3b), from a report of lane v84-e4b.
- Status: **retired with E-4d (2026-12-06)**: `yo fix --errors-as-values` is deleted with its tool
  (`src/fix-errors-as-values.yo`) once the last definitions were converted; this record stays for the
  history of the conversion. Before that: open for the tool. The four `src/build-runner.yo` sites the E-3b run rewrote are fixed by hand on E-3b (`v0284/e3b-fs`); `tests/internal/build-runner.test.yo` "artifact stamp: an input the depfile names that is gone disables the cache" covers them.

## Reproducer

```yo
{ ArrayList } :: import("std/collections/array-list");
{ Exception, IoExn } :: import("std/error");
{ Path } :: import("std/path");
{ read } :: import("std/fs/file");
_read_task :: (fn(path : &String, io : Io) -> Impl(Future(ArrayList(u8), IoExn)))({
  owned := path.clone();
  io.async((e : IoExn) => {
    // The unwind exits the io.async body: the task is aborted, and a join
    // reads it as `.None`.
    swallow := Exception(throw : (_e -> unwind(ArrayList(u8).new())));
    e.io.await(read(Path.new(owned.clone()), e.io), IoExn(io : e.io, exn : swallow))
  })
});
read_or_none :: (fn(path : &String, io : Io) -> Impl(Future(Option(ArrayList(u8)), IoExn)))({
  owned := path.clone();
  io.async((e : IoExn) => {
    t := e.io.spawn(_read_task(owned.clone(), e.io), e);
    e.io.await(t.join(e.io), e.io)
  })
});
```

Once `read` returns a `Result`, the tool writes `_read_task`'s body as

```yo ignore
    match(e.io.await(read(Path.new(owned.clone()), e.io), e.io), .Ok(v) => v, .Err(_e) => return(ArrayList(u8).new()))
```

The task now completes with an empty list, so `read_or_none` of a missing file
is `.Some([])` where it was `.None`. Nothing reports the change.

## Cause

`src/fix-errors-as-values.yo` rewrites a catch handler
`h := Exception(throw : (p -> unwind(V)))` into the `match` arm
`.Err(p) => return(V)` (`_ev_catch_arm`). That is the same program only where
`unwind` exits a synchronous `fn`. In an `io.async` body an `unwind` aborts the
task (`FutureState.Aborted`): a `join` reads it as `.None`, and an `await`
passes the abort on to the awaiting task. A `return(V)` completes the task with
`V`, so every join site that told the two apart now sees a value.

The E-3b run hit four such tasks in `src/build-runner.yo` (`_read_bytes_task`,
`_read_dir_task`, `_write_string_task`, `_git_output_task`). Each existed only
to turn a thrown failure into a join's `.None`; with `Result`-returning std
calls the failure is a value, so the fix removed the tasks and matches the
`Result` where the join was (`_cache_read_file`, `_read_stamp`,
`_write_stamp`, `_git_version`, the `.yo` walk and the workspace glob). The
other handlers the run converted in `src/`, `std/` and `tests/` are in
synchronous functions, or their body fails an `assert` before the `unwind`.

## Fix direction

The tool reports a catch handler bound inside an `io.async` body instead of
rewriting it (`fix: errors-as-values: <file>:<row>: an unwind here aborts the
task`), so the run exits non-zero and the site is converted by hand. A
cli-case with the reproducer goes with the fix.
