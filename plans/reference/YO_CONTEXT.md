# `yo context` — the agent context surface (language pack + API discovery)

**Status: LANDED 2026-09-23 — reference.** C1–C6 shipped in #847; the C7
audit pass (§4) and its three compiler fixes shipped in #856 and the C7 PR.
D1–D6 describe the command as it is. The one open item is exit criterion 3's
evals-grade measurement, which waits for the BEND B4 evals harness
(`backlog/BEND_LAWS_AND_AGENT_LOOP_LESSONS.md`), not for this plan.
Subsumes
[`backlog/BEND_LAWS_AND_AGENT_LOOP_LESSONS.md`](../backlog/BEND_LAWS_AND_AGENT_LOOP_LESSONS.md)
B3 tasks 1–2 (`yo guide`, `yo std`); B3 task 3's `AGENTS.md` recipe lands here
as phase C6, B4–B5 are untouched. Delivers
[`ROADMAP.md`](../ROADMAP.md) Phase 4.1 (the canonical context pack) plus the
API-discovery half that roadmap item doesn't name. **No compiler change**: no
syntax, no builtins, no `std/` change, therefore **no seed gate** (the one
constraint: `src/` implementation may use only std APIs the current
`SEED_VERSION` already carries).

---

## 1. The problem: recall, not completion

Yo is not in any model's pretraining (ROADMAP Phase 4: "nothing has Yo in
pretraining; everything rides on context"). The first question an agent hits
is **recall** — "which module do I import to hash a string?" — and no shipped
surface answers it:

- **`yo lsp` is the wrong shape for the agent loop.** It is session-shaped
  (initialize / didOpen / didChange), position-shaped (a cursor in an open
  document), and popup-shaped (a label + detail string, not a context-sized
  blob). Its own header (`src/lsp/completion.yo`) states the deliberate v1
  gaps: no text-based type re-parse, `foo().` receivers answer nothing.
  Completion enumerates identifiers already in the document, prelude names,
  dot-receivers with known types, and import-list members **once the module
  path is already known**. That serves the last 10% of discovery (member
  lookup) after recall has already happened; it cannot answer "what exists".
  LSP stays the right surface for the editor and for agents that keep a
  resident session — this plan does not touch it.
- **The skills cheatsheets are hand-curated** (`.github/skills/`, ~2.6k lines)
  and drift from `std/` silently; they teach language rules well but cannot
  enumerate an API surface that changes every release.
- **Reading `std/` sources** works (the agent has the files) but burns tokens
  on implementation bodies the model doesn't need.
- **`yo doc`** renders a whole tree to HTML/Markdown/JSON — but it is a
  two-step workflow (`-o dir`, then read files), has no search, and a full
  std build costs **26.1 s** (measured below).

The design splits cleanly into two halves sharing one verb:

1. **The pack** — a small, curated, versioned *language* guide (grammar,
   idioms, sharp edges) shipped with the toolchain and printed by the binary.
   This is ROADMAP Phase 4.1 as written; `bend guide` (~600 lines) is the
   precedent, and the BEND lessons doc names the gap exactly: "Missing:
   anything that *prints* the guide or the std from the binary".
2. **API discovery** — a *query* surface over the existing documentation IR:
   index, describe, search, scoped to the bundled std plus the project's
   declared dependencies. Never a pack: std is too big (§2) and too
   version-dependent, so wholesale loading is off the table by measurement.

## 2. Measured baseline

All numbers from this tree, 2026-09-22, `develop` `f76780f8a`, Mac Mini M4:

| Fact                                              | Value                                  |
| ------------------------------------------------- | -------------------------------------- |
| `yo doc ./std --std-path ./std --format json`     | **26.1 s**, exit 0                     |
| Modules / documented items                        | **175 modules, 2,069 items**           |
| `doc.json` size                                   | **3.4 MB**                             |
| One-line-per-item index, estimated tokens         | 2,069 lines ≈ **~30k tokens** — too big to load wholesale |
| Module list (the browsable unit)                  | 175 lines ≈ **~4k tokens** — loadable  |
| `std/json.parse`                                  | takes a static `str` (`src/doc_command.yo` header). **Corrected in C7:** `json.parse_string` takes a runtime `String`, so this row never forced the format |
| Cache root (`yo cache path`, `src/cache.yo` L36)  | `$YO_CACHE_DIR` → `$XDG_CACHE_HOME/yo` → `~/.cache/yo` (Windows: `%LOCALAPPDATA%\yo\cache`) |
| Release bundle layout (`.github/workflows/release.yml` ~L376, ~L444) | `bin/yo + std/ + vendor/mimalloc/ + LICENSE` |
| Bundled-skills lookup (`src/skills_command.yo` ~L186) | env pin (`YO_SKILLS`) → `current_exe()` ancestors → cwd ancestors |

