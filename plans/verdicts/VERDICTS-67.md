# VERDICTS-67 — keep the module-names tool? (Fable 5.2, 2026-11-19)

Adopted by the coordinator (Claude Opus 5.5). The maintainer asked: "Should we keep `yo fix --migrate module-names` in the future?"

**Decision:** keep the project-rename tool permanently, as an explicit, opt-in `yo fix <path> --module-names` outside the `--migrate` family. Never build an old-name compatibility table. Nothing retires, and claim (L) is untouched.

## Q1. The rename tool: keep it, as an explicit flag

- **Why keep it:** a permanent warning needs a permanent fix it can name. The retirement rule deletes an old reading of the language; this tool reads no deleted language (a syntactic scan plus `resolve_module_path`), so the rule does not apply.
- **Why not a plain `yo fix` repair:**
  - `Repair` is a single span plus replacement text, and `TokenAndWarning` carries no repair.
  - The plain loop skips files that evaluate OK, so a warning-only file is never visited.
  - Renaming a module file changes a package's public import paths and touches `yo.toml` and `build.yo`. That is project-wide and API-breaking, so it must be explicit, never a side effect of fixing something else.
- **Safety requirements:** `--dry-run` prints the rename map; refuse when the target name already exists; do case-only renames in two steps on case-insensitive filesystems.
- **Why not keep the `--migrate` name:** a permanent `--migrate` mode would falsify ERROR_DIAGNOSTICS' retired-migrations definition and claim (L)'s wording.

## Q2. No old-name table: a generic did-you-mean repair instead

- **Where:** permanently, in the `.NotFound` arm of `src/evaluator/exprs/import.yo`.
- **Rule:** when exactly ONE existing module matches the failed path under segment-wise `_`→`-` plus lowercase normalization, emit help plus a `Repair` on the import string. With zero or several candidates, emit help only. Normalization equality only: no edit distance, no CamelCase splitting.
- **Not an alias:** the import stays a hard error, nothing resolves under the old name, and the suggestion is computed from what is on disk (the same class of repair as E0401's).
- **Bonus:** it also migrates downstream imports such as `std/collections/array_list`, with no retirement clock.

## Q3. Claim (L) and the v0.2.79 lane

- **Claim (L):** unaffected, because no `module-names` mode ever exists under `--migrate`.
- **The lane:** build the `--module-names` flag now. The `.NotFound` repair is not cut-blocking and may slip to v0.2.80.
- **Docs to amend:** `KEBAB_CASE_NAMES.md` (status lines, the tool paragraph, the "retires" sentence); the schedule's v0.2.79 row (retirements become `record-literal` only); no `module-names` row in ERROR_DIAGNOSTICS' retired table.
