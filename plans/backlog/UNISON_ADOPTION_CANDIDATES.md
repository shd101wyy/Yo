# What to take from Unison: adoption candidates checked against the tree

> **Trued 2026-12-22 (backlog cleanup, against `origin/develop` `3a4b8df9ab`):** UN2 landed: F1 is fixed (#2539), so "fix F1 before v0.2.93" in §0 and §8 is done, and UN3's first half with it. F7 is out of date (`scripts/check-doc-blocks.py` runs in `test.yml`), and so is F6 (AGENTS.md names no `yo.lock` version any more). UN26 is built in part (doc-comment blocks are parsed in CI, not compiled and run). The other candidates are not built.

> **Read 2026-12-22 ([`VERDICTS-128`](../verdicts/VERDICTS-128-the-0-3-x-series.md)):** there is no v0.4.x. A slot below written "0.4", "0.4 or later" or "0.5+" is not a release: the item is unscheduled until [`ROADMAP`](../ROADMAP.md) names it, and a slot written "0.3.1" or "0.3.x" is the study's suggestion. The language is never frozen (`AGENTS.never-freeze`): a change that had to land "before the freeze or in 0.4" lands in any release, under the roadmap's rule for a breaking change.

**Status:** BACKLOG — research (Fable, 2026-12-16); nothing here is adopted until the maintainer decides each item. Written at the maintainer's request (a language-lessons study of Unison). Intended path: `plans/backlog/UNISON_ADOPTION_CANDIDATES.md`.

**Fact base for the Yo claims below:** develop `f61993440` with the seed v0.2.89 (the study was checked on that older tree; nothing was rewritten for later ones).

The Unison member of the candidate catalogues
([`RUST_ADOPTION_CANDIDATES.md`](../archive/RUST_ADOPTION_CANDIDATES.md),
[`ZIG_ADOPTION_CANDIDATES.md`](../archive/ZIG_ADOPTION_CANDIDATES.md),
[`KOTLIN_ADOPTION_CANDIDATES.md`](KOTLIN_ADOPTION_CANDIDATES.md)), with the same
filter (§0 of the Rust document) and the same discipline: every idea ends with
a verdict and a slot, and the catalogue is pull-only (`plans/README.md`).
It builds on five documents written the same day and repeats none of them: the
gap audit ([`LANGUAGE_FEATURE_CANDIDATES.md`](LANGUAGE_FEATURE_CANDIDATES.md) §8, N1 to N16) and the Hylo, Roc, Whiley and Why3, and Austral studies ([`HYLO_ADOPTION_CANDIDATES.md`](HYLO_ADOPTION_CANDIDATES.md), [`ROC_ADOPTION_CANDIDATES.md`](ROC_ADOPTION_CANDIDATES.md), [`WHILEY_WHY3_ADOPTION_CANDIDATES.md`](WHILEY_WHY3_ADOPTION_CANDIDATES.md), [`AUSTRAL_ADOPTION_CANDIDATES.md`](AUSTRAL_ADOPTION_CANDIDATES.md)).
Where a Unison idea is one of theirs, the row says "rider on": RO16 (the
latency ratchet), RO13 (`pure` as a computed verdict), RO19 (the checker keeps
going), RO23 (a recording `Io`), RO1 (sealed dependencies), WY2 (the proof
ledger), N4 (typed holes), AU13 (the trust surface pinned by hash). *Judgment*
marks an assessment.

**Rulings respected.** Errors are values (`ERRORS_AS_VALUES.no-handlers`). A
panic ends the process. No macros (`REMOVE_MACROS.D1`). No effects: `ctl` and
`unwind` are deleted, a handler is a trait value passed by argument
(`docs/en-US/CAPABILITIES.md:12`), and only the non-effect lessons of Unison's
abilities are counted here. `sink` is being deleted. `for` stays.
Verification overhead does not gate a feature. Explicit over implicit. No
backward-compatibility scaffolding. The language is never frozen
(`AGENTS.never-freeze`), so a slot below is an order of work.

**Sources and their limits.** Read on 2026-12-16 and 2026-12-17: the Unison
documentation site, five posts of its blog, the 2.0.0 release notes, four pull
requests of `unisonweb/unison` and the MCP server's instructions (the list is
at the end). Four limits:

- **No Unison program was run.** `ucm` was not installed. Every claim about
  Unison's behaviour is its documentation's or its release notes'.
- **The documentation describes two generations of the agent tooling.** The
  "MCP Setup" page lists sixteen tools by name (`search-by-type`,
  `list-definition-dependents`, `typecheck-code`, …). Unison 2.0.0
  (2026-11-19) replaced them with five. This study uses the release notes
  where the two differ.
- **Unison Cloud was read only through the language site** ("The big idea",
  the 1.0 announcement, one post on `Remote`). Its storage and deployment
  APIs were not read.
- The experience report ("Unison in production") is undated in the text I
  extracted; it predates the JIT. No talk was watched and no paper was read.

Every "Yo today" claim was checked on `~/Workspace/Yo` at `f61993440` (develop
after v0.2.88) by reading the tree. A claim marked **measured** comes from a
probe run with the released `yo 0.2.89` and its bundled std: 18 probe
directories, kept in
`~/Workspace/Yo-wt/v0273/fable/probes-2026-12-16/fable-unison/` with a
`RESULTS.txt` (the ones a claim rests on are inlined). F1 was also run with
the v0.2.90 candidate (`coord-logs/v90/bin/yo-final`, tree `92858b5c8`). A
claim marked *(verify)* was not run to ground. The compiler was not built and
`yo verify` was not run.

## 0. The verdict

- **Unison's big idea does not transfer as identity, and Unison's own record
  says what it costs.** A definition named by the hash of its syntax tree
  needs the code to live in a database, with its own hosting, diff, merge and
  review tools. Unison's team calls building them "a colossal amount of
  work", and it added projects, releases and library-level upgrades back on
  top because "this 'for humans' level of grouping is incredibly important".
  Yo's source stays text in git, and a name stays the reference (UN5, UN6).
- **What transfers is the hash as a derived key, and Yo already uses it at
  five grains**: a package tree, an artifact's inputs, a C chunk, a proof
  obligation and the `yo context` index (§5.1). The proof cache is Unison's
  design to the letter: the key is the query with every generated name
  renamed, "so no position or path is in it", and a hit prints
  `cached: proved` (`src/verifier/driver.yo:3`–`13`).
- **The grain Yo lacks is the test.** **Measured** (`p10`): a file with two
  tests that call two pure functions costs 29.5 s of CPU, and 27.4 s again
  when nothing has changed. Tier 1 picks the tests to run by `grep`
  (`testing.instructions.md:678`). Unison never re-runs a test whose
  dependencies kept their hashes. Yo can take that in three steps, two of
  which need no purity fact because a compiled test is cheap to run again
  (UN8, §5.2).
- **Unison's types are unique by default and its manual warns about the
  structural kind. Yo decided the same and its flow relation does not hold
  it.** **Measured** (`p3`, `p3j`,
  `p3k`): two `struct` or `newtype` declarations with one name and one shape,
  in two modules, are one type for an argument check. A module can therefore
  build a value of another module's opaque type: `p3k` compiles, runs, and
  divides by a zero that the type's only constructor refuses. `Type.eq` says
  they are two types (`p3h`), and for `enum` the check is right (`p3i`). This
  is F1, and it must be fixed before two versions of a package may coexist
  (UN2, UN3, §5.4).
