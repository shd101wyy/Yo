# `yo build --watch` passes `compile` twice to every in-process artifact compile

**Severity:** S3 — `yo build --watch` fails every artifact on its first round, so the incremental build loop that `.github/instructions/testing.instructions.md` documents does not work. A plain `yo build` works.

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

## Fix

Drop the `compile` insert: `get_args()` already carries it. The regression test is a `tests/cli-cases/` case that runs one `yo build --watch` round on a one-file project (`--watch-once`, if `build` gains it as `check` has) and expects rc 0.
