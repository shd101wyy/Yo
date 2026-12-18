#!/usr/bin/env python3
"""cats.py SAMPLES — category tables over a cpu_sample.c profile, after prof.py.

    python3 scripts/bootstrap/cats.py /tmp/run.samples > run.cats.txt

Reads SAMPLES.stacks.pkl (prof.py writes it; run prof.py with a FIDMAP, since every category
matches `<file>::<function>` names). Prints: the leaf category (exclusive: hashing, the
allocator, memcmp, Rc/drop glue, std, src/...); inclusive categories (a sample counts once per
category, and categories overlap); who is hashing, allocating and comparing, by first src/
frame; the nesting depth of specialization; and the callers of the hot families.

The CATS table names functions of the compiler as of plans/backlog/EVALUATOR_PERFORMANCE.md
(2026-12-17). A renamed function silently drops out of its category, which then reads 0%:
edit the table when a row looks wrong, and add a row for a new hot path.
"""
import sys, pickle, collections
if len(sys.argv) < 2:
    sys.exit(__doc__)
stacks = pickle.load(open(sys.argv[1] + '.stacks.pkl', 'rb'))
ns = len(stacks)
def leafcat(n):
    if n.startswith('std/hash.yo'): return 'hash: SipHash13 (std/hash.yo)'
    if n.startswith('std/collections/hash-map.yo') or n.startswith('std/collections/hash-set.yo'): return 'hash: HashMap/HashSet probe code'
    if n.startswith('libc:') and any(x in n for x in ('malloc', 'free', 'realloc', 'calloc', 'unlink_chunk', 'memalign', 'sysmalloc', 'mprotect', 'brk', 'mmap', 'munmap', 'tcache')): return 'allocator (glibc malloc/free)'
    if 'memcmp' in n or 'strcmp' in n or 'memchr' in n: return 'memcmp/memchr (string compare)'
    if 'memmove' in n or 'memcpy' in n or 'memset' in n: return 'memcpy/memset'
    if n.startswith('libc:'): return 'libc other'
    if n in ('__yo_decr_rc', '__yo_incr_rc', '__yo_dispose_dispatch') or n.startswith('__yo_venum_drop') or n.startswith('__yo_drop') or 'drop_glue' in n: return 'Rc count / drop glue'
    if n.startswith('std/collections/array-list.yo'): return 'std ArrayList'
    if n.startswith('std/string'): return 'std String'
    if n.startswith('std/'): return 'std other'
    if n.startswith('src/types/'): return 'src/types (self)'
    if n.startswith('src/env.yo') or n.startswith('src/value.yo'): return 'src env/value (self)'
    if n.startswith('src/evaluator/'): return 'src/evaluator (self)'
    if n.startswith('src/'): return 'src other (self)'
    return 'unmapped generic instances / runtime'
lc = collections.Counter()
for s in stacks:
    if s: lc[leafcat(s[0])] += 1
