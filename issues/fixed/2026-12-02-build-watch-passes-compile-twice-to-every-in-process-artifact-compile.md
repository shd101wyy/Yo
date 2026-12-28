# `yo build --watch` passes `compile` twice to every in-process artifact compile

**Severity:** S2 — a documented command, `yo build --watch`, builds nothing from v0.2.80 (2026-11-26) to v0.2.95: every artifact fails on the first round, and every later round finds no steps. A plain `yo build` works. (Filed as S3; raised on 2026-12-28, when the second fault below was found.)

**Status:** fixed for v0.2.96.

Filed 2026-12-02 by the v84-afa3 lane. Found with the v0.2.82 seed, on the `yo build --watch` this repository's own `build.yo` builds. The tree's `src/build-runner.yo` has the same code.

## Reproducer

Run this at the repository root (any project with an executable artifact behaves the same):

```bash
nix develop . --command bash -c 'yo build --watch --profile --std-path ./std --cc clang'
```

```text
Building yo v0.2.82-52-gae19e66a3 → yo-out/x86_64-unknown-linux-gnu/bin/yo
build: FAILED — compile: one input file per run, got 'compile' and 'src/main.yo'
profile: watch round 1 rss=461MB
```

## Root cause

The in-process branch of the artifact compile in `src/build-runner.yo` builds the argv as follows (around the `§7 step 2` comment):

```yo ignore
argv := cmd.get_args();
argv.insert(usize(0), String.from("compile"));
argv.insert(usize(0), String.from("yo"));
```

`cmd` already starts with the `compile` argument (`cmd = cmd.arg(String.from("compile"))`, where the command is built), so the argv becomes `yo compile compile src/main.yo …`. `run_compile` then reads `compile` as the input file and rejects `src/main.yo` as a second input.

The doubled word is older than the failure. Until 2026-11-26 (`213daad219`, first released in v0.2.80), `run_compile` kept the last input it was given, so `compile` was overwritten by `src/main.yo`; since then a second input is an error. v0.2.79 goes through the test below, v0.2.80 fails its first round.

## The second fault

Found on 2026-12-28 with v0.2.93, behind the first one: every round after the first ends with

```text
build: FAILED — Error: Unknown step "install". Available: (none)
```

A round clears the build registry and loads the build file, whose top level fills the registry. But the file's module is still in the module cache from the first round, so loading it evaluates nothing, and the registry stays empty.

## Fix

- The argv no longer gets a second `compile`: `get_args()` already carries it.
- `evaluate_build_file` drops the build file's module and the project's modules it imports before it loads the file (`mm_forget_build_file`, `src/module-manager.yo`).

Test: `tests/cli-cases/build-watch-rebuilds-after-an-edit` runs one `yo build --watch` for three rounds and the program after each: the first build, an edit of a module the program imports, an edit of a module `build.yo` imports.
