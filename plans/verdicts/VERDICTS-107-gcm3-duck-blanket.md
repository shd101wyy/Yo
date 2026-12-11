# VERDICTS-107 — GCM-3: does a `duck` blanket impl provide its trait to a checked body? (Fable 5.2, 2026-12-10)

Status: adopted by the coordinator on 2026-12-10 (option B, the prelude-scoped seed bridge). Landed with GENERIC_CONTRACT_MODEL GCM-3 (lane `v87-gcm3`, v0.2.87); §4's amendments are applied in `src/evaluator/utils.yo`, `src/evaluator/values/impl.yo`, the two tests, `FUNCTIONS.md` (en-US, zh-CN), `plans/backlog/GENERIC_CONTRACT_MODEL.md` ("The error"), `plans/backlog/SEED_VERSION_AUTOMATION.md` and `plans/ROADMAP.md`. F10 is filed as `issues/fixed/2026-12-10-e0634-names-a-trait-constructors-bound-by-its-member-set.md`. The probes (`v107-probes/`) stay in the coordinator's directory, not in this repository.

Question: GCM-3 (`origin/v0287/gcm3`, tip `9c38b421d`) makes E0634 an error. GCM-2's adopted rule says a `duck` blanket impl provides nothing to a checked body. The prelude's `Equivalent` and `Comparable` identity impls are `duck(T)` because the v0.2.86 seed cannot judge `where(T <: Eq(T))`, so `K <: Equivalent(K)` was not entailed and stage-1 `check ./std` raised 18 E0634 in `hash-map` and `btree-map`. The lane reversed the rule: a `duck` blanket impl provides its trait and members like an unbounded one. (1) Is that right for v0.2.87: permanent, interim, or something else? (2) Is GCM-3's +1.14% / +1.49% `instructions:u` acceptable?

Fact base: `origin/v0287/gcm3` `9c38b421d` on develop `30e942a90`; seed v0.2.86. Probes ran on the lane's stage-1 binary (`~/Workspace/Yo-wt/v87-gcm3/yo-out/x86_64-unknown-linux-gnu/bin/yo`, built 16:39, after the rule change `1db978ad7`) with the tree's `std`, and on the seed; sources in `~/Workspace/Yo-wt/v0273/fable/v107-probes/`. Labels: **measured** (run or counted today), **read**, **estimated**.

## 1. Ruling

**The permanent rule is GCM-2's: a `duck` blanket impl provides nothing to a checked body. v0.2.87 ships that rule with one dated exception, scoped to the prelude: a seed bridge for the two identity impls. The lane's general reversal does not ship as a language rule.**

