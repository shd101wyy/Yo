# `yo check` does not prove a target that an earlier target imports

**Severity:** S2 — `yo check a.yo b.yo` (and `yo check <dir>`) passes a verify-mode module whose contract is refuted when another target imported it first: nothing about it is proved, and `check ./src` in the default mode measured nothing.

Found 2026-12-16 by lane `v90-seb` while measuring G3 on `check ./src` (DEFAULT_ON_VERIFICATION §4), on
develop `e30f2e4ba` with `yo 0.2.89` and Z3 5.1.0.

## Reproducer

`tmp/dirck/a.yo`:

```yo
pragma(Pragma.VerifyOrAssert);
bad :: (fn(x : i32, ensures(r > x)) -> (r : i32))(x);
export(bad);
```

`tmp/dirck/b.yo`:

```yo
{ bad } :: import("./a.yo");
main :: (fn() -> unit)({
  _ := bad(i32(1));
});
export(main);
```

```text
$ yo check tmp/dirck/a.yo --std-path ./std
  refuted  fn@tmp/dirck/a.yo:1 [verify+]
    fn@tmp/dirck/a.yo:1/ensures#0: REFUTED  counter-example: x = #x00000000
yo: error: check: 1 file(s) failed evaluator coverage
$ yo check tmp/dirck/b.yo tmp/dirck/a.yo --std-path ./std
check: tmp/dirck/b.yo — evaluator OK
check: tmp/dirck/a.yo — evaluator OK
check: 2/2 file(s) passed
```

`yo check tmp/dirck` reports the refutation only because the directory walk reaches `a.yo` first. In
`check ./src` the walk's second file, `build-runner.yo`, imports most of the compiler, so with every module
of `src/` under `pragma(Pragma.VerifyOrAssert);` (the G3 copy of `scripts/verify-overhead-g3.sh --scope
src`) the run printed no verify line and wrote no verify cache entry: 7,140 G instructions:u against 7,056 G
unverified, which is the cost of the pragma check, not of verification.

## Root cause

`check_single_file` (`src/cli.yo`) armed only its own file as the verification target
(`set_verify_target_paths`) before loading it. A module registers its functions' verify tasks while it is
evaluated, and only if it is a target then. A module is evaluated once per run (the loader caches it), by the
first file that imports it, while only that file was armed; its own turn found it in the cache and registered
nothing. The prelude preload ran before any file was armed, so a std module the prelude loads was never
proved by `check ./std` either.

## Fix

`check_verify_targets` builds the run's whole target set (every file, both path spellings), and the check
run arms it before the prelude preload and keeps it armed for every file (`check_single_file` takes it). A
target is proved wherever it is first evaluated; its reports print under the file that reached it.

Test: the cli case `tests/cli-cases/check-proves-a-target-an-earlier-target-imports` (`yo check main.yo
lib.yo`, main.yo importing the `verify+` lib.yo, no solver in the sandbox). Before the fix the run printed
no `verify:` line (nothing registered); after it, the one "no Z3 solver" line.