- **A rename is the refactoring Unison makes free and Yo does by script.**
  **Measured** (`p1b`): renaming an export breaks each importer with E0403
  and no repair. LSP rename is same-file (`docs/en-US/LSP.md:149`). The
  tree's last trait rename was `perl -pi` over six directories with one
  hand-written exclusion (`scripts/rename-operator-traits.sh:25`–`31`). The
  compiler has the declaration identity and the import edges that a
  cross-module `yo rename` needs (UN12, §5.3).
- **Abilities stay rejected, and so do serializable closures.** Four lessons
  survive from abilities, none of them an effect: determinism decided from a
  signature, handlers as test interpreters, one `map` for every callback, and
  `io.test` as a separate command. Three are riders on RO13 and RO23; the
  fourth is the colouring cost Yo already measures every release (§5.6).
- **Unison 2.0 rebuilt its agent interface four weeks ago, and two of its
  choices fit `yo mcp`, which is unstarted.** Tools are tiered by what they
  can damage, and the help topics were tuned over 28 rounds against 59
  benchmark tasks until an unprompted model passed them (UN19, UN20, §5.5).
- **36 ideas, one row each** (§4): 9 adopt, 10 riders, 2 investigate, 8
  already matched, 7 rejected.

The ranked top five (§8 has the order and the first steps):

| # | Candidate | Why it ranks here | Slot |
| --- | --- | --- | --- |
| 1 | **UN2 (F1).** A named `struct` or `newtype` is one declaration in the flow relation, as it is in identity | A measured hole in `_` privacy, the rule UA-B (v0.2.93) puts `Io` and `Allocator` behind, and the precondition of every plan that lets two versions of a package meet. Unison's default is the unique type for the same reason | now (a bug; no surface) |
| 2 | **UN8.** Tests selected by import closure, test binaries reused by input hash, verdicts cached only where pure | The second run of an unchanged test file costs 27 s. Steps (a) and (b) are the artifact cache's own stamp applied to `yo test`, and neither stores a verdict | (a), (b): 0.3.x; (c): 0.4 |
| 3 | **UN12, UN13.** `yo rename`, and a rename that a dependency ships as data | The commonest refactoring in an agent-written tree is done with `perl`. A rename and a removal look the same to an importer today | 0.3.x; the map before the registry |
| 4 | **UN26.** A doc-comment example is compiled, and a doc link that names nothing is an error | `yo context` is the API surface a model reads, and it serves an example that does not type-check (**measured**, `p4`). 166 such blocks in std are parse-checked only | 0.3.x |
| 5 | **UN19, UN20.** `yo mcp` in tiers, and the manuals tuned by an eval loop | The pack is full (24,559 of 24,576 bytes). Unison's answer to the same limit is topics loaded on demand and measured against tasks | with FL-1 (A3) |

## 1. Unison in brief

All **read** on the dates above.

- **The idea.** "Each Unison definition is identified by a hash of its syntax
  tree." Named arguments become positions, every dependency becomes its hash,
  and "names are just separately stored metadata that don't affect the
  function's hash". The hash is a 512-bit SHA3 digest.
- **The codebase.** Code "lives in a database", SQLite since an early
  rewrite. A scratch file is parsed and type-checked; `update` adds its
  definitions. "A Unison codebase is never in a broken state."
- **The Codebase Manager (`ucm`).** `update` replaces a definition and
  re-checks its dependents; where they no longer type-check it opens the
  "impacted terms, including indirect dependents" in one file on a temporary
  branch. `move` renames. `dependents`, `dependencies`, `find : [a] -> [[a]]`
  (search by type), `upgrade old new` for a library, `todo`, `undo` over a
  reflog.
- **Caching.** "We can parse and typecheck definitions once, and then store
  the results in a cache which is never invalidated." "Unison caches test
  results unless the functions in a particular test's dependency graph
  receive a new hash", and so "regular unit tests can't access any abilities
  that would cause the test to give different results each time it's run,
  like `IO`". Tests that do I/O run under `io.test`, uncached.
