# VERDICTS-77 — Option B with two corrections: substitution re-ties a recursive instance's back-edge and type_key renders the cut without an instance id; ship in v0.2.81 (Fable 5.2, 2026-11-22)
Status: the verdict as delivered. Adoption is the coordinator's and the maintainer's.

Fact base: the issue doc at `1262783b1`, `lanes/fix-box-self.md`, `fix-box-self-logs/repro/`, and the develop tip `e55faf6c8` (`Yo-wt/v0280-coord`): `src/types/{substitution,creators,type-key,compatibility,intern}.yo`, `src/evaluator/types/{enum,struct}.yo`, `src/evaluator/calls/comptime-fn.yo`, `src/evaluator/values/impl.yo`, `plans/reference/TYPE_IDENTITY.md`. Seven new probes (p1–p7) were run with the lane's develop-built binary (`fix-box-self-logs/base-bin/yo`, clang, tree std) in `/tmp`, since deleted; the three that decide something are reproduced below. Everything in §8 is from reading only.

## 1. Verdict

**Option B, in the type layer, with two corrections to the lane's wording** (§4). Not A, not C. **v0.2.81**, as the first PR after the v0.2.80 cut; v0.2.80 takes only the corrected issue doc.

## 2. Why the defect belongs to `substitute`, not to generic-impl specialization

p3 fails with no generic impl at all. A plain `impl(i32, …)` whose untyped member takes its type from the trait's `-> GKind(Self)` emits two C types for `GKind(i32)`:

```yo
{ println } :: import("std/fmt");
GKind :: (fn(comptime(T) : Type) -> comptime(Type))(enum(Leaf(v : T), Node(elem : Box(Self))));
Wrap :: trait(wrap : (fn(self : &Self) -> GKind(Self)));
impl(i32, Wrap(wrap : (self -> GKind(i32).Node(elem : Box.new(GKind(i32).Leaf(v : self.*))))));
main :: (fn() -> unit)({
  x := i32(1);
  (j : GKind(i32)) = x.wrap();
  println(match(&j, .Leaf(a) => false, .Node(l) => true));
});
export(main);
```

Result: `returning '__yo_t_1774…' from a function with incompatible result type '__yo_t_7756…'`. The same member spelled `(fn(self : &Self) -> GKind(i32))(…)` compiles and prints `true` (p1), as does a bounded generic caller (p4). p5 (`-> Option(GKind(T))` in a generic impl, result position, nested) fails like the issue's rows.

- **C is rejected for this bug.** It re-derives generic impl member signatures by evaluation and leaves p3 and every other `substitute` caller (30 call sites in `impl.yo`, `calls/function.yo`, `calls/helper.yo`, `types/function.yo`) with the same wrong tail. C answers a different question (§8, item 4).
- **A is rejected.** It is the third member of an existing family of point repairs for "substitution keeps the def-era id" (`canonicalize_instantiation_via_ctfe_memo` at `calls/function.yo:11844` and `:16051`, and `_is_self_pattern`). It cannot be made exact from the type layer: an instance records a non-type argument as `Unit` (`_instance_type_args`), so the memo cannot be keyed from a type, and the instance may not have been minted yet.

## 3. The invariant

"One type" for a nominal instance is TYPE_IDENTITY's rule (same declaration, identical recorded type arguments, identical payloads), with payload identity read coinductively through the self-reference. Two properties make that hold; both are missing today.

