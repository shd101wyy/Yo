# Warnings for an unused import and an unused definition

**Status: ADOPTED 2026-12-30; the import warning is built (v0.2.99), the definition warning is not.** The import warning comes first: in v0.2.99 if it is small, else in v0.3.1, in both cases after the removal
of dead code in `src/`. Registry: `UNUSED_CODE_WARNINGS.rule`.

## Why

`yo check` warns about a local that nobody reads ("unused variable", `src/evaluator/exprs/begin.yo`, `docs/en-US/ERROR_DIAGNOSTICS.md`).
It says nothing about an import that the file does not use, or about a top-level definition that is not exported and that nothing in its
module names. Both are certain from one file: a module's public surface is its `export(...)` list. Rust warns about both.

## The rule

1. An imported name that its file does not use is a warning. `yo fix` removes the name; a statement with no name left
   becomes `import("m");`, which still loads the module for its effect.
   `derive(T, Debug)` uses `Debug`.
2. A top-level definition that its module does not export and does not name anywhere else is a warning.
3. A name that starts with `_` is silent, as for a variable. So a private `_helper` that nobody calls is not reported to users; in `src/`,
   where most private helpers are written that way, `scripts/check-dead-code.py` still finds it.
4. No warning for a name that is used only on another target, only at compile time, only in a contract clause or only in a `test(...)` body.
   The branches for other targets are folded away before they are evaluated, so the uses are read from the parsed file, not from the evaluation.
5. Never reported: `main`, `global_allocator`, a `test(...)`, an `impl`, a `derive`, an `extern` declaration, and an import without names
   (`import("…");`), which is written for its effect.
6. What the warnings cover then leaves `scripts/check-dead-code.py`, which keeps what only a known root can tell: exported definitions that
   nobody reaches, chains, methods, fields.

## What is known

Measured on `src/` of v0.2.97 (403 files, 14,142 top-level definitions) with `scripts/check-dead-code.py`, which follows names from the
compiler's roots:

- 293 imported names are not used by their file. A warning per file finds all of them.
- 55 definitions are reached by nothing. The rule "not exported, and named by no other statement of the module" finds 12 of them at once.
  The rest are exported and imported by nobody, or are named only by other dead definitions; a warning that is repaired and run again
  finds part of those.
- About 600 exported names of `src/` are imported by no file. For a library that is its API, so no warning can say anything of them.

So the warning is right for users and does not replace the script for the compiler's own code, whose roots are known.

## The sweep's trees

The tree's own unused names are removed by `yo fix --unused-imports`, once.
Counts of 2027-01-01.

| Tree | Names | In or out, and why |
| --- | --- | --- |
| `std/` | 46 | in: shipped, and `yo check ./std` reports them |
| `src/` | 125 | in: the compiler's own |
| `tests/` without `tests/cli-cases/` | 607 | in: compiled by the gates |
| `scripts/bench/`, `scripts/build-site.yo`, `scripts/kernel-trial/` | 4 | in: programs the repository runs |
| `build.yo` | 0 | in: nothing to do |
| `scripts/eval/` | 25 | out: the heads and references of the model trials, whose text is what is measured; a head imports what a solution may use |
| `scripts/test7/` | 110 | out: a respelled audit corpus, a record |
| `issues/repros/` | 99 | out: records, not rewritten |
| `tests/cli-cases/` | 56 | out: inputs of goldens, some of which test the warning |
| `yo init` templates (`src/init.yo`) | 0 | out: every imported name is used |
| code blocks in `docs/`, `pack/`, `plans/` | not counted | out: Markdown, which `yo fix` does not read; an example imports what it explains |

## Not chosen

- No warning, and the script for `src/` alone: it helps no user.
- A whole-program report (`yo check <root> --unused`) that also follows exports: only a package with a known root gains from it, and the script
  does that for the one we maintain.
