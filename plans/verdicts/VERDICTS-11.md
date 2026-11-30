# Fable consult #11 (2026-10-31): strip_mut_marker must stop writing the AST (before B8)

Decision (0.85): (a) strip `mut(<Identifier atom>)` binders at DESUGAR time in `desugar_if_calls` (src/expr.yo:1895), registry moved there; (b) side table rejected for the marker (too many readers incl. codegen `_module_init_var_atom`, assignment.yo:1347-1354); (c) RefCell child rejected.
Precedent: `match(&x, …)` peeled at desugar + token-keyed `g_borrowed_match_sites` (expr.yo:21-28, 2033).

Where/how:
1. `g_mut_binder_sites` + `register_mut_binding`/`is_mut_binding` in src/expr.yo beside g_borrowed_match_sites (name-token key, module|row:col|name).
2. `_is_mut_binder_target`/`_strip_mut_binders` branch in desugar_if_calls for decision 47's shapes (plans/VALUES_BY_DEFAULT.md:9609-9616): arg0 of `:=`/`::` (bare, thread_local(·), comptime(·)); arg0 of a `:` that is arg0 of `=` or a statement `(mut(x) : T);`; destructuring literal fields on a `:=` LHS; match arm patterns (walk variants/tuples/structs/or/`(w := p)`, stop at guard RHS) — never a closure `=>` or fn(...) slot. Add to `_contains_desugar_target` (expr.yo:1790).
3. The 5 strip_mut_marker sites (binding.yo:181,188; initialization_assignment.yo:1029; assignment.yo:1363; destructuring_assignment.yo:317,320; match.yo:1200-1201) → `is_mut_binding(&tok,&name)`; delete strip_pattern_mut_markers + the two clone holders (initialization_assignment.yo:1027, assignment.yo:1362). Malformed `mut(x.f)`/`mut(1)` stay in tree → read-only `reject_malformed_mut_marker` (from utils.yo:2437-2439) before reject_old_mode_spelling, byte-identical span/message. Parameters `mut(x) : T` not stripped (types/function.yo:1618/1685 still fire).
Unaffected: yo fix --migrate mut-bindings (raw parse), formatter (token stream), LSP (_decl_name_tok), macro/derive splices (run desugar_if_calls); quote bodies stay raw.
Tests: parser.test.yo _d42-style desugar assertions + is_mut_binding; negatives (mut(x.f), fn param, quote, closure); tests/mut_bindings.test.yo end-to-end (:124, :209, :159, :192) + a module-level `(thread_local(mut(g)) : i32) = 0` write case; `git grep 'list(idx) = name' src` empty; cli goldens for fix --migrate mut-bindings unchanged.

ADDITIONAL FINDING: 4 more binder-copy writes that break under B8:
- thread_local strips (assignment.yo:1395, initialization_assignment.yo:1170) → lower thread_local(name) in the same desugar branch and register it;
- 3 evaluator-driven rewrites codegen reads (calls/function.yo:1211 prop_args, exprs/property_access.yo:1898 deref insertion, values/dyn.yo:1549 dyn boxing) → #1692's side-table shape.
All must land on develop before B8's src flip (B8 branch still carries `list(idx) = name`, utils.yo:2441).
Docs: decision 47 "As built" (VALUES_BY_DEFAULT.md:9609) "stripped in place" → "stripped at desugar"; move the question doc per taxonomy.