| # | Part | Ruling | Confidence |
| --- | --- | --- | --- |
| 1 | "A `duck` blanket impl provides" as the permanent rule | **No.** It contradicts contagion and breaks the model's guarantee through any such impl (§3) | 90% |
| 2 | The same rule as a v0.2.87 interim, as built | **Not as built.** Narrow it to impls declared in `std/prelude.yo` (the gate the prelude's two other privileges use). User code keeps GCM-2's rule, and the docs keep stating it | 65% |
| 3 | Fallback if part 2 cannot be gated in the v0.2.87 window | Ship as built, labelled a seed bridge with the reversal decided, and with the `FUNCTIONS.md` sentence removed (en-US and zh-CN) | accepted, second choice |
| 4 | A bound the v0.2.86 seed accepts, written another way | **None exists.** The seed rejects the bounded identities (E0602), and no unparameterized trait means `Eq(Self)` | 85% |
| 5 | Generation B | **Decided now, not "then decide":** in v0.2.88 the identities take `where(T <: Eq(T))` and `where(T <: Ord(T))`, and the bridge is deleted. It merges before GCM-4 and blocks the v0.2.88 cut | 85% |
| 6 | Perf (+1.14% `check ./src`, +1.49% `check ./std`) | **Acceptable; not a merge blocker.** One attribution profile is owed in v0.2.88 (§6) | 80% |

**The decisive reason.** The contract model's guarantee is that a body checked at its definition does not fail at an instantiation that meets its bounds. `duck` is the one opt-out, and contagion keeps it visible: a checked variable cannot reach a `duck` binder unless its own signature says `duck`. A `duck` blanket impl holds "for every `T` whose body happens to compile", which is an unstated bound. Entailing a trait from it lets a checked body reach a `duck` binder with nothing in its signature saying so. The same operation is then E0634 through a `duck` function and accepted through a `duck` impl (probes `p2fn`, `p2`). The 2026-12-08 blanket-impl verdict already ruled this ("calling it passes a checked variable to a `duck` binder, which contagion already forbids"), and nothing learned since changes it. What changed is a bootstrap constraint, and a bootstrap constraint belongs in the bootstrap artifact (the prelude), not in the language rule.

## 2. Facts

| # | Fact | Label |
| --- | --- | --- |
| F1 | std has exactly two `duck(` uses, the two identities at `std/prelude.yo:1045` and `:1060`. Outside the prelude, a `duck` blanket impl over a bare type variable exists only in the lane's two test fixtures (`tests/where-clause-fn-inference.test.yo:419`, `tests/internal/generic-bounds-census.test.yo:60`); `src/` has none | measured |
| F2 | On develop the identities were unbounded, not `duck`. They became `duck` on the branch because their bodies (`T.(==)`, `T.cmp`) are themselves E0634 sites once E0634 is an error | read |
| F3 | The seed with the bounded identities fails a `K`-keyed `HashMap` lookup: `E0602: Type String does not implement required trait (equivalent : ...)`. The seed with the tree's `duck` identities is green | measured (`g1.yo`, seed, on a std copy with the two bounds substituted) |
| F4 | The stage-1 binary with the bounded identities is green on `std/collections/hash-map.yo`, `btree-map.yo`, `hash-set.yo`, `std/string/string.yo` and on user code generic over `HashMap(K, V)` and `BTreeMap(K, V)`. Generation B works on the code that becomes the v0.2.87 seed | measured (same std copy; full `check ./std` and `./src` not run) |
| F5 | Under the lane's rule a checked body with no bound on `K` entails `K <: Equivalent(K)`: `check` is green | measured (`p1.yo`) |
| F6 | Instantiating F5 with a type that has no `Eq` fails late: `E0610: No method "==" on NoEq`, primary span in the callee that declared its bound correctly, a note inside `std/prelude.yo:1045`, and a full instantiation trace ("in `via` with K = NoEq"). No help names the repair (`where(K <: Eq(K))` on the caller) | measured (`p1b.yo`) |
| F7 | Under the lane's rule a user's `duck` blanket impl launders an unchecked operation into a checked body with no bound; the same call through a `duck` function is the contagion E0634 | measured (`p2.yo`, `p2fn.yo`) |
| F8 | Under either rule, a caller that declares the trait (`where(T <: Loud)`) uses a `duck` blanket trait impl's member as a bound use, and it compiles and runs | measured (`p4.yo`, prints `2`) |
| F9 | With the bounded identities, F5's body is E0634 at the definition, the intended end state | measured (`p1.yo` on the std copy) |
| F10 | E0634 spells a bound whose trait comes from a trait constructor by its member set: `this call needs K <: {same}`. It also prints the callee's bound with the caller's variable (`the callee's Q <: Eq(K)`). Reachable in v0.2.87 with any user trait constructor; Generation B makes it the message for `Equivalent` | measured (`p5.yo`, `p3.yo`) |
| F11 | `HashMap`'s own impl requires `K <: (Eq(K), Hash)`, so the F5 hole is not reachable through a collection, only through a direct `Equivalent(K)` or `Comparable(K)` bound: 16 lines name one in four std files (`hash-map`, `hash-set`, `btree-map`, `string`), none in `src/` or `tests/` | measured (grep) |
| F12 | The prelude already holds two privileges gated on module identity (`is_prelude_or_generated_file`, `src/evaluator/memory-safety.yo:632`: overload sets, the `Deref` marker) | read |
| F13 | Perf, lane's own base build of develop `231ff12e0` against `54d5b5a6c`: `check ./src` 6,370,055,250,170 → 6,442,515,356,278 (+1.14%); `check ./std` 287,378,066,640 → 291,649,072,037 (+1.49%). The base already runs the check (E0634 was a default-on warning in v0.2.86). Before the last rebase the same pair read +0.99% / +1.23% | read (lane log) |
| F14 | Same day, other v0.2.87 lanes: E-6c-2 −2.40%, RM-4 −0.22%, the lend-collapse fix −0.20%, LH-5a +0.34% | read (coordinator log) |
| F15 | Where GCM-3's cost sits is not known. `perf` is not on this shell's `PATH`, and no profile was taken | not measured |

## 3. Options, ranked

| Rank | Option | For | Against | Confidence it is the best choice |
| --- | --- | --- | --- | --- |
| 1 | **B: prelude-scoped seed bridge.** GCM-2's rule stands; a `duck` blanket impl declared in the prelude provides until Generation B | The language rule does not flip twice. The hole is exactly v0.2.86's (F11). Docs and tests pin the permanent rule. Generation B is a deletion | A third prelude privilege for one release; about 15 lines and one more gate run on a READY lane | 60% |
| 2 | **A-interim: the general rule as built, labelled a bridge**, docs silent | No code change, already gated | The compiler accepts F7 for one release; tests pin a rule with a removal date; a second behaviour flip in v0.2.88 | 25% |
| 3 | Declare `K <: Equivalent(K)` on the collections for one release | Sound, no compiler exception | The bound leaks into every generic caller of a map and is deleted again in v0.2.88. It is the leak the `Equivalent` design exists to prevent | 5% |
| 4 | Slip E0634-as-error to v0.2.88 | No bridge at all | Slips the release's headline item for a hole that already exists in v0.2.86 | 5% |
| 5 | A-permanent | Simplest rule text ("no bound, nothing to entail") | §1's decisive reason; reopens contagion as a whole | 5% |

Rejected without a rank: hardcoding the two trait names in the evaluator (module identity is the standing mechanism, F12), and a version conditional in the prelude (no such builtin, and it would be compatibility scaffolding).

**Soundness of the interim, either way.** For v0.2.87 the guarantee has one stated exception: a body may take `Equivalent(K)` or `Comparable(K)` for a `K` with no `Eq(K)` or `Ord(K)`, and an instantiation with such a type fails in the prelude's identity body (F6). That is v0.2.86's behaviour, since the unbounded identities always provided. Under B that is the whole exception. Under A it extends to every `duck` blanket impl anyone writes (F7).

**Error quality for a model author.** F6 is recoverable: the trace names the type and every instantiation step. Its weakness is that the primary span sits in a correct callee and no help names the caller's missing bound. That is acceptable for one release on a path only direct `Equivalent`/`Comparable` users reach. Generation B replaces it with an error at the definition (F9), whose text needs F10 fixed to be copyable.

## 4. Amendments the lane makes before `v0287/gcm3` merges (B)

**Code, `src/evaluator/utils.yo` and its caller.**

- Restore `_gbc_blanket_is_duck` and its two uses (`_gbc_entails`, `_gbc_blanket_providers`) as on develop, and restore the doc comment of `_gbc_blanket_entailed`.
- Add the bridge: a `duck` receiver binder of an impl declared in `std/prelude.yo` does not count as `duck` for that predicate. `gbc_note_duck_impl`'s two call sites in `evaluate_impl` (`src/evaluator/values/impl.yo:6697`, `:6834`) have the impl's token and `ctx.std_path`; `is_prelude_or_generated_file` is the gate. One comment at the bridge names this verdict and the ledger entry, and says it is deleted in Generation B.
- Nothing else in the branch changes: `_param_clause_holds`, the narrowed rule (a), the overload-trial rollback and the closure-trait entailment stand.

**Tests.**

- `tests/where-clause-fn-inference.test.yo`: replace the `_DkSame` block with the user-visible fact, which survives Generation B unchanged (`g1.yo` is the shape, green on both std variants, F4):

  ```yo ignore
  has :: (fn(generic(K : Type, V : Type), m : &HashMap(K, V), k : &K, where(K <: (Eq(K), Hash))) -> bool)(m.contains_key(k));
  hasb :: (fn(generic(K : Type, V : Type), m : &BTreeMap(K, V), k : &K, where(K <: Ord(K))) -> bool)(m.contains_key(k));
  ```

  Keep the `_PwSame` test.
- `tests/internal/generic-bounds-census.test.yo`: the `quack` fixture returns to develop's expectations, now as an error: `verdict=missing member=quack` once, and one E0634 at `fixture.yo:30`.

**Docs.** `docs/en-US/FUNCTIONS.md` and `docs/zh-CN/FUNCTIONS.md`: replace the sentence the branch added ("A blanket impl over a `duck` binder ... declares no bound, so it applies to every type variable ...") with the permanent rule: a blanket impl over a `duck` binder provides nothing to a body checked at its definition; the caller declares the impl's trait as a bound (`where(T <: Tr)`, F8) or, for an inherent member, lists its variable in `duck(...)`. The bridge is not documented: it is a prelude privilege with a removal date.

**Plan, `plans/backlog/GENERIC_CONTRACT_MODEL.md`.**

- Line 254: drop "(GCM-3 reverses this, below)".
- "The error": replace the bullet "A `duck` blanket impl provides its trait and members ..." with: the GCM-2 rule stands; the prelude's two identities are `duck` behind a seed bridge scoped to the prelude (this verdict); Generation B is decided (the ledger entry). Delete "Whether the rule returns to 'provides nothing' is decided when ...".
- Add GCM-3's cost line beside the existing cost table (F13's numbers and both commits).

