# VERDICTS-52 — the no-slip plan for v0.2.77: cut Nov 15 (buffer Nov 16); 6 effective heavy jobs, staged lane starts; split the wasm legs and go to 8 internal shards NOW, because they were at their caps before #1876

**Binding, 2026-11-10 ~23:45 local (UTC+8; every time below is local).** Light work only: read the two handovers, COORD's
tail, RESULTS.md, the lane STATE tails, the schedule, `test.yml`; `gh` job timings of four batteries. Nothing built or run.

## 0. The one new fact (it decides §3)

Job minutes on develop batteries, `gh api …/runs/<id>/attempts/1/jobs`:

| Job (cap) | `3ff5d6f05` green, Nov 9 | `fe58873dd` Nov 9 | `983a05e69` Nov 10, pre-#1876 | `30e1411cd`, R-PROBE "A" |
| --- | --- | --- | --- | --- |
| `test-wasm32_emscripten` (150) | **149** | 91 | **147** | cancelled at 150 |
| `test-wasm32_wasi` (120) | 69 | **110** | 66 | cancelled at 120 |
| internal differential, 6 shards (150) | 105–130 | 66–130 | 100–130 | 92–141, shard 3 cancelled |
| `test (macos-26-intel)` shards (240) | 70–84 | 68–93 | 72–77 | 131–183 |
| Evaluator memory ratchet (90) | 31 | — | — | 85 (red) |
| Build stage 1 once (120) | 36 | 25 | 43 | 43 |

- **The timeouts are not only R-PROBE.** Emscripten ran 147 and 149 of 150 on two batteries *before* #1876; wasi ran 110 of
  120 once; the internal shards run 105–130 where `test.yml`'s own comment says "outgrows ~110 → more shards".
  `differential_shard.sh --table 6` predicts 90.8 min a shard, so the weights are about 30% stale.
- B2 puts these legs back at the third column, not below it. Emscripten then fails on variance about every other battery.
  With a release battery that must be green on the exact tip, that is a coin flip on the cut date.
- Emscripten was cancelled on `a4c34e1a1` and on `30e1411cd`: by AGENTS.md's flaky rule the second occurrence is real.

## 1. Lane scheduling