- **Types.** A `structural` type is identified by its shape alone
  (`Optional` and a user's `Maybe` are one type). "A type is 'unique' by
  default": the compiler mints an identifier and hashes it in. The language
  reference still presents shape identity as the base rule and `unique` as
  the remedy, so the default changed between the two pages *(when: not
  read)*.
- **Abilities.** Algebraic effects in the function arrow
  (`'{IO, Exception} ()`), with handlers that may resume. Higher-order
  functions are polymorphic in them (`(a ->{g} b)`).
- **Distribution.** "Arbitrary computations can just be moved from one
  location to another, with missing dependencies deployed on the fly": the
  receiver asks for the hashes it lacks. Any value, functions included, can
  be persisted. Unison Cloud is built on both.
- **Documentation.** A doc is a value of type `Doc`. Code in it is
  type-checked and evaluated, and a reference follows a rename.
- **Transcripts.** A Markdown file of `unison` and `ucm` code blocks that the
  tool runs top to bottom. `:error` marks an expected failure, `:bug` a block
  that should succeed and does not. "Simply write your reproduction as a
  transcript and attach the markdown file to your bug report."
- **Agents.** `ucm mcp`. Since 2.0.0 it has five tools: four that run a
  transcript at rising permission (`transcript-read-only`, `transcript`,
  `transcript-io`, `transcript-all`) and `learn`, a tree of help topics.
- **Releases.** 1.1.0 on 2026-01-29; 2.0.0 on 2026-11-19 (an LLVM JIT,
  anonymous records, standalone binaries, the new MCP server); 2.0.2 on
  2026-11-22.

## 2. Where Yo and Unison already agree

Listed so nobody proposes it again.

| Unison | Yo today | Where |
| --- | --- | --- |
| A result keyed by content is never invalidated | A proof verdict is keyed by sha256 of the canonical query, the solver binary's version and the run options; only reproducible verdicts are stored; a hit prints `cached: proved` | `src/verifier/driver.yo:3`–`13`, `:333`–`362` |
| The hash excludes names and positions | `canonicalize_smt_names`: "two queries that differ only in where their function sits, or in the path its module was loaded by, have one key" | `src/verifier/driver.yo:357`–`361` |
| Code is stored once under its hash | A package tree is `<cache>/store/sha256/<hex>`: "the same tree reached through two names or two commits is stored once, and a tree whose contents drift no longer answers to its name" | `src/cache.yo:23`–`26` |
| A dependency is pinned by hash | `yo.lock` v3 records `integrity = "yo1-sha256-…"` and `size` per package; a store tree is read-only and re-hashed | `src/lock-file.yo:45`, `:65`; `src/fetch.yo:355`–`369` |
| "No builds" for unchanged code | The second `yo build` of an unchanged project compiles nothing: the stamp is sha256 over the argv, the compiler binary and the depfile's inputs. Unchanged C chunks reuse their `.o` | `src/build-runner.yo:1107`–`1116`, `:2171`–`2175`; `src/cli.yo:3904`–`3907`; `tests/cli-cases/build-cache` |
| The API index is built once and queried | `yo context` keeps one index per tree, keyed by sha256 of its files | `plans/reference/YO_CONTEXT.md:175`, `:198` |
| A type is unique by default | A named `struct`, `newtype` or `enum` is its declaration; tuples and anonymous records are structural | `plans/reference/TYPE_IDENTITY.md:37`. The flow relation breaks this for two kinds (F1) |
| Search by type | `yo context --search "&str -> Option(usize)"` returns 17 std functions, by keywords over signatures (**measured**) | `yo context --help` |
| Errors as data types beside the effectful form | `Result`, `try`; nothing else | `ERRORS_AS_VALUES.no-handlers` |
| A transcript is a test with expected output | 638 CLI cases compare exit code, stdout and trees; a manual's block may say `expect=E0917` | `tests/cli-cases/`; `scripts/check-docs.py:21` |
| "No conflicts due to code formatting or whitespace" | One format, checked in CI (`AGENTS.fmt-gate-scope`); FL-3 plans the diff by meaning | `plans/DECISIONS.tsv`; `AGENT_ONLY_POSITION.md` §3.4 |
| One formatter, no options; "avoid giving users low-impact decisions" | `yo fmt` has one flag, `--check`; `--target` takes one spelling; no aliases | `yo fmt --help`; `plans/reference/TARGET_TRIPLES.md` |
| Every change can be undone | git; worktrees per piece of work | `AGENTS.md`, "Git" |
| A handler chosen by the caller, a seeded random source | A trait value passed as a parameter; "A seeded `Rng` is a value, passed like any other, for a reproducible run" | `docs/en-US/CAPABILITIES.md:12`, `:35` |
| A single executable (`ucm bundle`, 2.0.0) | The compiler's output is a native binary | — |

## 3. Where Yo deliberately differs

Each row is a recorded decision. "Reopen?" says whether Unison's experience is
a reason to look again.

| Unison | Yo | Decision | Reopen? |
| --- | --- | --- | --- |
| A definition is its hash; a name is metadata | A name in a module file is the reference | `LAZY_TOPLEVEL_BINDINGS`; `import("m")` | No (UN5). Take the hash as a key (UN1) and the rename as a command (UN12) |
| The codebase is a database | Text files in git | `AGENTS.md`, "Architecture" | No. "Read by people" means a person opens a file and a diff |
| Abilities, handlers that resume | Deleted (E-5) | `ERRORS_AS_VALUES.no-handlers`; `LEXICAL_HANDLERS.md` | No |
| One `map` for pure and effectful callbacks | Twins, counted per release | `scripts/census-colour-twins.py`; `GENERATORS.md` §12 | Only on the census (UN30) |
| Dependencies tracked per definition; any two versions coexist | One ref per dependency name; the two-majors relaxation is deferred | `src/resolver.yo:10`–`15`; `BUILD_AND_DEPENDENCY_SYSTEM_REDESIGN.md:18`, `:374` | In part: UN3 and UN4 |
| Code moves between machines at run time | Ahead-of-time C; "A native or LLVM backend" is a non-goal, and there is no run-time form of code | `plans/ROADMAP.md:100` | No (UN33) |
| Docs are values in the language | `///` comments rendered by `yo doc` | `plans/reference/DOCUMENTATION_GENERATION.md` | No. Take the checking (UN26) |
| A cached test result is the default | Every `yo test` compiles and runs | — (no decision) | Yes: UN8 |
| An interpreter with a JIT | C11 through a system compiler | `AGENTS.md`, "Architecture" | No |

## 4. The ideas, one row each

Columns: what it is; Yo today (checked); fit for agent-written, verified code;
cost and risk; recommendation; slot.

### 4.1 Identity and dependencies

| Id | What it is | Yo today | Fit | Cost and risk | Recommendation | Slot |
| --- | --- | --- | --- | --- | --- | --- |
| UN1 | **A definition is the hash of its syntax tree**, names excluded and dependencies replaced by their hashes | Five content keys, none per definition (§5.1). In a resident process only: `g_def_hash`, an FNV-1a of each definition's token span, and `g_def_deps`, definition to the definitions it needed (`src/evaluator/context.yo:1690`–`1704`; `INCREMENTAL_COMPILATION_ZIG_LESSONS.md:609`) | As identity: negative. As a key: high. It is what FL-2 ("results keyed by function") needs and has no design for | M: fold the dependencies' hashes in, hash a cycle as one unit, widen to SHA-256, persist. Risk: a verdict key must not be used for an artifact (§5.1) | **Reject as identity. Adopt as a derived key**: a closure hash per definition, internal, with no surface | 0.3.x, with FL-3; consumers in 0.4 (FL-2) |
| UN2 | **`unique` and `structural` types.** Unison's manual shows two structural types silently merged in a signature (`Author`, `Book`) and tells the reader to make them unique; unique is the default | Nominal by declaration (`TYPE_IDENTITY.md:37`). **Measured**: the flow relation accepts two declarations of one name and one shape for `struct` (`p3`) and `newtype` (`p3j`), not for `enum` (`p3i`). `p3k` forges an opaque `newtype` and runs | High: `_` privacy is the only opacity Yo has | S to M in `src/types/compatibility.yo:961`–`988`. Risk: a module evaluated twice mints a second declaration, and the arm may be hiding that *(verify)* | **Have, with a hole: fix F1** (§5.4) | now |
| UN3 | **No dependency conflicts**: two versions of a library are two sets of hashes and "you can work with both at the same time" | One ref per name; two requirers that cannot share one are an error (`src/resolver.yo:10`–`15`). The plan lets two majors coexist and asks for "a cli-case with two majors" (`BUILD_AND_DEPENDENCY_SYSTEM_REDESIGN.md:1361`–`1364`) | Medium, once a registry exists | None beyond the plan's. With F1 open, `v1.Email` flows into `v2.Email` at `yo check` and fails in the C compiler (`p3`) | **Rider on the two-majors relaxation**: F1 first; `p3` is the CLI case; E0601 already names both declaring files (`p3d`) | with the registry |
| UN4 | **Dependencies per definition**: "You may be using 3 functions from Alice's library and would prefer to hold off on upgrades except for bugfixes to the functions you're actually using" | The package is the unit. The reach of a project into a dependency is not reported | Medium: a reviewing model wants "did what I call change" | S on UN1 and FL-3. As a dependency unit it is what Unison itself stepped back from (§7) | **Reject as the unit. Rider on FL-3 and AU13**: `yo update --dry-run` lists the definitions this project reaches whose closure hash changed | with FL-3 |
| UN5 | **The codebase is a database**: append-only, queried, never broken | Files; `yo check` after each edit | Negative (§7) | A storage format, hosting, diff, merge, review | **Reject** | — |
| UN6 | **Hash literals** (`#a0v829`) as references in source | None | Negative: unreadable, and a model cannot produce one | — | **Reject** | — |

### 4.2 Results cached by hash

| Id | What it is | Yo today | Fit | Cost and risk | Recommendation | Slot |
| --- | --- | --- | --- | --- | --- | --- |
| UN7 | **Parse and type-check once.** The cache "is part of the Unison codebase format" | A resident process only (`--watch`, the LSP); reuse across processes is deferred behind the env-graph snapshot (`INCREMENTAL_COMPILATION.md`). The Roc study measured the floor (RO16) | High | FL-1's | **Rider on RO16 and FL-1.** Unison's cache is valid because its key is a closure of content. FL-1 keeps the state in one process instead, and UN1 is the key for whatever FL-2 later stores | FL-1's |
| UN8 | **Test results cached by hash**; a cached test may not do I/O | None. **Measured** (`p10`): 29.5 s, then 27.4 s unchanged; `--profile` puts the time in module evaluation, and the two tests run in milliseconds. A `build.test` step spawns `yo test` (`src/build-runner.yo:2455`–`2465`). Selection is by name pattern, shard, or `grep` | High: the pack tells a model to test after each edit | (a) S, (b) S to M, (c) M on RO13 and UN1 | **Adopt in three steps** (§5.2): select by import closure; reuse the binary and run it again; cache a verdict only for a test the `pure` verdict covers | (a), (b): 0.3.x; (c): 0.4 |
| UN9 | **Results travel with the code**: "Once anyone has parsed and typechecked a definition and added it to the codebase, no one has to do that ever again" | Every content-keyed cache is per machine. **Measured**: the first `yo context` query builds the std index in 155 s of CPU (187 modules, 3.1 MB); the release bundle holds `bin`, `docs`, `pack`, `std`, `vendor` and no index. The key is a function of std's files (`YO_CONTEXT.md:198`), which the release knows | High for the first minutes of every install and every `yo cache gc` | S for the index. Proof verdicts are a claim, so only the release may ship them | **Adopt**: ship std's context index in the bundle. **Rider on WY2** for std's proof verdicts. Never read a verdict a dependency ships (RO1's default) | any release |
| UN10 | **Unison's own CI**: one "attestation" file per check and input hash, sources hashed "with comments removed and whitespace collapsed", and since 2026-10-22 "the merge queue should not trust the attestations, since they were only produced on a single platform and also (in theory) they could be manually doctored" | Tier 1 is local and targeted; develop's battery runs everything; the PR fast path is docs-only | High: it is the rule UN8 needs before it lands | None | **Adopt as a decision row**: a cached verdict may shorten the local loop and a PR's signal; develop's battery and a release cut never read one | with UN8 |
| UN11 | **Watch expressions** (`> expr` evaluated on save, cached) | `comptime_print`; no REPL | Low | A second evaluator surface | **Reject** (RO24) | — |

