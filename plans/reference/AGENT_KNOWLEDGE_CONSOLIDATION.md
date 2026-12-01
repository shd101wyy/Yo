# Agent knowledge consolidation: no shipped skills, one home per rule

**Status: COMPLETE 2026-12-01 (v0.2.83). Every phase K0–K7 has landed; this
document is the reference for where Yo knowledge lives (D2) and for the docs
gate (K5).**

- **Landed:** K0 (#1138), K1 (#1139–#1142), K4 (v0.2.79), K2, K3 and K6
  (2026-11-24, branch `docs/akc-k2k3k6`), K5's report-only half
  (2026-11-21), and K5's blocking flip with K7's exit audit (2026-12-01,
  branch `v0283/akc`). Outcomes are under each phase below; the exit criteria
  are checked off in §5.
- **Follow-ups outside this plan** (§7): the std doc-comment citation sweep.
  The overdue `DEPRECATED` std aliases K7 found were deleted by #2208.
- **The pack cap is enforced:** `scripts/check-docs.py`'s `pack` check fails
  the blocking `docs-checks` job above 24,576 bytes.

History: APPROVED 2026-10-02; AMENDED 2026-10-13 (maintainer); trued
2026-11-07 after VBD (K7's grep list targets the parameter-mode
`mut(x) : T`, not the current `mut(x) :=` binding, and adds
`with_allocator`, `Trace`/collector, `rc(`/`box(`/`arc(`, `for_await` and
user macros); amended 2026-12-01 (K5's scope is the complete-program blocks,
coordinator decision).

The 2026-10-13 amendment:

- **D1 reversed.** User projects get no skill files. `yo init` writes
  `AGENTS.md` and a one-line `CLAUDE.md`, and `yo skills install` is deleted
  (K4).
- **K5** checks ` ```yo ` blocks, building on #1288.
- **A post-VBD docs sweep** is added (K7).

The audit numbers in §2 were measured on develop `c24ba33a1`; on 2026-10-13
the skills were still 4,416 lines and the pack 17.5 KB.

This plan extends [`YO_CONTEXT.md`](YO_CONTEXT.md) C6
("pack for rules, skills for workflow"). After the amendment, the pack and the
manuals carry the rules, and `AGENTS.md` carries the trigger.

**Compiler change:** K4 only (`yo init`, and deleting `yo skills install`).
Neither touches std, so there is no seed gate.

---

## 1. The problem

A release ships three overlapping bodies of Yo knowledge:

| Body | Size | How an agent gets it | Version-matched? |
| --- | --- | --- | --- |
| `pack/context.md` | 376 lines, 16.9 KB (24 KB cap) | `yo context` (pull) | yes, served by the installed toolchain |
| `.github/skills/` (6 skills) | ~4,400 lines (`syntax-cheatsheet.md` alone 2,132) | auto-loaded by the agent from the `SKILL.md` `description` (push) | **no**: `yo skills install` copies them into the project, and the copy goes stale on every upgrade |
| `docs/en-US/` manuals | — | `yo context --docs` / `--doc NAME` (#1133), and the website | yes |

Two costs follow.

- **Drift by construction.** Every new pitfall is supposed to be written into
  the cheatsheets, the pack and the instruction files ("update the cheatsheets
  … immediately", `AGENTS.md`), and in practice it never reaches all three.
- **Wrong answers.** The syntax cheatsheet contradicts itself in at least 8
  places: the old and new forms of a rule sit side by side. Several skills
  also state rules the compiler no longer has.

## 2. Audit (2026-10-02, read-only, section by section)

| Skill | Duplicate of pack/docs | Unique (raw → condensed) | Stale | Compiler-dev only |
| --- | --- | --- | --- | --- |
| yo-syntax | ~1,250 | ~270 → ~110 | ~250 | ~250 |
| yo-core-patterns | ~470 | ~110 → ~45 | ~25 | ~35 |
| yo-async-effects | ~350 | ~55 → ~30 | ~35 | — |
| yo-project-workflow | ~320 | ~15 | 2 | ~10 |
| yo-verification | ~150 | ~75 → ~60 | ~6 | — |
| yo-wasm-integration | ~45 | ~200 (mostly JS/npm) | ~3 | — |

Stale claims that would make an agent write wrong code (cheatsheet line
numbers; each claim gets re-verified in K0 before it is edited):

- `async-effects-recipes.md` 354–377: "swallow the error and resume with a
  fallback value by using `return` in the handler". That has been a compile
  error since #1100 (`DESIGN.md` 3274–3278).
- `syntax-cheatsheet.md` 2050: "`ArrayList.push` returns `Result`". `push` is
  infallible.
- `syntax-cheatsheet.md` 962: "`type` is a reserved keyword". Its own line 759
  and the pack say otherwise.
- `syntax-cheatsheet.md` 1591 / 2084: "template strings cannot be nested inside
  `${...}`". They can (line 111, pack line 205).
- `syntax-cheatsheet.md` 1645: "a backtick literal WITHOUT `${...}` is a `str`",
  which contradicts line 100 and the pack (198).
- `syntax-cheatsheet.md` 136, 138, 1197–1207, 1109, 1720: seed gates and
  "fmt never removes parens", all lifted (#1092; `AGENTS.md`: a one-operator
  chain left-associates and `yo fmt` flattens redundant parens).
- `wasm-integration-cheatsheet.md` 22: `{ malloc, free } :: import("std/allocator")`.
  std/allocator exports neither; they are `GlobalAllocator.malloc` / `.free`,
  and both return `Option`.
- `verification-cheatsheet.md` 242–246: lists `for` loops as unsupported, but
  `FORMAL_VERIFICATION.md` 242 documents verified `for` loops.
- `workflow-cheatsheet.md` 190, 209: `[T]` slices (removed) and `yield()`
  (it takes `io`).
- `core-patterns` `SKILL.md` 31: "Use `for(collection.iter(), …)`".
- **The pack has one too:** `pack/context.md` 89–90 says "`yo fmt` preserves
  your parens", contradicting its own lines 99–101.

Three more findings shape the plan:

- **~250 lines of compiler-developer content ship to users**: proto-evaluator
  source strings, `get_callee`, backticks in emitted C, seed gates, `src/` API
  gotchas, and core-patterns' "yo-self API". It belongs in
  `.github/instructions/`.
- **Some user-facing facts have no manual today:** `yo fmt`'s paren rules, the
  loop-invariant tutorial and `vacuous` / `--rlimit`, the law same-file
  limitation, `join_all` inside `io.async`, the async-recursion worklist,
  associated constants and static trait methods, the `String` out-parameter
  value-copy trap, `unwind` skipping restore, and the circular-derive trap.
  These need a home **before** anything is deleted.
- **Nothing compiles documentation code blocks.** GATE 8 (`gates_fast.sh`)
  covers only the installer and release snippets. Skills, pack and manual
  examples are unchecked, which is how the stale claims above survived.

## 3. Decisions

- **D1. No skills in user projects (revised 2026-10-13, maintainer).**
  - **What the original D1 said:** skills stay a separate, thin artifact. Their
    value was the trigger: an agent auto-loads a skill whose `description`
    matches the task, and `yo context` only helps once the agent knows to run
    it.
  - **Why the trigger no longer needs a skill tree:**
    - The `AGENTS.md` that `yo init` writes already opens its command block
      with "`yo context` — the language pack + API index — read this first".
    - Codex, Cursor, Copilot and Gemini read `AGENTS.md` natively. Claude Code
      reads `CLAUDE.md`, so `yo init` also writes a one-line `CLAUDE.md`
      holding `@AGENTS.md`, as this repository does.
    - Those two small files trigger every major agent. The content an agent
      then needs is `yo context`, which is version-matched.
  - **What the skill tree costs:**
    - The copy goes stale by construction: `yo skills install` copies one
      release's files, and the next upgrade makes them wrong.
    - Keeping it right would take the pruning installer the original K4
      planned, which is more code to maintain a copy that only says "run
      `yo context`".
    - It costs `src/skills_command.yo` (433 lines, copying into six agent
      directories), three skills cli-cases, the `init`/`skills` goldens that
      hash the skill tree (re-recorded twice on 2026-10-13, #1334 and #1339,
      for cheatsheet edits), and a copy in every release bundle.
  - **The accepted loss:** an agent that never reads `AGENTS.md`, working on a
    Yo file inside an unrelated repository, no longer gets Yo knowledge pushed
    to it. `yo context` stays one command away.
- **D2. One home per fact.**

  | Kind | Home | Why |
  | --- | --- | --- |
  | Language rules and sharp edges an agent needs before writing code | `pack/context.md` | version-matched, always one command away; 24 KB cap |
  | Depth, tutorials, rationale | `docs/en-US` + `docs/zh-CN` manuals | served by `yo context --doc` |
  | Compiler-development knowledge | `.github/instructions/` | never shipped to users |
  | Workflow and the trigger ("how to work in a Yo project", "run `yo context` first") | the `AGENTS.md` that `yo init` writes | read natively by most agents; `CLAUDE.md` imports it |

- **D3. The generated `AGENTS.md` contains nothing version-specific.** It holds
  the commands and the pointer to `yo context`; anything that changes between
  releases is reached through `yo context`. A project's `AGENTS.md` then stays
  correct when the user upgrades `yo`. (This was D3's rule for thin skills,
  which D1 now removes.)
- **D4. Code blocks in the pack and the manuals are checked.** A gate type-checks
  them (K5), so a removed form fails CI instead of surviving in prose.

## 4. Phases

Each phase is one PR, merged on local gates. Every phase runs `yo fmt` on any
touched `.yo` and keeps `docs/en-US` and `docs/zh-CN` in step.

**Order (amended 2026-10-13).** K0 and K1 have landed. Everything else waits
until VALUES_BY_DEFAULT V5 has landed, along with every Generation B half:
VBD is still changing the language these documents describe. After that:

1. K2 and K3: move the compiler-dev content out, and condense the pack.
2. K5: the snippet gate. Its first run is the inventory for K7.
3. K7: the post-VBD docs sweep.
4. K4: delete the skills and `yo skills install`.
5. K6: point the rules at the new layout.

Then VALUES_BY_DEFAULT §6 "After V5: retire the `yo fix` migrations" runs: the
six README example projects are migrated, then the `--migrate` modes are
deleted. The docs keep naming `--migrate` modes until that PR, which removes
them.

### K0 — Fix what is wrong (correctness first) — LANDED (#1138)

Re-verify each stale claim in §2 against the current compiler with a
`tmp/fixme.yo` probe, then correct it where it stands, before anything moves.
That covers the cheatsheets, both `SKILL.md` lines, the pack's line 89–90 and
`DESIGN.md` §recur 953, which still implies `recur` is required. A claim that
turns out true while a manual says otherwise is a docs bug. A claim that
reveals broken code is a compiler bug: it gets an `issues/` entry with a
severity and a failing test, as usual.

### K1 — Give homes to the unique facts — LANDED (#1139–#1142)

Write the §2 "no manual today" facts into their manual. Each takes a few lines
and is added in both languages:

- `FORMAL_VERIFICATION`: §Loop invariants (new, ~35 lines), `vacuous` /
  `--rlimit` / `--solver-path`, the law same-file limitation, the recipes.
- `ASYNC_AWAIT`: `join_all` inside `io.async`, the captured-local suspend
  issue, the async-recursion worklist.
- `DESIGN`: associated constants, trait where-clause projection, static trait
  methods, duplicate imports, the `String` out-parameter value copy, and
  `yo fmt`'s paren rules under §CLI.
- `ALGEBRAIC_EFFECTS`: `unwind` skips restore.
- `DERIVE_TRAITS`: the circular-derive trap (re-verify; the cheatsheet's
  example is itself rejected).
- A new **`WASM.md`** grown from `INSTALL_WASM.md` and the wasm cheatsheet's
  ~200 unique lines: API pattern, npm layout, JS/TS wrappers, string passing.

### K2 — Move compiler-dev content out of the shipped skills

(After V5. Re-audit first: VBD will have outdated part of the ~250 lines.)

Move the ~250 lines into `c-codegen`, `testing`, `debugging` and
`yo-syntax.instructions.md`, dropping anything those files already say. Seed
gates go to `plans/backlog/SEED_VERSION_AUTOMATION.md` when still live, and are
deleted when lifted.

> **LANDED 2026-11-24 (branch `docs/akc-k2k3k6`).** Mined from
> `c121df6cb:.github/skills/`; every kept fact was re-verified with a probe
> compiled by a tree binary built from develop `34359627e`. Six facts moved:
> the async-core-only `__yo_get_thread_id` versus the always-emitted
> `__yo_thread_self` (`c-codegen`); `Token.character` versus `byte_offset`, a
> swallowing handler's `unwind` skipping the restore, and `std/assert`'s own
> import path (`yo-design`); the `__yo_panic` message binding (`yo-syntax`,
> with its misleading error filed); "Yo has no X" comments (`debugging`).
> Dropped as stale: the proto-evaluator source-string pitfalls and
> `get_callee` (the API is typed `comptime(Expr)` now), the `src/`
> String-versus-`str` notes, the Windows-macro local names (locals are
> mangled in C), "a trap kills its test batch" (the runner isolates each
> test), `__yo_panic` beside a `()` arm (it compiles), `Tuple(A, B)(a, b)`
> passing `check` (E0606 now), the enum-binding C bug, the async-arm
> mis-lowerings and mid-body `return` (fixed by the single-pass lowering).
> Every seed gate the skills named is lifted (definition order, `\` before
> `${`, associated constants, bare prefix operators, `mut(name)` in `src/`,
> borrows in `io.async`, `yield`'s timer, `c_type` in `std/`), so none moved
> to `SEED_VERSION_AUTOMATION.md`. The rest was already in the instruction
> files.

### K3 — Pack: trim ~60 lines, add ~50–60

(After V5. The line numbers below are from the 2026-10-02 audit; re-read the
pack before editing.)

- **Trim:** shorten Verification (319–336) to a pointer to `--doc
  FORMAL_VERIFICATION` once K1 has moved its caveat. Remove the duplicate
  sharp edges (347–350, 360–363), the Option/Result block (219–235), and the
  toolchain and types prose already in the manuals.
- **Add:** the condensed unique sharp edges from the cheatsheets: `return(unit)`
  and dead code after `return`, `Option ==`, named tuple fields, parameter
  reassignment, `dyn` needing `Error`, `comptime_str`, the closed operator set,
  the `=>` arm-paren rule, and the E1104 comptime-locals rule.
- **Limit:** stays under 24 KB (`wc -c` in the PR). If the adds would overflow
  it, the overflow goes to a manual, not the pack.

> **LANDED 2026-11-24 (branch `docs/akc-k2k3k6`).** The pack had been
> rewritten as pack-version 4 since this list was drawn up: Verification is
> already a pointer, and the Option/Result and duplicate sharp-edge blocks are
> gone. Added, each probed with a tree binary: `return()` versus
> `return(unit)` and `return` ending its block, `Option ==` needing an `Eq`
> payload, positional tuples, parameter reassignment (E0902), `dyn` needing
> `Error`, the closed operator set, the `=>` arm-paren rule and E1104.
> `comptime_str` was not added: no probe reached a case an agent hits.
> 20,152 → 20,918 bytes.

### K4 — Delete the shipped skills and `yo skills install` (amended 2026-10-13)

> **LANDED 2026-11-17 (v0.2.79).** Everything below shipped as written, ahead of K2/K3
> (the ledger, `plans/archive/VBD_V0279_RETIREMENTS_AND_CLAIM.md` §4, decided K4 does
> not wait: none of its files is in the retype's surface). Consequence for K2: the
> compiler-dev content it was to move out of the shipped skills now lives only in git
> history. Read it with `git show c121df6cb:.github/skills/<skill>/<file>` (the last tree
> that has the six skills), and `yo-syntax`, `yo-core-patterns`, `yo-async-effects`,
> `yo-project-workflow`, `yo-verification` and `yo-wasm-integration` are the six names.
> K2 and K3 mine that tree instead of editing a live one. The "verify nothing unique is
> left" step was not run as a line-by-line diff of the ~4,400 lines: the unique facts K1
> rehomed are in the manuals, and the rest is K2/K3's list.

The original K4 slimmed each `SKILL.md` and made `yo skills install` prune.
With D1 reversed:

- **First, verify nothing unique is left.** K1 and K2 have rehomed the
  skills' unique facts. Diff each cheatsheet against the pack and the manuals
  one last time, and move anything still unique into its D2 home.
- **Delete** `.github/skills/` (all six skills and their cheatsheets).
- **Delete `yo skills install`**:
  - `src/skills_command.yo` and its dispatch and help text in `src/main.yo`,
    in both CLI languages;
  - the `skills-install`, `skills-install-zh` and `skills-unknown-action`
    cli-cases;
  - `yo init --no-skills` and the `init-no-skills` case.
  - `src/context_command.yo`'s pack lookup stays. Its comments describe it as
    mirroring the skills lookup, so they are rewritten to stand alone.
  - `scripts/bootstrap/gates_fast.sh` and `scripts/install.sh` stop pinning
    and installing `.github/skills`.
- **`yo init`** writes `AGENTS.md` and a one-line `CLAUDE.md` containing
  `@AGENTS.md`, and copies no skill tree.
  - The generated `AGENTS.md` drops its "Yo agent skills" section and its
    "refresh the skills" footer. It keeps the command block that starts with
    `yo context`.
  - An existing `AGENTS.md` or `CLAUDE.md` is left alone, as `AGENTS.md` is
    today.
  - Re-record the `init*` goldens. They no longer contain a skill tree, so
    later documentation edits stop touching them.
- **Release bundles** stop carrying `.github/skills` (`release.yml`'s seed
  and native bundles).
- **Docs, en-US and zh-CN:**
  - `README.md` "AI Agent Skills" becomes a short "AI agents" section: `yo init`
    writes `AGENTS.md`, and `yo context` is the version-matched language pack.
  - `BUILD_SYSTEM.md`'s project tree drops `.agents/skills/`.
  - `CONTEXT.md` says the same as the new README section.
- **Existing projects.** There is no compatibility shim (single-user policy).
  The six README example projects delete any committed skill copies during the
  migration that VALUES_BY_DEFAULT's "retire the migrations" step gates on.

### K5 — The snippet gate (amended 2026-10-13)

#1288 already makes `yo fmt` format ` ```yo ` blocks in `docs/`, `.github/` and
`README.md`, and CI checks that they parse. A fragment or an intentionally
invalid example is fenced ` ```yo ignore `. (The original text named
` ```rust ` blocks, but since 2026-10-10 every Yo block is fenced ` ```yo `.)

K5 upgrades that parse check to a **type-check**.

- **Scope (amended 2026-12-01):** every **complete-program** ` ```yo ` block
  (not `ignore`) in `pack/context.md`, `docs/en-US/*.md`, `docs/zh-CN/*.md`
  and `README.md` is extracted and run through the compiler. A complete
  program contains `export(`, `test(` or `main ::`, or declares its expected
  errors in the fence (` ```yo expect=E0xxx `). Every other block is a
  fragment: `yo fmt --check` proves it parses, and it is not type-checked.
  (The original text asked for every block; most fragments cannot stand
  alone, and fencing them all ` ```yo ignore ` would make the ignore count
  meaningless.)
- **Running it:** CI's `docs-checks` job runs the whole gate and is on
  merge-gate's needs. `gates_fast.sh` GATE 9 runs the links and parity checks
  (seconds, no compiler); the examples check is the CI job's (about 5 minutes
  with 4 jobs), and a local run covers the Markdown a branch changed
  (`--changed origin/develop`). A block that is a fragment and cannot
  type-check on its own is fenced ` ```yo ignore `.
- **Its first run is K7's inventory.** Every block still written in a pre-VBD
  form fails.
- **The opt-out risk (§6) stands:** K5 reports the `ignore` count, and a
  rising count gets questioned in review.
- **Status (2026-11-21):** landed REPORT-ONLY as `scripts/check-docs.py`
  (CI job `docs-checks`), together with a link check and an en/zh parity
  check. It type-checks the complete-program blocks (`export(`/`test(`/`main ::`, or a
  ` ```yo expect=E0xxx ` fence) rather than every block. Usage and the fence
  conventions: `.github/instructions/documentation.instructions.md`.

> **BLOCKING 2026-12-01 (branch `v0283/akc`).** The first full run with a
> tree binary of develop `a4083b16a` was already green: 219 program blocks
> (138 unique) checked, 0 failed; 743 fragments; 57 ` ```yo ignore `; links
> and parity 0 findings. `--report-only` is deleted from the script, the CI
> job fails on a finding and is on merge-gate's needs, and a docs-only PR
> (which builds no stage 1) restores develop's stage 1 from the build cache
> instead of checking with the seed. The ignore count fell from 57 to 56:
> the pack's one ` ```yo ignore ` block (a rejected-borrow fragment) went
> with the pack trim under §5.4.

### K6 — Rules that point at the old layout

> **LANDED 2026-11-24 (branch `docs/akc-k2k3k6`).** K4 had already rewritten
> `AGENTS.md`, `docs/*/CONTEXT.md` and the testing golden note. What remained:
> two "yo-verification skill" pointers (`yo-syntax`, `yo-design`), now
> `docs/en-US/FORMAL_VERIFICATION.md`, and the `reference/YO_CONTEXT.md` C6
> addendum.

- `AGENTS.md` "update the cheatsheets … immediately" becomes "update the pack,
  the manual, or `.github/instructions/`, whichever is the fact's home (§D2)".
  Its "skill files (`.github/skills/`)" check-after-a-change line, its
  `src/skills_command.yo` row and its `yo skills install` command go.
- Fix the references to the removed files: `.github/instructions/` (the
  `yo-syntax` cheatsheet's string-indexing pointer, the `yo-design` "keep …
  cheatsheets in step" lines, the `testing` golden note), `docs/en-US` and
  `zh-CN` `CONTEXT.md`, and `reference/YO_CONTEXT.md` (an addendum linking
  here: C6's "skills for workflow" is superseded by D1).

### K7 — The post-VBD docs sweep (added 2026-10-13, maintainer)

Once V5 has landed, the docs still describe the language as VBD found it. K7
removes that old content in one pass, after K5's gate has listed what no
longer checks.

- **Scope:** `docs/en-US` and `docs/zh-CN` (every manual), `README.md`,
  `pack/context.md`, `.github/instructions/`, and the doc comments in `std/`
  that `yo doc` publishes. `plans/`, `issues/` and `code-reviews/` are
  historical records and stay as they are (`AGENTS.md`, "Reading historical
  documents").
- **What goes:**
  - Every pre-VBD form: `ref(...)`/`atomic(...)` types, the old parameter
    words (`own`, `sink`, `inout`, `imm(x)`, `mut(x)`), `Dispose` (after the
    Drop rename), implicit copies of owning values, a bare closure into a
    `Dyn(Fn)` slot, and the pre-A1 future and handle forms.
  - **History narration in user docs** ("used to be", "since vX.Y.Z", "was
    renamed from", "before #NNN"): a manual describes the language as it is,
    and the record of how it got there belongs in `plans/` and `issues/`. A
    migration note may stay only where a migration still exists, until
    VALUES_BY_DEFAULT's "retire the migrations" step removes it.
  - Manuals and sections whose subject was deleted, such as
    `COMPILE_TIME_RC_WITH_OWNERSHIP_ANALYSIS.md` (replaced,
    VALUES_BY_DEFAULT §3.14), and the links that point to them.
- **How:**
  - K5's failures are the work list for code.
  - A grep list of the removed spellings, plus the history phrases above, is
    the work list for prose.
  - Each manual's en-US and zh-CN pages are swept in the same PR.
  - Split by manual if a PR gets large.
- **Exit:**
  - K5 is green over every manual with no new `ignore` tags.
  - The grep list finds nothing outside `plans/`, `issues/` and
    `code-reviews/`.
  - Each manual's zh-CN page matches its en-US page section by section.

> **LANDED 2026-12-01 (branch `v0283/akc`).** VBD docs PR-3 (#2199) had
> already swept the manuals, the pack and the instruction files for the
> post-VBD language, so K5's first blocking run found nothing to fix in code
> blocks. The grep list (`own(`/`sink(`/`inout(`/`imm(`/`mut(` as parameter
> modes, `ref(`/`atomic(`, `Dispose`, `with_allocator`, `Trace`/collector,
> `rc(`/`box(`/`arc(`, `for_await`, `AllowMacroDef`, `open(`, `ref_count`,
> the old operator-trait names, and the history phrases: "used to",
> "since/as of vX", version stamps, "was renamed"/"formerly"/"old name",
> "#NNN landed", dated "until 2026-…", "no longer", "previously", and the
> zh-CN 曾经/以前/旧版/不再/已删除/… forms) ran over `docs/`, `README.md`,
> `pack/context.md`, `.github/instructions/` and the `///`/`//!` comments of
> `std/`. True hits fixed:
>
> - the manuals: two version-stamped measurements
>   (`ALGEBRAIC_EFFECTS`, `PARALLELISM`), "old Yo" (`ASYNC_AWAIT`), the
>   closed 2026-09-25 audit history (`THREAD_SAFETY`), and one zh-CN "不再"
>   with no en-US counterpart; both languages each time;
> - `.github/instructions/`: the lifted `.V(..)` seed gate, two "no
>   longer"/"were deleted" phrasings;
> - `std/` doc comments, ~45 modules: the prelude's `Send`/`Sync`/
>   `Acyclic`/`Drop` docs named `ref(...)`/`atomic(...)` types and
>   `Dispose`; `Rc`/`Box`/`Arc` narrated `rc()`/`box()`/`arc()`;
>   `RwLock.with_read` was documented as binding by value (it lends `&T`)
>   with a pre-VBD example; `Array`'s `Default` doc named `fill` for what is
>   now `comptime_fill`; every module `## Stability` section that told when
>   something landed or what it replaced now says what is true.
>
> False positives, left as written: `sink(x)` and the `mut(x)` binding forms
> (current); inline-asm `inout`; `Regex.escape`, `File.open`, the log level
> `Trace`; "garbage collector" in "Yo has no collector"; the C runtime's
> `ref_count` field and "dispose function" in `ASYNC_AWAIT`'s internals;
> `yo-syntax.instructions.md`'s E0009 table row naming the deleted mode
> words (it documents the diagnostic); `CTFE.md`'s `AllowMacroDef` section
> (user macros exist until `backlog/MACRO_AND_ISO_REMOVAL.md` Part C deletes
> them); `docs/about/` (the author's story); the live `str` seed gate in the
> prelude; and the std `DEPRECATED, removed in v0.2.32` alias blocks, which
> are true of an overdue deletion, not stale prose (§7). zh-CN versus en-US:
> the parity check (pages, ```yo blocks, H2) and an H3/H4 count comparison
> agree on every page.
>
> The manuals also stopped citing `plans/` (29 lines per language, the
> remainder VBD docs PR-4, #2209, left): a release bundle ships no `plans/`,
> and `documentation.instructions.md` already forbade the citations. Each
> was a design-record pointer, so it was dropped, or replaced by a manual
> link (`FFI.md` → `MEMORY_SAFETY.md`) or a rule id (D3, D5); the two
> "Design Document" sections (`DERIVE_TRAITS`, `TYPE_REFLECTION`) went in
> both languages. The encoding modules' Stability prose, which still named
> the module-prefix aliases #2208 deleted, now names the surviving
> functions.

## 5. Exit criteria

Checked 2026-12-01 on develop `a4083b16a` plus branch `v0283/akc`:

1. Met: the §2 duplicates lived in the skills, deleted with K4; the pack
   states each rule in condensed form and points at its manual for depth.
2. Met: no `.github/skills/`, no `src/skills_command.yo`, no
   `yo skills install`.
3. Met: the §2 claims were fixed in K0; K5 is blocking and green.
4. Met: `pack/context.md` had grown to 29,020 bytes (it crossed 24,576 on
   2026-11-28 as VBD's docs PRs added to it); the trim brought it to 23,846
   bytes (23,971 with S3b-`str` PR E's `as_str` sentence, #2207) and `check-docs.py`'s `pack` check now enforces the cap (coordinator
   decision 2026-12-01: keep 24 KB, leave headroom for v0.2.83–v0.2.90's
   additions). What left the pack, under K3's overflow rule: the iterator
   combinator closure modes, `Ordering`'s methods and the key-snapshot idiom
   (to `SYNTAX.md`, "Iterator and for loop"); reference-field re-pointing and
   `get_mut`/`first_mut`/`last_mut` (to `OWNERSHIP_AND_BORROWING.md`); and,
   already in a manual and so only deleted from the pack, the handle trait
   impls' detail (`TRAITS.md`), the count API (`WEAK.md`), E0932 and E0627
   (`ALGEBRAIC_EFFECTS.md`), the `Io` value's detail (`ASYNC_AWAIT.md`), the
   by-value `&x` binder rule (`FUNCTIONS.md`), the format-spec grammar
   (`STRINGS.md`), wrapper patterns (`PATTERN_MATCHING.md`), float `cmp`
   (`DATA_TYPES.md`), the unsafe example (`FFI.md`) and the pack's one
   rejected-borrow fragment. Both languages for each added paragraph.
5. Met for the K7 grep list; the remaining hits are the false positives
   listed under K7.

1. No rule is stated in both the pack and a manual. A spot-check of the §2
   duplicate sections finds each in exactly one home.
2. `.github/skills/`, `src/skills_command.yo` and `yo skills install` are
   gone. `yo init` writes `AGENTS.md` and `CLAUDE.md` and copies no skill
   tree. Release bundles carry no skills.
3. Every §2 stale claim is fixed or deleted. The snippet gate (K5) type-checks
   the pack and every manual, and is green.
4. The pack stays under 24 KB.
5. K7's grep list of pre-VBD forms and history phrases finds nothing in the
   user docs.

## 6. Risks and open questions

- **Translation volume.** K1 adds roughly 400 lines to the manuals, and every
  one needs a zh-CN counterpart. It is the slowest part of the plan, so split
  K1 by manual if one PR gets too large.
- **Does `AGENTS.md` trigger as well as a skill did?** For agents that read
  `AGENTS.md` (or `CLAUDE.md`), it is loaded at session start, which is
  earlier and more reliable than a skill matching on its `description`. The
  loss is an agent that reads neither, working on Yo code inside an unrelated
  repository (D1). Measuring it waits for the BEND B4 evals harness, as
  `YO_CONTEXT.md` exit criterion 3 does.
- **The snippet gate's opt-out tag.** It must not become a way to hide stale
  examples. K5 reports the opt-out count, and a rising count gets questioned
  in review.

## 7. Follow-ups outside this plan

- **std doc comments cite `plans/` and `issues/` paths** (~340 lines). `yo doc`
  publishes them and a release bundle ships neither directory; the manuals
  cite no `plans/` path. K7's grep list did not cover citations, so a
  separate sweep rewrites or drops them.
- **Done:** the `DEPRECATED, removed in v0.2.32` std aliases K7 found
  (`issues/fixed/2026-12-01-std-deprecated-aliases-outlived-their-removal-release.md`)
  were deleted by #2208.
