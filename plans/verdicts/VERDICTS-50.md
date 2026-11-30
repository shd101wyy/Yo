# VERDICTS-50 — the alloc ratchet's 2.3x is R-PROBE's global switch: fix it, do not re-baseline; the probe's reference lookups run only for a receiver head (or a blanket's method name) that has a reference impl; g2 lane, a v0.2.77 cut gate with a dated fallback

**Binding, 2026-11-10.** Read against origin/develop `a4c34e1a1` (#1876): `src/evaluator/calls/function.yo` (`_r_probe_rank`
:1234, `_r_probe_candidates` :1302, the probe in `_find_receiver_method_of` :1512-1570), `src/evaluator/context.yo`
(`impl_receiver_head_name` :2141, `g_reference_impl_heads` :2183-2196, the pending-def noting :2524,
`type_head_name_for_impl_forcing` :3474), `src/evaluator/values/impl.yo` (`_fmg_cache_*` :3104-3160,
`find_methods_from_generic_impls` :3193, the noting sites :5335 and :5795), `src/env.yo`
(`get_receiver_methods_by_name_from_env` :5052), `std/collections/array_list.yo` (the new impls), `std/prelude.yo` :4843-5641,
`scripts/bootstrap/memory-ratchet.tsv`, the five src commits `fe58873dd..a4c34e1a1`, VERDICTS-25 Q2, VERDICTS-49.
Nothing was edited, built or measured: every cost statement below is from reading, and is marked as such.

## Read, not measured

- At `fe58873dd` no `impl(&C, …)` exists in std or src, so `reference_impls_seen()` was false for every program without its
  own reference impl and the else arm ran (rank the existing hits in place: no lookup, no string).
- #1876 adds `impl(generic(T, p), &(C(T), p), IntoIterator)` and the `&mut` twin for the std collections. Each notes a
  head, so the switch is true in every program, and every instance method call now runs, beyond the old work:
  1. a **second** `get_receiver_methods_by_name_from_env` on the receiver type (`probe_base_hits`), which repeats the lookup
     that filled `hits` a few lines above;
  2. **two more lookups**, on `t_reference(base, false)` and `t_reference(base, true)`. Both types are built fresh per call,
     so the generic-impl cache's identity front (`_fmg_cache_get`, keyed by the type handle) cannot hit and the slow map's
     key is rebuilt: a structural `type_key` string of the receiver (the tsv's 2026-10-15 entry measured those keys at
     ~5.6 KB on this tree). A direct hit on `C` never reached the generic registry before; now every call does, twice;
  3. `_method_entry_identity` for every candidate (`type_key` of the self type plus `type_to_string` of the fn type), a
     linear `seen` scan, three pool lists, a ten-pass rank sort, and three more lists for the `value_receiver` filter.
- The head index the narrow gate needs already exists: `reference_impl_head_noted(&probe_head)` is computed inside the
  branch, where it gates only the forcing of a pending impl.
- std has bare-binder blankets (`impl(generic(T), where(T <: Integer), T, …)` at prelude :4845, :5296, :5506, :5641;
  `impl(generic(S), where(S <: Stream), S, …)` in `std/async/stream.yo`). A bare binder unifies with `&C`, so the two
  reference lookups can return such an impl at `T := &C`, a candidate the lookup on `C` does not hold.

## Verdict

1. **The global switch is the prime cause and plausibly the whole step; it is not proven.** +9.2e9 calls over the instance
   method calls of `check src/main.yo` is a few thousand allocations per call, which is what two uncached key builds of a
   compiler-sized receiver type cost. Unchanged max RSS fits: the work is transient strings and lists, nothing retained.
2. **Fix. Do not re-baseline the 2.3x.** The reference lookups run only when a reference impl can answer.
3. **Owner: the g2 lane, directly after its gap-4 PR. A v0.2.77 cut gate, with a dated fallback (below).**
4. **No interim re-baseline.** The job stays red on develop until the fix lands; an `issues/` doc is filed today.

## 1. Attribution

**What else in the range could allocate.** Nothing at this scale, from reading. #1876's other half is real and is **not**
removed by this fix: the 217 borrowed `for` sites in `src/` now evaluate `(&xs).into_iter()`, a cursor instantiation and a
`next()` / `Option(&T)` loop (tens to low hundreds of millions of calls at most). #1864's `_return_check_drop_param` walks
each result expression without type keys; #1873-#1875 are error paths and one binding classification.