**Ledger, `plans/backlog/SEED_VERSION_AUTOMATION.md`, the 2026-12-10 entry.**

- Generation A, last sentence becomes: a `duck` blanket impl provides nothing to a checked body, except one declared in the prelude (the seed bridge, VERDICTS-107), so `HashMap`'s `K`-keyed lookups entail `K <: Equivalent(K)`.
- Generation B becomes a checklist with no open decision. v0.2.88, the first GCM PR once `SEED_VERSION` is v0.2.87, merged before GCM-4, and a blocker for the v0.2.88 cut:
  1. the identities take `where(T <: Eq(T))` and `where(T <: Ord(T))`; their comments lose the seed note;
  2. the bridge is deleted from `src/evaluator/utils.yo` and `gbc_note_duck_impl`'s callers;
  3. `git grep -n 'duck(' -- std` prints nothing;
  4. stage-1 `check ./std` and `check ./src` are green, and `instructions:u` is recorded against the PR's base (`_param_clause_holds` then runs on every identity match);
  5. the F10 issue is fixed in or before this PR.

**ROADMAP.** v0.2.88 row, one clause beside GCM-4: "GCM-3 Generation B (the prelude's identity impls take their bounds; the seed bridge deleted; before GCM-4)". The v0.2.87 row is unchanged.

