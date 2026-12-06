# `yo fix --future-io-row` leaves an await inside an arm the host never evaluates, and reports nothing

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
