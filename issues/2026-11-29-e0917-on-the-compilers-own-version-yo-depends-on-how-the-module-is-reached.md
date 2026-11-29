# E0917 on the compiler's own `src/version.yo` depends on how the module is reached: the build and `check ./src` accept it, other paths reject it

**Severity:** S3 — an inconsistent diagnostic: the same function body is E0917 on one path to the file and accepted on another. The compiler's own source carries the shape, so any tool that reaches `src/version.yo` the other way stops there (an A/B script with a `--std-path` outside the project did).

Found 2026-11-29 while measuring the allocation count of VERDICTS-78 Q2 (lane v81-display-q2): a stage 1 built from `4363e0126` running `compile src/main.yo --std-path ../base/std` stopped at `src/version.yo:38`.

## Reproducer

The v0.2.80 seed on `wip/v0281-display-pr2` `4363e0126` (develop `5cc23fb6f`), from the repository root unless said otherwise. The tree-built binaries of `4363e0126` and of `2ade8a8b0` agree on rows 3 and 4.

| How `src/version.yo` is reached                                                                      | Result                                                        |
| ---------------------------------------------------------------------------------------------------- | ------------------------------------------------------------- |
| `yo build`; `yo check ./src --std-path ./std`                                                        | pass                                                           |
| `yo check src/version.yo --std-path ./std`                                                           | rc 0                                                           |
| `yo check src/version.yo --std-path tmp/base/std` (`tmp/base/std` is a byte-identical copy of `std`) | rc 1, `check: 1 file(s) failed evaluator coverage`            |
| an entry outside `src/` that imports the file by absolute path, `--std-path ./std`                   | rc 0                                                           |
| the same entry, `--std-path` = the copy under `tmp/`                                                 | `error[E0917]` at `src/version.yo:38`                          |
| a byte-identical copy of the file next to that entry, imported as `./version_copy.yo`, `--std-path ./std` | `error[E0917]` at `version_copy.yo:38`                  |
| the original imported from there as `../../../src/version.yo`, `--std-path ./std`                    | rc 0                                                           |

```text
error[E0917]: Cannot assign to `ok`: it is a binding declared without `mut`, so it is immutable (plans/VALUES_BY_DEFAULT.md decision 47).
   --> src/version.yo:38:7
    |
 38 |       ok = false;
    |       ^^
help: declare it `mut(ok) := ...` (or `(mut(ok) : T) = ...`, `.Some(mut(ok))` in a pattern, `{ a, mut(ok) }` in a destructuring)

note: `ok` is declared here; write `mut(ok)` to make it mutable:
   --> src/version.yo:28:3
    |
 28 |   ok := true;
    |   ^^

note: while importing this module (import chain collapsed — the error above is from the imported file)
   --> src/main.yo:21:51
```

`_all_digits` declares `ok := true;` (28) and `i := start;` (29) and assigns both inside its `while` body (38, 40); `parse_yo_version` declares `version := content.trim();` (58) and reassigns it (65). By the rule `yo explain E0917` states ("A binding is immutable unless its name is wrapped in `mut(...)`") each is E0917, and every reduced copy of the shape is, wherever it is placed:

```yo ignore
f :: (fn(end_pos : usize) -> usize)({
  i := usize(0);
  while(i < end_pos, {
    i = (i + usize(1));
  });
  i
});
```

## Root cause

Not located. Established: the outcome is decided per module by where its file is reached from, not by its bytes (the copy next to the entry is rejected where the original is accepted) and not by the compiler build (the seed and two stage 1 binaries agree). The first thing to check is where the demand loader chooses between evaluating a module eagerly and on demand, and why a std path outside the repository's own `std` moves `src/version.yo` to the eager side.

## Test

None yet. The fix decides which outcome is wrong: either `src/version.yo` gains `mut(version)`, `mut(ok)` and `mut(i)` and every path agrees, or the eager path stops raising for what the on-demand path accepts.
