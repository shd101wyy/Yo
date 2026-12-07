# `yo fix --future-io-row` leaves an await inside an arm the host never evaluates, and reports nothing

**Status: FIXED (2026-12-06).** Fixed in the E-6b lane: the evaluator notes each two-argument await and
spawn in an arm it skips, and the tool reports it and exits non-zero.

**Severity:** S3 — the migration silently skips a two-argument await that sits in a `cond` arm a compile-time-known condition does not select, so a swept tree can still spell `a.await(f, io)`; the tool exits 0 and prints no site, and nothing fails until E-6c makes the second argument an error (for that arm's platform only).

Filed 2026-12-06 by lane v85-e4c2 (ERRORS_AS_VALUES E-4c-2), which ran the
v0.2.84 seed's `yo fix … --future-io-row` over its 17 changed `src/` files
after E-6b's sweep: `src/main.yo`'s `_relink_default_yo` still had
`io.await(write_string(Path.new(&shim), …, io), io)` in its
`if(platform == Platform.Windows, …)` arm. E-6b's own sweep over `src/`
(`fc6db3ea7`) left the same line. The lane edited that one site by hand.

## Reproducer

`tmp/rowfix-arm.yo`:

```yo
{ Path } :: import("std/path");
{ write_string } :: import("std/fs/file");
{ platform, Platform } :: import("std/process");
/// An await in a body the host evaluates: the sweep rewrites it.
_write_live :: (fn(io : Io) -> Impl(Future(unit, Io)))({
  io.async(e => {
    match(io.await(write_string(Path.new(`/tmp/rowfix-live.txt`), `x`, e), io), .Ok(v) => v, .Err(_err) => ())
  })
});
/// An await inside an arm the host never evaluates (`platform` is a compile-time constant):
/// the sweep leaves it and reports nothing.
_write_dead_arm :: (fn(io : Io) -> Impl(Future(unit, Io)))({
  io.async(e => {
    if(platform == Platform.Windows, {
      match(io.await(write_string(Path.new(`/tmp/rowfix-arm.txt`), `x`, e), io), .Ok(v) => v, .Err(_err) => ())
    }, {
      ()
    })
  })
});
export(_write_live, _write_dead_arm);
```

```bash
yo check tmp/rowfix-arm.yo --std-path ./std     # rc=0
yo fix tmp/rowfix-arm.yo --future-io-row --std-path ./std
git diff tmp/rowfix-arm.yo
```

With the v0.2.84 seed the fix prints, with rc=0:

```
fix: future-io-row: made 3 edit(s) in 1 file(s)
```

The three edits are both `Future(unit, Io)` rows and the live await:

```diff
-_write_live :: (fn(io : Io) -> Impl(Future(unit, Io)))({
+_write_live :: (fn(io : Io) -> Impl(Future(unit)))({
-    match(io.await(write_string(Path.new(`/tmp/rowfix-live.txt`), `x`, e), io), .Ok(v) => v, .Err(_err) => ())
+    match(io.await(write_string(Path.new(`/tmp/rowfix-live.txt`), `x`, e)), .Ok(v) => v, .Err(_err) => ())
-_write_dead_arm :: (fn(io : Io) -> Impl(Future(unit, Io)))({
+_write_dead_arm :: (fn(io : Io) -> Impl(Future(unit)))({
```

The await in `_write_dead_arm` keeps its second argument, and no site is
reported.

## Cause

The tool's header (`src/fix-future-io-row.yo`) states the contract: "A site
the rewrite cannot place is reported with its position and left as it is; the
run then exits non-zero", and "The evaluator finds the sites while the files
are evaluated". An await site is recorded when its call is evaluated
(`record_future_io_row_site`, `src/evaluator/types/future-trait.yo`, and
`src/evaluator/calls/function.yo`). A `cond` whose condition is known at
compile time evaluates only the selected arm (`src/evaluator/exprs/cond.yo`:
"A compile-time true condition was found — evaluate only its body"), so on a
Linux host the Windows arm's await is never evaluated, never recorded, and so
never reported: it is not a site the rewrite cannot place but one it never
heard of.

## Expected

Either the site is found (the unselected arm's calls are walked for sites) or
it is reported with its position and the run exits non-zero, so a tree that
the sweep claims is migrated is migrated.

## Where the swept tree still has one

`src/main.yo`, `_relink_default_yo`, the Windows arm (fixed by hand in E-4c-2's
branch `v0285/e4c2-drivers`). Any other `if(<compile-time constant>, …)` arm
with an await has the same gap; a grep for a two-argument `.await(` at a code
position under `src/` found no other on `ff6cb6be8` plus that lane's sweep.

## Fix

An arm that no evaluation reaches is now noted when its `cond` is evaluated: `cond.yo` walks each skipped
arm's body (a compile-time condition selected another arm, or this one's is false at compile time) with
`note_unreached_io_row_awaits` (`src/expr-traversal.yo`), which notes every two-argument `a.await(f, b)` /
`a.spawn(f, b)` written in it, closures included (`record_future_io_row_unreached`, `src/expr-info.yo`).
A note is keyed like a site, and an evaluation of the call forgets it, so a generic body's arm that one
specialization reaches is not reported. `yo fix --future-io-row` reports each noted call in a file it was
given and leaves it as it is:

```text
fix: future-io-row: <file>:<row>:<column>: an `await` inside an arm no evaluation reaches (a compile-time condition selects another arm, or this one is false at compile time); rewrite it by hand
```

The run still rewrites the sites it evaluated, then exits non-zero. The tool does not rewrite the noted
call: its bundle's type is unknown until the arm is evaluated.

## Verification

`tests/cli-cases/fix-future-io-row-reports-an-await-in-an-arm-no-evaluation-reaches`: an await in an
`if(false, ...)` arm (false on every host) is reported and left as it is, the three evaluated sites are
rewritten, rc 1 (with the stage 1 built from `802d043eb`: the report, then `made 3 edit(s) in 1
file(s)`). With the v0.2.84 seed the same fixture gives "made 3 edit(s) in 1 file(s)", rc 0, and the
await keeps its second argument.