### 4.3 Refactoring

| Id | What it is | Yo today | Fit | Cost and risk | Recommendation | Slot |
| --- | --- | --- | --- | --- | --- | --- |
| UN12 | **A rename breaks nothing**: `move.term old new`, and every dependent prints the new name | **Measured** (`p1b`): E0403 in each importer, no repair. LSP rename is same-file by declaration identity (`src/lsp/references.yo:4`; "a design question", `LSP_AUDIT_2026-09-29.md:157`). `yo fix --module-names` renames files and rewrites imports. 223 of 4,333 commits mention a rename (**measured**, `git log -i --grep`) | High | M: the occurrence collector exists per file; the reader edges exist in the resident process (`g_module_ordered_reads`, `record_module_member_read`) | **Adopt**: `yo rename <module> <Old> <New>` across the project (§5.3) | 0.3.x (A3) |
| UN13 | **A rename and a replacement are different events.** "The definition is still correct and hasn't changed; it just has a new name" | An importer cannot tell them apart. FL-3's API layer lists "exported names" | High at a dependency bump | S on UN1 and FL-3. It is not an alias: the old name stops resolving | **Rider on FL-3**: the API layer says `renamed`. A package records its renames, and `yo fix` applies them in a consumer (§5.3) | with FL-3; the map before the registry |
| UN14 | **`update` hands back a worklist**: every dependent that no longer checks, indirect ones included, in one file; `todo` lists what is left | One error per run (RO19) | High: Unison's instructions to agents say "change it and let UCM show you what that breaks … Don't read every dependent first" | RO19's | **Rider on RO19**: the batch is grouped by the changed definition and ordered direct dependents first | RO19's |
| UN15 | **`dependents` and `dependencies`**, for terms, types and since 1.1.0 single constructors | `g_def_deps` in a resident process; no query. LSP references are same-file | High before a signature change | S to M: the project must be evaluated, so it is cheap only under FL-1 | **Adopt**: `yo context --dependents <module> <name>` over the project | 0.3.x (A3) |
| UN16 | **Search by type** (`find : [a] -> [[a]]`) | Keywords over signatures (**measured**, 17 hits). Not up to the order of parameters or the names of type variables | Medium | — | **Have.** The unifying form is N4's hole ("values that fit") | N4's |
| UN17 | **Structural find and replace**: a rewrite rule is a typed term (`rewrite`), used to "add a new parameter to a function in an automated fashion" | `yo fix` applies repairs the compiler computed; each migration is a flag written in the compiler (`--module-names`, `--generic-bounds`) | Medium | A rule language is a second surface; "no value becomes code" | **Investigate, later.** The trigger is a package that needs to ship a migration that is not a rename | later |
| UN18 | **A name in scope is accounted for**: `delete` refuses while a dependent exists, and Unison's rules for agents make removing needless `use` clauses a required pass | **Measured** (`p2`): two unused imports, no warning ("module-level bindings are never warned", `docs/en-US/ERROR_DIAGNOSTICS.md:255`). `AGENTS.md` lists "unused imports" as a review duty | Medium: a duty a gate can do | S: a warning with a unique repair, so `yo fix` removes them | **Adopt** | 0.3.x |

### 4.4 The codebase manager and agents

| Id | What it is | Yo today | Fit | Cost and risk | Recommendation | Slot |
| --- | --- | --- | --- | --- | --- | --- |
| UN19 | **Agent tools tiered by damage**: read; "changes that are easy to undo"; "running arbitrary code, which can do anything IO can"; "externally visible actions". "Any command added later starts" in the last | `yo mcp` is unstarted (`YO_CONTEXT.md:326`; `BEND_LAWS_AND_AGENT_LOOP_LESSONS.md:901`); FL-1's process is to serve it | High | S on FL-1 | **Rider on `yo mcp`**: four tiers over the subcommands, and a pinned check that a new subcommand is classified (§5.5) | with FL-1 (A3) |
| UN20 | **`learn`**: help topics with a summary and a `/detail` level, linked to each other, loaded on demand, and "iterated against 59 benchmark tasks", 28 rounds, "until a Claude Sonnet agent could do them reliably with no prompting" | The pack is at 24,559 of its 24,576 bytes (**measured**). `yo context --doc NAME` prints a whole manual; DM-3 plans sections. TD-1 measured the surface on 29 items | High | S to M | **Rider on DM-3 and the evals corpus**: the pack links each section to its depth, and the eval loop edits the manuals, not only the grammar (§5.5) | A2, A3 |
| UN21 | **Judges for method**: a second model grades whether the worker "uses existing standard functions rather than reimplementing" and whether it "followed the recommended method" | Evals count first-attempt pass, repair rounds, tokens and codes | Medium | A judge is a model call per sample | **Rider on the evals corpus**: add a reuse judge first | A2 |
| UN22 | **A transcript is a bug report that runs**, with `:error` and `:bug` | 497 open issue docs and 841 files in `issues/repros/`; nothing re-runs an open issue's reproducer. The origins corpus has the rule for its own rows: `today` "fails when a row's first error changes" (`testing.instructions.md:515`) | High: an issue fixed by another PR stays open, and a reproducer that rots stops being evidence | S to M: a fence convention and a scheduled script; no compiler change | **Adopt**: an open issue names its reproducer and its first code, and a scheduled job lists the issues that no longer reproduce (§5.5) | any time |
| UN23 | **The codebase always type-checks**; unfinished work is on a branch | Worktrees and the gates; FL-5 (`yo gate`) is planned | — | — | **Have** | — |
| UN24 | **Opinionated tooling**: projects and releases as fixed shapes | One formatter, one target spelling, one manifest | — | — | **Have** | — |
| UN25 | **Unison Share**: every reference in hosted code is a link; docs render with live examples | `yo doc` HTML with its own highlighter | Low | A hosting service | **Have** the renderer; **reject** the service | — |