Consequences, each forced by a number above:

- **26.1 s per query is unacceptable** → build the index once, cache it
  content-addressed, query from the cache (D3).
- **~30k tokens for the full item index** → the interfaces are *search* and
  *per-module listing*, never "print everything"; `--list` prints the
  175-line module list (D4).
- **`std/json.parse` is static-str** → the cached index is a line-oriented
  text format, not JSON (D3). (The premise was wrong, as C7 found:
  `json.parse_string` reads a runtime `String`. The TSV format stays on its
  own merit: a query splits ~2k lines with no parser.)
- **The doc pipeline degrades silently on a mismatched std** (90/173 modules
  token-only when `--std-path` is wrong; `.github/instructions/documentation.instructions.md`)
  → the index builder resolves std exactly as the running binary does
  (`resolve_std_path`), so an installed toolchain never indexes a foreign
  tree by accident (D3).

## 3. Design

### D1 — One verb, two halves: `yo context`

```bash
yo context                                  # the pack (curated language guide)
yo context --list                           # module index of the bundled std
yo context <module>                         # one module's item index
yo context <module> <name>                  # one item, full entry
yo context <name>                           # unique → full entry; else ranked hits
yo context --search <query>                 # ranked search over names + docs
yo context ... --format text|json           # every query mode
yo context ... --deps                       # + the project's yo.toml dependencies
yo context ... --path <dir>                 # index an arbitrary tree instead
yo context ... --refresh                    # force an index rebuild
```

**Alternatives considered and rejected:**

- *BEND B3's two verbs* (`yo guide` + `yo std`): rejected in favor of one —
  an agent with no pretraining must discover the command from `--help` or an
  `AGENTS.md` line; one verb with predictable argument shapes halves that
  discovery cost, and the pack and the queries share every lookup mechanism
  (bundle resolution, env pins, CLI wiring). B3 tasks 1–2 are subsumed; if
  the maintainer prefers the two-verb spelling, only D4's argument grammar
  changes — the machinery (D2/D3) is name-agnostic.
- *Extending `yo lsp` with custom requests*: rejected — couples the agent
  surface to the session model for no gain; agents that want LSP already
  have LSP.
- *An MCP server now*: deferred (D6). The query layer is built as pure
  functions from query → text/json so an MCP wrapper, if ever wanted, is a
  thin shim over `src/context_command.yo`.

### D2 — The pack: `pack/context.md`

- **Source of truth**: one file, `pack/context.md` in the repo root. It is a
  product artifact like `std/`, not a doc: **English-only by ruling** — the
  bilingual rule covers `docs/` user documentation; the pack's audience is a
  model, and a second language doubles the token cost for zero benefit. The
  bilingual *CLI strings* still go through `tr(...)` like every subcommand.
- **Hard byte cap: 24 KB (~6k tokens)** — "small enough to sit in any model's
  context" (ROADMAP 4.1), enforced in CI by B5's `repo-shape` job when that
  lands; until then, `wc -c` in the PR checklist below.
- **Anti-drift rule**: the pack is about the **language**, never the API
  surface. No function listings, no per-module inventories — those come from
  the generated index. This is what keeps a curated file honest across
  releases; the skills cheatsheets' drift is the cautionary precedent.
- **Content outline** (distilled from `.github/skills/`, root `AGENTS.md`,
  and `docs/en-US/`):
  1. What Yo is — one paragraph: Yo→C11 via the system C compiler, RC + cycle
     GC, single-threaded async, designed for LLM authorship.
  2. The syntax rules that break Rust-trained instincts — no operator
     precedence (parenthesize every infix chain), `::` definitions and
     `impl` order-independence, `{ ... } :: import("m")` glob vs
     `{ a, b } :: import("m")` destructuring, records vs `struct(...)` (a
     brace group is a record unless it has a `;`), typed statement binds
     `(x : i32) = ...`, `if(...)` desugars to `cond(...)`, no overloading.
  3. Ownership and failure — dup/drop, the manufactured move, the `_`-prefix
     member privacy (E0405), the safe-mode class-1 panic vocabulary ban
     (`unwrap` & co. are compile errors in safe files), `unwind` vs `return`
     in effect handlers vs C `abort`.
  4. Async — single-threaded event loop (never add mutexes to async runtime
     state), `FutureState.Aborted`, `spawn_blocking`.
  5. Errors and diagnostics — throw/IoExn, `--error-format json`, `yo explain
     E0xxx`, `yo fix`.
  6. The agent loop recipe — `yo check` after every edit, `yo test` forms,
     `yo fmt`, when `--optimize 2` matters (deep recursion at `-O0`).
  7. Pointers, not copies — `yo context --search`, `yo doc`, `yo lsp`,
     `docs/en-US/`. Each pointer is one line.
