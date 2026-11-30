# VERDICTS-38 — A-narrow keys on the SPECIALIZED referent, so the v0.2.76 seed cannot read Gen B's text: v0.2.77 ships the payload respelling (PR-R) and then Gen A' (a written `r.*` in std/src is always the reference's deref); Gen B (sweep + deletion) moves to v0.2.78, `--migrate deref` retires in v0.2.79. G2, the parser PR and the retirement stay in v0.2.77 (the retirement keeps `deref`). The count stays 12.

**Binding, 2026-11-08.** Coordinator's blocking question for the v0.2.77 deref Generation B. Read against `origin/develop` at `a25a71ee1` (#1829 Gen A, #1830 unary), `origin/vbd/deref-gen-b` at `75a74e986` (14 commits over develop: 294 files, +4985/−4976; the deletion `55b47980d` keeps `deref_spelling_applies` beside a renamed `deref_rule_legacy_reader`; `9a7f5b39b` respells `x.*.*.m` → `x.m` (317) and whole-payload uses through an `as_ref()` that the branch USES at `std/prelude.yo:9764/9865/10469` but never DEFINES — `git grep "as_ref :"` on the branch is empty), `vbd-logs/derefadopt/STATE.md` (through the 09:20 BLOCKER), `vbd-logs/derefb/probe_generic_star.yo`, VERDICTS-34, `plans/handover/VBD_RELEASE_SCHEDULE.md` (rows v0.2.76–v0.2.79, §3 Count, §4, §5f decisions 30–36), `plans/backlog/SEED_VERSION_AUTOMATION.md` (the 2026-11-08 amendment), `src/evaluator/utils.yo:6806-6873` (`deref_reads_through_pointee`, `deref_rule_applies`, `deref_spelling_applies`), `src/evaluator/memory_safety.yo` (`is_deref_rule_exempt`), `src/evaluator/exprs/property_access.yo:801-860` (the reference-binding `.*` arm passes `rd_oi.ty()`, the type AT EVALUATION, as the referent), `src/evaluator/builtins/ptr_fns.yo:572-600` (E0921 is keyed on `_by_value_borrow_param_root`, not on the exempt trees), `std/prelude.yo` (Rc `newtype(_cell : __yo_cell(V))`, Box `newtype(_cell : *V)`, Box's own `unsafe(self._cell.*)` idiom at 10274/10283/10292, `Rc.make_mut`, `std/mem.yo` `replace`/`take`/`swap`), `gh release list` (latest v0.2.75; no v0.2.76 Release run dispatched). Probes: 31 single-file runs in `~/Workspace/Yo-wt/fable-derefb/` with the stand-in `vbd-logs/derefb/bin/yo-dev-a25a7` (`std/<probe>.yo` inside a copy of develop's std = the A-narrow/old reading; `user/<probe>.yo` = the full reading; `yo-delc3`, the deletion-only binary, cannot evaluate the unmigrated prelude — `E0926` at `prelude.yo:1156` — so a user file plus a local `newtype(_cell : __yo_cell(S))` proxy stands in for "Gen B reading of handle internals"). No repository edit; no build; no `check ./src`.

Standing preferences applied: the seed is the only gate; no scaffolding in the bootstrap chain; one semantics per line in every tree a seed and its tree binary both read; the cut's date is not moved by this question.

---

## 0. Positions

1. **The lane's diagnosis is right, on both halves (§1).** A-narrow decides "read through or not" on `rd_oi.ty()`, the referent type at evaluation, and generic bodies evaluate at call time, so inside std/src a written `a.*` on `a : &T` reads the OLD way whenever the specialization makes `T` a `Box`/`Rc`/`Arc`/pointer/`*`-field type (probe 1: `E0604` at `T = *(i32)` in the std tree, clean as a user file). Single-`.*` sites on CONCRETE read-through referents also differ (probes p4a/p4b: `r.*` on `&Rc(i32)` is the payload under A-narrow and the handle under the full rule, in both the read and the write direction). VERDICTS-34's "the two readings agree for non-`Deref` referents" was true per SITE only when the referent is concrete; it is false per TEXT, because Gen B's migrated text writes `.*` on generic-typed bindings everywhere (`Option`'s `Eq`, every collection body).
2. **Option 1, made precise (§2).** v0.2.77, built by the v0.2.76 seed (A-narrow), carries two PRs in this order: **PR-R**, the respelling of every written `r.*` on a read-through referent in std/src (the census's edit-3 set, ~355: 9 std + 346 src) and of every written `.*` on a generic-typed reference binding (today: none outside that set), into spellings both readings lower identically (§4); then **Gen A'**, evaluator-only: `deref_spelling_applies` drops its referent argument and becomes "spelled file, not `auto-generated://`, not a `for` desugar" — a written `r.*` in std/src is ALWAYS the reference's own deref; bare forms keep the old reading. PR-R first is a correctness condition: A' flips the meaning of every site PR-R removes, and nothing else. **Gen B** (the sweep, the deletion, the branch regenerated) moves to **v0.2.78**, first in that window, on the v0.2.77 seed, which reads every written `.*` exactly as Gen B does. **`--migrate deref` retires in v0.2.79**, beside `unsized` and `module-names`.
3. **Option 2 is incoherent without PR-R, and with PR-R it is VERDICTS-34's rejected uniform A on the cut's critical path (§2).** v0.2.76's own std/src text contains the ~355 old-reading payload sites; a predicate flip alone changes their meaning — not always to an error: `self.*.clone()` becomes a handle clone (a silent semantic change), `lhs.* == rhs.*` in `Rc`'s `Eq` becomes `Rc == Rc`, a self-call; `addr_of(self.*)` becomes E0921. Rejected.
4. **Option 3 is rejected (§2).** The predicate cannot see a binding's written type after specialization, a "generic-only" flip would give one tree two readings for the same written shape, and the concrete sites (p4a/p4b) differ anyway, so the respelling is needed regardless.
5. **The v0.2.77 row keeps G2, the parser PR and the retirement; only Gen B slips, and only by one release (§3).** The retirement PR retires every mode EXCEPT `deref` (VERDICTS-14 (iii): a mode retires one release after its last in-tree use, which is now v0.2.78's sweep). The count stays 12 (v0.2.68–v0.2.79). v0.2.78 gets heavier (deref Gen B + S2 + S3 + G3 + Part C) and Gen B goes first in it.
6. **The verified-neutral spellings (§4):** auto-deref member access and method calls through `&Rc`/`&Box`/`&Arc` (`x.m`, `x.m()`); a bare `r` passed to a `&T`/`&mut T` parameter (including `replace(r, …)` from `std/mem`); `unsafe.cast(self, *T)` for the handle's or pointer's own value; Box's existing `unsafe(self._cell.*)`; for Rc/Arc an `as_ref : (fn(self : &Self) -> &T)(unsafe(addr_of(self._cell.*)))` used as a call argument or bound with `:=` before use; `Rc(T)(___dup(self._cell))` for the handle clone. NOT usable: `__yo_return_self(r)` (miscompiles, both readings), `&self._cell.*` as a tail (P2, v0.2.77), `r.as_ref().m` written directly on a move-only payload and a generic fn forwarding `r.as_ref()` as its own `&T` tail (reading-independent typing/lowering limits, §5).
7. **Four reading-independent compiler findings for the lane to file (§5)**, none blocking the sequence; the T3' `addr_of(self.*)` emission is Gen-B-only and bounded.

---

## 1. (a) The diagnosis, verified

| # | Probe (std tree = A-narrow; user = full rule) | A-narrow | Full rule | Reads |
|---|---|---|---|---|
| 1 | `first_of :: (fn(generic(T), a : &T) -> T)(a.*)` at `T = *(i32)` (the lane's repro) | **E0604** body `i32`, declared `*(i32)` | OK, runs | generic referent, read-through at specialization |
| p4a | `whole :: (fn(r : &Rc(i32)) -> i32)(r.*)` | OK (payload) | **E0901** (`r.*` is the `Rc` handle) | concrete read-through referent, read |
| p4b | `r.* = Rc.new(i32(2))` on `r : &mut Rc(i32)` | **E0919** (payload is read-only) | OK (slot write) | concrete read-through referent, write |
| p4c | `r.*.m` on `r : &Rc(S)` | OK | OK | agree (auto-deref on the handle) |

The mechanism is `property_access.yo:817`: `deref_spelling_applies(tok, &rd_oi.ty(), ctx)` with `rd_oi.ty()` the specialized type; a generic body is evaluated per call. So in std/src under A-narrow the reading of one written `a.*` depends on the caller. Gen B's migrated text relies on the opposite (every `.*` is the reference's deref), so no seed carrying A-narrow can build it — the lane's `impl(*T, Clone(self -> self.*))` E0604 and `Option`'s `Eq` E0601 at `*void` are instances. The diagnosis stands.

Bound on the T3' codegen failure (migrated prelude `addr_of(self.*)` on `self : &Array`, a type name emitted where a value belongs): on the stand-in the shape is **E0921 in both locations** (p4d parameter, p4e `self` receiver, inherent and generic impls alike) — E0921 is keyed on `_by_value_borrow_param_root`, not on the exempt trees. So the deletion binary accepted a REWRITTEN atom (`r.*` recorded as `r`, `property_access.yo:838-860`) that the E0921 walk does not recognise, and codegen then emitted the type. It is Gen-B-only (the v0.2.77 text keeps the bare `addr_of(self)` of today's prelude, 7151/7161/8366/8373/10429/10463/10692) and is the lane's to fix in v0.2.78: either E0921 and codegen learn the rewritten atom, or the prelude's intrinsic receivers get a spelling that is not `addr_of(<&T param>.*)` (a `&Array` parameter is a copy by decision 34, so E0921 is right about user code; the prelude's index intrinsic reads the callee's copy on purpose).

---

## 2. (b) Which option, and the exact sequence

### Verdict: Option 1, as three generations on three seeds

The constraint is the seed chain: release N is built by release N−1 at stage 1, and the stage-1 binary and the tree binary must read every std/src line identically.

| Release | Seed that builds it | Compiler change | std/src text | Why each seed can build it |
|---|---|---|---|---|
| **v0.2.76** (cut as planned) | v0.2.75 | Gen A (A-narrow, #1829) — unchanged | none (the ~355 old-reading payload `r.*` sites stay) | already gated: seed check 0/0, fixpoint holds |
| **v0.2.77** | v0.2.76 (A-narrow) | **Gen A'**: `deref_spelling_applies(tok, ctx)` = `deref_rule_applies(tok, ctx) \|\| (!auto-generated && for_desugar_site_of(tok).is_none())`; `deref_rule_applies` unchanged; the edit-3 recording arm and the E0920 fall-through stay for the recorder and `auto-generated://` | **PR-R** first: zero written `r.*` on a reference binding whose referent reads through OR is a type parameter; `as_ref` added to `Rc`/`Arc` (and `Box`, for symmetry) | the seed (A-narrow) and the A' tree read PR-R's text identically because the text has NO written `.*` whose reading differs between them (§4 verifies each idiom); A' is exercised by no site. Fixpoint holds by construction |
| **v0.2.78** | v0.2.77 (A') | **Gen B**: `is_deref_rule_exempt`'s path trees deleted, `deref_spelling_applies` folded into `deref_rule_applies`, the E0920 fall-through and the edit-3 arm kept only for `auto-generated://` (as the branch's amended commit A does) | `yo fix std src scripts build.yo --migrate deref` regenerated on the tip with a local deletion binary (the lane's T_del chain, local only), plus stragglers | the seed (A') reads every written `.*` as the reference's deref = Gen B's reading; the migrated text has no bare whole-value read left, so the old reading of bare forms is never consulted. Stage 1 = the seed compiling migrated text: agrees line for line |
| **v0.2.79** | v0.2.78 | `--migrate deref` deleted (beside `unsized`, `module-names`) | none | cadence |

**What v0.2.77 must contain so that v0.2.78 can delete the exemption:** (1) PR-R's text, with the census as the oracle — the lane's `[genb-star]` instrumentation (a written `.*` on a read-through referent, evaluated per specialization) must print ZERO lines over `check ./std` and `check ./src` with the v0.2.76 seed or the stand-in, AND with an A' tree binary; (2) Gen A' in the compiler, with its test in a `std/**/*.test.yo` sibling the seed never loads (pin probe 1's shape at `T = *(i32)` and `T = Rc(i32)`, `ref_count(r.*)` on `&Rc(i32)` = the handle, `r.* = Rc.new(…)` the slot write, and a bare read still accepted beside them); (3) nothing that spells a bare whole-value use INSIDE `auto-generated://` expansions in a new way (the derive templates keep the old reading through v0.2.78, as the branch's amended commit A keeps). With those three, the v0.2.77 seed is exactly the compiler Gen B's text was written for.

**PR-R before A', never one PR?** One PR is sound (the respelled text + A' is readable by the seed), but two is safer and cheaper to gate: PR-R is gated by the SEED alone (`check ./std`, `check ./src`, the build, the census at zero) and conflicts with every open branch, so it goes in first, right after the v0.2.76 cut; A' is ~20 lines plus a test and merges behind it on a tree build + fixpoint.

### Why not the others

- **Option 2 (A' into v0.2.76 before it publishes).** v0.2.76's text has the ~355 sites; under A' they change meaning (positions §0.3): `self.*.hash(hasher)` and `self.*.clone()` resolve on the HANDLE (an `Rc` has `clone`; E0616 at best, a count bump at worst), `Rc`'s `(==)` calls itself, `__yo_ptr_read(addr_of(self.*))` reads the handle slot, `addr_of(self.*)` is E0921. So option 2 needs PR-R too — a ~355-site hand respelling with the check as the only oracle, inside a cut whose battery is 42/57 done and bounded to 2026-11-14 by decision 32, and it is exactly the uniform A that VERDICTS-34 rejected on count. Nothing is gained: A' in v0.2.76 would let Gen B ship in v0.2.77, but only if PR-R also ships in v0.2.76 — the same work, one release earlier, on the critical path. Rejected.
- **Option 3 (flip only inside generic specializations).** The spelling site has `rd_oi.ty()` and the binding, not the written `&T`; recovering it means threading the unspecialized parameter type through every call-time binder (the three binding sites AGENTS.md lists). Even then the concrete read-through sites differ (p4a/p4b), so PR-R is still required, after which A' uniform is strictly simpler. And a generic-only flip puts two readings of one written shape in one tree, which VERDICTS-1's single-semantics rule forbids. Rejected.
- **A tree-binary chain or an intermediate seed** stay rejected (VERDICTS-34 §1).

---

## 3. (c) The knock-on effect on the schedule

- **v0.2.77 row (decision 36 amended):** "N3's std/src `deref` adoption comes first" becomes "**PR-R (the payload respelling) first, then Gen A'**, before O-3…O-6, G2, the parser PR and the retirement". PR-R goes first for the same reason Gen B did — it touches ~100 src files and conflicts with everything — and it is small per site. Gen A' follows immediately. **G2, decision 49 S1, L1, the parser PR (V5 Gen B) and the retirement stay in v0.2.77**; none depends on the deref text (decision 36 ordered the adoption first only to keep the retirement last). **The retirement PR retires every mode except `deref`**: ERROR_DIAGNOSTICS' table of last releases lists `deref` with `unsized` and `module-names` (v0.2.79).
- **v0.2.78 row:** gains, FIRST in order, "N3 deref Gen B: the sweep regenerated on the tip, the deletion, the branch's stragglers, the T3' `addr_of` fix" — before decision 49 S2's sweep, G3 and Part C's renames, which regenerate on the tip anyway. S2's `--migrate unsized` sweep runs after the deref sweep (both tool-generated; the deref tool needs the deletion binary, the unsized tool the S1 seed, so the order is free; deref first keeps the 291-file diff off S2's path).
- **v0.2.79 row:** `--migrate deref` retires with `unsized` and `module-names`.
- **Count: unchanged at 12.** Gen B rides v0.2.78, already a forced seed (S2, G3); the retirement of `deref` rides v0.2.79, already the modes' retirement cadence release. Risk moves, not count: v0.2.78 is the heaviest window of the tail; if S2 slips, S3 moves to v0.2.79 as decision 30 already allows, and the deref sweep does not move with it.
- **README projects:** no new stage. `--migrate deref` has been published since v0.2.74; the projects migrated on stages 1/2; the mode stays available through v0.2.78.
- **VERDICTS-14 (iii)** ("the adoption merged before the retirement PR deletes the mode") is kept by excluding `deref` from v0.2.77's retirement, not by holding the retirement.
- **v0.2.77's release notes:** one Retracted-claims bullet: v0.2.76 said std and the compiler adopt `.*` in v0.2.77; they adopt it in v0.2.78 — v0.2.76's compiler reads a written `.*` inside std/src by the specialized type, so the migrated text needs a seed that reads it uniformly (v0.2.77, Gen A'). Nothing changes for user code.

---

## 4. (d) Spellings the two compilers read the same way (verified on the stand-in)

A-narrow = std-tree file; full = user file (or a user-file proxy `newtype(_cell : __yo_cell(S))` for the private handle internals; privacy is the only difference between a user file and a Gen-B std file). "Runs" = compiled with `--sanitize address --allocator system`, same output, ASan clean.

| Idiom | Site family it replaces | A-narrow | Full | Verdict |
|---|---|---|---|---|
| `r.m`, `r.get()` on `r : &Rc(S)`/`&Box(S)`/`&Arc(S)` (p2a) | `x.*.member`, `x.*.method()` (~323) | runs `1 1 2 3` | same | **neutral** |
| bare `r` to a `&Rc(S)` parameter; generic `pass_g(&a)` → `takes_g(a)` (p2a) | by-reference forwarding | runs | same | **neutral** |
| `replace(r, Rc.new(…))` from `std/mem` with `r : &mut Rc(i32)` (p5b) | a handle write through `&mut` (outside the prelude) | `old=3 2` | same | **neutral** (the prelude cannot import `std/mem`; inside it the bare `self = Rc.new(…)` stays legal through v0.2.77 and is migrated by the tool in Gen B) |
| `unsafe.cast(r, *S)` with `r : &Rc(S)` (p2e); `impl(*T, pc : (self -> unsafe.cast(self, *T)))` (p7c) | `make_mut`'s `cell := unsafe.cast(self, *T)`; the `*T` `Clone` | reads the handle/pointer value (`1` = the count word; `4 true`) | same | **neutral** |
| Box `unsafe(self._cell.*)` (p2c, and develop's own 10274/10283/10292) | Box payload reads | `2` | proxy `6` | **neutral** (already in-tree, generic) |
| Rc/Arc `unsafe(r._cell.*).m` (p2b, p3b) | payload member through the cell | `1`; proxy `4` | proxy `4` | **neutral** |
| `as_ref : (fn(self : &Self) -> &T)(unsafe(addr_of(self._cell.*)))` on `Rc(T)`, generic impl, used as `takes(r.as_ref())` (p10a) or `v := r.as_ref(); v.m` (p9a/p9b/p9c) | whole-payload uses: `&x.*.*` to a `&T` param (~32) | `5 1` | proxy p3c `4 4` | **neutral; use as a call argument or bind first** |
| `a.as_ref() == b.as_ref()` generic, `where(T <: Eq(T))` (p6c) | `Rc`'s `(==)`: `lhs.* == rhs.*` | `true false` | (privacy; the `&T == &T` operator is the same code path in both) | neutral for the `==` family |
| `Rc(T)(___dup(self._cell))` as the handle clone (p3d proxy) | `Clone`'s `___dup(self)` | `2 2` | `2 2` | **neutral** (concrete; verify generically in PR-R — `ref_count` after the clone, ASan) |
| `ref_count(self)` → `__yo_rc_weak_strong_count((*void)(unsafe.cast(self, *T)))` | `make_mut`'s `ref_count(self)`/`ref_count(self.*)` | (develop uses the count builtin on the cast cell at 9974) | same path | neutral by composition of two verified parts; verify in PR-R |
| `__yo_return_self(r)` on a reference binding (p2d) | — | C error `(*__yo_v_r)` on a struct value | same | **rejected** (compiler-internal binder; miscompiles) |
| `&self._cell.*` as a fn tail (p7a, p7b2) | `as_ref` body | "lends a borrow, not an expression of its own" | same | **rejected until P2** (v0.2.77) |
| `r.as_ref().m` written directly with `S` move-only (p6a, p7b1); a generic fn whose tail forwards `r.as_ref()` as `&T` (p10b SEGV at `0x8`, p10c E0901) | — | fails | same | **rejected shapes**, reading-independent (§5) |
| `ref_count(r)`, `addr_of(d)` on bare reference bindings (p5c, p5a) | old-reading bare forms | OK | E0926 | **not neutral — but not needed to be**: bare forms stay legal under A' and the tool migrates them in Gen B |

The rule PR-R applies: **remove every WRITTEN `.*` whose object is a reference binding and whose referent reads through or is a type parameter; leave every bare form alone.** Written `r.*` on a concrete non-read-through referent (what Gen A admits) may stay — A-narrow and A' agree on it.

---

## 5. Findings for the lane (reading-independent; file as issues, none blocks the sequence)

1. `a.as_ref().* == b.as_ref().*` — `.*` on a `&T` call result as an operator operand: internal error `check_if_function_parameter_matches_argument: arg has no ExprInfo` (p6b). S2.
2. A generic fn whose tail forwards a `&T` method result (`use_g :: (fn(generic(T), r : &Rc(T)) -> &T)(r.as_ref())`): the result is typed `T` at the use (E0901 on a move-only payload, p10c/p7b1) and SEGVs for `i32` (p10b). Same in a user file. O-2 return-lend territory; the G2 holders (`Rc.get_mut -> Option(&mut T)`) will meet it. S1 if a user can reach it without `unsafe` — probably S2 given `addr_of` in the body; the lane decides.
3. `{ v := r.as_ref(); v.m }` returning an `i32` field is E0912 "cannot return the local borrow `v`" (p8a): the field copy is flagged as the borrow escaping. S3.
4. `__yo_return_self(r)` on a reference binding emits `(*__yo_v_r)` on a struct value (p2d). Internal binder; S3, or document it as not for source.
5. The T3' `addr_of(self.*)` emission (§1): Gen-B-only; the E0921 walk and codegen do not see the rewritten atom.
6. The branch uses `as_ref()` at three prelude sites without defining it; PR-R defines it (§4's body) and the branch picks it up on regeneration.

---

## 6. Actions, with owners

| # | Action | Owner | When |
|---|---|---|---|
| 1 | Nothing changes for the v0.2.76 cut: no A' in it, no PR-R in it. Release notes carry no new retraction (v0.2.76's existing bullet already says "v0.2.77 migrates the text"; the v0.2.77 notes carry the next one, §3). | coordinator | — |
| 2 | **PR-R** off develop right after the v0.2.76 seed bump: respell the census's edit-3 set and every written `.*` on a generic-typed reference binding per §4; add `as_ref` to `Rc`/`Arc`/`Box` (docs RC/ARC/BOX en + zh-CN); oracle = `[genb-star]` census at ZERO with the v0.2.76 seed over `check ./std` and `check ./src`, seed build, the deref tests, ≤8 internals, cli-diff (std text shifts), fmt. Verify the handle-clone and `ref_count` idioms generically under ASan (`tests/rc`, `tests/arc`). | deref lane | first PR of v0.2.77 |
| 3 | **Gen A'** behind PR-R: the predicate (§2), its `std/**/*.test.yo` test (§2 item 2), doc comments on `is_deref_rule_exempt`/`deref_spelling_applies`/E0920. Tier 1: seed build, checks, tree build + fixpoint, the five deref tests, the same internals. | deref lane | second PR of v0.2.77 |
| 4 | `vbd/deref-gen-b` stays a draft, parked for v0.2.78: regenerate on the v0.2.77 tip with a local deletion binary; fold `deref_spelling_applies` into `deref_rule_applies`; fix T3'; file §5's issues now (on develop, so `check-issue-refs` and the triage see them). | deref lane | background; opens after the v0.2.77 seed bump |
| 5 | Schedule: decision 36 → amended as §3 (rows v0.2.77/78/79, §3 Count unchanged, §4's N3 row); `SEED_VERSION_AUTOMATION.md`'s 2026-11-08 paragraph: "Generation B moves to `SEED_VERSION` ≥ v0.2.77 (v0.2.78); v0.2.77 carries PR-R and Gen A'"; the retirement PR's mode list excludes `deref`. | coordinator (plans PR, docs-only, when no battery is in flight) | with the next plans PR |
| 6 | The `.*`-on-call-result and generic `&T`-forwarding findings (§5 items 1–2) go to the O-lane/G2 owner as holder prerequisites. | coordinator | now |

---

## 7. Amendments

- **VERDICTS-34 §2** ("the two readings agree for non-`Deref` referents", "the v0.2.76 seed reads the respelled text identically", action 2's "Generation B on the v0.2.76 seed"): per-site true, per-text false — a generic-typed binding's referent is read-through at some specialization. Gen B needs a seed carrying **Gen A'** (v0.2.77); Gen B is v0.2.78. VERDICTS-34's respelling (§2) stands and becomes PR-R, one release earlier than the sweep.
- **Schedule §5f decision 36** → **36 (amended 2026-11-08, consultation #38):** "Generation A (A-narrow) v0.2.76; PR-R + Generation A' v0.2.77, first in order; Generation B v0.2.78, first in order; `--migrate deref` retires v0.2.79. G2, the parser PR and the retirement (minus `deref`) stay in v0.2.77. Count 12."
- **VERDICTS-14 (iii)**: kept by exclusion (`deref` is not in v0.2.77's retirement).
- **Decision 32/33** (the v0.2.76 cut's bound and gates): unchanged.