### 4.5 Documentation and tests

| Id | What it is | Yo today | Fit | Cost and risk | Recommendation | Slot |
| --- | --- | --- | --- | --- | --- | --- |
| UN26 | **Docs are checked code**: snippets "are typechecked, so you know the code in your documentation is going to accurately represent your codebase"; a renamed term renames in the docs | **Measured** (`p4`): `yo check`, `yo doc` and `yo context` accept and print an example that passes a string for an `i32`, and a link to a name that does not exist. `yo fmt` parse-checks a `///` block (`p11`). The manuals' complete programs are compiled by a repository script (RUST T1). std has 166 doc-comment blocks, 3 of them `yo ignore` | High: the example is what a model copies | S to M: the extraction exists (`scripts/check-doc-blocks.py`); the runner compiles a block against its module. Risk: fragments, so the rule needs a fence word | **Adopt** as T1's remainder: `yo test` compiles each doc-comment block and runs the ones that assert; `yo doc` fails on an unresolved link (§8, Q4) | 0.3.x |
| UN27 | **Tests are named terms** (`square.tests.ex1`), with generators that try corner cases first (`0`, `1`, `maxNat`, then random) | `test("name", { … })`; RV-2 plans generated inputs | Low | — | **Have.** "Corner cases first" is one line for RV-2 and WH5 | RV-2's |
| UN28 | **`test` and `io.test` are two commands**, split by whether the test can do I/O | One command; every test body is handed an `Io` | Medium | — | **Rider on RO13**: the split is computed. `yo test --list` says which tests are pure, and those are what UN8's third step may cache | 0.4 |

### 4.6 Abilities

| Id | What it is | Yo today | Fit | Cost and risk | Recommendation | Slot |
| --- | --- | --- | --- | --- | --- | --- |
| UN29 | **Abilities and handlers with continuations** | Deleted (E-5) | — | A second kind of exit; `ensures` would no longer cover every value a caller receives | **Keep rejected** | — |
| UN30 | **Ability-polymorphic higher-order functions**: `List.map : (a ->{g} b) -> [a] ->{g} [b]` *(the signature is from memory; `test.verify`'s `{g}` was read)* | Twins: an iterator combinator and a stream one, a `try_` sibling. Counted on every release by `scripts/census-colour-twins.py` | It is the one thing effects buy that Yo pays for by hand | Effect rows in every function type | **Keep rejected.** The trigger is the census, already recorded | — |
| UN31 | **Determinism read off a type**: a test of type `[Result]` cannot do I/O | `yo effects` reports `(none)` for a function that may still print, read the clock or draw a random number (`docs/en-US/CAPABILITIES.md:29`–`42`) | High for UN8 | RO13's | **Rider on RO13**: cacheability is a fourth consumer of the `pure` verdict | RO13's |
| UN32 | **A handler as a test interpreter**: the same program run under a local handler in a test and a real one in production | A trait value chosen by the caller; `IoOps` decorators and `std/io/sim` are planned (EX-3); a recording `Io` is RO23 | — | — | **Have**, and planned | — |

### 4.7 Distribution and storage

| Id | What it is | Yo today | Fit | Cost and risk | Recommendation | Slot |
| --- | --- | --- | --- | --- | --- | --- |
| UN33 | **Serializable closures; code shipped by hash**, missing dependencies fetched on demand | A closure is a C struct and a function compiled ahead of time. There is no run-time form of code | Low for a systems language | An interpreter or a portable code format on every node | **Keep rejected** (a new row for §6) | — |
| UN34 | **Deployment as a function call** (`deployHttp`) | None | Low | A hosted platform | **Reject** | — |
| UN35 | **Typed durable storage**: a stored value is read back at the type it was written, because the type is a hash | Encoders are written impls (`ToJson`, `FromJson`); `derive` is closed at seven traits; nothing identifies the shape that wrote a blob | Medium | S, std only, if `Type.get_info` can compute it *(verify)* | **Investigate, later**: a comptime fingerprint of a type's shape that a file or a message carries and a reader checks | later |
| UN36 | **A standalone binary** | The default output | — | — | **Have** | — |

## 5. Notes on the candidates

### 5.1 The hash as a key (UN1)

What Yo keys by content today, and what each key leaves out:

| Grain | Key | Leaves out | Where |
| --- | --- | --- | --- |
| Package tree | SHA-256 over `<sha256 of contents>  <path>` lines, sorted | mode bits | `src/fetch.yo:355`–`369` |
| Artifact | sha256 over argv, compiler version and binary, the depfile's inputs, `yo.toml`, `yo.lock`, link inputs | the C compiler's identity | `src/build-runner.yo:1107`–`1116`, `:2171`–`2200` |
| C chunk | sha256 over the chunk's text, the flags, the compiler version | — | `src/cli.yo:3904`–`3907` |
| Proof obligation | sha256 over the canonical SMT text, the solver's `--version`, `rlimit`, seed, timeout | names, positions, paths | `src/verifier/driver.yo:333`–`373` |
| Context index | SHA-256 over `(path, content hash)` of every `.yo` file | — | `plans/reference/YO_CONTEXT.md:198` |
| Definition (resident process only) | FNV-1a 64 of the token span | comments, whitespace; and its dependencies | `src/evaluator/context.yo:1690`–`1704` |

- **The missing key is a definition with its dependencies.** The last row has
  the two halves: a source hash and the edge set. Folding each dependency's
  hash into its dependents gives Unison's hash at Yo's grain. A cycle of
  definitions is hashed as one unit, which is Unison's rule too.
- **Two hashes, for two questions.** A *source hash* that replaces the
  definition's own name by a placeholder answers "is this the same body under
  another name", which is what UN13 reads. A *closure hash* (the source hash
  and the closure hashes of what it needed) answers "can this definition's
  result have changed", which is what UN4, UN8's third step and FL-2 read.
- **A closure hash keys a verdict, never an artifact.** A comment that moves a
  line changes no token and so no hash, but it changes every
  `caller_location()` and every panic message after it. A test's pass or
  fail and a proof's verdict survive that; a binary does not. Artifacts keep
  the byte-level stamp.
- **It stays internal.** No syntax names a hash, and no file stores one that a
  person edits (UN6).

### 5.2 Tests (UN8)