- **Distribution**: release bundles add `pack/` next to `std/`
  (`release.yml`'s bundle-layout comments at ~L376 and ~L444 name the layout;
  update both, and the tar step). `scripts/install.sh` unpacks the bundle as
  a unit — verify it needs no separate change.
- **Lookup** mirrors `_find_bundled_skills_dir` (`src/skills_command.yo`
  ~L186), same three steps: `$YO_CONTEXT_PACK` env pin (the harness pin, like
  `YO_SKILLS`/`YO_STD`, so a staged binary in CI can find the checkout) →
  `current_exe()` ancestors (dev flow: `yo-out/<target>/bin/yo`) → cwd
  ancestors (installed binary run from a checkout). Missing pack = the same
  packaging-error shape `yo skills install` uses: name the lookup tried,
  exit 1.
- Version header inside the file (`pack-version: N; yo X.Y.Z`) — printed as
  the first output line so an agent can cite what it read.

### D3 — The index: prebuilt once, content-addressed, queryable in milliseconds

**Build** reuses the doc pipeline unchanged: per module, `mm_load_file` +
`build_doc_module` (the `run_doc` evaluator path in `src/doc_command.yo`),
with two deviations:

- **Fixed version string** — never `detect_git_version()`; git state must
  not leak into a cache keyed on content.
- **Degradation is marked, never silent** — the token-only fallback
  (`build_doc_module_from_tokens`) records the module as `degraded`, the
  index line carries `(untyped)`, and `--list` footnotes the count. Std
  resolution goes through `resolve_std_path()` so the installed toolchain
  always indexes its own bundled std (the `--std-path` pitfall cannot fire).

**Cache layout**, under the global cache root (`src/cache.yo`):

```text
<cache>/context/<std-key>/index.txt      # one line per item (the corpus)
<cache>/context/<std-key>/modules/<module>.md   # render_module_md output per module
<cache>/context/<std-key>/manifest.txt   # key inputs + build yo version
<cache>/context.lock                     # flock during build (store.lock pattern, src/cache.yo L152)
```

`<std-key>` = first 12 hex of SHA-256 over the sorted list of
`(relative-path, file-content-hash)` for every `.yo` file under the indexed
root. Any std edit mints a new key; old key directories are reclaimed by
`yo cache gc`, which learns the `context/` sibling (a small addition to
`src/cache.yo`; NOT the `store/sha256` layout — an index is not a package
tree, the verified-marker machinery is irrelevant).

**`index.txt` format** — line-oriented (tab-separated), *because
`std/json.parse` cannot read a runtime String* (§2):

```text
<module>\t<name>\t<kind>\t<signature>\t<doc-first-line>[\torigin=<defining-module>]
```

- `module` is the std-relative import path the agent would type
  (`collections/array_list`, not a filesystem path — the module-manager's
  `_canonical_module_path` is the normalizer).
- `signature` is the single-line form the model already renders.
- `doc-first-line` = first non-empty line of the doc comment, tabs/newlines
  collapsed to spaces; the full doc lives in `modules/<module>.md`.
- `origin=` appears **only for barrel re-exports**: a name re-exported by
  `std/string/index.yo` gets one index line per exposure (barrels are how
  agents import), but `origin=` names the defining module, and *describe*
  reads the entry from the origin's rendered file. This fixes, for `yo
  context` only, the "doc does not follow a re-export" hole yo doc has
  (`.github/instructions/documentation.instructions.md`) — yo doc's own
  behavior is untouched.

**Query cost model**: a query loads `index.txt` (≈ 2,069 lines, a few
hundred KB) and does String scans — milliseconds warm. Module describe reads
one cached `.md` (avg ≈ 20 KB). Nothing in the query path runs the
evaluator, so queries work identically on a cold checkout with a warm cache.

**Determinism rules** (a golden-diffed CLI needs them): every listing sorted
(module path, then name); no timestamps, wall-times, or git state in any
output or cache; identical input trees produce byte-identical caches.

### D4 — The query surface

Module addressing accepts `std/collections/array_list`,
`collections/array_list`, or a unique last segment (`array_list`); an
ambiguous bare segment lists the candidates and exits 1. Output samples
(illustrative — exact wording settles during implementation):

```text
$ yo context --list
std/assert                    test/assertion vocabulary (9 items)
std/collections/array_list    growable array-backed list (31 items)
std/collections/hash_map      hash map keyed by Hash + Eq (24 items)
... (175 modules total; yo context <module> for its items)
```

```text
$ yo context collections/array_list
std/collections/array_list — ArrayList(T): a growable array-backed list.
Stability: stable

  ArrayList        type     ArrayList(T)
  new              fn       (fn() -> ArrayList(T))
  push             method   (fn(self : ArrayList(T), item : T) -> unit)
  ...