1. **Effective heavy cap: 6 concurrent jobs, by staging, until S1b+c, S1d and P8 are READY; then 8. Never 12 again this
   cycle.** Numbers: at ~12 jobs a build is 2.6–3x slower, so throughput is 12 / 2.8 ≈ 4.3 build-equivalents; at 2 jobs it
   is ~1.0x (16:46–17:20, two seed builds in ~34 min). At 6 the expected factor is 1.3–1.5x (interpolated, **not measured**),
   i.e. throughput 4–4.6: the same work per hour, and a critical-path seed build in ~45 min instead of 85–100. The lock is
   FIFO with no priority, so the only way to favour S1 is to keep riders out of the queue.
   - **Calibrate once:** read the build wall inside `d49s1/s1c/gate6.txt` (started 23:28 beside 5–6 jobs). Seed build
     ≤ 45 min: the cap holds, go to 8 after the S1 train. ≥ 60 min: drop to 5.
   - **Do not edit `heavy-lock.conf` yourself** (the handover makes it the maintainer's call). Enforce by which lanes are
     alive and one line in each brief: "one heavy job at a time" (plane-b: 2; d49s1: 2 once S1e's gate runs). Tell the
     maintainer the number; if they agree, `HEAVY_SLOTS=8` is the backstop.
2. **Start order.** Now alive: B2 (2–3 jobs to ~01:00), d49s1 (1), d49s1d (1), plane-b (2) = 6–7. So nothing heavy starts
   before B2's pipeline ends.

   | Wave | When | Lanes | Why |
   | --- | --- | --- | --- |
   | 0 | now | one Sonnet "ci-split" agent (§3) | zero heavy slots |
   | 1 | ~01:00, as B2's slots free | **capture** (PR1 only), **brace Gen A** | PR1 carries VERDICTS-44's S1 use-after-free fix; Gen A is a seed need for v0.2.78's Gen B |
   | 2 | when S1b+c and P8 are READY (~04:00–06:00) | **o6** (both PRs are gates-only), **v5b3a** | finished code, cheapest PRs per slot-hour |
   | 3 | when S1d is READY, at the latest Nov 11 14:00 | **s1fix**, **plane-c**, **g2 gap 4** (the g2 agent, after B2 closes) | least finished; no seed need |

   A wave starts only if the live heavy count is below the cap. Agents: 3 + ci-split + waves = at most 11 of 12; keep one
   free for a `fix(develop)`.
3. **Lanes stop rebasing on every `src/` merge.** A lane rebases (a) on a textual conflict, (b) once, for its final gate.
   A READY PR whose `git merge-tree --write-tree origin/develop origin/<branch>` is clean merges on the Tier 1 it has;
   develop's battery scores the combination (strict is off by the maintainer's 2026-10-06 decision). This applies **now**:
   B2 landing at ~01:00 does not restart gate6, gate1, p8i or r3j. Only a merge-tree conflict does.

## 2. Cut scope, dates, order, freeze

4. **Cut date: Nov 15 (Sunday), dispatch by 12:00. Nov 16 is the buffer, not the plan.**
5. **IN, with the latest READY time. Past it the item is v0.2.78 without a further consult.**

   | Item | Class | Target READY | Latest READY |
   | --- | --- | --- | --- |
   | B2 `rprobe-head-method` | cut gate | Nov 11 01:00 | Nov 14 08:00, else the VERDICTS-51 re-baseline fallback at the freeze |
   | S1b+c `d49-s1-places` | cut gate | Nov 11 morning | Nov 13 12:00 |
   | S1d `d49-s1-dyn` | seed semantics for S2 | Nov 11 evening | **Nov 13 18:00** (the decision point) |
   | S1e `d49-s1-errors` | seed semantics for S2 | Nov 12 | Nov 13 18:00 |
   | S1f `--migrate unsized` | tool | Nov 13 | Nov 14 06:00 |
   | S1g (tests, DYN_DESIGN en+zh) | rider | Nov 13 | Nov 14 06:00 |
   | P8 | rider | Nov 11 morning | Nov 13 24:00 |
   | R3 | rider | Nov 11–12 | Nov 13 18:00, in final gates (unchanged rule) |
   | P3b gap 3 (`&&T` receiver slots) | seed need of G2 piece 3 | Nov 13 | Nov 14 06:00 |
   | brace Gen A | seed need of Gen B | Nov 12 | Nov 14 06:00 |
   | capture PR1 | rider with an S1 fix | Nov 11 | Nov 13 24:00 |
   | o6 deletions, o6 method-lend, v5b3a, s1fix await-operand, g2 gap 4, plane-c P2 | riders | as ready | Nov 13 24:00 |

   - **Nov 13 18:00 rule:** S1d or S1e not READY → cut without S1d–S1g, count 13, schedule doc updated in a plans PR
     (the Nov 9 §5 rule, unchanged). S1f or S1g missing alone does not add a cut **in my reading** (S2's sweep can run on a
     tree-built binary, as `deref` Generation B does; the README stage moves one release). Check that against the plan's
     Decision 49 §6 before recording it.
   - If P3b gap 3 or brace Gen A misses, the dependent (G2 piece 3, brace Gen B) moves one release. Do not hold the cut.
6. **OUT now, v0.2.78:** capture PR2, s1fix "generic fn at a Fn slot", plane-c P1, P3b gap 1, G2 piece 3, the musl-vs-glibc
   release toolchain (no release-engineering change at a cut). Their lanes do not start these before their v0.2.77 piece
   is merged; an agent that finishes early takes the next wave's lane.
7. **Merge order.**
   1. ci-split, then B2, in one window (~01:00), ci-split first: the battery B2 fires is then the first with both.
   2. **The S1 train, merged the minute each is READY:** S1b+c, then S1d by `rebase --onto` (content-identical restack,
      no rebuild if nothing else landed in between), then S1e, S1f, S1g.
   3. P8, then R3, then P3b gap 3. P8 goes in right after S1b+c if S1d is not READY yet; S1d and P8 both touch the
      projection-result diagnostics, so whichever is second runs merge-tree and rebases only on a conflict.
   4. Riders in two daily windows, **08:00 and 20:00**, in this order: capture PR1, o6 deletions, o6 method-lend, v5b3a,
      brace Gen A, s1fix, g2 gap 4, plane-c P2. Batching keeps one battery per batch and one rebase per lane per day.
8. **Freeze: Nov 14 08:00**, with the last rider window. From then only `fix(develop)` PRs for a red job of the release
   battery, and no docs-only merge while that battery is in flight. A green battery took 3 h 41 on Nov 9 (5 h 30 with the
   regression). Budget: battery 1 verdict ~13:00; one fix-forward round ~19:00; a second ~Nov 15 01:00; dispatch
   `release.yml bump=patch` Nov 15 morning after the battery-head diff is empty. A third red round is what uses Nov 16.
   - At the freeze, also run `gates_fast.sh` and `fixpoint_only.sh` locally on the frozen tip (2 slots): a verdict in
     about 1 h instead of 4. Do the same once right after the S1 train lands.

## 3. CI timeouts: yes, one `fix(develop)` PR now, splits and no raised caps

9. **Do it tonight, before the post-B2 battery, not after it.** §0 is the evidence; waiting buys one more 4–5 h battery
   that can only confirm it. The PR touches `.github/` and `scripts/bootstrap/` only: no `src/`, no rebases, no heavy slot.
   - **`test-wasm32_emscripten`: 2 legs.** `strategy.matrix.shard: [0, 1]`, `fail-fast: false`, name
     `test-wasm32_emscripten shard ${{ matrix.shard }}/2`; "Run WASM tests" gains `--shard ${{ matrix.shard }}/2`; the
     stage-2 build and the build-system smoke run only on shard 0. Cap stays 150. Expect ~40 build + ~55 tests.
   - **`test-wasm32_wasi`: the same 2-way split**, cap stays 120 (110 of 120 on `fe58873dd`). Keep its once-only steps
     on shard 0.
   - **Internal differential: 6 → 8 shards.** `matrix.shard: [0..7]` and `differential_shard.sh "$shard" 8`; the table
     predicts 68.1 min each, about 90 real at today's drift. Cap stays 150. Rewrite the job comment's "6-way" paragraph.
     Refreshing `differential-shard-weights.tsv` from run 42783395167's logs is optional; do not block on it.
   - **Not touched:** macos-26-intel (70–93 of 240 without the regression), the ratchet job (31 of 90), FV (#1877).
   - `merge-gate`'s `needs:` names job ids, so matrix legs need no edit there and no ruleset change; confirm by reading it.
   - Issue doc, written fixed in the same PR as #1877 did: `issues/fixed/2026-11-11-the-wasm-legs-and-the-differential-
     shards-run-at-their-timeouts.md`, **S3**, with §0's table. Title: `fix(develop): the wasm legs run as two shards and
     the differential tier as eight; emscripten ran 147-149 of its 150 minutes on two green batteries (S3)`.
   - Tier 1: `scripts/bootstrap/differential_shard.sh --table 8`, a YAML parse of `test.yml`, `check-issue-refs.sh`.
10. **Reading the post-B2 battery:** any of these legs over 75% of its cap after the split is a new issue. The battery on
    `2b8a432ae` (42829342914, in progress) is informative only; do not wait for it and do not rerun its timeouts.

## 4. What else is on the path

11. **B2 must carry the ratchet baseline** (VERDICTS-51 §3.6): the tsv row at B2's CI-method count, the dated entry with
    `fe58873dd`, A, B, B2 and the stats split (174,513 calls; 198 explicit, 214 method, 526 blanket), the issue moved to
    `issues/fixed/`. `release.yml` needs a green Test run on the exact SHA, so a ratchet left red blocks the cut by
    itself. Check the first battery's ratchet number against the tsv (±5%); S1 and P8 will move it a little, and a drift
    past 5% before the freeze is re-baselined in the PR that caused it, with its A/B, not at the freeze.
12. **B2's cli-diff must be one clean run on the final head.** The first parallel run lost its binary mid-run; only the
    `/tmp/rp2c.sh` rerun counts. 0 GOLDEN-DIFF, as for B.
13. **`/tmp` fixture collisions:** capture's `module_invalidation` 12/12 failure is unconfirmed. Rerun it alone, with no
    other `tests/internal` file running machine-wide, before calling it a bug. Briefs: one internal file at a time.
14. **Cancel the Tier-2 run of every PR the moment it merges** (check `workflowName`, never a `Release` run). macOS allows
    five jobs at once: on `30e1411cd` a macos-26-intel shard started 68 min late and ended the battery at 5 h 30.
15. **Optional, after B2, one agent, ≤ 1 h:** the glibc build of v0.2.76's source (`perf-v076/yo-out/…/bin/yo`) builds the
    tree in 20:16 against the musl seed's 33:12. If its stage-1 `yo.c` is byte-identical to the installed seed's for one
    lane head, lanes may use it for local `yo build` (CI keeps the real seed). Keep the `perf-v076` worktree until then.
    Skip it if the comparison is not clean on the first try.
16. **Release-day list, prepared on Nov 13 by an idle agent, not on the day:** the curated `## Changes` draft (#1841's
    real title; Retracted claims: `deref` Generation B → v0.2.78 and its mode retires in v0.2.79, `ref`/`atomic` removal
    → v0.2.79; the R-PROBE regression never shipped, so it is not a notes item; known-issues census of open
    `issues/2026-11-0[89]-*` and `2026-11-1*`); `pin-0277.sh` copied from `vbd-logs/expref/pin-0276.sh` for the five
    example repos; the README `--migrate unsized` stage only if S1f shipped; then `scripts/install.sh --no-deps`.
17. **The schedule doc** gets one plans PR before the freeze: what actually rode v0.2.77, P3b/brace/S1f outcomes, the count.

## 5. Not verified here

- The 1.3–1.5x contention factor at 6 jobs is interpolated from two points (2 jobs, 12 jobs). Item 1's calibration settles it.
- That `yo test --shard i/n` composes with `--c-compiler emcc` and the wasi leg's flags: read from `test-native`'s use of
  the same runner flag, not run. The ci-split agent confirms on its PR's own battery (it is a PR against `develop`).
- The S1f/S1g count reading in item 5.
- wasi's 66 → over 120 under "A" is attributed to R-PROBE by ratio only (macos-intel doubled the same way).