**Issue to file (F10), S3.** `issues/fixed/2026-12-10-e0634-names-a-trait-constructors-bound-by-its-member-set.md`: reproducer `p5.yo`; verbatim text ``this call needs `K <: {same}` (the callee's `Q <: {same}`)``; second symptom from `p3.yo` (``the callee's `Q <: Eq(K)` `` for a callee that wrote `Q <: Eq(Q)`); root cause to confirm in `_gbc_spell_trait` / `_gbc_trait_text`. Consequence to state: `yo fix --generic-bounds` cannot write a bound the message cannot name.

**PR body and release bullets** (`pr/v87-gcm3.md`, `notes/v0287-release-bullets.md`): no line says a `duck` blanket impl provides; the Deferred section names Generation B and the profile of §6.

**Gate after the amendment:** stage-1 build; stage-1 `check ./std` and `check ./src` (the 18 sites stay green through the bridge); the two test files above; fmt with the tree binary; `scripts/check-issue-refs.sh`. The cli-case goldens need no re-record unless one names the `FUNCTIONS.md` text.

**If the fallback (part 3) is taken instead:** the code and tests stay as built. The plan and ledger edits above still apply, with "scoped to the prelude" read as "general, for v0.2.87 only". The `FUNCTIONS.md` sentence is still removed in both languages. Generation B's checklist gains a sixth item: restore `_gbc_blanket_is_duck` and flip the two tests.