**The measurement** (after the exclusive window; CI's method, as the tsv's entries describe it: tree-built stage 1 emits the
stage-2 C, `clang -O2 -I scripts/bootstrap/libc_mimalloc`, `eval_work_ratchet.sh`, REPEAT=2):
- **Free first:** read `check_src_main_alloc_calls` in the develop battery logs for the heads between (`ed53a0795`,
  `ad6f8cf5c`). A battery at `ad6f8cf5c` near 7.1e9 puts the whole step on #1876 with no build.
- **A:** `a4c34e1a1` as is. Expect 16.195e9 (reproduces CI).
- **B:** `a4c34e1a1` with line 1525's `reference_impls_seen()` replaced by
  `reference_impl_head_noted(&type_head_name_for_impl_forcing(&t_slot_pointee(&receiver_type)))`, checking the **same**
  tree. A − B is the switch's cost, exactly. B is an experiment binary, not the fix (it lacks §2's parts 2-4).
- **C** (only if no battery covers it): `ad6f8cf5c` on its own tree. B − C is #1876's residual (the `for` lowering + std).
- B not within ~10% of C is a second finding: its own `issues/` doc, same owner, not a cut gate.

## 2. The fix

**Rule.** R-PROBE's candidate set and ranking are unchanged. The lookups on `&base` and `&mut base` are skipped when no
impl could make them return a candidate that the lookup on `base` does not.

**Invariant (I).** `get_receiver_methods_by_name_from_env(&C | &mut C, m)` returns a candidate absent from the lookup on `C`
only if a registered impl has
- (i) a receiver that is a reference whose pointee's head is `head(C)` (concrete: registered under the reference's id;
  generic: the pattern is a `Reference` over a nominal pattern, and unification needs the same head), or
- (ii) a receiver pattern that is a bare binder or a reference to a bare binder, and provides `m`.

No other pattern unifies with a reference type. A pending (unforced) impl is found by neither the old nor the new code
unless its head is noted, and noted heads still force.

**Change** (one PR, `src/` only):
1. **Gate.** `probe_refs := probe_explicit || reference_impl_head_noted(head(base)) || blanket_reference_method_noted(m)`.
   `head` is `type_head_name_for_impl_forcing`; an empty head is a key like any other (a headless receiver probes once a
   headless reference impl exists).
2. **Index (i), completed.** The two registration sites (`impl.yo` :5335, :5795) also note the **type-derived** head,
   `type_head_name_for_impl_forcing(t_slot_pointee(receiver type))`, beside today's syntactic one. Without it
   `impl(&MyAlias, Tr)` or `impl(&i32, Tr)` notes a name the receiver's type never spells, and the narrow gate would skip
   an impl the global switch finds. The pending-def site (`context.yo` :2524) stays syntactic: it also drives forcing.
