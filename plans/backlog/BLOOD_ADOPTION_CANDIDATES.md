# What to take from Blood: adoption candidates checked against the tree

**Status:** BACKLOG — research (Fable, 2026-12-23); nothing here is adopted until the maintainer decides each item, and no roadmap row is changed by it. Written at the maintainer's request ("an audit on the Blood programming language … and see if there is anything we could adopt from it"). Path: `plans/backlog/BLOOD_ADOPTION_CANDIDATES.md`.

**Which Blood.** `anomalyco/blood` (<https://github.com/anomalyco/blood>), the project behind <https://blood-lang.org>, first released on 2026-12-22. An older, unrelated project has the same name and a similar tagline: `jkindrix/blood` (created 2026-01-09; "algebraic effects, generational memory safety, multiple dispatch"). Pages by third parties mix the two, so every fact below comes from the site or from `anomalyco`'s two repositories, and nothing comes from a search result.

**Fact base.** Blood: `anomalyco/blood` at `d41fc1980a2e` (branch `dev`, 2026-12-23; the release `v0.0.19` is `2d107f137191`), `anomalyco/blood-benchmarks` at `a093f1b164ce`, and the site as served on 2026-12-23 (the home page, `llms.txt`, `llms-full.txt`, eleven example files, the changelog). Yo: `origin/develop` `825a73e626` (v0.2.92 published). The study was checked on that tree; nothing is rewritten for later ones.

The Blood member of the candidate catalogues
([`SILK_ADOPTION_CANDIDATES.md`](SILK_ADOPTION_CANDIDATES.md),
[`AUSTRAL_ADOPTION_CANDIDATES.md`](AUSTRAL_ADOPTION_CANDIDATES.md),
[`HYLO_ADOPTION_CANDIDATES.md`](HYLO_ADOPTION_CANDIDATES.md),
[`UNISON_ADOPTION_CANDIDATES.md`](UNISON_ADOPTION_CANDIDATES.md),
[`ROC_ADOPTION_CANDIDATES.md`](ROC_ADOPTION_CANDIDATES.md)), with the same
filter and the same discipline: every idea ends with a verdict and a slot,
and the catalogue is pull-only (`plans/README.md`). Blood's parts are
Rust's ownership without written lifetimes, Silk-shaped requirement and
failure rows, Hylo's parameter conventions, Unison's store of definitions and
Hypothesis's test generation, so most of it has been weighed. This study
repeats none of that: where a Blood idea is another document's, the row says
"rider on" and adds only what Blood's version changes. The riders are steps 2
to 5 of [`VERDICTS-128`](../verdicts/VERDICTS-128-the-0-3-x-series.md) (RV-2,
RV-6), [`VERDICTS-130`](../verdicts/VERDICTS-130-the-borrow-checker-and-a-loan-facts-pass.md)
B3 and B4, H5 and H12 (Hylo), N3 and N4 (the gap audit), UN1, UN7, UN8, UN15
and UN28 (Unison), SK8, SK9 and SK12 (Silk), RO1 (Roc), AU13 (Austral), K1 and
FX4, CP0 and CP2f, EX-3, `std/simd` with MJ27 to MJ30 (Mojo), and FL-2, FL-3,
FL-4, TD-2, DM-3 and SG-2 of
[`AGENT_ONLY_POSITION.md`](AGENT_ONLY_POSITION.md). *Judgment* marks an
assessment.

**Rulings respected.** Errors are values and a function leaves only through
its own `return` (`ERRORS_AS_VALUES.no-handlers`, `ERRORS_AS_VALUES.try`). A
future's type has no effect row (`ERRORS_AS_VALUES.future-no-row`). A
capability is a parameter and a handler is a trait value. No macros, and the
derivable list is closed at seven (`REMOVE_MACROS.D1`, `REMOVE_MACROS.D7`). No
SMT solver in the product (`PROOF_KERNEL`). No runtime dependent types
(`DEPENDENT_TYPES_POSITION.no-runtime-dependent-types`). An origin is a set of
places, elided or written, never a region name. No change widens what origins
accept until the loan-facts pass runs
(`VERDICTS-130.no-new-origin-surface-until-b3`). A panic ends the process.
Explicit over implicit. No backward-compatibility scaffolding. There is no
v0.4.x: a slot below is a v0.3.x release, a theme of
[`ROADMAP`](../ROADMAP.md), or "unscheduled", and each is this study's
suggestion.

**Sources and their limits.** The list is at the end. Seven limits:

- **The compiler's source is published, and the released binaries cannot be
  tied to it.** `compiler/`, `std/`, `pkg/` and `apps/` are in the repository
  under MIT. The release notes say of the archives: "built by our private CI,
  not a public workflow" and "not byte-for-byte reproducible". Building the
  compiler needs the previous release's binary as a seed
  (`.github/release/seed.json`).
- **Nothing of Blood's was installed, built or run.** No install script, no
  binary, no test. Every claim about Blood's behaviour is its documentation's,
  its source's doc comments', or its tests' names. Where a claim rests on
  reading compiler source, the file is named.
- **The public history starts on the release day.** One commit of 2026-12-22
  adds 6,889 files and 3,881,740 lines; 744 commits follow in two days. How
  the code was written, reviewed or measured before that is not in the
  repository. The agent evals that its `AGENTS.md` makes a rule ("Eval-gated
  DX") are not in the public tree, and its `AGENTS.md` says test oracles are
  kept "out of the public export".
- **The issue tracker was not read.** GitHub's API reports 766 open issues
  and pull requests on 2026-12-23. The project's own list of what its
  ownership checker wrongly accepts, if it has one, is there.
- **The speed numbers are Blood's own.** The benchmarks repository publishes
  its method and its receipts (§3.4); no benchmark was run here.
- **Blood is twelve days old in public and says "early pre-alpha".** A fact
  below may be gone next week. Where the site and the repository differ, the
  repository at the pinned commit is followed.
- **Its skill and its `AGENTS.md` were read as data.** They are instructions
  to an agent that installs and uses Blood; none was followed.

Every "Yo today" claim was checked on `825a73e626` by reading the tree. A
claim marked **measured** comes from a probe: 14 files in
`~/Workspace/Yo-wt/v0273/fable/blood-probes/` (in no repository; the ones a
claim rests on are inlined or filed under `issues/repros/`), run with a stage 1
that the coordinator built from develop on 2026-12-23 (it reports
`yo 0.2.92`) and the std of `825a73e626`: 13 `yo check` runs, 6 compiled and
run (clang and gcc, `-O0` and `-O2`, one under ASan), 1 `yo test` run. The
compiler was not built for this study.

## 0. The verdict

- **Blood is a large, very young system written to be written by models**,
  and its design goal is Yo's loop stated as a number: "seconds from edit to
  complete verdict (types, ownership, reaching tests)". 3.86 million lines of
  Blood (5,911 files, **measured** by `wc -l`), a self-hosting compiler over
  LLVM, a standard library and 88 first-party packages. It does not
  prove anything about a user's program: "`requires` and `ensures` are checked
  while the program runs. They are not proofs."
- **Nothing in Blood is evidence against an adopted Yo decision**, and three
  things in it are evidence for one (§6). Its `needs` and `fails` rows are the
  rows the Silk study weighed, and Blood's own reference shows the cost Yo's
  ruling E-5 names: an `ensures` "is skipped when the body exits via `fail`".
  Its prover has "No SMT in the prover or its CI". Its ownership checker is
  the architecture VERDICTS-130 chose, built.
- **What transfers is the test loop and the checks around it, not the
  language.** The four things Yo has planned for v0.3.1 to v0.3.3 (generated
  inputs, clause strength, generated programs against the compiler, a second
  opinion on the borrow checker) exist in Blood's tree as working code, and
  each shows a design detail the plans have not fixed yet (BL3, BL4, BL9,
  BL10).
- **Three gaps in Yo were measured while reading it.**
  - A refined parameter is checked by nothing: `show(i32(250))` against
    `refine(i32, le_100)` passes `yo check` with rc 0 and one summary line,
    and the program prints 250 (`p4`, `p4b`, `p4c`). Blood rejects the literal
    at compile time and traps or returns an `Option` otherwise (BL1).
  - A test that asserts nothing passes: three of three green, one with no
    assert and one whose assert is on a branch never taken (`p10`). Blood
    lints both (BL2).
  - E0901 at a field moved out through a `&mut` says "Move the whole value
    instead", which that position cannot do; the repair, `replace` from
    `std/mem`, is named nowhere in the message (`p7`, `p7b`).
- **Blood's borrow rules are Yo's rules with two inferences added and three
  things refused** (§3.3). The inferences: which parameters a result borrows
  from, and which parts of a `mut` argument a callee changes. Both are read
  from the callee's body, and Blood's specification states the price: "an edit
  to a body can make a caller fail". The refusals: no mutable reference as a
  value, no stored capturing closure, no iterator over a collection. Blood
  does not claim soundness: "the ownership checker is early pre-alpha and
  still accepts some unsafe programs". Yo keeps written origins (BL23, BL24).
- **Its speed comes from LLVM, an AVX2 baseline, a range prover that removes
  bounds and overflow checks, and libraries tuned one kernel at a time.** On
  line-for-line kernels its own receipts put it at 0.98 times `clang -O3`. The
  range prover is CP2f, built, with one idea CP2f lacks: a 97-line checker
  that replays each proof (BL29).
- **40 ideas, one row each** (§4): 7 adopt or adapt, 20 riders, 2
  investigate, 11 rejected or nothing to take. §2 lists 14 more things as
  already matched.

The ranked top six (§7 has the order and the first steps):

| # | Candidate | Why it ranks here | Slot |
| --- | --- | --- | --- |
| 1 | **BL1.** A refinement is checked where the value becomes refined | The one clause form that nothing checks from K0 to K6, and the form a model reaches for first (`NonZero(i32)`). A constant that refutes it is accepted today | question now; the constant case v0.3.1, the run-time case with step 2 (v0.3.2) |
| 2 | **BL2.** A test that checked nothing is not a pass | The audit's hole H2 is "only the author's tests run the asserts". The cheapest green a model can write is a test with no assert, and `yo test` prints a tick for it | v0.3.2, with `yo test --props` |
| 3 | **BL3, BL4.** The tape, the replay token and the five verdict words, as riders on `yo test --props` | Step 3 has to choose how inputs are generated, shrunk and replayed. Blood's choice needs no shrinker per type and makes "no input met `requires`" a non-pass | **taken** by AGENT_ONLY_POSITION RV-2 (2027-01-01), v0.3.1 |
| 4 | **BL9, BL10.** Riders on the generated-program job and on the second opinion | Blood's fuzzer compares four backends and a warm store against a cold one, and shrinks what differs; its second opinion reads the lowered program with its drops placed, on every build | v0.3.1 (step 5; B1 to B3) |
| 5 | **BL29.** A range pass whose proofs are replayed (rider on CP2f) | CP2f's soundness gate is a UBSan run and a mutation corpus. A proof that a small checker replays is a gate in the build | the "Fast programs" theme |
| 6 | **BL12, BL13, BL18.** Tests tiered by what they can reach, selected by reverse reach, and a local command log | They are what lets Blood's skill say "edit, then run `blood test`" and nothing else. The log is the recorder that FL-1's and SK12's replays need | the agent-loop theme; BL18 any release |

## 1. Blood in brief

All **read** on 2026-12-23.

- **The pitch.** "A stupidly fast language for building anything", "memory-safe
  with typed effects and built-in verification", "no garbage collector". The
  README's first bullet is the incremental check, the second is testing.
- **Status.** "Blood is early pre-alpha and will change a lot, with no backward
  compatibility before 1.0." Version 0.0.19. Hosts: macOS 15 on Apple Silicon,
  Linux x86-64 and arm64 with glibc; Windows "experimental". "We're not taking
  outside pull requests."
- **Size.** 3,859,454 lines in 5,911 `.blood` files: `compiler/` 1,477,391,
  `pkg/` 1,445,715, `std/` 502,014, `apps/` 360,351. 2,306 files are named
  `*_tests.blood` and 37,434 lines start a `test "…"`. Seven authors in the
  public history.
- **Ownership.** One owner; `x: T` borrows for reading, `mut x: T` borrows
  exclusively, `move x: T` takes ownership, and the call repeats `mut` and
  `move`. A `view T` is a read-only borrow. Nobody writes a lifetime: the
  checker computes a summary per function. `linear` types must be consumed.
  §3.3.
- **Effects.** `fn f(x: T) -> U needs { S } fails { E }`. A `service` is an
  interface, a `layer` implements it, and `provide { L } { … }` at a root
  (`main`, a test) supplies it. `fail`, `?`, `??`, `try { … } catch { … }`.
- **Contracts and refinements.** `requires cond` and `ensures { r => cond }` on
  free functions, checked at run time. `type Percent = u64 where self <= 100`.
- **Concurrency.** `scope { … }`, `fork`, `all { … }`, `race { … }`,
  `race_ok`, `scope(max_concurrency = N)`, `with_timeout`; OS threads through
  `PoolTasks`, fibers in the test interpreter.
- **Compile time.** `@derive(...)`, where a deriver is a Blood function that
  returns quoted code (`@deriver(f)` with `quote { .. }`); `const` evaluation
  under a step budget.
- **The compiler.** A store of definitions (`.blood/store`) queried per
  definition (`compiler/store_v2`, `compiler/query`), a type checker, an
  ownership checker (`compiler/own`), an IR named BIR with its own verifier and
  range prover (`compiler/prove`), an interpreter for BIR (`compiler/eval`)
  that runs compile-time code and tests, LLVM for release builds and a direct
  x86-64 and arm64 emitter for development builds.
- **Tools.** `blood check`, `test`, `lint`, `build`, `run`, `bench`,
  `profile`, `map`, `show`, `guide`, `pkg`, `lsp`, `daemon`. Diagnostic codes
  are words (`live_view`, `use_after_move`): 92 in the checker's table.
- **For an agent.** `skills/blood/SKILL.md` (17.8 KB), three reference pages,
  16 examples, 13 `blood guide` cards of about 4 KB each. §3.1.

## 2. Where Yo and Blood already agree

Listed so nobody proposes it again.

| Blood | Yo today | Where |
| --- | --- | --- |
| A loan ends at its holder's last use (rule 3) | The same | `VALUES_AND_OWNERSHIP.18` |
| A live view locks its place, not the fields beside it (rule 4) | The same (**measured**, `p2b`) | `VALUES_AND_OWNERSHIP.18` |
| `v.push(v.len())`: arguments finish before the call takes `mut` (rule 7) | A later argument may read what an earlier one lends | `pack/context.md`, "Local borrows" |
| A returned view keeps its source locked in the caller (rule 11) | **Measured** (`p1`): E0911, and the note names the elided result origin and the spelling that narrows it | `docs/en-US/OWNERSHIP_AND_BORROWING.md`, "origins" |
| A borrow returned from one branch, the source changed in the other ("one pattern that Rust refuses works here") | **Measured**: accepted (`p3`, and it runs clean under ASan), and the twin that keeps the `Option` and reads it after the push is E0911 (`p3b`) | VERDICTS-130 §0 |
| Known issue of v0.0.19: "in `f(p, g(mut p))`, `f` can receive `p` after `g` changes it" | Not present. **Measured** (`p9`): `sum(p, bump(&mut p))` and its three variants give `102 202 102 202` under clang and gcc at `-O0` and `-O2`; the by-reference form is E0910 (`p9b`) | `VALUES_AND_OWNERSHIP.28` |
| Overflow, division by zero, a bad shift and a bad index trap in every build; `@overflow(wrap)` per function | Traps at every `-O`; `wrapping_add` per operation | `SAFE_MODE.traps` |
| A trap ends the program; `defer` does not run | A panic ends the process | `ERRORS_AS_VALUES.panic-ends-the-process` |
| `requires` and `ensures` run as checks | A contract is a check at run time until K6 | `PROOF_KERNEL` K0 |
| No SMT solver in the compiler | The same | `PROOF_KERNEL` |
| No `unsafe` outside std, the compiler and a package that declares `ffi` | `unsafe(...)` per operation and `yo unsafe-report` (UA-A, v0.2.93) | `PROVED_BY_DEFAULT.UW` |
| No copy without `.clone()`; no hidden reference count | The same | `VALUES_AND_OWNERSHIP` |
| `m.with { mut v => … }` for a lock; no guard value | Closure doors | `std/sync/mutex.yo` |
| No backward compatibility before 1.0, enforced by a check (`tools/kaizen-check`) | `AGENTS.no-compat-shims` | `AGENTS.md` |

Also the same: one formatter, a toolchain version pinned per project, a
compiler that must rebuild itself, and documentation shipped inside the
toolchain for a model to read (`share/skill/`; `yo context`).

## 3. The four questions

### 3.1 What Blood does for a model that writes code

**The skill.** One file of 218 lines whose byte size is capped by a table in
the repository (`tools/docs-budget.tsv`: 18,000). In order:

1. The loop, in two lines: "Inner loop: edit, then run `blood test` (skip
   `check`/`lint` …)" and "Finish gate (once at end): `blood check` +
   `blood lint`".
2. A table "Write | Not" of 21 rows. Each row is a spelling a model brings
   from Rust and the Blood form: `let i: u64 = 0` and not `let mut`;
   `x.to_u64()` and not `as`; `.Some(x)` and not `Some(x)`.
3. A generated block of std signatures (45 dense lines), written by
   `skills/blood/gen-std-sig` from the store.
4. A list "Already Exists" of packages, so a model adds a dependency and does
   not write a parser.
5. Ownership in three bullets, pitfalls in four, the command table, where to
   read next.

Beside it: `references/errors.md`, **generated** from the compiler's code
table, one line per code with "Raised when" and "Fix" (92 rows, 13 KB);
`references/language.md` (42 KB) and `references/traps.md` (26 KB); 16
examples that a script checks (`skills/blood/check-examples`); and a test file
that fails when the skill and the compiler drift apart
(`compiler/drive/skill_drift_tests.blood`). `blood guide <topic>` prints one
of 13 cards offline, each with a byte cap in `docs/guide/topics.tsv`
(ownership: 4,000 bytes).

Yo has the same parts under other names: the pack (24,536 bytes of a 24,576
cap, every example compiled in CI), `yo context` for signatures, `yo explain`
and `yo fix`. Four differences are worth a row: the wrong-prior table comes
first (BL15); the whole code table is one read (BL16); every page an agent
reads has a byte budget, not only the pack (BL17); a manual topic is a card
of 4 KB and not a page (rider on DM-3).

**Diagnostics.** Yo is ahead. Blood's JSON carries rendered strings: "no
separate `code`, `span`, or `fix` fields" (`references/errors.md`). Yo's
carries spans and repairs, and `p1`'s E0911 explains the elision rule and
prints the signature that would fix the caller. Blood's codes are words; that
is not worth a renumbering (BL40).

**The test loop.** This is where Blood is ahead, and it is one mechanism seen
from four sides (**read**: `compiler/query/reach.blood`,
`compiler/query/close/test_schema.blood`, `compiler/drive/test_run/verdicts.blood`):

- `blood test FILE` runs the tests beside the file and the tests of its
  direct callers; `--all-reaching` widens; `blood test --list SYMBOL` prints
  "the tests that reach a definition".
- Every test's reachable code gets a tier "from the compiler's own facts …
  never from a name list": `Pure`, `TargetPure` (it reads `size_of`),
  `Sandboxed` (it asks for a file system or a clock through an in-process
  layer), `RunDependent`, `HostEffectful`.
- A pass of a cacheable tier is remembered under the digest of everything the
  test reaches. "Failures are never kept and a non-pass revokes that key's
  file."
- A cacheable test runs with a scrubbed environment (`LC_ALL=C`, `TZ=UTC`,
  `HOME=/nonexistent`, a fixed `PATH`, its own temporary directory).

So after an edit the command is `blood test`, and what runs is what the edit
can have changed. Yo runs every test of a file on every call, and each small
`yo check` in this study cost 16 to 22 s of user CPU on a loaded box (the
last line of each probe's output). UN8 plans the three steps; BL12 and BL13
are what Blood adds to them.

**Incremental checks.** "In Blood's own 3.6 million lines, checking a
one-line change to a compiler function took about 0.2 seconds" (README; its
own number). The mechanism, **read** in `compiler/query/stage/body.blood`: a
definition publishes separate facets (its contract, its loan summary, its
checked body), and a caller records which facets it read. Of a callee's body a
caller reads one thing: "its loan summary … This is the only facet read of a
callee's body, so a caller's recorded read set names the summary and never the
code." A body edit that leaves the summary's hash alone rechecks no caller; a
doc comment or a local's name is "absent by construction". The process is
one-shot over a store on disk, and a resident daemon is opt-in
(`BLOOD_DAEMON=1`). The cost is visible too: `compiler/store_v2` and
`compiler/query` are 53,420 lines without their tests. BL14.

**Rules for the agents that write Blood itself** (`AGENTS.md`, capped at
8,192 bytes). Three are Yo's own in other words: one canonical form for each
thing, no compatibility layer, measure before optimizing. One is new as a
written rule: "Eval-gated DX: test formatting, diagnostic, or syntax/DX
changes on agent evals". Its evals are not public, so what they measured
cannot be read (TD-1 is Yo's plan for the same).

### 3.2 Verification

Blood has no prover of programs. It has four layers of testing, and each is
the built form of a step in VERDICTS-128.

| Blood | What it is | Yo's plan |
| --- | --- | --- |
| `test "…" (seed: u64, mut random: std.Tape)`, `verify.property`, `--fuzz`, `--replay TOKEN` | Inputs drawn from a recorded choice stream, shrunk on failure, replayed from a printed token | Step 3, `yo test --props` (v0.3.2) |
| `verify.compare(fast, full)` | A differential test against an oracle, with the same shrinker | none |
| `verify.breaks(mutant, proof).assert_caught()` | A planted mutant must be caught; any other verdict is `Survived` | Step 4, `yo test --strength` (v0.3.3) |
| `tools/diff-fuzz` | Generated programs run on four backends; outcomes compared; a warm store compared with a cold one | Step 5, the generated-program job (v0.3.1) |
| `pkg/verify`: `Model`, `explore`, `liveness`, `conform`, `refine`, `linearizable`, `explore_dpor` | An explicit-state model checker as a library: every reachable state of a hand-written model, the shortest trace to a violation, and an implementation replayed against the model | none; "proofs about interleavings" are outside 0.3.x |
| `compiler/prove` | Ownership and numeric claims on the IR, re-verified before code is emitted | VERDICTS-130 B1 to B4; CP2f |

**What the model checker is.** A `Model<S, A>` has `init`, `actions`, `step`
and `check`. `explore` walks the state graph breadth-first, so a violation
comes with the shortest path to it. The verdict is one of five words
(`pkg/verify/README.md`):

- `Proved`: the space was exhausted;
- `Bounded`: "stopped early on `MaxStates` or `MaxDepth` — never a proof";
- `Sampled`: "randomized trials passed — evidence, never a proof";
- `Violated`, with a witness;
- `Unknown`, with a reason, among them `NoTrials` and `AllRejected`: "Zero
  total accepted trials return `Unknown`".

It proves a property of the model the author wrote, not of the program.
`conform` and `refine` connect the two: every reachable edge of the model is
replayed on an implementation (`Sut`), and a refused or divergent step is a
violation. That half is model-based testing, and it is what would be worth
having (BL6).

**What Yo should read from this.** The words. A run that tried inputs and a
run that exhausted a space are different results, and a run in which no
generated input met the precondition is not a result at all. `yo test --props`
"a small exhaustive scope and then random" (ROADMAP, v0.3.2) is two of these
words and should print which (BL4).

**Refinements.** `type Month = u8 where self >= 1 && self <= 12`:

- a literal outside the range does not compile;
- a value guarded on its path (`if n >= 1 && n <= 12 { quarter(n) }`) is
  accepted with no check, "over an unsigned base";
- anything else is `type_mismatch`, and the message names the two
  constructors: `Month(n)`, which traps, and `Month.check(n)`, which returns
  an `Option`;
- a `match` over a `Month` needs no fallback arm, and `Option<Month>` is one
  byte.

The rule is that a value of the refined type has passed the predicate, at
compile time or at run time. Yo's `refine(T, p)` has the opposite rule since
K0: the predicate is a `logic` function, "so it never runs", and
`docs/en-US/FORMAL_VERIFICATION.md` says "nothing checks either at run time".
§5.1.

### 3.3 The borrow rules, against Yo's origins

Blood's specification is `docs/features/ownership-spec.md`: "Sixteen rules say
what Blood's checker accepts and refuses. Read them once and you can predict
its answer. Rules 1–14 and 16 are built; rule 15 is a design that isn't."

| Rule | Blood | Yo | Same? |
| --- | --- | --- | --- |
| 1 | The signature says read, `mut` or `move` for each argument, and the call repeats it | `&T`, `&mut T`, by value; the call writes `&` and `&mut` (E0914) | Same facts. The default differs: a bare Blood parameter borrows, a bare Yo parameter takes (decision 30) |
| 2, 9 | A moved value is gone, as a whole | E0901; no partial moves | Same |
| 3, 4 | A loan ends at the last use; a view locks its place only | Decision 18 | Same |
| 5 | A `mut` call conflicts only with what the callee changes: a view of `g.name` survives `advance(mut g)` when `advance` writes `g.score` | **Measured** (`p2`): E0911. `&mut g` lends `g` whole | **Blood accepts more**, from the callee's body (BL24) |
| 6 | `let r = rows[i]` is a view; "Assigning `r.n` changes your local copy and leaves `rows` alone" | `r := &xs(i)`; a write through `&` is E0908 | Yo refuses the silent copy |
| 7 | Arguments finish before the call takes `mut`; one known hole (§2) | Two-phase for every `&mut` argument; E0910 | Same rule; Yo has no such hole (`p9`) |
| 8 | A `mut` place may be empty for a while and must be full at every exit (`mut_place_empty`) | **Measured** (`p7`): E0901; the repair is `replace` | **Blood accepts more** (BL25, H5) |
| 10 | Copy out of an element, never move | Decision 20 | Same |
| 11 | A result's origins are inferred; `-> view str from { a, b }` is a written ceiling | Elided: every reference parameter. Narrower: written, `-> &(T, y)`, and the body is checked against it | **Blood infers what Yo writes** (BL23) |
| 12 | A slice from `provide { std.mem.Arena }` cannot leave the block | Not compared: Yo's allocators are values | — |
| 13, 14 | A field or a `Vec` keeps a view when its type says `view T`; the type has no parameter | The type declares `comptime(p) : Origin`; `ArrayList(&T)` carries its element's origins | **Blood infers what Yo writes** (BL27) |
| 15 | A capturing closure cannot be kept in a local or a field ("not yet") | A closure with capture-list borrows is a value (`BORROW_CHECKER_COMPLETENESS.P4-1`) | **Yo accepts more** |
| 16 | A view cannot outlive the block that owns its source | E0912, E0909 | Same |

**How it is built** (**read**: `compiler/own/sig.blood`,
`compiler/ir/facts.blood`, `compiler/prove/verify_bir_own.blood`). Each
function gets a summary, `FactsSig`: the parameter paths it reads, the ones
it changes, the origins of its result, what escapes, and four facts beyond
ownership (`total`, `deterministic`, the host capabilities it reaches, whether
it may be interrupted). Recursive groups are solved to a fixed point over a
control-flow graph. The checker then plans the drops, and a second,
independent pass re-checks the lowered program with those drops in place: 14
rules over BIR, 10,844 lines, and the emitter accepts only a unit carrying a
token "minted solely by `verify_direct_unit`". The prover's README: "No
`assume` or bypass flags."

That is VERDICTS-130's ruling, built: facts per body from one walk, a solver
that reads only those, and a second opinion. Two things in it are riders
(BL10): the second opinion is not a nightly job but part of every build, and
it reads the program codegen will emit, so a drop placed wrongly by lowering
is its finding too.

**Is it sound?** Blood says no, in three places. `.github/SECURITY.md`: "the
ownership checker is early pre-alpha and still accepts some unsafe programs."
The release notes carry one known hole (§2). Rule 15 is unbuilt. The
repository holds tests of the rules (`compiler/own/*_tests.blood`, 55,040
lines; a fuzz test; the differential fuzzer) and, as far as this reading
found, no model or proof of them. Whether the checker is sound in practice
could not be tested here.

**What it refuses that Rust and Yo accept.** A mutable reference is not a
value: `mut` is a way to pass an argument, and the only writable borrow in
its list of types is the slice `mut [T]`. A capturing closure is passed where it is
written and nowhere else. `traps.md`: "No `Map.iter()` or `Vec.iter()`: use
`for_each`". The standard library is therefore written with callbacks
(`for_each`, `m.with { … }`, `Vec.drain_with`), and 3.86 million lines exist
under those limits. Yo decided the other way on each (first-class `&mut T`,
closures as values, `gen` and `Iterator`), and nothing here argues for going
back: the limits buy Blood a simpler checker, which Yo is replacing on its
own schedule.

**Why Yo keeps written origins.** *Judgment.* Three reasons, the first from
Blood's own text.

1. "Callers are checked against that summary, so an edit to a body can make a
   caller fail, and the caller is rechecked in the same run." In Yo a
   signature is what a caller, `yo diff` and a reviewing person read; a body
   edit that changes a caller's verdict is a contract change nobody wrote.
2. The elided default already gives the experience Blood advertises. Blood's
   home-page example (`longer(x, y) -> view str`, no annotation) is `p1` in
   Yo, with no origin written, and the error at the misuse is the same.
3. Rule 5 needs the `changes` summary of every callee. Where there is no
   body to read, Blood uses a ceiling (`compiler/own/sig.blood`: "bodiless
   trait, service, foreign and callback ceilings"). So the same call is
   accepted when its callee is known and refused when it goes through a
   trait *(reasoned from that comment, not run)*.

### 3.4 How it reaches its speed, and what the numbers are

**Mechanisms**, each **read** in the tree or its docs:

- LLVM at `-O3` for release builds, ThinLTO on request, and a CPU baseline of
  `x86-64-v3` (AVX2) on Linux and `apple-m1` on a Mac: "The program won't
  start on older CPUs" (`docs/blood-defaults.md`).
- `compiler/prove`: a numeric abstract interpretation over intervals and
  difference constraints that discharges "provable bounds, overflow, negation,
  division, and shift guards". A `requires` feeds it. A length is below 2^48 by
  construction, so `while i + 64 <= data.len()` cannot wrap. `blood profile
  --static` lists "which traps and spills are left".
- No hidden reference count and no copy on write; a 24-byte buffer; a string
  of up to 23 bytes inline; a per-thread allocator cache.
- `std.simd` with checked loads: `u8x32.load(bytes, at)` is a bounds-checked
  call, and the loop condition lets the prover remove the check. No `unsafe`.
- Libraries tuned one kernel at a time against instruction counts: of the 139
  commits dated 2026-12-23, several are `perf(...)` on one codec or one join.
  `blood profile --compare` "exits 2 when instructions, allocations or copies
  go up".

Only two of these are language or compiler features Yo lacks, and both are in
the backlog: the range pass (CP2f) and `std/simd`.

**The numbers.** The site's headlines ("2.37× faster than ripgrep at a regex
search", "15× faster than jq", "1.42× faster than simdjson") are Blood's own.
The method is published and is sound as a design
(`blood-benchmarks/METHODOLOGY.md`): outputs compared by digest before any
timing, the same CPU target on both sides, the allocator named, Rust also run
with overflow checks on, instruction counts beside wall time, interleaved
runs, a receipt per benchmark. What the receipts at `a093f1b164ce` support is
less than the headlines:

- They were taken with compiler 0.0.17 on "a shared 8-vCPU cloud VM" and are
  "tagged `exploratory` (not bare-metal publishable)"; 564 of 887 command rows
  are marked `NOISY`.
- Of 41 suites, 6 are measured through its judge: 1 "qualified", 1
  "direction-consistent", 2 "inconclusive", 2 "provisional". The ripgrep figure
  has a receipt (`results/v0.0.17/regex.json`, ratio 2.37) that is "on disk
  (awaiting … ingestion)", so its own judge has not ruled on it.
- On line-for-line kernels against `clang -O3` the geometric mean is 0.98, with
  `spectral-norm` at 0.83 and `nbody` at 0.93. The large wins are one library
  against another (its PNG decoder against libpng, 3.24×), which measures the
  libraries.
- The compile-time table is on a synthetic tree ("strictly monomorphic `u64`
  functions (no generics, traits, macros, or async)"): a warm check after a
  body edit in 78 ms at 1.045 million lines, and a development build after the
  same edit in 9.5 s, which it lists as 12.8 times slower than Cargo. The fast
  part is the check, not the build.

The repository lists its losses under "Honest Losses & Trade-offs". That
habit is worth more than any row in it.

## 4. The ideas, one row each

Columns: what Blood does; what Yo does today; the verdict; the cost; the
slot. **Adopt** and **Adapt** rows add something Yo lacks. A **rider** adds a
datum or a clause to a candidate another document owns. Sizes are S (days),
M (one to two lane-weeks), L (more).

### 4.1 Verification and tests

| Id | Blood | Yo today | Verdict | Cost | Slot |
| --- | --- | --- | --- | --- | --- |
| BL1 | **A refined value has passed its predicate**: a literal is checked at compile time, a guarded value is proved, anything else goes through `T(n)` (traps) or `T.check(n)` (an `Option`) | `refine(T, p)` erases; **measured**: a variable 250, the literal 250, and the literal 0 at `NonZero(i32)` all check with rc 0 and "1 clause(s) unchecked" (`p4`, `p4b`, `p4c`); `p4` prints 250. `check_non_zero` exists | **Adopt** in two steps, behind a question (§5.1) | S to M, then S on step 2 | the question now; v0.3.1; v0.3.2 |
| BL2 | **Lints for a test that cannot fail**: `AssertlessTest` ("no check at all"), `ConditionalAssert` ("some run of the test performs no check"), `SleepInTest` | **Measured** (`p10`): a test with no assert and one whose assert is never reached both print a tick. RV-6 ("no green without coverage") has no per-test instance | **Adopt**, counted at run time (§5.2) | S | v0.3.2 |
| BL3 | **The tape.** A run draws from a recorded choice stream; "Choice `0` is always the simplest value or variant, so lowering choices shrinks values"; the shrinker edits the tape (delete an element's span, zero, halve), never a value; a failure prints a token (`bt1_…`) that replays it | No generated input of any kind. RV-2 plans generators by type "built into the runner", a shrunk failure "appended to a regression file as a Yo test" | **Rider** on RV-2 and step 3 (§5.3) | — | v0.3.2 |
| BL4 | **Five verdict words**: `Proved`, `Bounded`, `Sampled`, `Violated`, `Unknown`; zero accepted trials is `Unknown` | `yo test --props` is planned as "a small exhaustive scope and then random"; the words for its outcomes are not fixed | **Rider** on RV-2 and RV-6 (§5.3) | — | v0.3.2 |
| BL5 | **A budget is a count**: `@budget(max_steps: …, max_heap_allocs: …)` traps at the step or allocation that breaks it; commit `fb6b2833`: "replace all ten wall-clock checks with `@budget(max_steps)`" | `yo test --timeout` is seconds. Step 3 plans "a step budget". The `Debug` allocator counts blocks, and one CLI case asserts zero allocations | **Rider** on step 3: the budget of a generated run is a count of loop iterations and calls, so a regression file gives one verdict on every machine; seconds stay the outer limit | — | v0.3.2 |
| BL6 | **A model and an explorer in the library**: `Model` (`init`, `actions`, `step`, `check`), breadth-first `explore` with the shortest trace, and `conform` and `refine`, which replay every reachable edge on an implementation | None. `tests/` holds hand-written state-machine tests | **Adopt** the smallest part as std, after step 3 (§5.4) | M, std only | 0.3.x after v0.3.2, as filler |
| BL7 | **Liveness under fairness, linearizability (Wing and Gong's search), and a schedule explorer with partial-order reduction** (`liveness.blood`, `linear.blood`, `conc.blood`) | None. EX-3 plans a simulation executor; the agent-loop theme has "a seeded order for the ready queue under `yo test`" | **Investigate** with EX-3: each needs a deterministic executor first. Not a proof of interleavings: the verdict is `Bounded` unless the space is exhausted | L | with EX-3 |
| BL8 | **A gate that must fail**: `verify.breaks(mutant, proof)`, where any verdict but `Violated` is `Survived`; and sites that must be reached (`rt.expect(.Sometimes, name)`) "to catch vacuous passes" | Step 4 plans mutants and "clause coverage beside the rate" | **Rider** on step 4: a mutant the run could not decide (a budget hit, no accepted input) counts as survived, never as killed; and the report lists the arms of the body that no generated input reached | — | v0.3.3 |
| BL9 | **`tools/diff-fuzz`**: seeded, well-typed, terminating programs; outcomes normalized to a value, a trap kind, a timeout or a refusal; compared across the interpreter, two LLVM levels and the direct emitter; a `ddmin` shrinker writes `repro-seed-<S>.blood`; `--edit-mode` checks a warm store against a cold one | Step 5: "a nightly job compiles generated safe programs under the sanitizers, two C compilers and two optimization levels". Not built | **Rider** on step 5 (§5.5) | — | v0.3.1 |
| BL10 | **The second opinion is in the build and reads the lowered program**: `verify_bir_own`, 14 rules, fail-closed, no bypass flag | VERDICTS-130 B3: a nightly job beside the checker "that decides nothing", with "codegen's drop points compared with the facts'" | **Rider** on B3 and B4, and on H12 (§5.6) | — | v0.3.1; B4 |
| BL11 | **A simulated disk with a fault schedule, and time a test can assert**: `std.sim.Disk.faults(.{ eio_at: 2, space: 0 })`; under `Tasks.Deterministic` a test asserts that a cancel happened at 20 ms and the scope returned at 26 ms | EX-3 plans `std/io/sim` and virtual time; SK8 asks that its stand-ins be std modules | **Rider** on EX-3 and SK8: its acceptance list names a fault by operation index, and one test that asserts the virtual time of a cancellation and of the cleanup after it | — | **taken** by USER_DEFINED_IO_EXECUTORS §11.1 (2027-01-01) |

### 4.2 The agent loop and tools

| Id | Blood | Yo today | Verdict | Cost | Slot |
| --- | --- | --- | --- | --- | --- |
| BL12 | **A test's tier is computed, and decides whether its pass may be remembered** (§3.1) | Every run executes every test. UN8 step (c): "verdicts cached only where pure"; SK9 decides by watching the run | **Rider** on UN8 (c), SK9 and UN28 (§5.7) | — | the agent-loop theme |
| BL13 | **Tests are selected by reverse reach from a definition**: a file's sibling tests and its direct callers', `--all-reaching`, `test --list SYMBOL`, and a cap (500) above which the command asks for the flag | Selection is by name pattern, shard or path. UN8 (a) selects by import closure; UN15 plans `yo context --dependents` | **Rider** on UN8 (a) and UN15: the unit is the definition once FL-2 keys results by function; until then the import closure. The cap is worth copying: a selection that silently grows to everything teaches nothing | — | the agent-loop theme |
| BL14 | **A definition publishes facets, and a caller records which it read** (§3.1). Warm body-edit check: 78 ms at 1.0 million synthetic lines, 143 ms on its own compiler (its numbers) | A resident process only (`--watch`); reuse across processes waits for the env-graph snapshot (UN7). FL-2 plans results keyed by function | **Rider** on FL-2 and UN1: the split to copy is contract, summary, body, with the summary the only part of a body a caller may read. Blood reaches its number without a resident process, at the price of 53,420 lines of store and query engine; that is a datum for FL-1, not a reason to change it | — | the agent-loop theme |
| BL15 | **The skill opens with the wrong spellings** (21 rows, "Write \| Not"), and the compiler has a code for them (`old_syntax`: "write the form the message names") | The pack states them inline, one per paragraph. TD-2 plans a coded diagnostic with a unique repair per foreign spelling | **Rider** on TD-2: when its codes land, the pack gains the table (the foreign form, the Yo form, the code), near the top | — | v0.3.2 (TD-2) |
| BL16 | **The whole code table in one read**: `references/errors.md`, generated, 92 rows of code, "Raised when" and "Fix" | `yo explain --list` prints 125 lines of code and title; a fix is one `yo explain E0xxx` per code | **Adapt**: `yo explain --list` gains a form that adds each code's one-line repair from the registry (the flag's name is open), so a model reads the table once (about 10 KB) | S | v0.3.2, with FL-4 |
| BL17 | **A byte budget for every page an agent reads** (`tools/docs-budget.tsv`: `AGENTS.md` 8,192; each guide card about 4,000; "Out of room? Cut something, or link to the code") | The pack is capped (24,576). `AGENTS.md` is 25,234 bytes and the seven files of `.github/instructions/` are 4 KB to 96 KB, uncapped (**measured**, `wc -c`) | **Adopt** as a ratchet (§5.8) | S | any release; no surface |
| BL18 | **A local command log, off by default**: `BLOOD_CALLS` writes `calls.jsonl` with each command's arguments, paths, timings and test failures; "Blood never sends it anywhere" | None (grep of `src/cli.yo`). FL-1's gate is "replay a recorded agent session", and nothing records one | **Adopt** (§5.9) | S | any release; before FL-1 |
| BL19 | `blood test --failed` reruns the last failures; `--last` prints the last report; `--slowest N`; `--trace` runs one test in the interpreter and prints its last 256 events and its locals | None of the four (`yo test --help`) | **Adopt** `--failed` only: the JSON events already carry each test's status, and the last run's failures go in a file under `yo-out/`. `--trace` needs an interpreter for run-time code: reject | S | 0.3.x filler |
| BL20 | **Typed holes**: `?N: Type`, reported with the expected type and the locals in scope; `tools/blood-suggest` fills one | N4: adopted into the backlog as a rider on `todo()` | **Rider** on N4: a third shipped instance, with the hole numbered so a tool can address it | — | with N4 |
| BL21 | **Each release ships an API diff and an upgrade note** (`api-diff.txt`, `UPGRADE.md` of at most 4 KB) beside the version-matched skill | Release notes are written by hand; FL-3 plans `yo diff <rev>` with an API layer | **Rider** on FL-3: the `### Breaking changes` list of a release is `yo diff <previous tag>` over std, generated | — | with FL-3 |
| BL22 | **Lints kept by ratchet files**: `NeedlessClone`, `CloneInLoop`, `WildcardEnumMatch` (on in `compiler/` only), `UnusedPureResult`, `UnusedNeeds` | A model's reflex repair for E0901 is `.clone()`; nothing reports a clone whose source is not used again. A `_ =>` arm over an enum hides a variant added later | **Investigate**: two censuses over `std/` and `src/` (a `.clone()` whose source has no later use; a wildcard arm over an enum declared in the same package), then a warning with a unique repair for the first if the count is not noise. `UnusedPureResult` is K5's and SK4's; `UnusedNeeds` is SK3's twin | S (the counts) | 0.3.x filler |

### 4.3 Ownership

| Id | Blood | Yo today | Verdict | Cost | Slot |
| --- | --- | --- | --- | --- | --- |
| BL23 | **A result's origins are inferred from the body** (rule 11) | Elided means every reference parameter; a narrower origin is written and checked. **Measured** (`p1`): the E0911 note already prints the spelling | **Keep rejected** (§3.3). One **rider** on FL-4: when the callee is in the same package and its body yields from one parameter only, that note's repair is `unique`, and `yo fix` writes `-> &(T, y)` | — | — |
| BL24 | **A `mut` call conflicts only with what the callee changes** (rule 5) | **Measured** (`p2`): E0911. The explicit form exists: lend the field, `advance_score(&mut g.score)` | **Keep rejected**: read from the body, and answered by a ceiling where the callee has no body to read. Reopen only as a written form, after B4 | — | — |
| BL25 | **A `mut` place may be empty for a while** (rule 8) | **Measured** (`p7`): E0901. H5 weighed Hylo's version: "Investigate", sound "only while a panic ends the process", full again at every `io.await` and `yield` | **Rider** on H5: a second shipped language with the rule, and its exit condition as one coded error (`mut_place_empty`). It widens what the move checker accepts, so it waits for B3. The misleading help is filed (§8, F1) | — | with H5 |
| BL26 | **Mutation is a way to pass an argument; a capturing closure is second-class** (rules 1, 15) | First-class `&mut T`; closures as values | **Nothing to adopt** (H2 said the same of Hylo). §3.3 has what the limit costs Blood's library | — | — |
| BL27 | **A field keeps a view with no parameter on the type** (rule 13) | The type declares its origin parameter | **Keep rejected**: with no parameter a signature cannot say which of two holders a view came from, and Blood answers from the body again | — | — |
| BL28 | **Linear types as shipped**: `linear struct`, `T: ?Discard`, `linear_not_consumed`, `defer` and `errdefer` to consume on every exit, and a second collection API for linear elements (`Vec.new_linear`, `push_linear`, `pop_linear`, `drain_with`) | N3 is a question (`issues/questions/2026-12-16-should-yo-have-must-consume-linear-types.md`); AU1 to AU6 corrected its first version and arrived at the bound `?Discard` | **Rider** on N3: Blood ships the spelling AU3 proposed, and shows two costs the question should price: every container needs a twin API for elements that cannot be dropped, and `?` needs `errdefer` beside it, because an early exit would drop the value | — | with the question |

### 4.4 Speed

| Id | Blood | Yo today | Verdict | Cost | Slot |
| --- | --- | --- | --- | --- | --- |
| BL29 | **A range prover whose proofs are replayed**: intervals and difference constraints, no solver; a claim on the IR is re-verified before emission, and `witness.blood` replays a proof with "zero search, zero recursion, zero heap allocation" in 97 lines; "No `assume` or bypass flags"; an SMT solver only "offline as a differential soundness oracle for transfer functions" | CP2f: the same domains ("intervals and difference bounds"), planned, with a UBSan run and a mutation corpus as its soundness gate | **Rider** on CP2f (§5.10) | — | the "Fast programs" theme |
| BL30 | **The checks that are left are a report, and the ratchet counts instructions**: `blood profile --static`, `--prove`; `--compare` "exits 2 when instructions, allocations or copies go up" | CP0 plans guard counters; the memory ratchet measures RSS | **Rider** on CP0: the per-function count of guards still emitted is printed for users, since it is what tells a model how to restate a loop; and the pack gains Blood's three sentences of "code the prover can follow" in Yo's terms once CP2f exists | — | with CP0 |
| BL31 | **A SIMD load is a checked call on a slice**: `u8x32.load(bytes, at)`; `load_tail` pads the last block | `std/simd` is a candidate (LANGUAGE_FEATURE_CANDIDATES §2); MJ27 to MJ30 are four decisions for it | **Rider**, a fifth decision: a load takes a slice and an index and is bounds-checked like `xs(i)`; no load takes a pointer in safe code; CP2f's pass is what removes the check | — | with `std/simd` |
| BL32 | **AVX2 as the default CPU baseline** | The C compiler's default for the target triple | **Keep rejected**: a program that does not start on an older CPU is a default nobody chose. A build may ask for a baseline; `--target` stays a triple (`TARGET_TRIPLES`) | — | — |

### 4.5 Other language areas

| Id | Blood | Yo today | Verdict | Cost | Slot |
| --- | --- | --- | --- | --- | --- |
| BL33 | **`needs` rows, services, layers and `provide`** | A capability is a parameter; a handler is a trait value | **Keep rejected** (§6) | — | — |
| BL34 | **`fails` rows, `fail`, `?`, `??`, `try`/`catch`** | `Result`, `try`, a declared error enum | **Keep rejected** (§6). *`??` alone was reopened on 2026-12-24, for `Option` only, and paused the same day: [`COALESCING_OPERATOR`](COALESCING_OPERATOR.md)* | — | — |
| BL35 | **`@derive` as a compile-time function**: a deriver returns quoted code; JSON, a command line, an HTTP router and client, SQL rows, columns (`std.SoA`), a generator (`std.Draw`) | `derive` is a builtin over seven traits; anything else is a written `impl`, whose body may be a shape form | **Keep rejected** (§6). One **rider** on RF-J: Blood's list is the demand a shape-form library should be measured against, and most of it is a walk over a type's fields (JSON, `bind.Pack`, SQL rows, the command line, `std.Draw`) | — | — |
| BL36 | **`all`, `race`, `race_ok`, `scope(max_concurrency = N)` as blocks**; a scope returns after every task has finished its cleanup | `io.spawn_scoped`; K1 (`TaskScope`), `try_join_all` and FX4 (`map_concurrent`) are std candidates in CE-1 | **Rider** on K1 and FX4: no syntax. Two semantics to copy: `race` joins the losers before it returns, and a limit on concurrency belongs to the scope | — | **settled** in COMPOSABLE_EFFECTS §3.10 (2027-01-01): losers are joined; the limit stays with `map_concurrent` |
| BL37 | **A fetched package may do nothing until the root grants it**: `Dep { caps: [...] }`, `Grant { via: ["http", "tls"], caps: [.Fs] }`, `allow_ffi`, `allow_callbacks`; `test_caps` widens for tests | SG-2 plans an allow list per package; RO1 a sealed default; AU13 the trust surface pinned by hash | **Rider** on SG-2 and RO1: a grant to a dependency of a dependency names the chain, and only the root's grants count; tests have their own, wider list | — | the packages theme |
| BL38 | **No imports**: every name is a full path or in the prelude | `{ names } :: import("module")` | **Keep rejected**: an import list is what `yo context` and a selection by import closure read | — | — |
| BL39 | **`let` is mutable; a bare parameter borrows** | `mut(x)`; a bare parameter takes ownership | **Keep rejected** (`VALUES_AND_OWNERSHIP.30`; explicit over implicit) | — | — |
| BL40 | **Diagnostic codes are words** | `E0911`, with `yo explain` | **Keep rejected**: the title is in the message, and renaming more than a hundred codes buys nothing a model cannot read today | — | — |

## 5. Notes on the candidates

### 5.1 BL1: a refinement is checked where the value becomes refined

**Measured.** The whole program, `p4b`:

```yo
{ println } :: import("std/fmt");

le_100 :: logic((fn(x : i32) -> bool)(x <= i32(100)));

show :: (fn(p : refine(i32, le_100)) -> i32)(p);

// Blood: "the compiler rejects a literal outside the limit" (`quarter(13)` does not compile).
main :: (fn() -> unit)({
  println(`${show(i32(250))}`);
});
export(main);
```

```text
contracts: 1 clause(s) unchecked — nothing checks them at run time, and no command proves them in this release
  fn@p4b-refine-literal.yo:5 refine#0
check: p4b-refine-literal.yo — evaluator OK
```

rc 0. With a variable in place of the literal (`p4`) the compiled program
prints `250`. With std's own family, `half(i32(10), i32(0))` against
`denom : NonZero(i32)` is accepted the same way (`p4c`).

`yo check` says so, in one line, and the manual says so. What is wrong is
the shape of the feature after K0:

- A `requires(x <= i32(100))` on the same function is an assert in every
  build. The refinement that says the same thing is nothing in any build.
  The stronger-looking form is the weaker one, and a model that reads
  `NonZero(i32)` in a signature will take it as enforced.
- A constant that refutes the predicate is accepted. Before K0 the solver
  refuted it; `FORMAL_VERIFICATION` §7 planned "literal construction (CTFE
  discharges when the value is known)".
- `std/spec/refine.yo`'s module documentation says "a plain `T` does not
  coerce silently". It does (§8, F2).

**Proposal**, as a question (§8, F3), in two steps and one refusal:

1. **A compile-time-known argument is evaluated.** When the argument at a
   refined parameter is a compile-time value, the evaluator runs the `logic`
   predicate on it, as CTFE runs any function. A false result is a coded
   error at the call that prints the predicate and the value; a true one
   discharges the obligation, and it leaves the "unchecked" count. This
   rejects a program v0.3.0 accepts, so it lands under the roadmap's rule
   for a breaking change.
2. **Under `yo test` the obligation runs.** Step 2 makes every clause run in
   a test build, `logic` calls included. `refine#N` is named there: an assert
   at the call site, before the call, in the caller's names.
3. **No niche, and no flow rule.** Blood's one-byte `Option<Month>` and its
   proof from an `if` guard are a layout rule and a range analysis. The
   first has no demand; the second is CP2f's domain and can discharge a
   `refine#N` later without a new rule.

Outside test builds a refined parameter stays as it is until K6, and the
line `yo check` prints stays. The alternative, an assert in every build, is
what `requires` already is; a signature that wants the check in release
builds writes `requires`. *Judgment*: the manual should say that in one
sentence under `refine`.

### 5.2 BL2: a test that checked nothing

**Measured** (`p10`; filed, §8 F4):

```yo
{ assert } :: import("std/assert");

double :: (fn(x : i32) -> i32)(x + x);

// Blood's lint `AssertlessTest`: a test that cannot fail.
test("doubles without checking", {
  y := double(i32(2));
  _ := y;
});

// Blood's lint `ConditionalAssert`: some run of the test performs no check.
test("checks only on a branch that is never taken", {
  y := double(i32(2));
  if(y > i32(100), assert(y == i32(4), "never reached"));
});

test("checks", {
  assert(double(i32(2)) == i32(4), "2 + 2");
});
```

```text
  ✓ doubles without checking
  ✓ checks only on a branch that is never taken
  ✓ checks

3 passed
```

Blood finds the first two by analysis of the test's body and of the helpers
it calls (`compiler/lint/rules/test_quality.blood`). Yo can do it exactly and
with less: a test build already wraps each test, so it can count.

- **Rule.** The test build counts, per test, the checks that executed: a
  call of the `assert` family, or a contract clause that ran. A test that returns with a count of zero is reported
  `passed, checked nothing`, in the human output and as a status in `--json`,
  and the run's exit code is 1. A test whose point is "this does not trap"
  says so with one line, `assert(true, "runs to the end")`, which is a
  statement a reviewer can read.
- **It is RV-6's per-test instance.** RV-6: "Every gate prints what it
  covered and fails at zero". Today that holds for a run that matched no
  test, not for a test that asserted nothing.
- **Why with `--props`.** A property whose every generated input was
  rejected by `requires` is the same condition (BL4's `Unknown`), and the
  counter is the same counter.
- **Cost.** One counter in the test harness and in `std/assert`, the
  reporter, the census of how many of the tree's own tests it flags (each is
  then fixed or given its line).

### 5.3 BL3 and BL4: the tape and the verdict words

RV-2 says generators are "built into the runner" by type and a failure is
shrunk. It does not say how. Blood's answer is Hypothesis's, and it removes
a whole component:

1. **A run reads choices from a tape.** `t.pick(n)` returns a number below
   `n` and records it. A generator for a type is a function of the tape:
   an enum picks a variant, then draws its payload; a list draws a length,
   then its elements.
2. **Choice 0 is the simplest value.** The first variant, zero, the empty
   list. A draw past the end of a recorded tape reads as 0.
3. **The shrinker edits the tape and replays.** It deletes the span of one
   list element, zeroes a choice, halves it. Every candidate is still a
   valid input, because the same generator reads it. No type needs a
   shrinker of its own, and a `requires` that filtered the original input
   filters the candidates too.
4. **A failure is a token.** The tape, encoded. The regression file holds
   the token beside the rendered input, so a replay does not depend on the
   generator staying the same: a token that no longer reads back is reported
   as drifted, not as passed (`Unknown { DriftedReplay }`).
5. **One draw in eight snaps to a boundary** of its range on later attempts
   (`std/tape.blood`), and attempt 0 is uniform.

Its README adds an honest line: "Shrinking is heuristic … so witnesses are
small rather than guaranteed globally minimal."

The words `yo test --props` should print per function, taken from BL4:

| Word | Means | Exit |
| --- | --- | --- |
| `exhausted` | Every input of the small scope ran and none failed | pass |
| `sampled N` | N accepted random inputs ran and none failed | pass |
| `violated` | An input failed; its shrunk form and token follow | fail |
| `no input` | No generated input met `requires` (or the budget ended first) | fail |

`no input` is the one Yo's plan does not have. Without it a function whose
precondition the generator never satisfies reports green forever.

### 5.4 BL6: a model, an explorer and `conform` in std

The part worth having is small:

```yo ignore
// A sketch, not a design: the names are placeholders.
Model :: trait(
  State : Type,
  Action : Type,
  init : (fn(self : &Self) -> ArrayList(Self.State)),
  actions : (fn(self : &Self, s : &Self.State) -> ArrayList(Self.Action)),
  step : (fn(self : &Self, s : &Self.State, a : &Self.Action) -> Option(Self.State)),
  holds : (fn(self : &Self, s : &Self.State) -> bool)
);
```

- `explore(&m, limits)` walks the states breadth-first over a `HashSet`, and
  returns `exhausted`, `bounded` (a limit was hit: not a pass unless the
  test says a bound is what it wants) or `violated` with the shortest list
  of actions, printed as a Yo test.
- `conform(&m, &mut sut, limits)` replays every explored edge on an
  implementation that exposes `reset`, `apply` and `observe`. This is where
  it earns its place: the author model writes a twenty-line model of a
  protocol, and the explorer, not the author, chooses the sequences its
  implementation is run on.

It needs no language feature: `State` is `Eq`, `Hash` and `Clone`. It shares
step 3's regression file and its words. What it must not become is a claim:
`exhausted` is a statement about the model, and the roadmap's sentence stays
"consistent with its stated contracts on every input that was tried".
Liveness, linearizability and schedules (BL7) are a different size and wait
for a deterministic executor.

First users inside the tree, if it is built: `std/async/channel` and
`std/sync`'s state machines, whose tests enumerate sequences by hand today.

### 5.5 BL9: four details for the generated-program job

Step 5 is one sentence in the roadmap. Blood's fuzzer (2,629 lines,
`tools/diff-fuzz/README.md`) has made four choices that the job will have to
make:

1. **What is compared.** Not output text: a normalized outcome, "exact `u64`
   value, trap kind, failure, timeout, crash, gap, or refusal". Each
   generated case is a function returning one integer. For Yo: the value,
   the panic's kind, a sanitizer report, a timeout, or a compile refusal,
   compared across clang and gcc, two `-O` levels, and wasm32.
2. **Batching and bisection.** Ten cases per program; when a batch crashes
   or fails to compile, a binary search finds the seed.
3. **A shrinker in the job.** `ddmin` over blocks and statements, bounded
   (60 oracle runs), writing a reproducer file and a JSON beside it. The
   job's output is then an `issues/repros/` file, which is what "files what
   it finds" needs.
4. **An edit mode.** The fuzzer changes one constant in a helper and checks
   that each backend's warm store gives what a cold one gives. For Yo this
   is SK12's differential replay with generated edits, and the open issue
   `issues/2026-11-19-check-watch-reports-e0920-on-unchanged-lines-the-cold-check-accepts.md`
   is the kind of bug it finds.

Its generator's coverage list (in the README's first bullet) is also a
checklist: every integer width, wrapping and guarded arithmetic, structs
passed by move and by `mut`, enums and exhaustive `match`, `Option`, arrays
changed in place, bounded loops, bounded recursion, failures and their
handlers, closures, scoped tasks.

### 5.6 BL10: where the second opinion stands

VERDICTS-130 places the loan-facts pass beside the checker in a nightly job
until B4. Blood's second pass differs in two ways, and both are worth
writing into B3's design before it is built:

- **It reads the lowered program.** Its input is the IR with the drops
  already placed and every borrow already an instruction. So it checks two
  things at once: that the source was accepted rightly, and that lowering
  kept the property. Yo has had bugs of the second kind: the pitfalls list
  of `AGENTS.md` records three (a leak through a lowered call, a tail
  expression's deferred drops, a generic callee's binder). B3 already compares
  "codegen's drop points … with the facts'"; the stronger form is that the
  pass's facts are produced from what codegen consumes, not from a parallel
  walk of the AST.
- **It is fail-closed in the build, with no switch.** That is B4's end
  state, and Blood shows the cost is paid: 10,844 lines for the pass, one
  shared control-flow graph, a per-module memo. VERDICTS-130's gate for B4
  ("at most 10% of `check ./src`, or it stays a CI job") stays the right
  gate.

H12 (Hylo: "the ownership checks run over one IR") was parked until "a
lowered IR exists for another reason". The loan-facts pass's steps, places,
loans and flows are that IR.

### 5.7 BL12: tiers for tests

UN8 step (c) waits for a `pure` verdict (RO13); SK9 proposed deciding by
watching the run. Blood decides before the run, from the same per-function
facts its ownership summary carries, and its lattice has two tiers the Yo
plans lack:

| Tier | A test whose reachable code… | Its pass is remembered |
| --- | --- | --- |
| pure | is deterministic and holds no capability | for every target |
| target-pure | also reads the target (`size_of`, a `cfg`) | per target |
| sandboxed | uses a file system, clock or random source that is an in-process stand-in | per target |
| run-dependent | counts steps or allocations | never |
| host | reaches the real host | never |

- **`sandboxed` is the tier that matters for Yo.** Every Yo test body is
  handed an `Io` (UN28), so "pure" as "takes no `Io`" covers few tests. A
  test whose `Io` is `std/io/sim` (EX-3) and whose reachable code uses no
  ambient read or act (SK2) is as repeatable as a pure one.
- **Three rules to copy with it.** Only a pass is remembered; a failure
  revokes. A remembered test's environment is scrubbed when it does run, so
  it cannot pass by reading `HOME`. And UN10's rule stands: develop's
  battery trusts no remembered verdict.

### 5.8 BL17: byte budgets for the pages an agent reads

`plans/reference/AGENT_KNOWLEDGE_CONSOLIDATION.md` capped the pack. The pages
a coding agent reads before it writes compiler code are larger and have no
cap: `AGENTS.md` 25,234 bytes, and `.github/instructions/` 379,498 bytes in
seven files (`c-codegen` 95,328, `yo-syntax` 95,852, `yo-design` 87,011).

- **Rule.** `scripts/docs-budget.tsv` lists each page and a cap, set to
  today's size. `tree-hygiene` fails when a page is over its cap. A cap is
  lowered freely and raised only "when the page covers a new subject", in the
  same change, as Blood's file says.
- **What it buys.** The pressure Blood's file states: "Out of room? Cut
  something, or link to the code." Without it every lesson is appended and
  none is removed.
- **Rider on DM-3.** Blood's `blood guide <topic>` cards are the same idea
  for the manuals: 13 topics, each under about 4 KB, each ending in "See
  also". `yo context --doc NAME#section` returns a section; a cap per
  section is what keeps a section an answer.

### 5.9 BL18: a local command log

`YO_CALLS=<file>` makes each `yo` invocation append one JSON line when it
exits: the subcommand and its flags, paths relative to the project root, the
duration, the exit code, the diagnostic codes it printed, and for `yo test`
the counts. Off unless set; no hostname, no user name, nothing sent (Blood
records the hostname; Yo should not).

Three plans need it and none has it:

- FL-1's measure is "replay a recorded agent session", and SK12's
  differential mode runs "a recorded session of twenty edits". The log, with
  the tree's commits, is the recording.
- TD-1 wants "diagnostics by code" on first attempts. A week of lane work on
  this box is that table, at no model cost.
- RO16's latency budget needs the distribution of real `yo check` times, not
  a benchmark's.

### 5.10 BL29: proofs that are replayed

CP2f removes a guard when "the pass's own proof" says its trap is
unreachable, and tests the pass with UBSan and a mutation corpus. Blood adds
a third thing between the pass and the emitter:

- The pass (untrusted, with search) produces, for each discharged guard, a
  witness: a path of difference constraints whose sum bounds the index, or a
  negative cycle that shows a branch is infeasible.
- A checker replays the witness by adding the constraints along it:
  "`witness_add_i64`, `replay_diff_witness_scoped`, `replay_diff_witness`,
  and `replay_neg_cycle_i64`. Zero search, zero recursion, zero heap
  allocation". 97 lines.
- The emitter drops a guard only for a replayed witness.

For Yo this is small and it fits two decisions already made. A wrong
elision in CP2f is "a wrong value, not UB" only for arithmetic; for an index
guard it is a memory error, and the guard's absence is exactly what a
sanitizer run cannot see in code that was never fuzzed. And "a proof is
something a small checker accepts" is PROOF_KERNEL's position; CP2f need not
wait for the kernel to hold it. Two more details:

- **A `requires` is an input to the pass**, in clause order, so `at <= len`
  written before `len - at` makes the subtraction safe. That is a sentence
  for the pack when CP2f lands.
- **The solver is an oracle for the transfer functions, in CI.** Z3 is CI's
  oracle until K4; checking each transfer function of the range pass against
  it on generated operands is a use of the oracle that needs nothing in the
  product.

## 6. Keep rejected, and the evidence either way

Each with the decision it would reverse.

| Blood | Why not | Decision |
| --- | --- | --- |
| `needs` rows, services, layers, `provide` (BL33) | The row repeats what a parameter says and moves the choice of implementation away from the call. Blood's own table has six codes for wiring alone (`service_wiring`, `missing_provider`, `ambiguous_provider`, `provider_cycle`, `layer_captures_borrow`, `effect_kind_mismatch`), and an ordering rule for wrapping layers | `docs/en-US/CAPABILITIES.md`; `ERRORS_AS_VALUES.future-no-row`; the Silk study, E4 |
| `fails` rows and `fail` (BL34) | A second way out of a function | `ERRORS_AS_VALUES.no-handlers`; `ERRORS_AS_VALUES.try` |
| A deriver that returns quoted code (BL35) | A value that becomes code | `REMOVE_MACROS.D1`, `D5`, `D7` |
| Origins inferred from bodies (BL23, BL24, BL27) | A body edit changes a caller's verdict | `plans/ROADMAP.md` non-goals; decision 30; VERDICTS-130 |
| No imports (BL38) | The import list is an input to tools | — (rejected here) |
| Mutable `let`, borrowing bare parameters (BL39) | Implicit | `VALUES_AND_OWNERSHIP.30` |
| An AVX2 default (BL32) | A default that fails at start-up | `TARGET_TRIPLES` |
| Word codes (BL40) | Churn | — (rejected here) |
| A one-byte `Option` of a refined integer (BL1, part 3) | A layout rule with no demand | — (rejected here) |
| `blood test --trace` (BL19, part) | Needs an interpreter for run-time code | — (rejected here) |

**Evidence against a Yo ruling: none found.** Said once, for each ruling the
brief named.

- **No effect rows; capabilities as parameters.** Blood's rows buy three
  things: a test replaces a service without threading a parameter, a test's
  tier is known statically, and a package's grants are checked. Yo gets the
  first by passing an `Io`, and plans the other two from bodies (SG-1, SG-2).
  Blood offers no measurement that rows make a model more often right. It
  does show that the facts Yo wants to compute (`deterministic`, the host
  capabilities reached, `total`) can be carried per function and used by
  tools: they are fields of its summary beside the written rows, because the
  written rows are not exact enough for the test runner.
- **Errors as values.** Blood's reference, on contracts: an `ensures` is
  "skipped when the body exits via `fail`". That is the hole
  `ERRORS_AS_VALUES.ensures-every-return` closes, in a language that kept
  the second exit. Contracts are also "unsupported on trait/impl,
  service/layer, and intrinsic ops", and a closure "cannot name a failure
  set". This is evidence for the ruling.
- **No macros.** Blood's derives carry real weight (JSON, SQL rows, command
  lines, an HTTP client and router from one declaration). It is an existence
  proof that a model uses derives well, and no evidence that a quoted-code
  deriver is needed for them: most are per-field walks (JSON, `bind.Pack`,
  SQL rows, the command line, `std.Draw`), which shape forms cover. Two
  (`std.SoA`, `http.Api`) generate new declarations; if a Yo library ever
  needs that, it is RF-2's question, which is parked for exactly such a
  case. Blood's tree also shows
  the cost in its incremental engine: a test file exists because a derive's
  metadata changed a verdict while the definition's hash did not
  (`compiler/drive/derive_meta_verdict_tests.blood`).
- **No SMT solver in the product.** Blood made the same decision and built
  on it. Evidence for.

## 7. Ranked, and the order

| # | Item | Size | Depends on | First step |
| --- | --- | --- | --- | --- |
| 1 | BL1, refinements checked | S to M | the question (F3); step 2 for its second half | The verdict on F3. Then `p4b` and `p4c` become a CLI case that must fail, and one sentence in both manuals under `refine` |
| 2 | BL2, a test that checked nothing | S | nothing | The census: run the counter over `tests/` and `std/` and list the tests at zero |
| 3 | BL3, BL4, the tape and the words | — | step 3's design | Two paragraphs in RV-2: generation from a tape, and the four outcome words with `no input` as a failure |
| 4 | BL9, BL10, riders on step 5 and B3 | — | their designs | §5.5's four choices in the job's plan; §5.6's first point in B0's design doc |
| 5 | BL29, replayed range proofs | — | CP0, CP2f | One paragraph in CP2f: the witness and its checker as the soundness gate for index guards |
| 6 | BL18, the command log; BL17, the budgets | S each | nothing | `YO_CALLS` in `src/cli.yo` behind one environment read; `scripts/docs-budget.tsv` at today's sizes |

After these: BL12 and BL13 when UN8 is started; BL6 when step 3 has landed;
BL16 with FL-4; BL19's `--failed` and BL22's two counts as filler.

Not on the list, and the reason: nothing from §4.3 and nothing from §4.5.
Blood's language is Rust, Hylo and Silk recombined, and each of those was
weighed. Its contribution to Yo is in what surrounds the language.

## 8. To file

Not Blood ideas. Found by the probes, filed with this study (2026-12-23).

| | Finding | Probe | Kind | Filed as |
| --- | --- | --- | --- | --- |
| F1 | E0901 at a field moved out through a `&mut` says "Move the whole value instead" and names no repair that applies there (`replace`, `take`) | `p7`, `p7b` | bug, S3 | `issues/2026-12-23-e0901-at-a-field-moved-out-through-a-mut-reference-names-no-repair-that-applies.md` |
| F2 | `std/spec/refine.yo` documents "a plain `T` does not coerce silently"; a plain `i32`, and the literal `0`, are accepted at a `NonZero(i32)` parameter | `p4c` | bug, S3 (documentation) | `issues/2026-12-23-std-spec-refine-says-a-plain-value-does-not-coerce-silently-and-it-does.md` |
| F3 | Should a refined parameter be checked where a value becomes refined? | `p4`, `p4b` | question (BL1) | `issues/questions/2026-12-23-should-a-refinement-be-checked-where-a-value-becomes-refined.md` |
| F4 | `yo test` passes a test that executes no check | `p10` | gap, S3 (BL2) | `issues/2026-12-23-yo-test-passes-a-test-that-executes-no-check.md` |
| F5 | Three doc examples in std bind a local named `old`, which is E0407: `std/mem.yo` (two) and `std/sync/refcell.yo` (one). The doc-block gate fails only on parse errors | `p11` | bug, S3 (documentation) | `issues/2026-12-23-three-std-doc-examples-bind-old-which-is-e0407.md` |
| F6 | E0401 for an unimported `panic` reads `did you mean "Sync"? import it: { panic } :: import("std/assert");` | `p3`, first run | a second case of an open issue | a dated note on `issues/2026-12-03-the-e0401-did-you-mean-help-suggests-operator-names.md` |

One number, as in the Silk study: each `yo check` of a 10-to-25-line probe
cost 16 to 22 s of user CPU here, at a load of 37 to 41. Blood's README
claims 0.2 s for a one-line change in 3.6 million lines. That is its number
and RO16's subject, not a new candidate.

## Sources

Read on 2026-12-23.

- <https://blood-lang.org/>: the home page (text extracted from the HTML),
  `llms.txt`, `llms-full.txt`, `sitemap.xml`, the eleven `*.blood.txt`
  examples and `changelog.md`.
- `https://github.com/anomalyco/blood` at `d41fc1980a2e`. Read in full:
  `README.md`, `AGENTS.md`, `.github/SECURITY.md`,
  `docs/features/ownership-spec.md`, `docs/compiler-workflow.md`,
  `docs/blood-defaults.md`, `docs/guide/` (`ownership`, `effects`, `testing`,
  `concurrency`, `perf`, `traps`, `language`, `bytes`, `topics.tsv`),
  `skills/blood/SKILL.md`, `skills/blood/references/errors.md`,
  `compiler/README.md`, `compiler/prove/README.md`, `pkg/verify/README.md`,
  `tools/README.md`, `tools/diff-fuzz/README.md`, `tools/docs-budget.tsv`,
  `releases/v0.0.19.md`. Read in part (doc comments and declarations):
  `compiler/own/*.blood`, `compiler/ir/facts.blood`,
  `compiler/prove/witness.blood`, `domain.blood` and `verify_bir_own.blood`,
  `compiler/query/stage/body.blood` and `sig.blood`, `compiler/query/reach.blood`,
  `compiler/query/close/test_schema.blood`,
  `compiler/drive/test_run/verdicts.blood`, `compiler/runner/test_exec.blood`,
  `compiler/lint/types.blood` and `rules/test_quality.blood`,
  `compiler/bir/types.blood`, `std/tape.blood`, `std/simd.blood`,
  `skills/blood/references/language.md` and `traps.md`.
- `https://github.com/anomalyco/blood-benchmarks` at `a093f1b164ce`:
  `README.md`, `METHODOLOGY.md`, and the keys of three receipts under
  `results/v0.0.17/`.
- GitHub's public API, without credentials, for the two repositories'
  creation dates and counts and for `jkindrix/blood`'s description.

Not read: the issue tracker; the other 5,800 source files; `pkg/` beyond
`verify`; the UI, SQL and HTTP libraries; `docs/blood-style.md` and
`docs/lexicon.md` beyond three searches; the install scripts; the release
archives.

## Method

- Read `AGENTS.md`, `plans/README.md`, `plans/ROADMAP.md`, the Silk and
  Austral catalogues as models, VERDICTS-128 and VERDICTS-130, the rows of
  `plans/DECISIONS.tsv` on errors, effects, capabilities, macros, derive,
  origins, borrows, testing and verification (`scripts/decisions-for.sh`),
  `AGENT_ONLY_POSITION.md` §3, the row tables of the Unison, Roc, Hylo and
  Kotlin catalogues, CODEGEN_PERFORMANCE's CP2f, `docs/en-US/FORMAL_VERIFICATION.md`
  on `refine`, `docs/en-US/OWNERSHIP_AND_BORROWING.md` on origins, and the
  pack.
- Both repositories were cloned into a directory of their own and only read.
  No script, binary, build or test of Blood's was run. Counts over Blood are
  `git ls-files`, `wc` and `grep` over the clone.
- 14 probe files (`RESULTS.txt` beside them has each command and its exit
  code). Every ` ```yo ` block above is one of them, formatted with the stage 1
  named at the top.
- Not done: no build of Yo, no run of the pinned Z3, no Blood program
  compiled or run, no benchmark repeated.

## Maintenance

Pull-only. When an item is adopted it moves to the plan that owns it (RV-2
for BL3 and BL4, the step-5 plan for BL9, VERDICTS-130's B0 design for BL10,
UN8 for BL12 and BL13, CP2f for BL29, AGENT_ONLY_POSITION for BL16 to BL18)
and its row here gains the link. A row whose premise changes is marked
"premise stale, re-decide" in place; rows are not rewritten. Blood changes by
hundreds of commits a day: a re-read pins a new commit and appends, and the
numbers of §1 and §3.4 are frozen at `d41fc1980a2e` and `a093f1b164ce`.