## 5. Generation B's dependency on GCM-4

GCM-4 (v0.2.88) verifies a generic body against the contracts of the members its bounds provide. A member reached through the bridge is provided by an impl whose body no bound describes. Generation B therefore merges first. If the v0.2.87 seed turns out not to judge some identity position that F4 did not cover, the repair is in `_param_clause_holds`; the bridge is not widened and not extended past v0.2.88 without a new verdict.

## 6. Perf

**Acceptable.** The reasons, in order:

- The increment pays for the release's headline guarantee, and it is measured against a base that already runs the check (F13).
- It sits well inside the tolerances this project uses elsewhere (the ±5% allocation-call ratchet; VERDICTS-104's 5% gate on `check ./src`), and the release's other lanes more than offset it (F14).
- Nothing known makes it grow with program size beyond the check's own sites.

**What is owed, not gating v0.2.87:**

- One profile, taken by the Generation B PR in v0.2.88: `perf record -e instructions:u` of `check ./std` on the GCM-3 stage 1, with the share of the bounds-check, coherence and overload-trial symbols written into the plan's cost section. It is unmeasured today (F15). **Estimated** suspects, from reading the diff: the mark and rollback around every overload-candidate trial (`_trial_call_overload_candidate`, on every operator call), the linear dedupe scan in `emit_deferred_error`, and the registration-time inherent coherence checks.
- An action threshold: if one site carries more than half of the delta, fix it in that PR. Otherwise close the item with the numbers.
- CI's allocation-call ratchet is the hard limit on the merge: if `check_src_main_alloc_calls` leaves its ±5% band, that is fixed before the release, per the ratchet's own rule.

## 7. What would change this

- **The maintainer wants `duck` blanket impls as a feature**: extension members on every type, callable from checked code, checked per instantiation. Then contagion is reopened as a whole (functions and type constructors too), in its own verdict. Part 1 does not fall by itself.
- **The bridge cannot be scoped cleanly**: the prelude test at `gbc_note_duck_impl`'s callers proves unreliable (the cached prelude environment, LSP re-registration by owner), or the amendment fails its gate twice. Take the fallback; do not spend a second day on it.
- **A user-written `duck` blanket impl over a bare variable turns up in an example repo** that v0.2.87 must compile. Under B its checked callers declare the trait bound (F8), which is a one-line repair, so this argues for B's rule, not against it. It would move part 2 only if the repair proved impossible for an inherent impl.
- **The v0.2.87 seed fails Generation B** on a position F4 did not reach (a full `check ./src` with the bounded identities was not run). The lane can close this before the cut by running stage-1 `check ./std` and `check ./src` against a std copy with the two bounds substituted. If that run fails, fix `_param_clause_holds` in v0.2.87, so the seed carries the fix.
- **Perf**: a profile showing the cost is per call site in user code and not per generic definition, or `check ./src` drifting past +3% cumulative across GCM-3 and its Generation B. Either makes the profile's fix a v0.2.88 release item instead of a follow-up.