Unison's rule has two halves: the key is the test's dependency closure, and a
cached test cannot do I/O. Yo can take the first half now and the second
later, because a Yo test is a compiled program and running it again costs
milliseconds.

| Step | What it does | Sound because | Cost | Slot |
| --- | --- | --- | --- | --- |
| (a) Select | `yo test --affected <rev>` (the name is not final) runs the test files whose last depfile names a file changed since `<rev>`, and every file with no depfile | Nothing is cached; a skipped file is one whose inputs are byte-identical. The depfile is what the artifact cache already trusts (`src/build-runner.yo:2171`; `--emit-deps`, `src/cli.yo:4219`) | S | 0.3.x |
| (b) Reuse the binary | A test file whose input stamp matches keeps its binary, and the binary is run again | The verdict is always fresh; only the compile is skipped. It prints `(cached: inputs unchanged, skipping compile)`, as `yo build` does | S to M | 0.3.x |
| (c) Cache the verdict | A test that RO13 judges pure is not run when its closure hash, the compiler binary, the target and the flags are unchanged; it prints `cached: passed` | The test reads nothing but its arguments. Asked for by a flag, and refused in CI (UN10) | M | 0.4 (A4) |

- **Step (a) replaces a recipe.** Tier 1 says "Feature tests: grep for what
  changed" (`testing.instructions.md:678`). An import closure is a
  computation the compiler already does.
- **Its limit is run-time input.** A depfile lists the files the evaluation
  opened. A test that reads a fixture when it runs has an input the depfile
  does not name. So (a) and (b) are for the local loop and a PR's signal, and
  develop's battery runs every file.
- **Step (b) has a known failure class**, a stale binary served as fresh
  (`issues/fixed/yo-build-artifact-cache-serves-a-stale-binary.md`). It
  reuses that fix's stamp code and adds no second implementation.
- **Step (c) is where Unison's second half applies.** Unison enforces it by
  type. Yo computes it (RO13) and reports it per test (UN28).
- Under FL-1 the same three steps hold, and (b)'s compile becomes a query.

### 5.3 Renames (UN12, UN13)

`yo rename <module> <Old> <New>` renames one exported binding of one module:

- the `::` definition and its `export(...)` entry;
- every destructuring import (`{ Old }`, `{ Old : local }`) and every member
  read (`m.Old`) in the project, found by declaration identity (the LSP's
  `collect_symbol_occurrences`, which is per file today) and never by
  spelling;
- backticked references in doc comments of the project (`` [`Old`] ``), which
  is where UN26's link check gets its meaning.

It refuses when `New` is taken in the module or in any importer's scope, and
it prints the map it applied, as `yo fix --module-names` does. An occurrence
inside a deferred `generic(...)` body is judged by scope, as LSP references
judge it today (`src/lsp/references.yo:9`–`18`). It runs one `check` over the
project afterwards and reports the verdict.

**A rename as data (UN13).** A dependency that renames an export breaks its
consumers exactly as a removal does. With UN1's source hash the API layer of
`yo diff` can tell the two apart. The package records what it found:

```toml
# the dependency's yo.toml (the field name is not final)
[renames]
"0.4.0" = ["lib: total -> add_pair", "codec/json: parse_string -> parse"]
```

- `yo update` reads the maps between the old and the new version, and E0403
  in a consumer gains a `unique` repair, so `yo fix` rewrites the import.
- It is not an alias and adds no deprecation window: `total` does not resolve
  in 0.4.0. The map feeds one rewrite.
- The tree keeps such a map by hand already. `AGENTS.md`, "Reading historical
  documents", is 28 rows of old name to new name, written for a reader.

### 5.4 Identity in the flow relation (UN2, F1)

`plans/reference/TYPE_IDENTITY.md` states the rule: a named `struct` or
`newtype` is the same type "only when they come from the same declaration",
and flow is "identity plus these coercions, and nothing else". The coercion
list has no entry for two named declarations. **Measured**:

| Two modules each declare | `Type.eq` | Passed as an argument |
| --- | --- | --- |
| `Email :: struct(addr : String)` and the same | different (`p3h`) | **accepted** (`p3`); the C compiler rejects it |
| the same, on other lines or in files of other names | — | **accepted** (`p3b`, `p3c`) |
| `UserId :: newtype(v : u64)` and the same | — | **accepted, and it runs** (`p3j`) |
| `Email` with one field, `Email` with two | — | E0601, "two different types with the same name", both files named (`p3d`) |
| `Email` and `Mail`, same field | — | E0601 (`p3e`) |
| `Kind :: enum(Low, High(level : i32))` and the same | — | E0601 (`p3i`) |

The forging probe, three files in three directories:

```yo ignore
// real/token.yo
/// A token that `issue` has checked: its value is never zero. The field is private.
Token :: newtype(_v : u64);
issue :: (fn(v : u64) -> Option(Token))(cond((v != u64(0)) => .Some(Token(_v : v)), true => .None));
spend :: (fn(t : Token) -> u64)(u64(100) / t._v);
export(Token, issue, spend);

// forge/token.yo
Token :: newtype(_v : u64);
forge :: (fn(v : u64) -> Token)(Token(_v : v));
export(Token, forge);

// main.yo
{ println } :: import("std/fmt");
real :: import("./real/token.yo");
{ forge } :: import("./forge/token.yo");
main :: (fn() -> unit)({
  println(real.spend(forge(u64(0))));
});
```

```text
integer division or remainder by zero (at file:///…/p3k/real/token.yo:4:42)      rc=134
```

- **The arm.** `src/types/compatibility.yo:961`: "Two DIFFERENT declarations
  are one type under the lenient rule only when their shapes agree." The 2026-09-25
  fix closed the case where the shapes differ
  (`issues/fixed/struct-compatibility-accepts-a-name-match-or-an-anonymous-wildcard.md`);
  equal shapes still pass. The exact relation already has the predicate that
  refuses them (`_struct_decls_differ`, `:46`).
- **What it defeats.** A `_` field makes a type "not constructible or
  destructurable from outside" (`MEMBER_VISIBILITY.underscore-private`). The
  forger does not construct `real.Token`; it constructs its own, and flow
  converts it. UA-B (v0.2.93) puts the fields of `Io` and `Allocator` behind
  the same rule. For a `struct` the C compiler stops the program, since the
  two declarations are two C types; a `newtype` runs.
- **Unison's manual is the same lesson from the other side.** Structural
  identity is offered as a convenience, the tutorial has to warn about it
  (`bookFinder : Author -> [(Author, Author)] -> Optional Author`), and the
  default is unique.
- *Not established:* whether an accepted program depends on the arm. A module
  evaluated twice in one process mints a second declaration
  (`issues/2026-11-29-a-std-module-reimported-after-clear-module-cache-fails-to-unify.md`
  is that class), and the fix has to keep a re-evaluated declaration at one
  source position one type.

### 5.5 The agent workflow (UN19 to UN22)

**Tiers (UN19).** Unison's four levels, applied to `yo`'s subcommands:

| Tier | Unison | Yo |
| --- | --- | --- |
| Read | find, view, docs, history, diffs | `check`, `context`, `explain`, `effects`, `fmt --check`, `test --list`, `doc` to a scratch directory, `verify` when the pinned Z3 is present |
| Edit, undone by git | typecheck, update, rename, branches | `fmt`, `fix`, `rename` (UN12), `init` |
| Run code | `run`, `io.test` | `test`, `compile` and run, a `build` step that runs a program |
| Outside the tree | push, delete | `add`, `install`, `update`, `build` when it fetches, `cache clean`, `cache gc`, `version install`, `verify` when it installs Z3 |

- The useful rule is the last sentence of Unison's table: a command added
  later starts in the top tier. For Yo that is a pinned check in DC-2's
  style: a subcommand with no tier fails `tree-hygiene`.
- Two Yo commands straddle a line and should be split for the server, not
  for the CLI: `build` (fetching, then running steps) and `verify` (proving,
  or first installing a solver).
- It is RO1's idea at another boundary. RO1 says what a dependency may do by
  default; this says what an agent may do by default.

**Topics tuned by measurement (UN20, UN21).** The pack is 17 bytes under its
cap, and the rule for an overflow is to move depth to a manual. Unison's
`learn` gives that rule a shape and a test:

- Each topic has a summary and a `/detail` level, and links name other topics
  by path. For Yo: a pack section ends with the `yo context --doc NAME#section`
  that holds its depth (DM-3 plans the query).
- The topics were edited until tasks passed. TD-1 measured Yo's *surface* and
  found no form that costs a model. The same harness can measure the
  *manuals*: a task fails, the topic it should have read is edited, the task
  is run again.
- Unison's judges grade method as well as outcome. The first one worth
  having for Yo is reuse: the answer calls the std function that exists.

**An issue that runs (UN22).** An open issue doc gains one fence, in the form
the manuals already use:

````markdown
```yo repro expect=E0601
// the reproducer, or a pointer: issues/repros/<name>.yo
```
````

- A scheduled job runs each open issue's reproducer and lists the ones whose
  first code changed or that now pass. It never fails a build.
- `:bug` is Unison's word for "this should succeed and does not". Yo's
  equivalent for the language suite is `scripts/bootstrap/known-failing.tsv`
  (55 lines); the issue fence is the same record kept beside the diagnosis.
- `scripts/check-issue-refs.sh` already walks the issue docs, so the fence is
  checked for presence there.

### 5.6 Abilities: what is left after the effects are removed

| Lesson | Unison's form | Yo's form | Row |
| --- | --- | --- | --- |
| Determinism is decidable from a signature | No `IO` in the type | The `pure` verdict of the effects report | UN31, rider on RO13 |
| I/O tests are a separate population | `io.test` | A computed column in `yo test --list` | UN28 |
| A program runs under a substitute interpreter | A handler | A trait value; an `IoOps` decorator; `std/io/sim` | UN32; RO23 |
| One higher-order function for every callback | `{g}` | Twins, counted | UN30 |

Nothing here reopens E-5. The fourth row is the cost of that decision, and the
tree already measures it: a census that grows is the recorded trigger, and
Unison's row polymorphism is what the alternative looks like when it is built.

### 5.7 Distribution

Unison can send a closure to another machine because its code has a run-time
form that both ends can execute and a name that both ends compute the same
way. Yo has neither and plans neither: a closure is a struct and a C
function. Two smaller things are true without them.

- Two Yo processes can agree on *data*. A fingerprint of a type's shape,
  computed at compile time and carried in a header, turns "the reader was
  built from another version of this struct" from corrupt data into a
  refused read (UN35). It is the only part of "typed durable storage" that
  needs no codebase.
- A program that needs remote execution names its entry points and sends
  arguments, as every ahead-of-time language does. That is a library, and it
  is not proposed here.

## 6. Keep rejected

| Unison has | Why Yo keeps refusing | Where it is recorded |
| --- | --- | --- |
| Abilities; handlers that resume | One kind of exit; a handler is a trait value | `ERRORS_AS_VALUES.no-handlers`; `LEXICAL_HANDLERS.md` |
| Effect rows on function types | Function colouring is counted, not typed | `scripts/census-colour-twins.py` |
| `Exception` and `Abort` abilities | A failure is a `Result` | `ERRORS_AS_VALUES.try` |
| Structural types as an option for named declarations | Nominal by declaration | `TYPE_IDENTITY.md:37` |
| Code in a database; names as metadata | Text in git; a name is the reference | new here (UN5) |
| Hash literals in source | — | new here (UN6) |
| Serializable closures and code shipped at run time | Ahead-of-time C | new here (UN33); `plans/ROADMAP.md:100` |
| Dependencies resolved per definition | The package is the unit; one ref per name | `src/resolver.yo:10`–`15` |
| Watch expressions, a REPL | A model does not sit at a prompt | the Roc study, RO24 |
| An interpreter and a JIT | C11 | `AGENTS.md`, "Architecture" |

## 7. What Unison's own record says

Lessons that are not features, each from Unison's text.

1. **The idea was cheap and the tools were not.** "… actually realizing all
   that potential has been a colossal amount of work." The first store "used the
   file system as a terrible database"; the move to SQLite "took us many
   months"; code was shared for a while as "large SQLite database files on
   GitHub". A language that keeps text files inherits git, review and search.
2. **Grouping for people came back.** The codebase began as a freeform
   "versioned namespace tree", with conventions in a document that "maybe 2
   people in the world actually read". Projects, releases and library
   upgrades were added because a curated bundle is "easier to learn" and
   "easier to maintain as a dependency". Yo's package grain is the right
   default (UN4).
3. **"… whenever possible, avoid giving users low-impact decisions."** It is
   Yo's stance on formatting, targets and aliases, stated by a team that
   tried the other way first.