```

````text
$ yo context collections/array_list ArrayList.push
std/collections/array_list — ArrayList(T)

push :: (fn(self : ArrayList(T), item : T) -> unit)

  Appends `item` at the end. Amortized O(1).

  ## Examples
  ```rust
  list := ArrayList(String).new();
  list.push(String.from("hi"));
  ```
````

- **Bare `<name>`**: exactly one index hit → print its full entry (the
  `kubectl explain` feel); several → ranked hit list with module provenance;
  `--verbose` prints the full entries of the top hits.
- **`--search <q>`**: case-insensitive AND match over name, module path,
  signature, and doc-first-line from `index.txt` — the query is
  whitespace-tokenized and every token must match somewhere (fixed
  2026-10-03: it used to be one literal substring over the whole query, so a
  natural-language query hit nothing). Ranking per token: exact name > name
  prefix > name substring > module substring > signature > doc, the entry
  scoring its weakest token; byte-identical entries (the same method on
  several types of a module, signatures all printing `Self`) collapse to one
  hit; ties broken by (module, name) sort. Deterministic. **`--deep`**
  additionally linear-scans the cached `modules/*.md` bodies (≈ 3.4 MB of
  String scans — fast enough, and it is opt-in so the default stays
  predictable).
- **`--format json`** for every query mode (mirrors `--error-format json`):
  one object per hit with stable field names `module`, `origin`, `name`,
  `kind`, `signature`, `doc`; errors as `{"error": "...", "suggestions":
  [...]}`.
- **Exit codes**: 0 results; 1 no match (stderr carries up to three
  did-you-mean names from the ranking); 2 usage/packaging error — the same
  family as `yo verify`'s exit paths.
- All strings bilingual through `tr(...)` (`src/cli_lang.yo`); `--help` text
  for the subcommand.

### D5 — Scope: the bundled std, the project's deps, or any tree

- **Default corpus**: the running binary's std (`resolve_std_path`).
- **`--deps`**: adds every dependency of the nearest `yo.toml` — manifest
  and lock read via `src/manifest.yo` / `src/lock_file.yo`, package trees
  from the content-addressed store (`store_tree_dir`, `src/cache.yo` L97),
  each indexed by its lock `integrity` hash under the same `context/`
  scheme, so a dep is indexed once per version, not per project. Requires
  `yo install` to have run (same rule as every non-build command —
  `plans/archive/BUILD_AND_DEPENDENCY_SYSTEM_REDESIGN.md`); a missing store
  tree is the standard "run yo install" error.
- **`--path <dir>`**: index an arbitrary tree instead (the dev flow — `yo
  context --path ./src Main` works on the compiler itself); keyed by the
  same content-hash scheme so foreign trees don't collide with std's cache.
  The key also names the std the tree is evaluated against: a tree that
  holds a `prelude.yo` (a std copy, a checkout's `std/`) is evaluated
  against itself — as `yo check ./std` does — and keys as `std self`; any
  other tree is evaluated against the binary's std (or an explicit
  `--std-path` / `YO_STD`, which always wins) and keys on that std's content
  hash. So one evaluation's index is never served for another.
- **Env pins for tests and CI**: `$YO_CONTEXT_PACK` (D2) and
  `$YO_CONTEXT_CACHE` (cache-dir override), mirroring `YO_SKILLS`/`YO_STD`.

### D6 — Deliberate non-goals

- **No MCP server** — revisit after real usage shows which queries agents
  actually make (the query layer is shim-ready by construction, D1).
- **No LSP changes.**
- **No embeddings / semantic ranking** — substring + prefix first; a
  deterministic lexical ranking is debuggable and needs no model.
- **No indexing of the current project's own sources** — agents read
  sources; the corpus is std + declared deps.
- **No context auto-injection** into prompts or editors.
- **No `yo doc` behavior changes** — the index builder *consumes* the doc
  pipeline; barrel/re-export and any other doc rendering stay as they are.

## 4. Implementation phases

Each phase is an independently shippable PR. Every phase's checklist:
`yo fmt` on touched `.yo` files; `yo check ./src`; `yo compile src/main.yo
--skip-c-compiler` whenever `src/` changed; the named tests (internal tests
one file at a time, `--parallel 1`; cli-cases recorded with `--record` and
reviewed by hand); user-visible changes documented in **both**
`docs/en-US/` and `docs/zh-CN/`; only std APIs the current `SEED_VERSION`
carries. Wiring anchors in `src/main.yo`: `SUBCOMMAND_NAMES` (~L7268), the
per-subcommand usage/help block (~L8426 region), the dispatch chain
(~L8715).

### C1 — The pack ships (`yo context` bare)

> **Status: LANDED (PR `feat/yo-context-c1`).** `pack/context.md` (12.7 KB,
> pack-version 1) + `src/context_command.yo` wired as the `context`
> subcommand; bundles carry `pack/` and the smoke legs assert `yo context`
> answers from outside the checkout. One deliberate deviation from the D2
> sketch: **`$YO_CONTEXT_PACK` is AUTHORITATIVE when set** — an invalid pin
> is a loud error, never a silent fallback — because a wrong explicit pin
> failing quietly would print some unrelated pack and would make the
> `context-pack-missing` cli-case non-deterministic on machines whose
> directory ancestry happens to contain a `pack/`. The pack-version
> citation is token-parsed from anywhere in the header prose, not a
> fixed-position line.

**Scope.** The static half, no doc-pipeline dependency.

1. Write `pack/context.md` per D2's outline and cap (≤ 24 KB; the writing is
   the bulk of the phase — distill, don't link).
2. `src/context_command.yo`: `run_context` skeleton — pack lookup
   (`_find_bundled_context_pack` mirroring `_find_bundled_skills_dir`,
   `src/skills_command.yo` ~L186), print, packaging error.
3. `src/main.yo` wiring (three anchors above); `src/cli_lang.yo` strings;
   `--help`.
4. Release bundle carries `pack/`: `release.yml` bundle-layout comments
   (~L376, ~L444) and the tar step; verify `scripts/install.sh` unpacks it
   (it unpacks the bundle as a unit — confirm, don't assume).
5. `docs/en-US/CONTEXT.md` + `docs/zh-CN/CONTEXT.md` — the command page,
   extended by each later phase.

**Tests**: cli-cases `context-pack` (sandbox pins `$YO_CONTEXT_PACK` to the
checkout's pack, the way the skills cases pin `YO_SKILLS`),
`context-pack-missing` (override pointing nowhere → packaging error, exit 1).

**Exit**: a fresh install prints the guide; `wc -c pack/context.md` ≤ 24576.

**Estimate**: 4–5 days (1 for code + bundling, 3–4 for writing the pack).

### C2 — The index builds and caches (`--list`, `--path`, `--refresh`)

> **Status: LANDED (PR `feat/yo-context-c2`, stacked on C1).**
> Measured: cold std build 28.3 s (target ≤ 40 s), warm `--list` **45 ms**
> (target < 300 ms), 175 modules. **Open decision resolved (D4/C3):** the
> per-module describe cost measured 0.7–1.2 s cold / ~0.15 s amortized —
> both cheap, so C3 may slice the cached markdown (a) freely.
> **Barrels:** the doc pipeline's evaluator path DOES document
> house-shaped barrels (`_x :: import(...)` + `export(...(_x))`) — the
> plan's `origin=` is set directly from each spread source module (the
> name-matching fallback the sketch proposed was dead machinery and was
> deleted). `std/string` indexes at 295 items with origins.
> **Safe-mode discovery:** this phase surfaced that safe-mode 3 (#837)
> broke every `HashMap` insert compiled by a #837-carrying compiler —
> `mix_u64`'s wrap-by-design multiply traps (layer 1), and the prelude's
> `wrapping_mul` fallback looped `rhs` times, i.e. ~2^64 for hash operands
> (layer 2), plus `src/utils.yo`'s own FNV. Fixed on `develop` by #841
> (the wrap-by-design migration to `wrapping_*`, which superseded this
> campaign's own fix, #850); CI never saw it because every CI binary was
> built by the pre-#837 seed.

**Scope.** The data half's foundation. New file `src/doc/context_index.yo`.

1. Builder: `context_index_build(root : String, cache_dir : String)` — walk
   `.yo` files, per module `mm_load_file` + `build_doc_module` (fixed
   version string, degradation marked), emit `index.txt` +
   `modules/<module>.md` + `manifest.txt`, per D3's format including the
   barrel `origin=` rule.
2. `context_std_key(root)` — the sorted (path, content-hash) digest;
   manifest records inputs so a stale cache is detectable, not just keyable.
3. Cache plumbing: `<cache>/context/<key>/…`, `context.lock` flock around
   builds (the `store.lock` pattern), `yo cache gc` learns `context/`
   (`src/cache.yo`), `$YO_CONTEXT_CACHE` override.
4. Scanner: `context_index_load` + the rank helpers of D4 (pure, unit-tested
   without any evaluator).
5. CLI: `--list`, `--path`, `--refresh`. First query with no valid cache
   builds it (one ≈ 26 s std build), printing progress the way `yo doc`
   does.

**Tests**: `tests/internal/context_index.test.yo` — key stability (same
tree twice → same key; one edit → new key), build/scan round-trip over a
fixture mini-std, degraded marking, determinism (two builds byte-identical);
cli-case `context-list` over a fixture tree via `--path` + a pinned
`$YO_CONTEXT_CACHE` (keeps the case off the 26 s real-std build).

**Exit**: `yo context --list` cold ≈ 26 s (build) / warm < 300 ms; `yo cache
gc` reclaims an orphaned key dir.

**Estimate**: 1 week.

### C3 — Describe (`yo context <module>`, `<module> <name>`, bare `<name>`)

> **Status: LANDED (PR `feat/yo-context-c3`, stacked).** Describe slices the
> item's section from the cached `modules/<module>.md` (decision (a) — the
> heading anchors are regular: `` ### `anchor` ``, methods deeper inside
> type sections; the slice runs to the next same-or-higher heading). Module
> resolution: exact > unique last segment > unique suffix; ambiguity lists
> candidates (exit 1); misses offer up to three did-you-mean names.
> `Type.method` addresses methods by plain name — the index stores them
> unqualified.

1. Module index rendering from the cache (D4 sample).
2. Item describe. **Open decision, measured in C2**: (a) slice the item's
   section out of the cached `modules/<module>.md` (fastest; depends on
   `render_module_md`'s heading structure being stable), or (b) re-render
   the single item by running `build_doc_module` on the one origin module
   (cost: a per-module evaluator load — measure; the prelude is cached, so
   this is likely 1–2 s). Pick (a) if the headings are regular, else (b);
   record the choice and the number in this doc.
3. Name resolution: module addressing forms, bare-name uniqueness, ambiguity
   → candidates + exit 1, not-found → exit 1 + three did-you-mean names on
   stderr.

**Tests**: cli-cases `context-module`, `context-item` (a barrel re-export
described from its origin), `context-not-found`, `context-ambiguous`.

**Estimate**: 3–4 days.

### C4 — Search + JSON (`--search`, `--deep`, `--format json`)

> **Status: LANDED (PR `feat/yo-context-c4`, stacked).** Lexical ranking
> (exact 400 / prefix 300 / name-substring 200 / signature 100 / doc 50 /
> deep-body 10), ties by (module, name); deterministic selection sort.
> `--format json` covers list/module/item/search with stable keys.
> **Codegen hole found en route** (issue:
> `issues/fixed/comptime-literal-argument-not-checked-against-parameter.md`):
> a str literal passed as a String argument inside template interpolation
> type-checks but emits no str→String conversion — the C rejects it.
> Measured in C7: the hole was wider (any comptime literal to any concrete
> parameter of a plain call, interpolation or not) and is now a check-time
> E0601, so `String.from(...)` is the correct spelling, not a workaround
> (`issues/fixed/comptime-literal-argument-not-checked-against-parameter.md`).

1. Index scan + ranking (D4), `--deep` body scan over cached module files.
2. `--format json` for every query mode, stable field names (D4); error
   objects with suggestions.
3. Ranking unit tests: the rank table (exact/prefix/substring/body), tie
   determinism, case-insensitivity.

**Tests**: cli-cases `context-search`, `context-json`.

**Estimate**: 3–4 days.

### C5 — Dependencies (`--deps`)

> **Status: LANDED (PR `feat/yo-context-c5`, stacked).** Dep corpora come
> from the nearest manifest's yo.lock: git deps via the store tree
> (`store_tree_dir` by integrity — a missing tree asks for `yo install`),
> path deps live from their directories. Dep modules are prefixed with the
> dependency's import NAME (`mylib/util`) — the plan's `!` separator proved
> unnecessary: the prefix itself is the provenance, and it is exactly the
> first path component the agent types. `context_index_ensure`/
> `context_module_name` take an explicit prefix (`""` = tree basename);
> `ContextIndexModule` gained a runtime (never-persisted) `index_dir` so a
> merged-corpus query slices pages from the owning corpus.

1. Nearest-manifest + lock walk (`src/manifest.yo`, `src/lock_file.yo`);
   per-dep index build over store trees (`store_tree_dir`), keyed by lock
   `integrity`; merged corpus for `--list`/`--search` under `--deps`, dep
   hits provenance-tagged (`mydep!pkg/mod` — settle the exact separator
   during implementation, it must not collide with module paths).
2. Missing store tree → the standard "run yo install" error.

**Tests**: cli-case `context-deps` — fixture project + a **local-path
dependency** (`yo add ./path`), so the case is network-free like the other
manifest/cli cases; internal test for the manifest→store walk.

**Estimate**: 4–5 days.

### C6 — Consolidation sweep

> **Superseded in part (2026-11-24):** C6's split "pack for rules, skills for
> workflow" no longer holds. The shipped skills and `yo skills install` were
> deleted (v0.2.79), and each fact now has one home: the pack, a manual, or
> `.github/instructions/` (decisions D1 and D2 of
> [`AGENT_KNOWLEDGE_CONSOLIDATION.md`](AGENT_KNOWLEDGE_CONSOLIDATION.md)).

> **Status: LANDED (PR `feat/yo-context-c6`, stacked).** `yo init`'s
> AGENTS.md recipe leads the toolchain block with `yo context` (+ `check`);
> the five bundled SKILL.md files carry a `yo context` pointer (API
> discovery lives in the toolchain, skills stay rules/workflow); the root
> AGENTS.md project-commands list names the command; ROADMAP 4.1 is
> LANDED. The sweep also carried four more missed wrap-by-design
> subtractions (PCG rotate + both thresholds in `std/rand.yo`, prelude
> popcount's isolate-lowest-bit, CRC32's mask) into the #850 fix-set — the
> rand one turned the locally-vacuous `rand-empty-range-panics` cli-case
> green. Re-recorded goldens: cache-gc (gc summary line), init-*/skills-*
> (recipe + pointers), lsp-member-definition + build-stamp-dotted-dir
> (prelude/tree moved).
>
> **Correction (audit, 2026-10-01):** task 1 landed WITHOUT its last line —
> the scaffolded `AGENTS.md` (`src/init.yo`) carries context/build/test/
> check/fmt but NOT `yo verify --strict ./spec` (confirmed by `git log -S`;
> the line never existed). It was filed as
> `issues/fixed/init-agentsmd-template-omits-the-verify-recipe.md`
> (fixed 2026-10-04: the recipe line landed and `yo init` scaffolds `spec/`
> — the claims/proofs wall README plus a seed law); the `spec/` convention
> it teaches had been blocked by
> `issues/fixed/law-over-an-imported-callee-cannot-verify.md` (fixed 2026-10-03).

