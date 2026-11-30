# Fable verdicts 19 — Rc/Arc reflection after V5 Gen B; verifier result cache

Consultation 2026-11-05 (Fable 5.1), read-only against develop `3ae61815c` (#1760) and `~/Workspace/Yo-wt/vfy-cache` `175f4d7a1` (#1761).

## Q1: reflection of Rc/Arc — CONFIRM choice A

`Type.get_info(Rc(T))` is `.Struct([_cell : __yo_cell(T)], .NewType)` and the cell reads as `.Object`/`.AtomicObject` holding `T`. That is the declared shape (`std/prelude.yo:9775`, `:10386`), and it is the right thing to report.

Rationale:

- Reflection is a description of the type as written, not of its semantics. The plan already settled the rule: "Reflection keeps its names and changes its reading" (`plans/VALUES_BY_DEFAULT.md` §3.6). A view over a cell IS a newtype over a cell; saying otherwise is a lie the next reader has to unlearn.
- Option B would make `get_info` and `get_struct_fields` disagree on the same type, needs a compiler special case for two std names, and re-adds the retained handle per borrowed `for` that Gen B removed. Three costs for a cosmetic gain.
- Option C (`.Handle`) adds a kind with exactly two inhabitants that no user can construct. A kind that only std can produce is not a reflection category; it is a flag with a name.
- `__borrow_guard` (`std/prelude.yo:11089`) holding `.None` for Rc/Arc is sound and is the correct reading, not a side effect: the flag lives on the `ref` object, the payload behind an `Rc`/`Arc` handle is read-only (E0919, decision 46), so there is nothing to invalidate and nothing to hold. The `ref_count == 1` assertions in `tests/type_reflection.test.yo` pin the right property.
- The doc line added by #1760 ("match on the kinds, not on the implementation field's name") is the correct contract. One wording note, not a follow-up: say "one field" rather than naming `_cell` anywhere a user might copy it.

No follow-up. If a user ever needs "is this an Rc/Arc?", the answer is `Type.contains_rc_type` or a trait bound, not a StructKind.

## Q2: caching rlimit-exhausted unknowns — CONFIRM

Checked against the code, not the PR text:

- The key is `epoch=3 / solver=<binary --version> / rlimit / seed / timeout / encode_content(q)` (`driver.yo:274-283`). **The rlimit budget is in the key.** `--rlimit N` reaches it (`main.yo:5484` → `rlimit_opt` → `cfg.encode_opts`). Raising the budget produces a new key, so a user who raises `--rlimit` re-proves; no bug here.
- The escalation ladder (`run_vc_query`, `driver.yo:459-470`) retries at 20× rlimit and 4× timeout and stores the stage-2 answer under the stage-1 `cfg` key. That is correct: the ladder is a fixed function of the base config, so "unknown at 20B after unknown at B" is reproducible for the same base key. The reported text `rlimit exhausted (U of 20B)` is honest about which stage exhausted.
- The predicate (`solver_answer_of_response`, `driver.yo:378-405`): `used >= budget` and reason ≠ `timeout` caches; `timeout`, or `canceled` with `used < budget`, does not; no `:rlimit` answer, incompleteness, and SolverError do not. The `used >= budget` test is the right discriminator, since z3 only reports a count at or past the budget when the rlimit stopped it, and a timeout that happened to fire at the same instant would have been an rlimit stop on a quiet machine anyway.

Why caching these is right: an rlimit-exhausted `unknown` under the same binary, seed, budget and script is a deterministic answer (SPARK's "same prover, same steps, same result"). Not caching it would re-run the most expensive queries in the tree (the ones that take the whole budget, up to 20× × 4× of it) on every `yo verify`, which is the opposite of what a cache is for. The alternative ("never cache unknown") buys nothing, because the one scenario it protects, a raised budget, already changes the key.

Two notes, neither blocking:

1. `solver=<--version>` does not name the platform. Z3's rlimit count can differ between builds of the same version (allocator and arch paths). The cache is per-user and per-machine (`~/.cache/yo/verify-cache`), so this cannot bite today; it becomes a concern only if the cache is ever shared or shipped. Record it in `FORMAL_VERIFICATION.md` beside the epoch note.
2. An rlimit-exhausted `unknown` cached under epoch 3 stays `unknown` until the budget, seed, query or solver changes. That is by design, but `yo verify --no-cache` is the escape hatch; make sure the `unknown: rlimit exhausted` line in text output mentions it, since a user who sees the verdict a second time will wonder whether it was re-asked.
