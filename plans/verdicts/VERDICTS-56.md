# VERDICTS-56 — musl bundle: clang without fortify, fastmem x64-only, rollback by dispatch input

**Binding, 2026-11-11.** Read against develop `e951c3637`: STATE.md, `release.yml`, `test.yml`, `fixpoint-arm64.yml`, `scripts/musl-fastmem.c` on `release/musl-perf`. Nothing compiled or run.

1. **Recipe: approved, amended.** Both arches get `clang -U_FORTIFY_SOURCE` (8 GB peak; GCC takes 17.9 on a 16 GB runner). fastmem is **x64-only**: there g beats e by 11–13% in both rounds; on arm64 it would replace musl's asm memcpy unmeasured. I read the file: no defect found. Conditions:
   - `memcpy` gets `memmove` semantics. Fortify trapped overlap until now.
   - The exhaustive test and the `nm -u` assert run in the battery, on the linked object.
   - One script under `scripts/` holds the compile, called by all three sites: the battery runs the file the release runs.
2. **Arm64.** "Cannot be tested before release" is wrong: `fixpoint-arm64.yml` is dispatchable on `ubuntu-24.04-arm`. Push a bare branch whose copy runs the arm64 musl-bundle steps (own concurrency group, no upload), then `gh workflow run fixpoint-arm64.yml --ref <branch>`. I have not tried it. Cross + qemu is the pre-check (lld, no timing; emit for the arm64 target). Arm64 takes the new recipe only if that native run is green by READY; otherwise it keeps today's `cc` line.
   - **Rollback:** add a `musl_recipe` input, `fast|legacy-arm64|legacy`; delete it in v0.2.78.
   - On a red leg: cancel nothing, merge nothing, then `gh workflow run release.yml --ref develop -f bump=none -f musl_recipe=legacy-arm64`. HEAD is still the pure bump commit, so the gate reads its parent's battery and the draft's `target_commitish` is already right; confirm it.
   - A fix needing a commit costs a green develop battery on that SHA, then `bump=none`, then the draft PATCH (with `tag_name`).
3. **GCC:** accepted. `gcc -std=c11 -fsyntax-only -w`, same `-I`/`-D`, same container.
4. **(e):** v0.2.78, S3; no driver flag now. Position, unverified: emit the save-old-value copies as `__builtin_memcpy` rather than strip hardening from user programs.
5. **Deadlines.** READY Nov 12 18:00; merged Nov 13 12:00. No green develop battery containing it at the Nov 14 08:00 freeze means revert; v0.2.77 ships the old recipe. If only fastmem misses, ship e.