- **I1, substitution commutes with the back-edge.** For a recursive instance `N` and substitution `σ`, the self-reference inside `σ(N)` denotes `σ(N)`: `resolve(shell of σ(N))` is `σ(resolve(shell of N))`. Enforced in `substitute` (the shell arm) and in the finals registries of `src/types/creators.yo`. Today the shell is a leaf the walk copies, so it still resolves to `N`.
- **I2, an eval-minted id never decides identity.** Two presentations of one instance (the constructor's, id `Y`; a substituted copy, def-era id `X`) get one `type_key` and are `are_types_compatible_exact`. Enforced in `type_key`'s EnumT arm and in `compatibility.yo`'s cycle guards. Today the cut returns `eid`.

`_is_self_pattern` is the existing special case of I1+I2 for one node (the receiver pattern). After the fix it must be redundant; that is gate 3.

## 4. Design

1. **Enum shell.** A substituted shell keeps its id (`<eid>__self_shell`) and carries a list in its `type_arguments` slot, empty on a constructor-minted shell as today. `resolve_enum_shell`: an empty list reads `g_enum_finals[shell id]` (unchanged); a non-empty list reads a second table keyed by (shell id, list).
2. **`substitute` at a shell.** Resolve it to `F`. Compute the images under `σ` of `F`'s recorded type arguments. If none changed, return the shell. Otherwise look up (shell id, images); on a miss, install an in-progress entry, compute `σ(F)` (inner shells hit the entry, so the walk terminates), and store it. Return the shell carrying the images. One registration per key, never one per walk.
3. **Struct shell.** The same, with the struct id (the shell shares it) and `g_struct_finals`; the registry's finals are stamped with their type arguments so step 2 can read them. This closes the false E0605.
4. **`type_key`, EnumT arm.** The cut renders `rec:` + the declaration identity (`enum_decl_identity`) + the keys of the instance's type arguments, not `eid`. The same replacement applies to the two other places the arm returns a bare `eid` for a generic instance: the `depth > 4` fallback and the reference-semantics field key.
5. **Readers of a shell.** Every site that compares or keys a shell by id alone must include the carried list. Known: `_ctfe_args_equal` (strips `__self_shell`, then `_ctfe_same_id_type_args_agree`), `_tk_arg_id`, intern's `_ik_arg_id`.

**Correction 1: do not track recursion by (declaration, args).** The lane's B proposes it. p6 compiles and prints `true` today and would break: `F(bool)` sits by value inside `F(F(bool))`, and both carry one declaration and the same recorded arguments `[i32]`, so a (declaration, args) guard reads the inner one as a self-reference. Keep the cycle *detection* on the instance node `(eid, type args)` (`_tk_node_id`), which is exact once I1 makes each presentation uniform, and change only the cut's *rendering*.

```yo
{ println } :: import("std/fmt");
F :: (fn(comptime(A) : Type) -> comptime(Type))({
  G :: (fn(comptime(B) : Type) -> comptime(Type))(enum(L(a : A, b : B), N(elem : Box(Self))));
  G(i32)
});
main :: (fn() -> unit)({
  x := F(bool).L(a : true, b : i32(1));
  y := F(F(bool)).L(a : x, b : i32(2));
  println(match(&y, .L(a, b) => match(a, .L(a2, b2) => a2.*, .N(e2) => false), .N(e) => false));
});
export(main);
```

**Correction 2: recorded arguments do not always determine the instance.** p7 is p6's `F` used as `k : &F(T)` in `impl(generic(T : Type), Pair(T), …)`; it fails today with the issue's C error. `σ` changes `F(T)`'s payload (`a : T`) and not its recorded arguments (`[i32]`, the inner constructor's stamp), so step 2 as written returns the shell untouched. The exact key is `σ` restricted to the free type variables of `F`; the recorded arguments are that key only when they mention every such variable. Target: carry the images of the recorded arguments followed by the images of the variables they do not mention (empty for every single-constructor generic), with readers comparing against a final's recorded arguments over the recorded length. Permitted fallback if that tail is invasive: land steps 1–5 for the recorded-argument case, keep p7 as a failing-known row, and file it as its own issue. Not permitted: registering under recorded arguments alone without checking that they cover the free variables, because two substitutions that agree on the arguments and differ on a captured variable would then share one final (a false "same", which TYPE_IDENTITY classes as a miscompile).

## 5. Risks