4. **The nominal default is where Unison ended up** (UN2).
5. **A cache is not a gate** (UN10). Unison's merge queue skipped its
   transcripts on a passing attestation until 2026-10-22 (#6319) and has run
   all of them since.
6. **Agent documentation is tuned, not written** (UN20). 59 tasks, 28
   rounds, one model with no prompt.
7. **The agent is told to let the compiler find the fallout** (UN14). That
   advice is only as good as the number of errors one run reports, which is
   RO19.

## 8. Ranked top five, and the order

| # | Item | Cost | Depends on | First step |
| --- | --- | --- | --- | --- |
| 1 | UN2: fix F1 | S to M | nothing | File the issue with `p3k` and `p3j`; a census of what the lenient arm accepts on `check ./src` and `check ./std`; then apply `_struct_decls_differ` in the flow arm. Before UA-B |
| 2 | UN8 (a), (b) | S; S to M | the depfile and the artifact stamp, both landed | `yo test` writes a depfile per file under `yo-out`; `--affected` reads them; Tier 1's "grep for what changed" line is replaced. UN10's decision row lands with it |
| 3 | UN12, UN13 | M; S | UN12: nothing. UN13: UN1's source hash, FL-3 | A question doc for cross-file rename (the LSP audit left it "a design question"); the CLI first, the LSP request after |
| 4 | UN26 | S to M | nothing | Decide Q4. Then `yo test` over `///` blocks of one std directory as a trial, counting the blocks that need `yo ignore` |
| 5 | UN19, UN20 | S; S to M | FL-1, DM-3 | Add the tier table to FL-1's row and to `YO_CONTEXT` D6's revisit note; add "manuals" as an arm of the evals harness |

Next after these: UN22 (issues that run; no compiler change), UN9 (ship the
std index), UN15 (`--dependents`), UN18 (the unused-import warning), and UN1
(the closure hash, when FL-3 starts).

Open questions for the maintainer, each with a recommendation:

- **Q1.** Is flow nominal for `struct` and `newtype`, as it is for `enum`?
  *Recommendation:* yes; fix F1 before v0.2.93.
- **Q2.** May a gate read a cached test verdict? *Recommendation:* no. The
  local loop and a PR's signal may; develop's battery and a release cut may
  not (UN10).
- **Q3.** Does a package record its renames? *Recommendation:* yes, decided
  with N2 before a registry exists (UN13).
- **Q4.** Is a doc-comment example a test by default? *Recommendation:* a
  block with an `assert` or a `test(` is run, every other block is compiled
  against its module, and `yo ignore` opts out, which is the manuals' rule
  (UN26).

## 9. Findings to file

Found while probing; nothing was filed (this study is read-only). The probes
are in `fable/probes-2026-12-16/fable-unison/`.

| | Finding | Probe | Kind |
| --- | --- | --- | --- |
| F1 | Two `struct` or two `newtype` declarations with one name and one shape, in two modules, flow into each other: `yo check` accepts a `v1.Email` where a `v2.Email` is expected, and a module can pass its own `Token(_v : 0)` to another module's function over an opaque `Token`. The `struct` case fails in the C compiler (`passing '__yo_t_…' to parameter of incompatible type`); the `newtype` case compiles and runs. `Type.eq` answers "different", and the `enum` case is rejected. Reproduced with v0.2.89 (check, compile, run) and with the v0.2.90 candidate (check). The arm is `src/types/compatibility.yo:961`–`988` | `p3`, `p3b`, `p3c`, `p3g`, `p3j`, `p3k`; controls `p3d`, `p3e`, `p3f`, `p3h`, `p3i` | bug, S2 (an invalid program accepted; `_` privacy bypassed) |
| F2 | E0403 with one candidate ("Did you mean \"total\"?") carries `"repair":null`, so `yo fix` reports "no machine-applicable repair", and its span is the first character of the import statement, not the name | `p1` | bug, S3; the repair is FL-4's `candidate` tier |
| F3 | `yo doc` and `yo context` publish a doc-comment example that does not type-check and a link to a name that does not exist, with exit code 0 | `p4` | S3 (doc tool); the design side is UN26 |
| F4 | `yo context` prints Yo examples fenced as `rust`: the index stores `render_module_md` output (`src/doc/context-index.yo:403`), and that renderer retags `yo` fences for GitHub (`src/doc/render-markdown.yo:9`–`15`, "Only this renderer's output is read on GitHub") | `p4` | S3 |
| F5 | `yo context --search` returns `_`-private methods (`_find_arg_index`, `_lookup_group_name`) at the top score, beside callable ones. Same root as the open `issues/fixed/yo-doc-document-private-is-a-no-op.md`, which does not mention the context index | the `ctx` run; `p12` | S3; a note on the open issue |
| F6 | `AGENTS.md:87` says "`yo.lock` v2"; the tree writes version 3 (`src/lock-file.yo:45`) | read | doc, S3 |
| F7 | `scripts/check-doc-blocks.py` is named by no workflow and no script; `yo fmt --check` does its parse half | read; `p11` | cleanliness, S3: wire it into UN26 or delete it |
| F8 | An unused import is not warned | `p2` | not a bug (documented); UN18 |

## Sources

Read on 2026-12-16 and 2026-12-17:

- <https://www.unison-lang.org/docs/>: "The big idea"; "What problems does
  Unison solve" (the table); "Common workflows for updating Unison code"; "Testing your
  Unison code"; "Documenting Unison Code"; "Transcripts"; "MCP Setup";
  "Organizing your codebase with projects"; "UCM Command Reference"; the
  language reference on hashes, unique types and structural types; "Defining
  your own Unison data types". Fetched as HTML and read as text.
- <https://www.unison-lang.org/unison-1-0/> ("Announcing Unison 1.0").
- Blog posts on the same site: the experience report on Unison in production;
  "reducing churn"; the new update process; "Unison 1.1.0 is here"
  (2026-01-29); "visualizing Remote".
- <https://github.com/unisonweb/unison>: the 2.0.0 release notes
  (2026-11-19) and the release list; pull requests #6307, #6319, #6328 and
  #6338 (descriptions only); `docs/mcp/learn/instructions.md` on `trunk` and
  the file list of that directory.
- <https://github.com/unisoncomputing/unison-llm-support>, `instructions.md`
  (headings and the cleanup rules).
- <https://www.unison-lang.org/roadmap/>.

Not read: the Unison Cloud documentation, the abilities tutorials beyond
their first page, any talk or paper, the `learn` topics other than the
instructions, the benchmark tasks, the compiler's source.

## Method

- Read `AGENTS.md`, `plans/ROADMAP.md`, `plans/DECISIONS.tsv` (173 rows on
  this checkout), `plans/backlog/AGENT_ONLY_POSITION.md` (§3.4 and the
  stages), `plans/reference/TYPE_IDENTITY.md`, `YO_CONTEXT.md` (D3, D6),
  `INCREMENTAL_COMPILATION.md` and `INCREMENTAL_COMPILATION_ZIG_LESSONS.md`
  (§6), `BUILD_AND_DEPENDENCY_SYSTEM_REDESIGN.md` (§4.2 and the deferred
  list), `docs/en-US/CAPABILITIES.md`, `LSP.md`, `ERROR_DIAGNOSTICS.md`
  (warnings), `.github/instructions/testing.instructions.md` (Tier 1), the
  gap audit and the four studies of the same day.
- Read in `src/`: the headers of `cache.yo`, `lock-file.yo`, `resolver.yo`
  and `fetch.yo`; the cache section of `verifier/driver.yo`; the artifact
  stamp of `build-runner.yo` and `run_test_suite`; the definition tables of
  `evaluator/context.yo`; `lsp/references.yo` and `lsp/rename.yo` (headers);
  the struct arm of `types/compatibility.yo`; `doc/render-markdown.yo`.
- 18 probe directories; `yo check`, `yo compile`, `yo test`, `yo doc`,
  `yo fix --dry-run`, `yo fmt --check` and `yo context`, 5 to 35 s of CPU
  each, and one 155 s index build.
- Counts by `ls`, `wc`, `grep` and `git log` on the tree.
- Not done: no build of the compiler, no `yo verify`, no run of `ucm`. The
  census of what the lenient arm of F1 accepts in `src/` and `std/` was not
  taken. UN35's fingerprint was not written.

## Maintenance

Pull-only. When an item is adopted, it moves to the plan that owns it (F1 to
`issues/`; UN8 and UN10 to `testing.instructions.md` and a decision row; UN12
to a question doc and then the LSP plan; UN13, UN4 and UN1 to FL-3's row of
`AGENT_ONLY_POSITION`; UN19 to FL-1 and `YO_CONTEXT` D6; UN20 and UN21 to
DM-3 and the evals corpus; UN26 to RUST T1) and its row here gains the link.
A row whose premise changes is marked "premise stale, re-decide" in place;
rows are not rewritten.