1. `yo init`'s `AGENTS.md` template (`src/init.yo` ~L186): the four-line
   recipe — `yo context` to learn, `yo check` after every edit, `yo test`
   forms, `yo verify ./spec` before committing (it read `--strict ./spec`
   until [`DEFAULT_ON_VERIFICATION`](../backlog/DEFAULT_ON_VERIFICATION.md) D13; BEND B3 task 3
   folded here); re-record the `init-*` cli-case goldens (the `AGENTS.md`
   hash is in `expected_tree`).
2. Skills cheatsheets: drop per-API listings in favor of `yo context`
   pointers; keep the language-rule cheatsheets (the pack now carries their
   distilled core — reconcile so there is ONE authoritative statement per
   rule: pack for rules, skills for workflow).
3. Root `AGENTS.md` project-commands list gains `yo context`.
4. Bookkeeping: ROADMAP Phase 4.1 annotated LANDED (pack) with this doc
   linked; `plans/README.md` — BEND bullet amended (B3 tasks 1–2 subsumed
   here), this doc promoted/moved per conventions; `pack/context.md` added
   to B5's `repo-shape.allow` when B5 lands (coordination note there).

**Estimate**: 2–3 days.

### C7 — Audit pass (2026-09-23)

> **Status: LANDED.** Every item below is fixed, each with a test: the
> `context-*` cli-cases (split so every command in a case runs, plus cases
> for exit codes, JSON misses, barrels, module ambiguity, `--deep`, `--deps`
> without a lock and gc), and `tests/internal/context_index.test.yo`
> (per-test temporary fixtures, name-keyed caches, degraded marking,
> non-vacuous reuse, byte-identical rebuilds). Found along the way and fixed:
> std's `json.stringify` wrote raw control bytes
> (`issues/fixed/json-stringify-writes-raw-control-bytes.md`), and an
> `unwind` type mismatch inside an exception handler was swallowed into an
> abort() stub (`issues/fixed/unwind-type-mismatch-in-a-handler-is-swallowed.md`).
> The cli harness now normalizes the toolchain version (`yo <VERSION>`), so
> the pack case no longer pins a release.