3. **Index (ii), new.** `g_reference_blanket_methods : RefCell(HashMap(String, bool))`, filled where a generic impl is
   registered, when the evaluated receiver pattern is a bare binder or a reference to one, with **every method name the
   impl registers** (trait defaults included: take the names from what is registered, not from the impl's AST).
4. **One path.** Every instance call takes today's probing branch: the base lookup on `probe_base` for a reference
   receiver, the `value_receiver` filter, the stable rank order, and the miss note. `_r_probe_candidates` takes
   `probe_refs`; when false it skips the `&`/`&mut` loop and builds no identity strings. The base hits are the ones
   already in `hits` whenever the receiver type is not a reference (the same call with the same arguments; the pending
   force between the two is by a head that, when the gate is false, is not noted). The `else` arm of line 1525 is deleted:
   with std's impls it is dead, and two paths are how a gate changes behaviour.
5. `reference_impls_seen` loses its last reader; delete it and its export (`context.yo` :2191, :3971).

**Why it changes no resolution result.** By (I), a skipped lookup would have added nothing to the pool; the pool, its
ranks and its receivers are then identical, and everything after reads only those. The miss note is recorded as today.

**Proof obligation in the PR.** A debug knob `YO_DEBUG_RPROBE_AUDIT=1`: when the gate says skip, run the full probe too and
abort with the call site if its hit list (identities, in order) differs. Run it over `check ./src`, `check ./std`,
`tests/impl_ref.test.yo`, `tests/origins/reference_read_rule.test.yo` and the borrowed-`for` tests #1876 added. The knob
stays in the tree (the regression test for (I) when a receiver-pattern shape is added) and is off for the ratchet run.

**Tests and goldens.**
- **No golden moves.** "Receiver slot types probed: …" keeps printing on every miss (one string on an error path), so
  #1880's derive-clone re-records stand. A GOLDEN-DIFF in cli-diff is a bug in the PR, not a re-record.
- New, in `tests/impl_ref.test.yo`: a reference impl through an alias (`impl(&Alias, Tr)`) and on a primitive
  (`impl(&i32, Tr)`); a user bare blanket `impl(generic(T), T, Tr)` reached at `T := &C` by `(&c).m()` and by a `&C`
  binding; a type with no reference impl beside one with.
- `memory-ratchet.tsv`: `check_src_main_alloc_calls` takes the fixed head's count, with a dated entry giving A, B, C and
  the residual's cause. A residual over +5% is re-baselined **in the same PR** under the VBD rule: that part is what the
  program now does (the `for` lowering), the #1742 precedent. The 2.3x is not: it is the 2026-10-30 precedent, where the
  defect (-680M) was fixed and only the true cost was accepted.

**Piece 3 (v0.2.78).** The blanket `&T` impls put `to_string`, `hash` and `cmp` into index (ii) (infix operators do not
probe, VERDICTS-49 gap 1). That PR reports its ratchet delta; if material, the remedy is interning `t_reference` results so
the cache's identity front hits, not a wider gate.

## 3. Why fix, why now, who

1. **It is a defect against the design's own statement**, not VBD's cost. `context.yo` says "a program without reference
   impls resolves exactly as before"; the switch assumed reference impls are rare, and std made them universal. "No perf
   gates during VBD" waives the cost of the values model (every tsv entry it justifies); not a switch a small gate removes.
2. **The seed.** v0.2.77 is the first seed carrying #1876. Unfixed, every stage-1 build in every lane and in CI through
   v0.2.78, and every user build, pays it (CI's check: 10:22 → 12:02, +16%). A seed's cost cannot be fixed forward.
3. **The maintainer is asking why builds are slow**, and a red ratchet at 16e9 is blind to any further regression.

**Owner: g2.** It wrote #1876, its gap-4 PR is small, and piece 3 is parked until v0.2.78. plane-b owns R-PROBE's
semantics but is on the seed-gating chain (P8 → R3 → P3b) and is not interrupted; this PR changes no probe step. It lands
**before** P3b, which touches the same function and rebases over it. Not coordinator-sized: it needs a `src/` build, Tier 1
and the audit run.

**Cut gate, with a fallback.** The fix merges before the v0.2.77 cut. If it is not on develop by **Nov 14**, the coordinator
re-baselines `check_src_main_alloc_calls` to the tip's count in a `fix(develop)` PR whose tsv entry names this verdict and
the open issue, v0.2.77 cuts on schedule, and the fix is the **first** merge of v0.2.78, lowering the baseline in the same
PR. The release does not slip for it: P3b's declaration acceptance is the seed gate that matters (VERDICTS-49).

## 4. Meanwhile

- **Do not re-baseline now.** The ratchet fails both ways, so an interim raise buys a second tsv edit and hides the number
  the fix must hit. No release is due before the deadline, and fail-slow CI keeps every other job's verdict.
- **File today** `issues/fixed/2026-11-10-r-probe-runs-its-reference-lookups-on-every-instance-call.md`, **Severity: S2** (2.3x
  allocation calls and +16% check wall time in every program; no wrong result): the two CI counts with run IDs, the
  mechanism marked "from reading" until A/B/C are in, the audit knob as its test.
- Lanes treat `Evaluator memory ratchet` as known-red until then and still read its RSS line (passing, 1795 MB).

## Record keeping

`VBD_RELEASE_SCHEDULE.md` v0.2.77 row: "R-PROBE reference lookups gated by head / blanket method (VERDICTS-50; cut gate,
fallback Nov 14)". VERDICTS-25 Q2 and `context.yo`'s doc on `g_reference_impl_heads`: cite (I) in place of the global switch.
