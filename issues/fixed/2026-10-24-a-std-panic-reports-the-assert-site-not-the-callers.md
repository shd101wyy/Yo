# A std `panic`/`assert` reports `std/assert.yo:39:17`, not the caller's line

**Severity:** S3 — every panic raised through std's `panic`/`assert` names the same line inside `std/assert.yo`, so the message never points at the call that failed; the program still aborts with the right message.

**Status:** fixed. Found 2026-10-24 while writing the undefined-behavior table of
`plans/backlog/ALLOCATOR_PLACEMENT.md` (§4: an arena deinit under a live block is a defined panic). Re-scoped the
same day when `std/arena` was deleted: the first repro was `Arena.deinit`'s panic; the defect is every std
`panic`/`assert`, so the repro is now a plain `assert` (the file was renamed from
`2026-10-24-arena-deinit-panic-reports-the-assert-site-not-the-callers.md`). Fixed in v0.2.89 by C6
Generation B (lane `v0289/c6b`, VERDICTS-108 §4): the `std/assert.yo` five, the prelude's `Option`/`Result`
`unwrap`/`expect` (with `unwrap_err`/`expect_err`) and `std/testing`'s `bench`/`bench_auto` take
`(loc : SourceLocation) ?= caller_location()` and forward it, and `panic` ends in `__yo_panic(msg, loc)`.
Test: `tests/cli-cases/std-panics-report-the-callers-site`.

## Repro

`issues/repros/2026-10-24-a-std-panic-reports-the-assert-site.yo`: a failing `assert` in `main`.

```
$ yo compile issues/repros/2026-10-24-a-std-panic-reports-the-assert-site.yo -o a.out && ./a.out
n is not four (at file:///home/<user>/.local/lib/yo/v0.2.69/std/assert.yo:39:17)
$ echo $?
134
```

Measured 2026-10-24 with the installed v0.2.69 (and, for the first repro, with `--std-path ./std` on develop
`48b8e93a1`, where the path becomes the checkout's `std/assert.yo:39:17`). The caller's site is line 5 of the
repro. The deleted `Arena.deinit` printed `Arena.deinit: 1 block(s) still live (…) (at …/std/assert.yo:39:17)`
the same way, and two open issue logs quote the same location for unrelated test failures
(`issues/windows-1ms-deadline-race-loses-since-cancellation-landing.md`,
`issues/2026-10-20-the-mutex-fifo-across-loops-test-sees-a-wrong-waiter-count-one-run-in-a-few.md`).

## Root cause

`generate_panic` (`src/codegen/exprs/panic.yo:26`) bakes the location of the `__yo_panic` call's own token into
the message: `ploc` (line 50) for a literal message, `rloc` (line 79) for a run-time one, the branch std's
`panic` takes. std's `panic` (`std/assert.yo:32-42`) builds its message at run time and
calls `__yo_panic` from one line (`.Some(p) => __yo_panic(p)`, line 39), so every caller of `panic` gets that
line baked in. `assert` and the other std modules that import `panic` (`std/async/index.yo`,
`std/time/datetime.yo`, `std/time/instant.yo`; the deleted `std/arena.yo` was one) all inherit it.

## Fix direction

The caller's location has to reach `panic` as a value. That is `caller_location()`: `ZIG_ADOPTION_CANDIDATES.md`
Z4, owned by `plans/backlog/COMPTIME_METAPROGRAMMING_AUDIT.md` C6 as amended by VERDICTS-108 §4 (2026-12-11).
`source_location()` cannot do it as this paragraph first said: a `?=` default is recorded once at the definition,
so `?= source_location()` would be the helper's own line for every caller. The split is two builtins:
`caller_location()` is legal only as the `?=` default of a `SourceLocation` parameter and is filled at each direct
call that omits the argument. `panic`, `assert`, `assert_eq`, `assert_ne`, `assert_approx` and `Option`/`Result`
`unwrap`/`expect` take `(loc : SourceLocation) ?= caller_location()`, forward it, and print it instead of their own
line.

**Plan.** Generation A, the compiler (the two builtins, the prelude `SourceLocation`, a two-argument
`__yo_panic(msg, loc)`), is on the v0.2.88 ROADMAP row; Generation B, std's adoption, is on v0.2.89 (a use of a new
builtin in std fails the whole module under the seed, so std waits one release). This issue closes with Generation
B and moves to `issues/fixed/` then. An operator trait's method (`Index`) cannot take the parameter, so an
out-of-bounds subscript keeps naming a std line; that waits for a call chain. A narrower interim, marking `panic`/`assert` so codegen bakes
the caller's token (Rust's `#[track_caller]`), needs the same plumbing for nested callers (a std method that
calls `panic` on its caller's behalf, as `Arena.deinit` did), so Z4 is the fix rather than a special case.

## Test

When fixed: a cli-case runs the repro, and its golden expects `(at <repro>:5:3)`, `assert`'s caller line in a
user file; a second case covers a std method that panics on its caller's behalf and forwards its own caller's
`loc`. Both fail today.