A read-through of C1–C6 against D1–D6, with each finding reproduced on a
tree-built binary. Two compiler bugs came out of it and ship as their own
PRs: the comptime-literal argument hole above, and template interpolation
bodies scanned as template text (escapes decoded inside `${...}`, a brace in a
string literal ending the body, every diagnostic inside `${...}` reported at
`1:1`: `issues/fixed/template-interpolation-body-is-not-scanned-as-code.md`).
`yo context` itself:

1. **Correctness.** The cache key omits the corpus name, so two identical
   trees share one index under the first tree's module names. Module describe's
   JSON has no closing brace. Build progress goes to stdout ahead of JSON.
   Item describe ends at any `#` line, even inside a doc's `## Examples` or a
   code fence. The one-argument form skips suffix and ambiguity resolution.
   Barrel entries are described without their origin's doc. Exit codes miss
   D4 (usage = 2; a search with no match = 1, with did-you-mean on stderr).
   `--refresh`/`--path` alone silently print the pack. `yo cache gc` deletes
   `context.lock` and every key directory without taking the lock. A killed
   `--refresh` leaves a valid manifest over half-written files. `--deps`
   ignores a missing or unparsable `yo.lock`. `--deep` scores every item of a
   matching module.
2. **Workarounds removed.** `_json_str`'s byte-built escapes become std's
   `JsonValue` + `json.stringify`; the byte-96 backtick scan and `_nl()` go.