- **C-name churn.** Every recursive value enum's key changes, and with it its C name and the names of everything keyed over it (the compiler's own `TypeValue`, `EvalValue`, `Expr`). No external user sees C names; the cost is to in-flight gates (below). Declaration order may move if any emission is sorted by key.
- **False merge.** The sig tables (`g_enum_sig_keys`) are global and first-wins. An id-free cut merges presentations that the `eid` kept apart. That is the fix, and it is also where a wrong merge would come from. The declaration identity stays in the cut and in the sig lookup; gate 4 counts types.
- **Hot path.** `substitute` gains work only at shell nodes: one registry read and a walk over a short argument list. Do not call `type_key` from `substitute` (cost, and `creators.yo` cannot import `type-key.yo` or `compatibility.yo`; `resolve_*_shell` must work from the id and the carried list alone). `type_key` gains argument keys at each cut of a generic recursive enum.
- **evalwork memo (`invariant_origin_names`, type-identity handles, epoch-cleared).** A new table that `type_key` or `type_to_string` reads must call `bump_type_key_epoch` on insert, and each bump clears that memo, so registration must be once per key. Its emit-diff gate is byte-identity against a develop binary; this change breaks byte-identity for every tree. Land evalwork-memo first, then re-measure `eval_work_ratchet` (ceiling 11,117,530,182) and the memory ratchet on stage 2 without `--emit-c`. The same ordering holds for VERDICTS-70 row 1 (emit-diff identity).
- **P12 / origins.** An instance records its origins in `type_arguments` (`_restamp_instance_origins`) and `substitute` carries origins. The registry key must not erase them (a recursive holder's tail would keep the old origin, the same back-edge defect for origins), while `type_key` keeps erasing them. Consequence: entries per origin-distinct copy. Count registrations on `check ./src`; rebase onto P12's `_ctfe_args_equal` change before measuring.
- **Deref (PR D, F2).** `ArrayList(Self)` and `[Self]` payloads put shells in type-argument positions of generic impls (`Deref` `Target`). A carried-list shell compared by id alone there would memo-hit the wrong instance; that is step 5, and `std/encoding/json.yo` is its test.

## 6. Gates

1. `yo check ./src`, `yo check ./std` (both `--std-path ./std`), `yo build --std-path ./std`, `yo compile src/main.yo --skip-c-compiler`.
2. Rows, each compiled and run under `--sanitize address --allocator system`: the issue's `fixme`, v1, v2, v5, v7, v8; v6 (struct twin: passes `check`, runs); p3; p5; p6 (must stay green); p7 (green, or failing-known with its issue); a 6-deep nesting row (`Option(Option(Option(Option(Option(GKind(T))))))` in a generic impl signature); a recursive holder with an origin parameter; a `ref(enum(…))` twin if the form still parses. They go in an existing test file.
3. A debug knob in the style of `YO_DEBUG_TYPE_KEY_MEMO_CHECK`: at `fmg_spec_ty`, with `_is_self_pattern` disabled, assert `type_key(substitute(σ, receiver pattern)) == type_key(receiver)` and exact compatibility both ways. Zero mismatches over `check ./src` and `check ./std`.
4. Emit-diff, base binary against tree binary on one head, `src/main.yo` plus the hollow-sweep corpus sample: after renaming every key-derived identifier to its first-occurrence ordinal, PR 1 (§7) is identical or differs only in declaration order, with an equal type count; PR 2 has an equal or lower type count, and each merge is named in the PR body.
5. `fixpoint_only.sh` (FIXPOINT_HOLDS, stage-2 hollow=0) and `hollow_sweep69.sh` against `known-failing.tsv`. This PR warrants both before merge although neither is Tier 1: the C compile of every language test is the detector for a split or a merge.
6. Ratchets as in §5. `tests/internal`: the files importing `types/substitution`, `types/type-key`, `types/creators`, `types/compatibility`, at most 8, one per call.
7. Language tests one file per call: the recursive enum and struct files, `std/encoding/json`, the phantom-enum file, and the files of the earlier era-split issues (range-op, nested same adaptor, stream combinator twice, option of a recursive value enum, Rc of a parameter over a recursive struct).
8. `scripts/cli-diff-test.sh` if a golden holds C names; tree-binary fmt; `scripts/check-issue-refs.sh`; the issue moves to `issues/fixed/`; `plans/reference/TYPE_IDENTITY.md` gains the recursion rule (I1, I2) and loses "instantiations share the declaration's id", which the code contradicts (`stable_type_id` mints per instantiation; substitution is what shares an id).

## 7. Schedule

**v0.2.81.** The bug predates R7 (the v0.2.78 seed fails the same way), so it is not a v0.2.80 regression. The fix renames C types tree-wide, which invalidates the byte-identity gates of lanes that are landing now, and it touches `substitute` while the evaluator-work ratchet is over its ceiling. Do not hold the cut for it.

- v0.2.80: merge the branch as it stands (doc only), so the S2 is listed under known open issues with its corrected trigger.
- v0.2.81, two stacked PRs so each emit-diff has one meaning: **PR 1** is step 4 (rendering only, a pure rename); **PR 2** is steps 1–3 and 5 with the rows. One battery for the stack.
- Follow-up, not in these PRs: once gate 3 is clean, `_is_self_pattern` and both `canonicalize_instantiation_via_ctfe_memo` calls are candidates for deletion. That is the queue's "type_key canonicalization" item.

## 8. Read, not run: audit these and file what holds

1. `compatibility.yo`'s enum guards (`vkey`, `vkey_eta`, `vkey_vp`) are keyed by the id pair, and `visited` is pushed and not popped. One def-era id names several instances (`X[T]`, `X[i32]`), so an assumption recorded for one pair may answer for another in the same comparison. This is probably why the reproducer passes `check`. `enum_instance_node_id` exists for this and `trait-checking.yo` already uses it.
2. The `depth > 4` fallback returns the bare `eid`: two instantiations of one def-era id nested that deep would share a key, and a copy and the constructor's instance would split. The 6-deep row in gate 2 tests it.
3. Whether a reference-semantics generic recursive enum has the same split (its fields key by id by design).
4. C's real subject: a constructor that branches on its argument is evaluated once with the argument abstract and then substituted, which cannot re-run the branch. If a probe confirms it, that is an `issues/questions/` doc (recommendation: evaluate, do not substitute; not before v0.2.82), separate from this fix.

## Adoption (coordinator, 2026-11-22)

ADOPTED under the maintainer's standing delegation (design questions → Fable's recommendation). v0.2.80 takes
only the corrected issue doc (branch `fix/an-untyped-trait-member-literal-on-a-generic-box-self-enum` @
1262783b1); the two stacked PRs (type_key rendering, then substitution + registries + tests) are the first
type-layer work of v0.2.81, after the evalwork memo (emit-diff identity gates) has landed. The four
read-only audit items get probes or issue docs in that lane.