print('samples', ns)
print('== leaf category (exclusive)')
for k, v in lc.most_common(): print('%8d %5.1f%%  %s' % (v, 100.0 * v / ns, k))
CATS = [
 ('static-origin-marks walk', ['::_static_origin_marks', '::static_origin_marks_text', '::static_origin_marks_differ']),
 ('collect-some-types walk', ['::_collect_some_types_into', '::get_all_some_types']),
 ('carries-origin / mentions-some-type walks', ['::_carries_origin_inner', '::_any_carries_origin', '::_mentions_some_type_into', '::type_mentions_some_type']),
 ('invariant-origin walks', ['::_invariant_origin_pairs', '::_invariant_type_argument_pairs', '::_ctor_arg_is_invariant', '::invariant_origin_names']),
 ('type_key rendering', ['type-key.yo::type_key', '::_type_key_at']),
 ('type_to_string rendering', ['string.yo::type_to_string', 'string.yo::_tts']),
 ('type interning (key render + lookup)', ['intern.yo::intern_type', 'intern.yo::type_intern_key', 'intern.yo::_intern_key_into']),
 ('substitution', ['substitution.yo::']),
 ('type compatibility', ['compatibility.yo::']),
 ('synthesizer (unification)', ['synthesizer.yo::']),
 ('trait resolution (type_implements_trait)', ['::type_implements_trait', '::_find_matching_generic_impl', '::try_match_generic_impl']),
 ('  of which try_match_generic_impl', ['::try_match_generic_impl']),
 ('method lookup', ['::find_methods_from_generic_impls', '::_find_methods_from_generic_impls_scan', '::_find_receiver_method_of', 'type-trait-methods.yo::', '::impls_of_constructor_method', '::get_receiver_methods_of_bounds_from_env']),
 ('specialization (create_specialized_function_inline)', ['::create_specialized_function_inline']),
 ('  create_specialization_at_call', ['::create_specialization_at_call']),
 ('def-time fn body trial', ['::_trial_eval_fn_body']),
 ('closure body trial', ['::_trial_eval_anon_body']),
 ('trait default materialization', ['::_materialize_default_body']),
 ('impl block evaluation (evaluate_module_value)', ['impl.yo::evaluate_module_value']),
 ('operand type probe (_try_eval_operand_type)', ['::_try_eval_operand_type']),
 ('comptime fn call (CTFE)', ['::evaluate_comptime_fn_call']),
 ('  CTFE memo lookup (_ctfe_args_equal)', ['::_ctfe_args_equal']),
 ('overload candidate trials', ['::_trial_call_overload_candidate']),
 ('static-assoc-impl candidate trials (_sai_)', ['::_sai_try_candidate', '::_sai_static_candidates']),
 ('index-method specialization trial', ['::_specialize_index_method_trial']),
 ('guarded (error-catching) evaluation', ['::evaluate_expression_guarded', '::_evaluate_expression_guarded_inner']),
 ('derive builtin', ['derive.yo::']),
 ('module body summaries (_summarize_module_bodies)', ['::_summarize_module_bodies']),
 ('nominal_declares_move_only / type_needs_drop', ['::nominal_declares_move_only', '::type_needs_drop', '::_type_needs_drop_inner']),
 ('_impl_type_captures_sig', ['::_impl_type_captures_sig']),
 ('expr_info table get/set', ['::expr_info_table_get', '::expr_info_table_set']),
 ('diagnostic construction', ['error.yo::']),
 ('env name lookup', ['::get_variables_from_env', '::_frame_positions', '::_frame_index_for', '::get_variable_from_env', '::get_variables_from_frame', 'env-lookup.yo::']),
 ('  of which frame index build', ['::_frame_index_for']),
 ('env snapshot / clone / merge', ['::snapshot_env', '::merge_and_check_envs', '::save_move_states', '::restore_move_states', '::clone_env', '::expr_info_env_snapshot']),
 ('closure capture handles', ['::_capture_handle_val', '::fv_capture_source', '::get_funcval_cap_slices', '::capture_env_for', '::_impl_type_captures_sig']),
 ('mutation summary / effects', ['effects/']),
 ('contracts / verifier', ['contracts.yo::', 'src/verifier/']),
 ('  V: prepare_callsite_contracts (evaluator, per body)', ['::prepare_callsite_contracts', '::_prepare_callsite_contracts']),
 ('  V: _contract_instance (callee clauses re-evaluated per call site)', ['::_contract_instance']),
 ('  V: _run_contract_verification (the drain after each file)', ['::_run_contract_verification', '::verify_and_strip_tasks']),
 ('  V: vc.yo (symbolic walk, VC build)', ['src/verifier/vc.yo::']),
 ('  V: encode.yo (SMT-LIB text)', ['src/verifier/encode.yo::']),
 ('  V: driver.yo (cache keys, pool, discharge)', ['src/verifier/driver.yo::']),
 ('  V: z3.yo (spawn, parse)', ['src/verifier/z3.yo::']),
 ('  V: terms.yo', ['src/verifier/terms.yo::']),
 ('  V: register_verify_task / resolve_verify_mode / file_has_pragma', ['::register_verify_task', '::resolve_verify_mode', '::file_has_pragma', '::_is_verify_target']),
 ('  V: contracts.yo anywhere', ['contracts.yo::']),
 ('  index trait calls (IndexUnchecked twin lives here)', ['index-trait.yo::']),
 ('memory-safety / borrow checks', ['memory-safety.yo::', '::_local_borrow', '::lend_through', '::local_borrow']),
 ('lex + parse', ['lexer.yo::', 'parser.yo::']),
 ('AST clone (fresh ids)', ['::clone_expr_fresh_ids']),
 ('ast_expr_to_string', ['::ast_expr_to_string']),
 ('match evaluation', ['match.yo::evaluate_match', 'pattern-compile.yo::']),
 ('module load (demand loader)', ['module-manager.yo::']),
]
print('== inclusive categories (a sample counts once per category; categories overlap)')
res = []
for name, pats in CATS:
    c = 0
    for s in stacks:
        hit = False
        for f in s:
            for p in pats:
                if p in f: hit = True; break
            if hit: break
        if hit: c += 1
    res.append((name, c))
