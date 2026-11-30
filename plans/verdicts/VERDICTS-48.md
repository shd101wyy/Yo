# VERDICTS-48 — brace groups land inside the VBD campaign: Generation A rides v0.2.77, Generation B is early v0.2.78, the mode retires in v0.2.79; never a cut gate

**Binding, 2026-11-10.** Fable consult on "apply the brace-group syntax change during the VBD campaign or after", judged on what is
right for the language and the campaign (compatibility is not an input). Amends the placement in VERDICTS-47, §5f decision 38,
`plans/backlog/BRACE_BLOCKS.md` and `plans/backlog/POST_VBD_PLAN.md`. The rule itself (VERDICTS-47) is unchanged.
Read against origin/develop `e18320b92`: `plans/handover/VBD_RELEASE_SCHEDULE.md` (§1 rows v0.2.77–v0.2.79, §4, §5f decisions 30–38),
`plans/backlog/POST_VBD_PLAN.md`, `plans/backlog/BRACE_BLOCKS.md`, VERDICTS-46/47, `AGENTS.md`.
Probe: one program in `/tmp/fable48/` with the installed seed v0.2.76: `r := .{ x };` is rejected ("Expected identifier for enum
variant access, got: `_(x : x)`"). So the seed gate is real: std, src and `build.yo` cannot spell `.{ … }` until a seed carries
Generation A. Nothing in the repository was edited, built or tested.

## Verdict

**During, on three conditions that keep it off the campaign's critical path.**

1. **Generation A rides v0.2.77 as a rider, never a cut gate.** One compiler-only PR: the parser accepts `.{ … }` beside today's
   bare form, `yo fmt` lays it out, `yo fix <path> --migrate record-literal`, its parser tests and one cli-case. It changes no
   existing program's meaning and sweeps nothing. It merges on its own Tier 1 before the v0.2.77 cut; the cut does not wait for it
   one hour, and it is not an input to the 2026-11-13 decision about decision 49 S1.
2. **Generation B is the second PR of the v0.2.78 window,** directly after N3's `deref` Generation B and before V5 batch 3b, S2,
   the `unsized` sweep, S3, G3 and kebab-case Part C. One PR: the migration regenerated on the tip over
   `std src tests docs build.yo`, the `yo init` template, skills, instruction files and embedded programs; then the flip, the
   diagnostics table, the deletions, the goldens. Never hand-merged, never open across another sweep.
3. **`--migrate record-literal` retires in v0.2.79** with `unsized`, `deref` and `module-names`. "Every `yo fix` migration is
   retired" stays true at the campaign's end.

**Fallback ladder (no step adds a release or delays a cut):**
- Generation A misses the v0.2.77 cut: it lands early in v0.2.78; Generation B is then the first PR of v0.2.79, ahead of batch 3c
  (`Token`), and the mode retires in v0.2.80.
- Generation A also misses v0.2.78, or Generation B is not merged before batch 3c opens: brace groups leave the campaign and the
  post-VBD placement of today (v0.2.81 / v0.2.82) is restored as written. No third attempt inside VBD.

## Why, ranked

1. **The seed cadence is free now and costs two dedicated releases later.** v0.2.77 and v0.2.78 are both forced seeds that will be
   cut anyway, one release apart, which is exactly the A/B spacing this change needs. After VBD the same pair occupies v0.2.81 and
   v0.2.82 and reopens machinery the campaign will just have closed: a migration mode with its own retirement release (v0.2.83)
   and a README-project stage across six repositories for one mode. Inside VBD it rides stages that already exist: the v0.2.77
   README stage already runs `--migrate unsized` and takes `record-literal` in the same pass (every README project's `build.yo`
   holds a `build.x({ … })` record), and the v0.2.78 stage already exists for `module-names`.
2. **The sweep is small and mechanical, and it is the cheapest sweep in the window by two orders of magnitude.** About 190 `.yo`
   record values, of which 124 are cli-case build fixtures no lane edits, 14 in src and 9 in std. Kebab-case Part C in the same
   window is about 130 file renames and 1,300 import strings; the `deref` and `unsized` sweeps are larger again. A branch that is
   open across the flip and adds a record value gets a parse error whose repair is one character from plain `yo fix`. No binder,
   import, pattern or capture list moves.
3. **The interim rule is the worse rule for the models writing the campaign.** Today's "record unless `;`" carries the three traps
   VERDICTS-47 lists (`{}` rejected, `{ x }` a record, the silent JavaScript shorthand). About ten lanes write Yo tests and docs
   against it every day. Placement after VBD keeps that rule until about late January and has S2's tests, G3's, the parity
   close-out, the ownership guide promoted in v0.2.80 and the B4 evals corpus (v0.2.81) all written in a spelling already decided
   against. Placement during ends it about four weeks from now, and the both-spellings window is the one release the seed forces,
   which is the shortest the no-scaffolding rule allows.
4. **Generation A is seed-safe and independent of every VBD parser item.** It adds an arm on the prefix dot; it does not touch
   brace-group classification. So it has no ordering constraint against P4's `closure_capture_list` rewrite (v0.2.77), decision
   43's `&y` entries or decision 47's capture lists, which are binders and keep bare braces. The flip does touch the brace-group
   path, and under this placement it lands after P4 by construction and a full release before the `ref`/`atomic` parser drop
   (the PR with the 2026-12-19 deadline), so the two parser changes never share a window in the primary placement.
5. **VBD ends with the surface the docs teach.** K7/K4 in v0.2.79 and the post-VBD K6–K7 sweep both run after the flip, so
   nothing is written twice. This is a real but minor reason: the roughly 60 doc sites are rewritten by the migration either way,
   and placement after VBD already put Generation B ahead of K7. It does not decide the question; reasons 1–3 do.

**The case for "after", and why it loses.** The maintainer's concern is the right one: v0.2.77 is rated Medium with S1 on its
critical path, and v0.2.78 carries S2. A syntax change that could move either cut would be wrong to add. The conditions above
remove that: Generation A gates nothing and has a free fallback, Generation B is placed at the quietest point of v0.2.78 (the
first days after the cut, while S2 is still being written) and is bounded by the ladder. What remains is one agent for about
two short PRs. If no agent can be spared from S1's critical path this week, the ladder's first step applies; that is a staffing
call for the coordinator and does not need another consultation.

## Constraints on ordering

- **Staffing.** Generation A takes one Sonnet lane inside the cap of 10. It outranks V5 batch 3a for an idle agent (3a has a
  home in early v0.2.78; Generation A's slip costs a release of interim rule). It never takes an agent from S1, G2, PR-R or A'.
- **Generation A's PR contains no sweep.** Local agents run the v0.2.76 seed, which rejects `.{ … }`; docs, skills, instruction
  files and existing tests keep the bare spelling until Generation B. Its new tests must not sit in any `yo test` step a workflow
  runs with the seed (the #1440 trap; grep `.github/workflows/`).
- **Generation B's position.** After `deref` Generation B (both are regenerated-on-tip sweeps on the v0.2.77 seed; `deref` is
  first by decision 36) and before batch 3b opens its first PR. It must be merged before kebab-case Part C; Part C does not wait
  for it. If S2's sweep is already open when Generation B is ready, Generation B waits for that sweep to merge, then regenerates.
- **Tier 1 for Generation B** as in VERDICTS-47 (tree-binary census at zero before the flip commit, cli-diff-test with each
  GOLDEN-DIFF read, `scripts/check-embedded-yo.sh`, tree binary first on `PATH` for string-embedded programs).
- **README projects.** `--migrate record-literal` joins the v0.2.77 README stage (binding: each project's tree is record-dot
  clean on v0.2.77 before v0.2.78 is cut). Under the first fallback it joins the v0.2.78 stage instead.
- **The 2026-12-19 parser PR is untouched.** It stays the `ref`/`atomic` drop after batch 3e. Under the first fallback the brace
  flip lands before 3c, so the two still do not overlap.

## The edits

**`plans/handover/VBD_RELEASE_SCHEDULE.md`**

- §5f decision 38, replaced:
  > 38. **Brace groups land inside the campaign** (maintainer question 2026-11-10; Fable consultations #46, #47, #48). The rule:
  > `.{ … }` builds a record, `{ names }` on a binding side picks fields, every other `{ … }` is a block
  > ([`../backlog/BRACE_BLOCKS.md`](../backlog/BRACE_BLOCKS.md)). **Generation A** (the parser accepts `.{ … }`; `yo fmt`;
  > `yo fix --migrate record-literal`; compiler only, no sweep) rides v0.2.77 as a rider and is never a cut gate.
  > **Generation B** (the regenerated sweep and the flip, one PR) is the second PR of v0.2.78, after `deref` Generation B and
  > before batch 3b. `record-literal` retires in v0.2.79. Fallback: A in early v0.2.78, B first in v0.2.79 ahead of batch 3c,
  > retirement v0.2.80; if that misses too, post-VBD phase 1 (v0.2.81 / v0.2.82). The first version of this decision (#1869, the
  > `{ x, }` rider) stays withdrawn, and the after-VBD placement (#1870) is superseded. **Count unchanged at 12.**
- §1 row v0.2.77: add "Rider, never a cut gate (§5f decision 38): brace groups Generation A. The README stage runs
  `--migrate record-literal` beside `unsized`."
- §1 row v0.2.78: after the `deref` Generation B sentence add "**Second in order: brace groups Generation B** (§5f decision 38):
  `--migrate record-literal` regenerated on the tip, then the flip; needs the v0.2.77 seed."
- §1 row v0.2.79: the retirement sentence lists `--migrate record-literal` with `unsized`, `deref` and `module-names`.
- §4: two rows. "Brace groups Generation A | `BRACE_BLOCKS.md` | v0.2.77 rider | no (seed-safe)" and "Brace groups
  Generation B; retire `record-literal` | `BRACE_BLOCKS.md` | v0.2.78 second PR; retirement v0.2.79 | needs the seed carrying A".

**`plans/backlog/POST_VBD_PLAN.md`**

- §0, the list of what VBD leaves: add "Brace groups are final: `.{ … }` builds a record, a bare expression brace is a block."
- Phase 0 (v0.2.80), VBD slips: add "brace groups Generation B and the `record-literal` retirement, if the schedule's §5f
  decision 38 fallback was taken".
- Phase 1, lane A: delete the brace-groups bullet. Table rows v0.2.81 and v0.2.82: delete "brace groups Gen A" and "brace groups
  Gen B". Keep one line under phase 1: "Brace groups return here (Generation A v0.2.81, Generation B v0.2.82, ahead of K7) only
  if both in-campaign attempts missed."

**`plans/backlog/BRACE_BLOCKS.md`**

- Status line: "Placed inside the VBD campaign (Fable consultation #48): Generation A in v0.2.77 as a rider, Generation B second
  in v0.2.78, the mode retired in v0.2.79; fallback in the schedule's §5f decision 38." The rest of the doc stands.

## What this does not change

- The rule, the position table, the diagnostics and the content of the two PRs: VERDICTS-47 as written.
- Until Generation B merges, the tree and every instruction file keep today's rule; nobody teaches `.{ … }` early.
- No VBD cut date, no forced boundary and no release count. The S1 decision on 2026-11-13 is made as if this verdict did not exist.
