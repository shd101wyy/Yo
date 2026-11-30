# Fable consult #10 (2026-10-30): V4 EvalValue shape + AstExpr copy-then-write

## Axis A (representation): A1 now; the conversion is A2, done exactly once; A3 not built (0.9)
V5 Gen A must turn `EvalValue :: ref(enum(...))` (src/value.yo:46) into `Rc(EvalValueNode)` anyway = A2. B8 does not need it (ref(enum) stays a handle; handle=ref writes admitted until V5 Gen B). A3: decision 21's 2026-10-13 table (TypeValue value form: check ./src 190.6 s → 432.9 s, self-emit 406 → 1045 s, +15–30% RSS) — cite it, do not build.

## Axis B (place cells): B2 (0.85)
B1 dead (E0919 for assignment.yo step 6 slots writes, env.set_value; post-B8 the binder-copy trick is E0901). B2: one named `ValueCell` = Rc(RefCell(ArrayList(EvalValue))) (std/sync/refcell.yo with/with_mut/replace/take) for Variable.value (env.yo:226; value_cell_of env.yo:68 single ctor; g_empty_value_cell :63), PtrVal.target_value, ArrayVal/ComptimeListVal/TupleVal/StructVal.field_values, ComptimeRef's 4 fields (expr_info.yo:286–295). Reads keep spelling via get/len/Index impls; writes via with_mut. Read-only payload lists (EnumVal.fields, FuncVal.cap_vals, StructVal/TraitVal.field_names, TraitVal.field_values) as SharedList-style Rc lists (src/types/definitions.yo:54). B3 (variable+path) post-VBD with evaluator-performance work.
Gate: ABBA stage-2 `check ./src --std-path ./std`, 3 rounds: ≤3% wall, ≤3% max RSS, plus fixpoint. Fallback if it fails: decision 41's expression-scoped RefCell.get/get_mut (not in std yet) for a closure-free get(i).

## Order: two PRs, both before V5 Gen A
PR1 = B2 (~250 sites/~20 files: value.yo, env.yo, expr_info.yo, assignment.yo step 6, ptr_fns.yo, property_access.yo, index_trait.yo, comptime_index_fns.yo, clone_value.yo, codegen/exprs/comptime_value.yo) — the real B8 prerequisite; land first, B8 rebases (1-line overlap). Amend plan "V4 › EvalValue" (replace Rc(ArrayList(Self)) with the cell + decision 46 cross-ref).
PR2 = A2 AFTER B8's src sweep merges (or fold into V5 Gen A — same edit); same ABBA as non-regression; record "A3 not built, see decision 21 table".

## AstExpr copy-then-write: CONFIRMED, one site (0.95)
origin/vbd/v4-astexpr-children src/evaluator/builtins/contracts.yo strip_proved_ensures_asserts (branch ~2559–2567): `stmts := args; stmts.clear(); stmts.extend(kept);` writes the shared list through a handle copy. Post-B8 it stops compiling (E0901/E0917/E0919); a `.clone()` "fix" would silently drop the write. Fix: do not write the AST — record the stripped ensures-assert ExprIds in a side table (shape of note_unlabeled_ensures_atom, same file) and have the begin-block emitter skip them (caller src/verifier/driver.yo:1010 holds &t.func_val). Restores decision 21's "AstExpr immutable after construction".