for name, c in res: print('%8d %5.1f%%  %s' % (c, 100.0 * c / ns, name))
# who is hashing / allocating: leaf category by first src frame
def by_first_src(pred, title, k=25):
    c = collections.Counter(); tot = 0
    for s in stacks:
        if s and pred(leafcat(s[0])):
            tot += 1
            src = [x for x in s if x.startswith('src/')]
            c[src[0] if src else '(none)'] += 1
    print('== %s: %d samples (%.1f%%), by first src/ frame' % (title, tot, 100.0 * tot / ns))
    for name, v in c.most_common(k): print('%8d %5.1f%%  %s' % (v, 100.0 * v / ns, name))
by_first_src(lambda c: c.startswith('hash:'), 'hashing (SipHash + map probe)')
by_first_src(lambda c: c.startswith('allocator'), 'allocator')
by_first_src(lambda c: c.startswith('memcmp'), 'memcmp')
# recursion multiplicity: how deep is specialization nesting
d = collections.Counter()
for s in stacks:
    d[min(sum(1 for f in s if f.endswith('::create_specialized_function_inline')), 6)] += 1
print('== nesting depth of create_specialized_function_inline on the stack')
for k in sorted(d): print('%8d %5.1f%%  depth %s' % (d[k], 100.0 * d[k] / ns, k if k < 6 else '6+'))
def callers(title, fam, k=14, depth=2):
    c = collections.Counter(); tot = 0
    for s in stacks:
        idx = [i for i, f in enumerate(s) if any(p in f for p in fam)]
        if not idx: continue
        tot += 1
        j = idx[0]
        while j < len(s) and (any(p in s[j] for p in fam) or not s[j].startswith('src/')): j += 1
        ch = []
        while j < len(s) and len(ch) < depth:
            if s[j].startswith('src/') and (not ch or ch[-1] != s[j]): ch.append(s[j])
            j += 1
        c[' <- '.join(ch) if ch else '(root)'] += 1
    print('== callers of %s: %d samples (%.1f%%)' % (title, tot, 100.0 * tot / ns))
    for name, v in c.most_common(k): print('%8d %5.1f%%  %s' % (v, 100.0 * v / ns, name))
callers('static-origin-marks walk', ['::_static_origin_marks', '::static_origin_marks_text', '::static_origin_marks_differ', '::_id_already_visited_type', 'creators.yo::resolve_'])
callers('collect-some-types walk', ['::_collect_some_types_into', '::get_all_some_types', '::_id_already_visited_type', 'creators.yo::resolve_'])
callers('frame index build', ['::_frame_index_for', '::_frame_positions', '::get_variables_from_env', '::get_variables_from_frame', '::get_variable_from_env'])
callers('capture handles', ['::_capture_handle_val', '::fv_capture_source', '::get_funcval_cap_slices', '::fv_source_name', '::fv_source_val'])
callers('type interning', ['intern.yo::'])
callers('type_key', ['type-key.yo::', 'string.yo::'])
callers('try_match_generic_impl', ['::try_match_generic_impl'], 12)
callers('diagnostic construction', ['error.yo::'], 14, 3)
callers('create_specialized_function_inline', ['::create_specialized_function_inline', '::create_specialization_at_call'], 12)
callers('mutation summary', ['effects/mutation-summary.yo::'], 10)