3. **Spec gaps.** Every user-facing string goes through `tr(...)`. `--help`
   covers every flag. JSON errors are `{"error", "suggestions"}` objects. A
   missed item gets did-you-mean. `--verbose` exists. The `origin` field is
   always present. Listings are sorted per D3.
4. **Pack.** Five factual errors are corrected (a plain backtick literal is a
   `String`, never a `str`; `for` is `for(xs, (x) => ...)`; `push` returns
   `unit`; named fns capture nothing, `=>` closures do; the trait-argument
   example).
5. **Tests.** The context cases are split so every command in a case runs;
   the pack case stops pinning the release version; the missing cases from
   C2–C5 are added; the internal test's fixtures get unique per-run
   directories.

## 5. Campaign exit criteria

1. ✅ Fresh machine, binary-only: `yo context` prints the pack (< 50 ms);
   `yo context --list` cold ≤ 40 s (28.3 s measured), warm < 300 ms
   (45 ms measured); describe/search warm < 300 ms (cache reads).
2. ✅ `yo context --search hash` answers with the hash module and the
   string-hash fn in one call (verified on the bundled std corpus).
3. Dogfooding: this repo's own agent sessions use `yo context` for API
   recall; the evals-grade measurement waits for B4's harness.
4. ✅ No hand-maintained API listing in the agent-facing surface — the
   skills carry pointers to `yo context`, not API listings.

## 6. Risks and open questions

- **Per-module describe cost** (C3's open decision) — measure in C2, decide
  before C3 starts.
- **`yo cache gc` shape** — the `context/` sibling is a new cache citizen;
  gc must treat a key dir as one unit (never collect half of one). Small,
  but it is the one place this plan touches existing storage code.
- **Bundle-layout comments** — two places in `release.yml` narrate the
  layout; both must change in C1's PR or the next release engineer trusts a
  stale comment.
- **Portable-C distribution** — the single-file `yo.c.gz` artifacts carry no
  `std/`; a portable-C-built `yo` has pack-only context plus `--path`
  queries. Acceptable (documented); revisit only if someone actually uses
  it.
- **Pack maintenance** — the anti-drift rule (D2: language, never APIs) is
  the control; the byte cap is the enforcement.
- **Naming** — `context` is the ROADMAP's reserved name; if the maintainer
  prefers BEND B3's `guide`/`std` spelling, D4 is the only section that
  changes.
- **Index size growth** — std grows ~a module a release; at 2× today's size
  the full index is ~60k tokens, still fine for search (it's scanned, not
  loaded) and `--list` stays 175→~350 lines. No cliff in sight.
