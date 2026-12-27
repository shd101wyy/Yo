# Evaluator performance: audit and plan

> **Amended 2026-12-27 ([`COMPILE_TIME`](COMPILE_TIME.md), which orders this plan's items under the maintainer's goal
> `COMPILE_TIME.goal`):** §0's shares were measured again there (§2.2): EP1 and EP2 took their rows from 25.8% and 8.1%
> to 1.5% and 1.8%, and `check src/main.yo` is 3,968 G instructions. §7's "a serialized prelude" stays rejected in that
> form. EP13, the warm process, gives way to a process image, the evaluated heap written once and mapped (its §5).

> **Trued 2026-12-22 (backlog cleanup, against `origin/develop` `3a4b8df9ab`):** More has landed than the status said, and the status sentence is corrected below. #2551 landed EP1 (a) to (c), EP2, part of EP3 (the no-clone prefilter and the bucket map; (c) quiet matching and (d) the yes/no memo are not built) and EP6's move-only row. #2550 landed EP7 (a) and (b); #2548 landed EP14. Not built: EP1 (d), EP4, EP5, the other nine rows of EP6, EP7 (c), EP8 to EP13, EP15 to EP18. EP15 (c) (encode once, the cache key before the walk) lost its premise when the solver left the product at PROOF_KERNEL K0 (v0.2.92). v0.2.92 was published without §6's row for it (EP4 step 1, EP5, the rest of EP6, EP11 (a), EP3 (d), EP15 (b)); what it carries for `check` is outside this plan (#2633: a callee's clauses are evaluated once per body and not at every call, which undoes v0.2.91's slowdown on a large project). §0 and §1 are measured before #2551; the ratchet today is 3,847,299,853,488 instructions and 2,264,847,443 allocation calls (`scripts/bootstrap/memory-ratchet.tsv`). The open memory levers are listed in the 2026-12-22 notes of [`EVALUATOR_MEMORY_REDUCTION`](EVALUATOR_MEMORY_REDUCTION.md) and [`CODEGEN_MEMORY_REDUCTION`](CODEGEN_MEMORY_REDUCTION.md); EP18 is their new census.

**Status: ADOPTED 2026-12-17: D1 to D5 as recommended (§5; rows `EVALUATOR_PERFORMANCE.D1` to `.D5` in [`DECISIONS.tsv`](../DECISIONS.tsv)). EP14 and EP7 (a) and (b) land in v0.2.91 (§4, "As built"); EP7 (c) waits for the allocation lane; EP1 (a) to (c), EP2, part of EP3 and one row of EP6 landed with them (#2551; the note above).** Written at the maintainer's request for an audit of every way to make the evaluator faster (type checking, CTFE, trait resolution, the verifier's front end), measured on `yo check`. It sits above the v0.2.91 allocation lane (`v0291/perf2`, 17 local commits, −59% allocation calls) and takes that lane's head as its baseline. Companion plans: [`EVALUATOR_MEMORY_REDUCTION`](EVALUATOR_MEMORY_REDUCTION.md) (RSS; paused), [`PARALLEL_COMPILATION`](PARALLEL_COMPILATION.md) (cores), [`DEFAULT_ON_VERIFICATION`](DEFAULT_ON_VERIFICATION.md) D16 (the verification overhead G3).

> **Placed 2026-12-22 ([`VERDICTS-128`](../verdicts/VERDICTS-128-the-0-3-x-series.md)):** there is no release "after 0.3" other than 0.3.x. [`ROADMAP`](../ROADMAP.md) places what is left of §6: the open v0.2.92 and v0.2.93 rows first, the "0.3.x" row as the release "Fast check", and EP13 with the agent loop after it.

Candidates are named EP1 to EP18. Five decisions are the maintainer's (§5). The first three PRs, and a fourth for the verifier, are specified in §6.

## 0. The answer

1. **The evaluator's time is not spent checking types. It is spent in lookups that scan a list, and in walks over whole types that are repeated for every comparison.** `check src/main.yo` evaluates 3.9 million expression nodes and spends about 1.9 million instructions on each. Half of the CPU time is in six places that a table would answer:

   | Where | CPU, `check src/main.yo` | Allocation calls, same run | CPU, a 12-line program | What it is |
   | --- | ---: | ---: | ---: | --- |
   | The CTFE memo lookup (`_ctfe_args_equal`) | 25.8% | 3.5% | 0.2% | A linear scan of every cached instantiation of a type constructor, about 55 comparisons per call. Each comparison walks both argument types to the leaves twice. |
   | `_impl_type_captures_sig` | 8.1% | 19.6% | 11.3% | A signature string of a callee's type captures, built on every generic call, read only when the callee is already on the specialization stack. |
   | Generic-impl matching (`try_match_generic_impl`) | 8.0% | 17.0% | 9.9% | `T <: Trait` tries every generic impl of the trait in turn: clone the entry, build an environment, unify, and build a diagnostic for each failure. |
   | Move-only and needs-drop questions | 4.9% | 13.5% | 4.0% | `nominal_declares_move_only` is asked 52 million times; outside its front cache it renders a `type_key` to look up its memo. |
   | Frame name-index builds | 4.2% | 3.9% | 14.8% | Every called function gets a flattened copy of its defining scope and a fresh hash index of its names; the two caches that hold them clear themselves wholesale (at 512 and 2,048 entries). About 3% and 9% of CPU on a clean binary: two thirds of this row is hashing, which the profiled binary inflates (§1). |
   | Module body summaries | 3.6% | 3.6% | 3.2% | `_summarize_module_bodies`, once per module. |

   The first three are three PRs (§6): 35 to 40% of the CPU time of `check src/main.yo` and about 35% of its allocation calls.

2. **Allocation calls rank the work differently from time.** The CTFE memo lookup is a quarter of the run's time and 3.5% of its allocation calls, because the lane already made it allocate little; `_impl_type_captures_sig` is 8% of the time and 19.6% of the calls. A lane that steers by allocation calls reaches the second and not the first: its 17 commits removed 59.2% of the allocation calls and 11.7% of the instructions (8,445.7 G to 7,458.5 G). The work metric needs an instruction count beside it (EP7).

3. **After those, the cost is the representation.** Types are compared and keyed by rendered strings, names are `String`s hashed with SipHash a byte at a time, and every generic call re-evaluates a clone of the callee's body. That is what is left: specialization 23.3% of CPU, the allocator 13.9%, hashing about 0.6 T instructions, type rendering and interning 10%. These need interned type ids (EP9), symbols (EP10), a cheaper internal hasher (EP8) and a decision about what `check` re-evaluates (EP11).

4. **For a user, `yo check` of a small file is the prelude plus std's bodies.** A 12-line program that imports `String`, `ArrayList`, `HashMap` and `fmt` costs 53.5 G instructions, 3.9 times the empty program. 73% of that is loading the four std modules and their imports, and 64.5% of the run is inside a function-body check; the program's own 12 lines are not measurable. Checking std's bodies on demand (EP12) is the largest lever on the latency a user feels, and it is a decision about what `check` checks, not an optimization.

5. **Verification's 1.887× is one quadratic loop, not the verifier.** The profile that D16 of the verification plan left for later (E8) shows a default-mode `check ./src` spending 36% of its time draining verify tasks (1,380 s in the first drain, after 1,860 s of evaluation), and 99% of a drain is `register_recursion_cliques` (`src/verifier/vc.yo:238`): a reachability search that scans the whole list of call edges, cloning each edge's name, for every node it visits from every function. Walking the bodies, encoding and solving took 3.3 s of the 1,380. The evaluator's own share of verification is about 10% of the evaluation time. An adjacency map and one strongly-connected-components pass is a single PR (EP14) and should take G3 from 1.887× to an estimated 1.1× to 1.15×.

6. **What not to build:** a query engine, a threaded evaluator, a serialized prelude, arenas, or probabilistic keys (§7).

## 1. Fact base

**Tree.** `f94925a585`, the head of `v0291/perf2`: develop `2849db18a` (#2521) plus the lane's 17 commits. A frozen detached worktree of it is the input of every measurement.

**Binaries.** All three are the stage-2 C of a tree, compiled with `clang -O2` against glibc (`scripts/bootstrap/libc_mimalloc`), the work ratchet's recipe. The lane built them; this study built none.

| Name | Tree | Use |
| --- | --- | --- |
| `c17` | `f94925a585` | Clean. Instruction counts, allocation counts, callgrind totals. |
| `s2` | `f94925a585`, emitted with `YO_DEBUG_FN_ORIGIN=1` | Symbolized (a function-id map resolves 6,474 of its symbols). It also carries entry counters in the 12 functions of `std/hash.yo`, which stop clang from inlining them. Used for every profile. |
| `base` | `2849db18a` | The develop baseline. |

**The counters in `s2` inflate hashing.** On the empty program `s2` runs 16.21 G instructions against `c17`'s 13.61 G, and all of the difference is inside `std/hash.yo`: 3.84 G there in `s2`, so about 1.24 G in a clean binary. Every hashing number below says which binary it comes from. Shares of everything else are about 1.07 times larger on a clean binary than the `s2` shares printed here.

**Instruments.**

| Instrument | What it gives | Note |
| --- | --- | --- |
| `tools/pe` (`perf_event_open`, `instructions:u`, inherited) | Exact user instruction counts of a whole run | The PMU works on this WSL2 box; `perf` itself is not installed. |
| `tools/cpu_sample.so` (an `LD_PRELOAD`: a per-thread CPU-time timer, `backtrace()` in the handler) | Whole-stack CPU samples: 172,330 for `check src/main.yo`, one per 10 ms | Stacks are 127 frames deep at the median, 501 at most, none truncated. `tools/prof.py` and `tools/cats.py` turn them into self, first-`src/`-frame, inclusive and caller tables. |
| `valgrind --tool=callgrind` | Instruction counts by function for the empty program | 13.81 G against `pe`'s 13.61 G. |
| `alloc_count.so`, `alloc_sample.so` (the lane's) | Allocation calls, and 269,785 allocation stacks of the lane's head (one per 10,007 calls, 94 frames deep) | Re-read here with the inclusive tables; a category far out on the stack undercounts. |
| Function-entry counts (`~/Workspace/Yo-wt/v90-ratchet-logs`, v0.2.90 tip) | How often each function is entered | Taken before the lane; used only for call counts the lane did not change. |
| `YO_SPEC_REPORT=1` | Cloned nodes, node evaluations | Its "specializations" line counts call sites, not minted bodies. |

**The box.** 32 threads, 94 GB, WSL2, load average 12 to 14 throughout. Seconds are not comparable between runs (the empty check took 3.3 s to 6.4 s of user time on one binary); instruction counts, allocation counts and sample shares are.

## 2. The cost model

### 2.1 `check src/main.yo`

| | develop `2849db18a` | lane head `f94925a585` |
| --- | ---: | ---: |
| Allocation calls | 6,618,119,671 | 2,699,732,706 |
| Bytes allocated (cumulative) | 614.9 GB | 236.8 GB |
| Instructions (user) | 8,445.7 G | 7,458.5 G |
| Peak RSS (glibc, `time`'s maximum resident set, E7) | 2,683,040 KB | 2,690,608 KB |
| Expression nodes evaluated | | 3,923,476 (3,648,991 distinct) |
| AST nodes cloned with fresh ids | | 2,665,057 |

The lane removed 59.2% of the allocation calls and 11.7% of the instructions, and left the peak where it was.

Per evaluated node that is 1.9 million instructions and 688 allocation calls. Entry counts from v0.2.90 give the multiplicities behind it:

| Per evaluated expression node | Count |
| --- | ---: |
| Hash computations (`h1_hash`) | 404 |
| Visits of `_static_origin_marks` | 615 |
| Visits of `_collect_some_types_into` | 405 |
| Lookups of a nominal type's shell (`resolve_enum_shell`) | 1,145 |
| `_compat_impl` entries | 12.6 |
| `snapshot_env` calls | 3.2 |
| Diagnostics built (`_diagnostic_of_token`) | 1.05 |

A check that reports nothing builds 4.1 million diagnostics.

**By leaf (where the program counter is; `s2`, 172,330 samples).**

| Leaf | Share |
| --- | ---: |
| `src/types` own code (the type walks) | 23.4% |
| `src/evaluator` own code | 14.5% |
| glibc `malloc`/`free` | 13.9% |
| SipHash-1-3 (`std/hash.yo`); about 3.2% on a clean binary | 9.5% |
| `HashMap`/`HashSet` probe code | 8.1% |
| `src/env.yo`, `src/value.yo` own code | 7.8% |
| `memcmp` (string equality) | 6.7% |
| `memcpy`/`memmove` | 4.0% |
| `Rc` counts and drop glue | 3.7% |
| `ArrayList` | 3.6% |
| Everything else | 4.8% |

One function is 10.0% of the run by itself: `_id_already_visited_type` (`src/types/utils.yo:3154`), the visited check of the two type walks. It scans a list of handles and compares each one's id string, so a walk over a type that reaches n nominal types costs n² string compares.

**By subsystem (inclusive: a sample counts for every category on its stack, so rows overlap).**

| Subsystem | Share | Evidence |
| --- | ---: | --- |
| Function bodies being checked (`_trial_eval_fn_body` on the stack) | 79.4% | The rest is module-level code, impl registration and loading. |
| CTFE calls (`evaluate_comptime_fn_call`) | 25.1% | |
| The CTFE memo's comparison (`_ctfe_args_equal`), from those calls and from `canonicalize_instantiation_via_ctfe_memo` | 25.8% | 6.0 M comparisons for 110 K CTFE calls. |
| Specialization (`create_specialized_function_inline`) | 23.3% | Nested up to six deep; 10.2% of samples are two or more deep. |
| The static-origin-marks walk | 18.2% | 16.3% from the CTFE memo, 1.5% from its canonicalizer, 0.5% from the method-lookup key. |
| The collect-some-types walk | 11.4% | 7.3% from the CTFE memo's `_has_abstract_some`. |
| Trait resolution (`type_implements_trait`) | 9.4% | 8.0% in `try_match_generic_impl`; 6.7% reaches it from `_find_matching_generic_impl`. |
| Method lookup | 9.2% | |
| Closure capture handles | 9.1% | 5.8% from `_impl_type_captures_sig`. |
| `_impl_type_captures_sig` | 8.1% | 152 K calls, about 0.9 ms each. |
| Environment name lookup | 5.6% | 4.2% is building frame name indexes. |
| Environment snapshot, clone, merge | 5.5% | `merge_and_check_envs` 2.0% self. |
| Synthesizer (unification) | 5.4% | |
| `nominal_declares_move_only`, `type_needs_drop` | 4.9% | 52 M calls. |
| Mutation summaries and effects | 4.8% | 3.2% is `_summarize_module_bodies`. |
| `type_key` rendering | 4.4% | Its largest callers are `value_to_signature_string` (for `_impl_type_captures_sig`) and the move-only memo. |
| Overload candidate trials | 3.9% | |
| Memory-safety and borrow checks | 3.9% | |
| Substitution | 3.7% | |
| `type_to_string` rendering | 2.8% | |
| Type interning (render a key, look it up) | 2.8% | 1.1% from `try_match_generic_impl`. |
| Operand type probes (`_try_eval_operand_type`) | 2.8% | |
| Type compatibility | 2.1% | |
| Diagnostics built and discarded | 1.7% | 1.3% from failed impl-candidate unifications. |
| Lexing and parsing | 0.9% | |

**Who hashes (17.6% of samples on `s2`: SipHash plus probing).** `resolve_enum_shell` 3.4%, `_frame_index_for` 1.7%, `module-loader.yo::_canonical` 1.7%, `_intern_key_into` 1.3%, `get_func_type` 1.2%, `lookup_type_ctor_value` 0.8%, `expr_info_table_get` 0.7%. The run computes 1.35 G hashes over 65.2 G bytes: 0.92 G are string keys averaging 70 bytes, 0.41 G are integer keys.

**Who allocates (2.70 G calls; the lane's sample).** `_tts` 15.5%, `format_param_with_mode` 5.9%, `_ctor_arg_is_invariant` 5.4%, `create_specialized_function_inline` 3.3%, `_type_key_at` 2.5%, `_collect_some_types_into` 2.1%. Read inclusively (a call counts for every function on its stack): `type_key` rendering 23.6%, `type_to_string` rendering 22.8%, `_impl_type_captures_sig` 19.6%, `try_match_generic_impl` 17.0%, the move-only and needs-drop questions 13.5%, the synthesizer 11.5%, memory-safety and borrow checks 9.7%, the invariant-origin walks 6.7%, frame index builds 3.9%, module body summaries 3.6%, the CTFE memo lookup 3.5%.

### 2.2 The floor: an empty `main`

`check` of a two-line program: 13.61 G instructions, 12.84 M allocation calls, 152 MB (glibc; develop's base is 15.53 G and 16.76 M). 96% of it is evaluating `std/prelude.yo`.

| Part (callgrind, inclusive, `s2`) | Share |
| --- | ---: |
| Evaluating the prelude | 95.9% |
| of which `impl` blocks (`evaluate_module_value`) | 84.6% |
| of which function bodies (`_trial_eval_fn_body`) | 39.8% |
| of which closure bodies inside them | 16.8% |
| Name lookup (`get_variables_from_env`) | 23.8% |
| of which building frame name indexes | 22.7% (about 15% on a clean binary) |
| `derive` | 14.1% |
| CTFE calls | 12.9% |
| `try_match_generic_impl` | 11.7% |
| Diagnostics built and discarded (`_diagnostic_of_token`) | 7.6% |
| `find_methods_from_generic_impls` | 7.0% |
| `display_module_path` (it asks for the working directory on every call) | 3.2% |
| Lexing and parsing | 3.8% |
| `_scan_import_literals` | 1.8% |
| Indexing std's exports (`_index_std_exports`: about 180 file reads for the E0401 import hint), on every check | 1.0% |

The empty check hashes 97 MB of key bytes in 4.8 M hash computations. It builds 12,358 diagnostics that nobody prints, at about 100 thousand instructions each (a quarter of that is `_source_line_of_token` finding the line), and 2,780 capture environments.

### 2.3 A small program

`tmp/hello.yo`: 12 lines, four std imports. 53.5 G instructions, 50.0 M allocation calls, 208 MB.

| Part (6,965 samples, `s2`) | Share |
| --- | ---: |
| The prelude | 24.1% |
| The four std modules and their imports (`_load_module_at_abs`) | 73.1% |
| Function bodies being checked | 64.5% |
| Specialization | 28.5% |
| Environment name lookup | 17.1% (frame index builds 14.8%; about 9% on a clean binary) |
| Trait resolution | 12.9% |
| Closure capture handles | 12.5% |
| `_impl_type_captures_sig` | 11.3% |
| Method lookup | 10.2% |
| The allocator (leaf) | 18.7% |

Other inputs, for scale (instructions): `std/collections/array-list.yo` 28.2 G, `std/collections/hash-map.yo` 39.8 G, `src/token.yo` 65.6 G, `src/lexer.yo` 126.3 G.

### 2.4 Verification

G3 (`scripts/verify-overhead-g3.sh --scope src`, 2026-12-16) put the default mode at 1.887 times the unverified `check ./src` in instructions (7,058.2 G to 13,316.9 G) and 1.470 times its peak RSS (2,811 MB to 4,132 MB), the same cold, warm and after an edit, with five functions that have obligations. Its judgment was "the cost is the verify-mode evaluation and walk of every function", and it took no profile. E8 took one: the same recipe on the lane's head, CPU-sampled on `s2`.

`check <dir>` evaluates one entry file at a time, in path order, and after each it drains the verify tasks that file's modules registered (`_run_contract_verification`, `src/cli.yo:908`, into `verify_and_strip_tasks`, `src/verifier/driver.yo:1392`). The first entry, `src/build-runner.yo`, reaches the evaluator and the type modules; the fifth, `src/cli.yo`, reaches the rest of the compiler; the other 263 entries find everything loaded. The run took 4,177 s of user time (418,794 samples) and peaked at 4,366 MB:

| Phase | CPU time | What the samples show |
| --- | ---: | --- |
| Evaluation behind `build-runner.yo` | 1,862 s | The first 1,080 s were profiled whole: no frame of `src/verifier`. Against the unverified profile they add contracts 8.0% (`_prepare_callsite_contracts` 7.7%, nearly all of it `_contract_instance` 7.4%) and raise `index-trait.yo` from 1.1% to 3.0%. Recognizing a verify target (`_is_verify_target`, `resolve_verify_mode`, `register_verify_task`) is 0.3%. |
| **Its drain** | **1,380 s** | See the next table. Two obligations proved at its end. |
| Evaluation behind the next four entries, through `cli.yo` | about 790 s | The 500 s that were sampled look like the first phase. |
| `cli.yo`'s drain | 137 s | The same shape; 1.6 s in the walk. One obligation proved, one refuted (the open `_fold_scmp` issue, which is why the run exits 1, as G3's does). |
| A third drain and the remaining entries | about 20 s | |

The drains are 36% of the run. The sampler lost two stretches of the evaluation phases (§8); both drains above are sampled whole.

Inside the 1,380 s drain (138,159 samples):

| Where | Samples | Share of the drain |
| --- | ---: | ---: |
| `register_recursion_cliques` (inlined into `verify_and_strip_tasks`; its frames are `ArrayList` reads, `memmove`, `malloc`, `free`, `memcmp`, and in its second pass `HashMap` probes) | about 136,700 | 99% |
| `_walk_window`: the VC walk of every task, encoding, the cache and the solver | 331 | 0.2% |
| `_scan_call_edges`: collecting the edges | 100 | 0.1% |

The function builds two parallel lists of call edges, `from` and `to`, one pair of `String`s for every call expression in every task body, not deduplicated. Then, for each task, it runs a depth-first search in which every node popped from the stack scans the whole edge list and clones each edge's `from` string to compare it (`from.get(ei).cloned()`): one `malloc`, one `memmove`, one `memcmp` and one `free` per edge, per visited node, per task. A second pass asks, for every pair of tasks, whether each reaches the other, with up to five string clones and four hash probes a pair. Its comment calls the input "the small task graph", which it was when a verify target was one annotated module; with every module of `src/` a target the graph is the compiler's call graph, about 8,000 functions.

So the 0.887 of extra work is, in order: the clique prepass (about 1,500 s of this run, about 85% of the time verification adds to it), call-site contract instances (about 7% of evaluation time), the unchecked-index twin (about 2%). The walk, the encoder and the solver together are under 5 s. The run's seconds cannot be divided by another run's to re-derive the factor (§8); the shares within it agree with G3's 1.887×: 36% in the drains plus a tenth of the evaluation is 43% of the run, a factor of 1.75 in time. The 1.47× RSS was not attributed; the prepass keeps one `HashMap(String, bool)` of reachable names per task until it returns, which is the first thing to measure (EP14).

### 2.5 Memory

Peak RSS of `check src/main.yo` is 2,700 MB on glibc at the lane's head. The memory plan stopped at 970 MB on 2026-09-29 and the values-by-default campaign took it to 1.7 GB; nobody has taken a holder census since. Three facts from this study bear on it:

- 2,665,057 AST nodes are cloned with fresh ids during the run. The memory plan's Phase 4 Design 1 (specializations share the body, parked on `mem/phase4-spec-keys`) was sized against 1.43 M cloned nodes; the population has nearly doubled.
- Allocation is churn, not growth: 236.8 GB are allocated to hold 2.7 GB.
- `YO_SPEC_REPORT=1` alone adds 1.0 GB (3,709 MB against 2,700 MB), so no memory number may be taken with it on.

## 3. The ten questions

### Q1. Representation: strings and keys, or interned ids

Types are `Rc(TypeValueNode)` with `String` ids. There are four notions of identity, each computed by its own code:

| Identity | Function | Form |
| --- | --- | --- |
| Interning | `type_intern_key` (`src/types/intern.yo:693`) | A full-content string rendered for the whole subtree, at every level `substitute` rebuilds. Only `substitute` interns (one call site). |
| C type identity | `type_key` (`src/types/type-key.yo:1011`) | A string. It is stateful: it registers struct and enum signatures and bumps the type-key epoch when it does. 166 call sites. |
| Instantiation identity | `_ctfe_args_equal` (`src/evaluator/calls/comptime-fn.yo:305`) | A pairwise predicate (ids, eras, shells, static-origin bits). No key exists, so the memo scans. |
| Compatibility | `_compat_impl` (`src/types/compatibility.yo:334`) | Structural, with a per-call visited list of rendered pair keys. No pointer-equality fast path. |

`type_to_string` has 652 call sites, some of them keys. Counts at v0.2.90: `type_key` 5.0 M calls (121 M node renders), `type_to_string` 34 M (145 M node renders), `type_intern_key` 4.1 M, `_compat_impl` 49.5 M, `_synthesize_types_impl` 23.3 M.

The lane's answer is an "identity front cache" per query: a list of handles sorted by address, binary-searched, with an insert that shifts the tail, cleared wholesale at 16,384 entries or when the type-key epoch moves. There are eight of them (`g_tk_fast`, `g_tk_cacheable_*`, `g_lacks_copy_fast`, `g_move_only_fast`, `g_fmg_fast*`, `g_invariant_names_*`, `g_type_sig_fast`). They exist because a type has no id to key a table on.

**Would interned ids remove the cost?** They would remove rendering for keys (`type_key` 4.4%, interning 2.8%, part of `type_to_string` 2.8%), the string hashing behind them, and they are what makes every per-type fact (EP9) a table read. They would not remove the three largest items of §0, which are scans and need an index whatever the key is. So: targeted indexes first (EP1 to EP6), ids second (EP9), and the ids are staged so that no step touches the thousands of `match(ty, Rc(.Struct(...)))` sites.

The memory plan's Phase 5a found retention-point interning a null result and named the obstacle: a type variable's resolution cell mutated after construction. That obstacle is gone. `SomeT.resolution` has been an immutable value since TYPE_SYSTEM_SOUNDNESS Phase 3.7 (`src/types/definitions.yo:540`); the two cells left are `SomeTBounds` and `TraitTBody`, and both are identified by the cell, which is what interning by pointer needs.

### Q2. Hashing

`SipHasher13.write` (`std/hash.yo:132`) feeds one byte at a time through `_push_byte`: a checked multiply, a checked shift and a checked add per byte, and a round every eighth byte. The lane's `hashbench` measures 1.0 to 1.2 ns per byte; a block version in plain Yo that produces the same values measures 0.64 to 0.68 ns per byte at 64 bytes and up. `h1_hash` (`std/collections/hash-map.yo:79`) reduces with `%`, a division per hash, on a capacity that `_bucket_count` keeps a power of two.

In `check src/main.yo` (clean estimate from the unit counts: 65.2 G bytes, 13.6 G rounds, 1.35 G hashes): about 0.6 T instructions in `std/hash.yo`, about 8% of the run's instructions, but about 3% of its time, because the hash loop runs at several instructions per cycle and the evaluator around it does not.

- **HashDoS is not a concern for the compiler's own tables.** Their keys are ids the compiler minted and names from source the user is compiling on their own machine. `HashMap.new()` already uses the fixed key (0, 0), because the fixpoint gate needs deterministic iteration order, so the compiler has no flooding resistance today and nothing is given up.
- **The checked arithmetic is a small part of the cost.** `_round` already uses `wrapping_add` and shifts by constants. The per-byte loop is the cost: it assembles each word from eight calls. Wrapping operations are the definition of every hash function in question, so using them is legitimate; `wrapping_add`, `wrapping_mul` and `wrapping_shl` exist.
- Recommendation in two parts. EP5 (no decision): make `write` absorb eight bytes per step, with identical output. EP8 (a decision): give the compiler's internal tables a multiply-rotate hasher. The gain of EP8 is instructions more than seconds; it matters most after EP10 turns string keys into integers.

### Q3. Memoization and invalidation

Two epochs exist. `g_trait_impl_epoch` moves on every impl registration. `g_type_key_epoch` moves on shell finalization and on `type_key`'s own registrations, so reading a key can clear every identity cache.

| Pure query | Memo today | Calls |
| --- | --- | ---: |
| `type_implements_trait` | none | 3.3 M |
| `find_matching_generic_impl`, `try_match_generic_impl` | none | 0.6 M, 6.0 M |
| CTFE memo equality (`_ctfe_args_equal`) | it is the memo; linear | 6.0 M |
| `static_origin_marks_text` | none | 12.6 M |
| `get_all_some_types` | none | 25.6 M |
| `type_carries_origin` | none (a global flag gates it) | 6.8 M |
| `are_types_compatible*` | none, no pointer fast path | 24.2 M |
| `synthesize_types` | none | 5.5 M |
| `nominal_declares_move_only` | `type_key` string, front cache | 51.9 M |
| Method lookup through generic impls | string key, front cache; a miss scans every bucket and entry | 7.4 M |
| Specialization cache | linear list per `func_id`, bucket cloned per lookup | 159 K lookups |
| `invariant_origin_names` | front cache on the call path, none on the return path | |

**Scheme.** Targeted tables, three rules:

1. A fact that depends only on the type's structure and on shell resolution is cached per handle and invalidated by a **shell epoch** of its own, moved only by `register_enum_final`, `register_struct_final` and `register_shell_subst_final`. It must not share `g_type_key_epoch`, which `type_key` moves.
2. `T <: Trait` for a type that mentions no type variable is **monotone in positive impls**: registering one can turn a no into a yes, never a yes into a no. A yes is kept until an impl is unregistered (the LSP purge, `_undo_generic_impl_registration`) or a negative impl is registered. A no is kept until `g_trait_impl_epoch` moves, because a blanket impl makes one trait's answer depend on another's. If impl visibility is consulted on this path, the key carries the current module, as the method-lookup key does.
3. Every memo ships with a `YO_DEBUG_*_MEMO_CHECK=1` knob that recomputes on every hit and aborts on a difference, as `YO_DEBUG_TYPE_KEY_MEMO_CHECK` does. The gate for a memo PR is that knob over `check src/main.yo`, plus byte-identical stage-2 C.

**A query engine (salsa-style) is not worth it.** The evaluator is an effectful interpreter over 601 module-level globals, 333 of them hash tables; a query needs a pure function of declared inputs, and declaring them is the work. The pure queries are the dozen in the table. Memoize those.

### Q4. Trial evaluations

| Evaluate, then discard | Share of CPU | Count |
| --- | ---: | ---: |
| Impl candidates unified and rejected (`try_match_generic_impl`) | 8.0% | 6.0 M tries for 0.6 M questions: 9.3 per question |
| Overload candidate trials (`_trial_call_overload_candidate`) | 3.9% | |
| Operand type probes (`_try_eval_operand_type`: save move states, evaluate, restore) | 2.8% | |
| Static-impl candidate trials (`_sai_*`) | 1.2% | |
| Diagnostics built for results nobody prints | 1.7% (7.6% of the floor) | 4.1 M |

The definition-time body "trial" is not waste for a concrete function: it is the check (errors are fatal, `src/evaluator/calls/function-type.yo:2048`). For a generic function it runs once on a fresh-id clone and a clean result is remembered (`g_deferred_trial_clean`).

What to do: index impl candidates by the head of the receiver pattern so that one or two are tried instead of nine (EP3); make unification report failure as a value with no diagnostic when the caller only wants yes or no (EP3); build a diagnostic's text when it is printed (the lane has started: `_classify_message` no longer allocates per pattern, but `_diagnostic_of_token` still runs `_classify_message` and `_source_line_of_token` for every error value).

### Q5. Generic specialization

Specialization is 23.3% of the CPU time, and it nests. 2,665,057 AST nodes are cloned with fresh ids for it (trial clones included) against 3.65 M distinct nodes evaluated in total.

The cache (`_find_specialization_cache`, `src/evaluator/calls/helper.yo:2872`) is a linear list of buckets by `func_id`; a lookup clones the matching bucket and compares each entry's compile-time arguments with `eval_value_eq` and its runtime parameter types with `are_types_compatible_exact`. Identical specializations are found, so bodies are not re-checked for an identical key; the cost is that finding them is a scan, and that the key is fine-grained: a closure argument's identity, the receiver and the resolved return type all enter it, so one generic body is evaluated once per distinct closure passed to it.

Sharing across modules: yes. The caches are global, because per-module caches once minted two `ArrayList(u8)` types (`src/evaluator/calls/comptime-fn.yo:71`).

The lever is not the cache. Since GENERIC_CONTRACT_MODEL (GCM-3, v0.2.87) a generic body is checked against its bounds at its definition, and an instantiation can add an error only through a `duck(T)` binder or a compile-time value (an array length, a literal's range, `comptime_assert`). For every other generic function `check` learns nothing from re-evaluating the body at each instantiation except facts codegen needs. EP11 proposes that `check` stops doing it. It is a decision (§5, D3).

### Q6. The prelude and std

**What the cache caches.** `g_cached_prelude_env` (`src/module-manager.yo:131`) is the evaluated prelude environment, in memory, for one process. Every process parses and evaluates `std/prelude.yo` again. Every module of the process clones it (`mm_fresh_module_env`, an O(prelude) copy that also gets a fresh name index). Nothing evaluated is ever written to disk; the only disk caches are the package store, build stamps, the verifier's verdicts, the `yo context` index and the cc plan.

**A serialized snapshot is not practical.** It would hold the environment graph, every `FuncVal` with its AST body and captures, the `TypeValue` graph, and about thirty registries that impl and trait registration fill (`type-trait-methods.yo`, `impl.yo`, `function-value.yo`, the `g_func_*` tables, `g_type_intern`, the specialization caches), plus four id counters whose values are baked into ids throughout. Nothing in the compiler serializes any of it.

**What works instead.** A process that already holds the evaluated prelude: `YO_TEST_FORK` does this for tests, `check --watch` and the LSP do it for edits. And doing less: the floor's own breakdown says about 15% of it is name-index builds, 7.6% is discarded diagnostics, 3.2% is `display_module_path` asking for the working directory, and 1.0% is indexing std's exports for a hint that only an E0401 prints. EP4 and EP6 take about a quarter of the floor without any snapshot.

**Lazy checking.** Today laziness is about order, never coverage: every pending definition of a module is evaluated by the module's end (`src/evaluator/values/anonymous-module.yo:927`), every `::` body of an imported module is checked on import whether or not anything calls it, and a body error in an imported module fails the importer. Provided trait members are re-materialized per concrete impl (clone the default, evaluate it with `Self` bound), which is 0.8% of the floor and 0.1% of `check src/main.yo`: it is not where the tuple impls' cost is, and the lane's measurement agrees (the where-bound rendering is).

Skipping unused std bodies loses no diagnostic that belongs to the user: std is checked in full by its own gate (`yo check ./std`), and a generic std body is checked against its bounds at its definition. What it needs is a rule for which facts a body provides to its callers and a way to force the body when one is asked for. That is EP12, and a decision (D4).

### Q7. Memory

See §2.5. The drivers named by the last census (the `ExprInfo` table, environments, the specialization population, `TypeValue` lists) are the same objects this study finds churning. Arenas were studied and rejected for the retained set (`archive/ARENA_ALLOCATOR_FEASIBILITY.md`); for scratch they would help only where a phase's allocations die together, and the largest scratch producers found here (the walks' visited lists, the key strings, the candidate environments of impl matching, `get_variables_from_env`'s result lists) are better removed than pooled. After EP1 to EP6 the allocator's 13.9% should be re-measured before anything is designed for it.

### Q8. The verifier's front end

§2.4 has the profile. The answers to the questions as asked:

- **Where the 1.887× goes.** Not into VC generation, encoding or solving: `_walk_window` is 3.3 s of a 1,380 s drain. It goes into `register_recursion_cliques`, a prepass that is quadratic or worse in the number of tasks and that allocates a string for every edge it looks at. The evaluator's share is `_contract_instance`, which re-evaluates fresh-id clones of a contracted callee's clauses at every call site (7.4% of evaluation time, results kept in `g_callsite_contracts` for the life of the process), and the `IndexUnchecked` twin recorded for every subscript (`_record_index_unchecked_twin`, `src/evaluator/calls/index-trait.yo:1953`), which only erasure consumes and `check` never erases.
- **Is the solver the cost?** No. One fresh `z3 -smt2 <file>` per obligation is a few milliseconds each and the whole compiler has five functions with obligations. A persistent solver process buys nothing at this population.
- **Does the cache help?** It cannot help the measured cost. Its key is the sha256 of the canonical query text, so everything in front of the solver has run before the lookup: warm and cold are both 1.887×. A key taken before the walk (a hash of the task's body and of the contracts it reads) would skip 3.3 s.
- **Incrementality.** The plan's S4-3 walk-skip and "a cheaper walk" are aimed at the same 3.3 s. They are not the lever.

D16 scheduled this work for after 0.3 on the assumption that the cost was structural. It is one function (EP14), and two small evaluator items (EP15).

### Q9. Parallelism

[`PARALLEL_COMPILATION`](PARALLEL_COMPILATION.md) §2 stands: 601 module-level globals now (576 then), non-atomic `Rc` on every tree, demand-driven order-sensitive evaluation, and gates that compare emitted bytes. A threaded evaluator stays where that plan put it: P5, research, after the single-thread work. Two things changed since it was written:

- Its P4 step 2, forked checking of many files, is still unbuilt and is now the cheapest multi-core win for `check <dir>`: evaluate the prelude and the shared import closure once, then fork one child per entry file, as `YO_TEST_FORK` does for tests. It needs no thread safety. It does nothing for `check src/main.yo`, which is one entry.
- The single-thread work in this plan is worth more than P5's ceiling. P5 cites rustc's parallel front end at up to 50% less wall time on 8 threads after years; §6's first three PRs are 35 to 40% on one.

P5's first step, one `CompilerSession` object in place of the globals, is the prerequisite for threads, for a clean reset between watch rounds, and for any per-session memo ownership. It is worth doing for the second and third reason alone, after 0.3.

### Q10. Incremental `check --watch`

`check --watch` (`src/check-watch.yo`) stays in one process and polls `mtime:size`. Per round it diffs definitions by parsing (`mm_definitions_changed`), tries per-definition revalidation (`mm_revalidate_plan`, `mm_revalidate_apply`), and otherwise invalidates the module and its reverse import closure (`mm_invalidate_document`), purging about 18 owner-keyed registries. The prelude and every untouched module are reused. An edit to std or the prelude ends the watch with "restart".

Cost model: a round costs the edited module's reverse closure, not the program. For a leaf module that is seconds; for a module everything imports (`src/expr.yo`) it is nearly a full check. The LSP is cruder: it re-evaluates the open document from scratch on every analysis and never calls the per-definition path.

Every per-module cost this plan removes is paid again on each round, so EP1 to EP6 speed the watch loop as they speed the cold check. The watch-specific item is small: the LSP should use `mm_revalidate_*` (EP17).

## 4. Candidates

Gains are shares of CPU samples of `check src/main.yo` on `s2` unless a row says otherwise; "hello" is §2.3's program and "floor" is §2.2's. A share is an upper bound on the gain: what replaces the code costs something. Allocation gains are from the inclusive read of the lane's sample. Releases: v0.2.91 to v0.2.93 are before the 0.3 freeze (v0.2.94).

### Local: indexes and memos (no decision needed)

**EP1. The CTFE memo lookup stops walking types.**
- *Idea.* (a) Cache `static_origin_marks_text` and `_has_abstract_some` per handle. (b) Return true at once for two handles that are one object, after the shell test. (c) Find the bucket of a `func_id` in a map. (d) Then key each bucket by the head of its first type argument, so a lookup compares the entries that can match.
- *Evidence.* 25.8% of CPU under `_ctfe_args_equal`; 6.0 M comparisons for 110 K CTFE calls; `static_origin_marks_differ` runs first in the function (`comptime-fn.yo:323`) and renders both sides to the leaves; the walk's visited check is quadratic (10.0% of the run in `_id_already_visited_type`).
- *Gain.* 20 to 25% of CPU; at most 3.5% of allocation calls. Nothing on hello (its buckets are small).
- *Risk.* Low for (a) to (c): pure functions of the handle and of shell resolution. (d) changes which entries are compared, not the predicate, and is safe only if the head key is coarser than the predicate; it can wait.
- *Size.* One PR. v0.2.91.

**EP2. `_impl_type_captures_sig` is built when something reads it.**
- *Idea.* The signature distinguishes two instantiations of one generic-impl method on the specialization stack. Build it only when the callee's `func_id` is on that stack; otherwise both guards are false whatever it says.
- *Evidence.* 8.1% of CPU, 11.3% on hello; 152 K calls at about 0.9 ms; each walks every capture of the callee (a module-level function captures its module's scope) and renders a signature per type capture (13.4 M `value_to_signature_string` calls, 88 per call).
- *Gain.* 7 to 8% of CPU; about 10% on hello; 19.6% of allocation calls (about 530 M).
- *Risk.* Low. *Size.* One small PR in `calls/helper.yo`. v0.2.91.

**EP3. Generic-impl matching tries the candidates that can match, quietly, once.**
- *Idea.* (a) Index each trait's bucket by the head constructor of the receiver pattern, with one list for patterns whose head is a type variable. (b) Do not clone the `GenericImplEntry` to try it. (c) Unify without building a diagnostic when the caller wants only success or failure. (d) Remember the answer for a type with no unresolved variable, by Q3's rule 2.
- *Evidence.* 8.0% of CPU in `try_match_generic_impl` (9.9% on hello, 11.7% of the floor); 9.3 candidates tried per question; 1.3% of CPU building diagnostics for the failures; `find_matching_generic_impl` (`values/impl.yo:2453`) finds its bucket by a linear scan of the trait keys and clones each entry.
- *Gain.* 6 to 8% of CPU; about 10% on hello and on the floor; up to 17% of allocation calls (about 460 M), in proportion to the candidates no longer tried.
- *Risk.* Low for (a) to (c). Medium for (d): visibility and `where` evidence must be in the key or excluded; ship it behind the memo-check knob.
- *Size.* One PR for (a) to (c), one for (d). v0.2.91 and v0.2.92.

**EP4. Scopes are shared, not flattened.**
- *Idea.* A called function's environment is built by `capture_env_for` (`src/env.yo:3660`): it copies every variable its definition could see into one fresh frame, and the first lookup in that frame hashes every name into a fresh index. The copies are kept in a table cleared wholesale at 512 entries (`src/env.yo:3705`), the indexes in one cleared at 2,048 (`src/env.yo:1528`). Step 1: stop the thrash (evict one entry, not all; size the tables to the program). Step 2: a capture environment is a list of views, each a shared frame and a visible length, and a frame's name index belongs to the frame, so no copy and no second index exist.
- *Evidence.* Frame index builds are 4.2% of CPU, 14.8% on hello and 22.7% of the floor on `s2` (about 3%, 9% and 15% clean); `capture_env_for` runs 1.42 M times (2,780 in the empty program); `clone_env` gives each of the 416 modules a copy of the prelude frame with a new index.
- *Gain.* Step 1: unknown until measured, at most the shares above. Step 2: those shares, and part of the 9.1% in capture handles.
- *Risk.* Step 1 low. Step 2 medium: `Frame` is read through a dozen accessors and by codegen. An earlier attempt to put a `HashMap` field on `Frame` hit an exponential walk in `_patch_self_shell` (`issues/fixed/patch-self-shell-exponential-walk.md`); re-test that before choosing the field over the side table.
- *Size.* Step 1 one PR (v0.2.92). Step 2 two or three (0.3.x).

**EP5. SipHash absorbs words.**
- *Idea.* `SipHasher13.write` takes eight bytes per step when no tail is pending, and `write_u32`/`write_u16` shift into the tail without a loop. `h1_hash` masks instead of dividing. Output is bit-identical, so map iteration order and the fixpoint do not move.
- *Evidence.* Q2. The division is one per hash, 1.35 G of them.
- *Gain.* About 0.23 T instructions of `check src/main.yo` (3.5 of the 4.1 instructions per byte) and 1.35 G divisions, 1 to 2% of its time; the same for every Yo program that uses a `HashMap`.
- *Risk.* Low; `tests/hash.test.yo` has the reference vectors. The seed compiles std, so the new `write` must use only what the seed's compiler accepts.
- *Size.* One PR in `std/`. v0.2.92.

**EP6. The remaining local items (for the allocation lane).** Each is a memo or an in-place read of the kind the lane already ships.

| Item | Share of CPU | Fix |
| --- | ---: | --- |
| `nominal_declares_move_only`, `type_needs_drop` | 4.9%; 13.5% of allocation calls | The memo key is a `type_key` string, and the handle cache in front of it is cleared whenever `type_key` registers a signature and never holds a type that mentions a variable. Key by handle under the shell epoch of PR 1. |
| `_summarize_module_bodies` | 3.2% | Profile it; 416 calls cost 55 s of this run. |
| `_id_already_visited_type` | 10.0% self (mostly inside EP1) | Compare handles by address before ids; use a set past a few entries. Applies to every `ArrayList` visited list in `src/types/utils.yo`. |
| `resolve_enum_shell`, `resolve_struct_shell` | 3.4% in hashing alone; 8.8 G calls | Skip the table lookup for a type that is not a shell (a flag in the node or a per-handle bit). |
| `module-loader.yo::_canonical` | 1.7% | 166 M calls hash a path string each; canonicalize once per token source. |
| `_diagnostic_of_token` | 1.7%; 7.6% of the floor | Classify and read the source line when the diagnostic is printed. |
| `display_module_path` | 3.2% of the floor | It calls `current_dir()` per call (`src/utils.yo:1424`); read it once. |
| `_index_std_exports` | 1.0% of the floor | Build the index when an E0401 is about to be printed (`src/cli.yo:640`). |
| `merge_and_check_envs`, `save_move_states` | 2.0%, 0.8% self | Profile after EP1 to EP3. |
| `record_import_edge` | 26.6 M calls, 1.0% of allocations | Record an edge once per importer and module. |

**EP7. The metric and the tools.**
- *Idea.* (a) A second ratchet column: user instructions of `check src/main.yo` where a PMU exists (this box), and callgrind `Ir` of the empty program and of a fixed small program in CI (deterministic, two to eight minutes). (b) Check `tools/cpu_sample.c`, `tools/pe.c`, `prof.py` and `cats.py` into `scripts/bootstrap/`. (c) A `YO_EVAL_STATS=1` report of the counts this study had to infer: CTFE lookups and comparisons, specializations minted against call sites, impl candidates tried, name indexes built, diagnostics built, nodes evaluated by kind (source, trial clone, specialization clone).
- *Evidence.* §0 item 2; `YO_SPEC_REPORT`'s "specializations" counts call sites.
- *Size.* One PR. v0.2.91, before EP1 lands, so that EP1 is measured by it.
- *As built (v0.2.91, 2026-12-18), (a) and (b).* `scripts/bootstrap/eval_work_ratchet.sh` counts both numbers in the same `check src/main.yo` runs. The allocation calls stay the exact gate everywhere. The instructions come from `insn_count.c`, this study's `tools/pe`, and are gated against `check_src_main_instructions_u` in `memory-ratchet.tsv`, ±2% both ways, on the median of the runs. Where no PMU is visible, the instruction leg prints `SKIP` and the allocation count decides alone. The baseline is 7,047,209,098,754 instructions at integ/v0291 `4674428bd1`: after the allocation lane's 17 commits, before EP1 to EP3. Three runs spread by 617,297 instructions (9 × 10⁻⁸); the checkout's path moves the count more, about 0.02% to 0.03% per character. In CI, `eval_insn_report.sh` reports callgrind `Ir` of `check` on `scripts/bootstrap/eval-work/empty.yo` and `small.yo` (the §2.2 and §2.3 programs) in the `memory-ratchet` job's `rss` leg, about 11 to 17 minutes on this box, and never gates. Two runs agreed to the instruction: 16,578,990,055 and 59,880,131,897 on the same binary. The tools are in `scripts/bootstrap/`: `cpu_sample.c`, `prof.py`, `cats.py`, and `cgmap.py` for callgrind outputs. The recipe is in `.github/instructions/debugging.instructions.md`. (c), the `YO_EVAL_STATS=1` counters, waits until the allocation lane stops changing the evaluator files it touches.

### Representation (a decision each, or a multi-PR migration)

**EP8. An internal hasher for the compiler's tables.** See D1.
- *Idea.* `HashMap(K, V)` with a hasher parameter does not exist; the compiler gets its own `FastMap`/`FastSet` aliases over a multiply-rotate hasher (FxHash's shape: one multiply and one rotate per word, a final avalanche), used for id-keyed and name-keyed internal tables.
- *Gain.* After EP5, about another 0.3 T instructions (the rounds), and it makes integer keys cheap enough for EP10 to pay.
- *Risk.* Iteration order of every converted table changes once, so emitted C changes once; the fixpoint still holds because the hasher is deterministic. Low.
- *Release.* 0.3.x, with EP10.

**EP9. Type facts, then type ids.**
- *Step A (v0.2.92 or v0.2.93), no representation change.* One table, node address to a facts record that holds the handle: static-origin marks, whether it mentions an unresolved variable, whether it carries an origin, its some-types, its invariant names, needs-drop and move-only, `type_key`, the display string. Each fact is filled on first use and stamped with the epoch it depends on (Q3 rule 1). It replaces the eight front caches and their wholesale clears.
- *Step B (0.3.x).* Intern at construction with shallow keys: the variant, its scalar fields and its children's ids, instead of a rendered subtree. The construction sites (86 at the memory plan's count) go through the `mk_*` factories; a `SomeT` is its own identity. `type_intern_key` goes away, and `substitute` stops re-rendering a subtree at each level.
- *Step C (0.3.x).* Equality of interned handles is pointer equality; `_compat_impl`, the synthesizer's `checked` list and the memo keys of EP1 and EP3 use it.
- *Gain.* A: the 2 to 3% of CPU the walks keep after EP1, and no more cliff at 16,384 handles. B and C: `type_key` 4.4%, interning 2.8%, part of `type_to_string` 2.8%, compatibility 2.1%, and a share of hashing and allocation (`_tts` and `_type_key_at` are 18% of allocation calls).
- *Risk.* A low. B medium to high: the 2026-07-02 wrong merge is the precedent. The shallow key must be at least as fine as `type_intern_key`; the gate is byte-identical C and the era-split tests.
- *Not needed for 0.3.* Nothing here changes the language.

**EP10. Symbols.** `Symbol :: newtype(u32)` and one intern table (the memory plan's Phase 5b). Order by measured hashing: nominal type ids and function ids (the `resolve_*_shell`, `get_func_type`, `lookup_type_ctor_value` tables), module paths, then variable names. Each step is mechanical and broad; each keeps C byte-identical. 0.3.x. It turns 0.92 G string hashes into integer hashes and most of the 6.7% in `memcmp` into integer compares.

**EP11. Specialization.** See D3.
- *(a) No decision.* The specialization cache and the CTFE cache find their bucket through a map by `func_id`, and compare without cloning the bucket. v0.2.92.
- *(b) Decision D3.* In `check`, a call to a generic function whose body is checked against its bounds, with no `duck` binder and no compile-time value parameter, is typed from the signature; the body is not re-evaluated for the instantiation. `compile` evaluates it when codegen collects the function.
- *(c)* The memory plan's Phase 4 Design 1 (a specialization evaluates the original body under a specialization key, with no clone) for the bodies that are still evaluated.
- *Gain.* (a) 1 to 2%. (b) up to the 23.3% that specialization takes, and the larger part of the 2.67 M cloned nodes in RSS. (c) memory only.
- *Risk.* (b) high: every fact a caller reads from a callee's evaluated body must be found and either derived from the signature or forced. Start with a census (EP7's counters): how many specializations are of functions that qualify, and which body-derived facts their callers read.
- *Release.* (a) v0.2.92. (b) a census in v0.2.93, the change in 0.3.x. (c) with the memory plan.

**EP12. Lazy bodies outside the checked set.** See D4.
- *Idea.* `yo check <paths>` checks every body in the files it was given and their project. A body in std or in a dependency is evaluated when a fact from it is needed (an opaque return's hidden type, an effect or mutation summary, a contract to prove at a call) and not otherwise. `yo check ./std` and a dependency's own check are unchanged.
- *Evidence.* §2.3: 73% of a small program's check is loading the std modules it imports, and 64.5% of the run is inside a body check (the prelude's bodies included).
- *Gain.* A small program's `check` from about 53 G instructions toward the floor plus std's signatures and impl registration, an estimated 20 to 25 G (2 to 2.5 times faster). Little for `check src/main.yo`, where std is a few percent of the bodies.
- *Risk.* Medium to high. It is the same inventory as EP11(b), body-derived facts, so the two share their first PR.
- *Release.* 0.3.x.

**EP13. A warm process.** `yo check` asks a resident process that holds the evaluated prelude (and, with EP12, std's signatures), forked per request as `YO_TEST_FORK` forks per test. Removes the floor (13.6 G instructions, about 1.6 s) from every invocation after the first. Post-0.3; the agent loop is the user. A serialized snapshot is rejected (§7).

### The verifier

**EP14. The recursion-clique prepass in linear time.**

- *Idea.* `register_recursion_cliques` numbers the task fids (`HashMap(String, usize)`), keeps an edge only when its callee is a task (a function that is not a task has no outgoing edge in this graph, so it can be on no cycle), stores the edges as one deduplicated `ArrayList(usize)` of callees per task, and finds the strongly connected components with an iterative Tarjan pass. Components with more than one member are the cliques. They are stored as today: each once, members in task order, cliques in the order of their first member, so every report and obligation is byte-identical.
- *Evidence.* §2.4: 99% of both drains, about 1,500 s of a 4,177 s run, about 85% of what verification adds.
- *Gain.* The drain from 1,380 s to seconds. G3 from 1.887× to an estimated 1.1× to 1.15× (what is left is EP15). The RSS factor is to be measured in the same PR: the per-task reach sets go away.
- *Risk.* Low. One function, about 100 lines, no change of result. `tests/internal/verifier-mutual.test.yo` and the fixtures `tests/spec/fixtures/valid/mutual-recursion.yo` and `negative/mutual-recursion-false.yo` cover the cliques, and `scripts/verify-overhead-g3.sh --scope src --no-gate --keep-going` is the before and after.
- *Release.* v0.2.91, before S6a makes every module a verify target. See D2.
- *As built (v0.2.91, 2026-12-18).* As the idea says, in `register_recursion_cliques` and `_scan_call_edges`: the edges are deduplicated per task and counting-sorted into one adjacency array, and the Tarjan pass keeps its own frame stack. `YO_DEBUG_RECURSION_CLIQUES=1` prints each batch's cliques; the dumps of the binaries with and without EP14 are identical on all 280 files of `tests/spec`, on `check ./std` and on the verified copy of `src/` (91 lines; its first batch is 6,176 tasks and 66 cliques, one of 55 members), and the `yo verify --format json` reports differ only in `elapsed_ms`. G3 on `check ./src` (`scripts/verify-overhead-g3.sh --scope src --no-gate --keep-going`, two stage-1 binaries of the same tree on one copy, instructions:u from a `perf_event_open` counter):

  | Run | Without EP14 | With EP14 |
  | --- | ---: | ---: |
  | unverified | 6,982.8 G, 2,854 MB | 6,988.1 G, 2,857 MB |
  | edit (the gate's run) | 13,535.4 G, 4,182 MB | 7,723.8 G, 4,198 MB |
  | work factor | 1.938× | **1.105×** |
  | RSS factor | 1.465× | 1.469× |

  The work factor lands at the bottom of the estimate; what is left is EP15. The RSS factor did not move, so the per-task reach sets were not it: the extra 1.34 GB is still unattributed, and a holder census of the verified run is the next step (EP18's tools).

**EP15. Verification's share of evaluation.**

- (a) *Contract instances per callee, not per call site.* `_contract_instance` (`src/evaluator/builtins/contracts.yo:4055`) clones and re-evaluates a callee's `requires` and `ensures` at each call site so that the VC walk can read them with the site's arguments bound. Evaluate the clauses once per callee specialization and let the walk substitute the arguments in the term it already builds. 7.4% of a verified check's evaluation time. Medium risk: it moves a substitution from the evaluator to `vc.yo`. v0.2.93 or 0.3.x.
- (b) *No `IndexUnchecked` twin where nothing erases.* Record it only when the command can drop a proved bounds check (`compile` with erasure). About 2% of a verified check. Low risk. v0.2.92.
- (c) *Encode once on a miss* (today a miss encodes twice), and *key the cache before the walk*. Seconds at today's population. Do them when a tree has thousands of obligations, not before.

### Cores, watch, memory

**EP16. Forked `check <dir>`** ([`PARALLEL_COMPILATION`](PARALLEL_COMPILATION.md) P4 step 2). Warm one process with the prelude and the first file's closure, fork per remaining entry, replay output in file order. Linux and macOS. 0.3.x. A threaded evaluator stays P5.

**EP17. The LSP revalidates per definition.** It already has `mm_revalidate_plan` and `mm_revalidate_apply` from `check --watch` and does not call them. 0.3.x.

**EP18. A new holder census at 2.7 GB.** The memory plan's tools (`holder_census_t.py`) on the lane's head, then re-rank its §8.3. Expect the cloned-node population (2.67 M) on top. v0.2.93, after EP1 to EP3 have removed the churn that hides in a peak.

## 5. Decisions for the maintainer

**D1. A second hasher for the compiler's internal tables (EP8).** Recommendation: **yes, inside the compiler only**, after EP5 and with EP10. std's `HashMap` keeps SipHash-1-3 with the fixed default key: it is the documented, Rust-shaped default, and `with_keys` is the flooding defence. The compiler's tables are not attacker-facing and are already unkeyed. Expect 0.3 T instructions, not seconds. Do not expose a hasher type parameter on `HashMap` for this; that is an std API question with its own cost in specializations.

**D2. The verification overhead is fixed now, not after 0.3 (EP14; reopens the timing in D16 of [`DEFAULT_ON_VERIFICATION`](DEFAULT_ON_VERIFICATION.md)).** Recommendation: **yes, in v0.2.91, ahead of S6a.** D16 let S6a ship without G3 and put the optimization after 0.3 because no profile existed and the cost looked structural. The profile says one prepass function is nearly all of it, and S6a turns that function loose on every user's whole program: the compiler's own tree, about 8,000 functions, pays 23 minutes in one drain. The fix needs no design. After it, re-run G3; if it lands near 1.1×, the 1.25× bound can be a gate again, which is the maintainer's call.

**D3. `check` does not re-evaluate a bounds-checked generic body per instantiation (EP11b).** Recommendation: **adopt the direction, gate it on a census.** The contract model already says an instantiation of such a function cannot add a type error. The rule would be: `check` and `compile` report the same diagnostics, and `check` may skip an evaluation only when no diagnostic and no caller-visible fact can come from it. The census (v0.2.93) answers how many specializations qualify and which facts callers read; if fewer than half qualify, drop it.

**D4. Bodies in std and in dependencies are checked on demand (EP12).** Recommendation: **yes for std, and decide dependencies separately.** std ships with the compiler and is checked by its own gate; re-checking its bodies in every user's `check` finds nothing. For a dependency from `yo.toml` the honest options are "check its bodies when it is installed, and stamp it" or "always check"; the first is what a package ecosystem wants, and it can wait until there is one.

**D5. An instruction count beside the allocation ratchet (EP7).** Recommendation: **yes.** The allocation count stays (it is deterministic everywhere); the instruction count is a gate on this box and a report in CI (callgrind on two small inputs). Without it, the next regression of the CTFE-memo kind passes the gate.

## 6. Roadmap

| Release | Items |
| --- | --- |
| v0.2.91 | EP7 (the metric and tools), EP1, EP2, EP3 (a) to (c), EP14 |
| v0.2.92 | EP4 step 1, EP5, EP6 items, EP11 (a), EP3 (d), EP15 (b) |
| v0.2.93 | EP9 step A, the EP11/EP12 census, EP18 |
| v0.2.94 (freeze) | Nothing new; the ratchets hold |
| 0.3.x | EP4 step 2, EP8, EP9 steps B and C, EP10, EP11 (b), EP12, EP15 (a), EP16, EP17 |
| After 0.3 | EP13, the `CompilerSession` object (P5 step 1) |

Nothing in v0.2.91 to v0.2.93 changes the language, std's API, or emitted C beyond what the fixpoint gate compares.

### PR 1: the CTFE memo lookup (EP1)

**Files.** `src/evaluator/calls/comptime-fn.yo`, `src/types/utils.yo`, `src/types/type-key.yo` (the identity-slot helpers), `src/types/string.yo` or `creators.yo` (the epoch).

1. Add a shell epoch: a counter beside `g_type_key_epoch`, moved by `register_enum_final`, `register_struct_final` and `register_shell_subst_final` (`src/types/creators.yo:889`, `:1052`, `:1139`) and by nothing else. `type_key` moves `g_type_key_epoch` when it registers a struct or enum signature (`src/types/type-key.yo:88`, `:117`, `:504`, `:510`), so a memo keyed on that epoch is cleared by reading keys.
2. One table of per-handle facts: a `HashMap(usize, TypeShapeFacts)` keyed by the node's address, each record holding the handle (so the address cannot be reused), the static-origin marks and the abstract-some bit, each filled on first use. It is cleared when the shell epoch moves and never for its size: the lane's sorted-list form clears at 16,384 entries, and the CTFE memo may hold more argument types than that. EP9 step A grows this table; it is not a ninth front cache.
3. `static_origin_marks_text(ty)` (`src/types/utils.yo:1615`) and `_has_abstract_some(ty)` (`comptime-fn.yo:148`) read the table, for every handle: both walks read only structure, `SomeT.resolution` (immutable) and shell resolution. `static_origin_marks_differ` returns false at once when the two handles are one object.
4. `_ctfe_args_equal` (`comptime-fn.yo:305`): after the `_either_substituted_shell` branch, return true when `aty` and `bty` are one object. Every branch below it is reflexive.
5. `_cfc_bucket_index` (`comptime-fn.yo:89`): a `HashMap(String, usize)` from `func_id` to bucket index, kept beside the list.
6. `_id_already_visited_type` (`src/types/utils.yo:3154`): test the address first (`__yo_ptr_eq`), then the id. The walks still run once per handle and epoch.
7. A knob `YO_DEBUG_CTFE_MEMO_CHECK=1`: every table hit is recomputed and a difference aborts with both values, as `YO_DEBUG_TYPE_KEY_MEMO_CHECK` does.

Not in this PR: keying buckets by head (EP1 (d)). Measure first; with steps 2 to 4 a comparison is a few id tests and two table reads.

**Gate.** `check ./src` and `check ./std`; `YO_DEBUG_CTFE_MEMO_CHECK=1` over `check src/main.yo` with no abort; stage-2 C byte-identical to the base's for the same tree (the lane's `e-base-vs-head` recipe); the language tests that name the memo (`grep -l -i 'ctfe\|memo' tests/*.test.yo`), `tests/internal/` files that import `calls/comptime-fn`, capped at eight.

**Expected.** User instructions of `check src/main.yo` down 20% or more; CPU samples under `_ctfe_args_equal` from 25.8% to under 2%; allocation calls down 2 to 3%.

- *As built (v0.2.91, 2026-12-20, lane `v0291/cells-u0`, partial).* Steps (a) to (c) landed in #2551; (d), the head-keyed buckets, is not implemented. The lookup stops walking an entry's remembered type-argument facts until the structure agrees (`_cfc_entry_matches`, `src/evaluator/calls/comptime-fn.yo`): outside `YO_DEBUG_CTFE_MEMO_CHECK` two type values are compared once with an all-false `CtfePre`, so a rejected candidate costs no `static_origin_marks_text`/`_has_abstract_some` walk, and an entry the structure lets through is refreshed and compared with the real facts as before; on a miss the given facts are walked just before the temporary entry is stored. Measured in `~/Workspace/Yo-wt/v91-cells-u0` on the branch tree (43-character path, `scripts/bootstrap/eval_work_ratchet.sh`, `REPEAT=1`, stage-2 libc): `check src/main.yo` 3,851,106,726,615 instructions:u against the lane's own pre-change A-leg 4,267,687,383,741 in the same directory (−9.76%); the coordinator's same-directory run of the change on the U0 tree read 3,863,823,607,211 against the base's 4,291,446,072,890 (−9.965%; the first form read −10.059%). Allocation calls on the branch tree 2,084,806,196 against the A-leg's 2,090,242,248 (−0.26%). The END-SCAN of `_id_already_visited_type` (step 6 without the address test) was tried and withdrawn: it measured +0.497% on `check src/types/utils.yo` and +0.907% on `check src/main.yo` in the same directory (hits sit at the front of the visited list), was reverted, and its two pinning tests stay.

### PR 2: `_impl_type_captures_sig` on demand (EP2)

**File.** `src/evaluator/calls/helper.yo`.

1. Add `_spec_stack_names_fid(ctx, fid) -> bool`: true when `ctx.currently_specializing_function` or any entry of the specializing stack has `original_func_id == fid`. It reads ids only.
2. At `helper.yo:10166` (`try_to_call_function_with_arguments`): compute `callee_bindings_sig` only when `_spec_stack_names_fid(ctx, &callee_fid_g)`; otherwise `is_recursive_spec` is false and `_find_mutual_specializing_info` returns `.None` without it.
3. At `helper.yo:4287`: the same test before `_specialization_in_progress`.
4. At `helper.yo:4740` (the push) the signature is still built: once per minted specialization, not per call.
5. If step 4 still shows in the profile, cache the signature per `(func_id, env_key)`; a `FuncVal`'s captures do not change after it is built.

**Gate.** As PR 1 without the knob; plus the tests of the bug the signature fixed (`Eq(ArrayList(ArrayList(i32)))`: `grep -l 'ArrayList(ArrayList' tests/*.test.yo`) and `tests/internal/` files that import `calls/helper`, capped at eight.

**Expected.** CPU samples under `_impl_type_captures_sig` from 8.1% to under 0.5%; about 10% of a small program's check; allocation calls down about 19% (about 530 M).

### PR 3: generic-impl matching (EP3 (a) to (c))

**Files.** `src/evaluator/values/impl.yo`, `src/evaluator/trait-checking.yo`, `src/evaluator/types/synthesizer.yo`.

1. **Bucket lookup.** `g_impl_registry_keys` gets a `HashMap(String, usize)` beside it; `find_matching_generic_impl` (`impl.yo:2453`), `_find_methods_from_generic_impls_scan` (`impl.yo:4057`) and `register_generic_impl` (`impl.yo:525`) use it.
2. **A head for each entry.** At registration compute the head of `receiver_type_pattern`: for a struct or enum its declaration identity (`constructor_func_id` when set, else the id with the self-shell suffix stripped; `enum_decl_identity` for enums), for a primitive its tag and width, for a pointer, slice, array, tuple, reference, function or `Dyn` its variant tag, and "any" for a type variable, a type application, an empty identity (the synthesized `Option`), or anything else. Store it in a list parallel to the bucket.
3. **Filter.** Before `try_match_generic_impl`, compute the same head for the concrete type (after `resolve_enum_shell` and `resolve_struct_shell`, and through a resolved `SomeT`). Try an entry only when its head is "any", the concrete head is "any", or the two are equal. The filter sees the type as `try_match_generic_impl` does (whatever it peels before unifying, the filter peels). It must never skip an entry `try_match_generic_impl` would accept; when in doubt the head is "any".
4. **No clone.** Read the entry in place for the filter; clone only the entries that are tried.
5. **Quiet unification.** `SynthesizeOptions` gets a `quiet` flag: on failure return an error value that carries no rendered message and builds no `Diagnostic`. `try_match_generic_impl` sets it on the unifications whose error it discards (`impl.yo:1871` on).
6. A knob `YO_DEBUG_IMPL_HEAD_CHECK=1`: run the unfiltered scan as well and abort if it finds a match the filter skipped.

Not in this PR: the yes/no memo (EP3 (d)).

**Gate.** As PR 1, with `YO_DEBUG_IMPL_HEAD_CHECK=1` over `check src/main.yo` and `check ./std`; `tests/internal/type-trait-methods.test.yo` and the trait tests (`tests/trait*.test.yo`, `tests/generic-impl*.test.yo`); `scripts/cli-diff-test.sh`, because a diagnostic that was built and is now not must not have been one a user sees.

**Expected.** `try_match_generic_impl` calls from 9.3 per question to under 2; CPU samples from 8.0% to under 2%; the empty program down about 8%; allocation calls down 10 to 15%.

### PR 4: the recursion-clique prepass (EP14)

Independent of the three above and smaller than any of them; it can go first.

**File.** `src/verifier/vc.yo`, `register_recursion_cliques` (`:238`) and `_scan_call_edges` (`:171`).

1. Before scanning, build `index : HashMap(String, usize)` from task fid to task position (the first position wins when a fid repeats).
2. `_scan_call_edges` takes the index and a `&mut ArrayList(usize)` for the current task's callees. It pushes a callee's position only when the normalized callee fid is in the index and is not the caller. The two `String` lists go away.
3. Sort and deduplicate each task's callee list.
4. An iterative Tarjan pass over the positions (an explicit stack of position and next-edge cursor, no recursion: the graph is the compiler's call graph). Each component with more than one member is a clique.
5. Store the cliques as today: members sorted by task position, cliques sorted by their first member's position, each member as its fid `String`. `_clique_of` and its callers do not change.

**Gate.** `tests/internal/verifier-mutual.test.yo`; `yo verify` over `tests/spec` per path and `std/collections`, the JSON reports byte-identical before and after; `scripts/verify-overhead-g3.sh --scope src --no-gate --keep-going` before and after, with `PERF` unset on this box (use `tools/pe` for the instruction counts).

**Expected.** The 1,380 s drain becomes seconds. G3's work factor from 1.887× to between 1.1× and 1.15×; report the new RSS factor, which this study did not attribute.

### After the three

EP7 is independent and lands first if a second agent is free. Then, in order:

1. EP6's move-only item (4.9% of CPU, 13.5% of allocation calls), on PR 1's table.
2. EP4 step 1 (the two caches stop clearing wholesale), measured on the empty program and hello.
3. EP5 (SipHash by words, a mask in `h1_hash`).
4. EP11 (a) (specialization buckets found through a map, no bucket clone).
5. EP3 (d) and the rest of EP6.

**Who.** The three PRs touch files the allocation lane is editing (`comptime-fn.yo`, `calls/helper.yo`, `values/impl.yo`), and that lane has the measuring recipe running. PR 1 and PR 2 fit it as its next commits; PR 3 and EP7 suit a second lane.

## 7. What not to do

- **A query engine.** The evaluator's functions are not pure and making them so is the whole cost. A dozen memo tables with stated invalidation do the same work (Q3).
- **A threaded evaluator now.** 601 globals and non-atomic counts. The first three PRs here are worth about what eight threads would be, and they make every later thread cheaper too.
- **A serialized prelude.** Thirty registries, four id counters and a closure graph with AST bodies, for a format that must be invalidated by every compiler change. A warm process (EP13) gives the same result with `fork`.
- **Arenas for scratch.** The scratch found here should not be allocated at all (visited lists, key strings, candidate environments). `archive/ARENA_ALLOCATOR_FEASIBILITY.md` already rejected arenas for the retained set.
- **Probabilistic type keys.** A 64-bit hash as the identity of a type is a wrong merge waiting for a collision; the 2026-07-02 wrong merge came from a key that was too coarse. A hash may select a bucket; equality decides.
- **More front caches.** Eight sorted-list caches that clear at 16,384 entries are a workaround for a missing id. PR 1 starts one table of per-handle facts and EP9 step A moves the eight into it; do not add a ninth list.
- **Atomic `Rc`, or an immortal bit, ahead of a measured need.** `Rc` counts and drop glue are 3.7% of this run.
- **Re-baselining.** When the instruction ratchet lands, its first value is the lane head's. EP1 to EP3 lower it; nothing raises it without a named cause.
- **Optimizing by seconds on this box.** The same binary measured 3.3 s and 6.4 s on the empty program within an hour, and `check src/main.yo` took 1,716 s of user time on the slower binary (E1) and 2,336 s on the faster one an hour later (E7), with twelve heavy jobs beside it.
- **A walk-skip, a pre-walk cache key or a persistent solver for the verification overhead.** They aim at 3.3 s of a 1,380 s drain (§2.4). Fix the prepass (EP14) and measure again before designing anything.
- **Retention-point interning** (measured null twice, memory plan Phase 5a) and **one `TokenSource` per lexing** (rejected, §0.24 there).

## 8. Experiments and artifacts

All under `~/Workspace/Yo-wt/fable-evalperf-logs/`. Nothing was built; the worktree `~/Workspace/Yo-wt/fable-evalperf` (detached at `f94925a585`) holds only the checked source and `tmp/` inputs.

| Id | What | Result |
| --- | --- | --- |
| E1 | CPU-sampled `check src/main.yo` on `s2` | 172,330 samples, 1,716 s user, 2,700 MB. `e1.prof.txt`, `e1.cats.txt` |
| E2 | callgrind of the empty program, `c17` and `s2` | 13.81 G and 16.41 G instructions. `cg.empty.*.out`, `cg.empty.s2.incl.txt` |
| E3 | `pe` instruction counts and allocation counts of small inputs | §2.2, §2.3 |
| E4 | CPU-sampled `tmp/hello.yo` on `s2` | 6,965 samples. `hello.prof.txt`, `hello.cats.txt` |
| E5 | `YO_SPEC_REPORT=1 check src/main.yo` on `c17` | 2,665,057 cloned nodes, 3,923,476 node evaluations. `e5.log` |
| E6 | The lane's allocation sample re-read inclusively | `alloc.prof.txt`, `alloc.cats.txt` |
| E7 | `pe` on `check src/main.yo`, `c17` and `base` | `c17` 7,458,509,263,739 instructions (2,336 s user), `base` 8,445,671,288,046 (2,988 s user): 11.7% fewer for 59.2% fewer allocation calls; peak RSS equal. `e7.status` |
| E8 | CPU-sampled `check <copy>/src` with `pragma(Pragma.VerifyOrAssert)` in every module (G3's recipe), `s2` | 418,794 samples, 4,177 s user, 4,366 MB, exit 1 (one refuted obligation, as in G3). §2.4. `e8p.prof.txt`, `e8p.vcats.txt` (the first 1,080 s), `e8r.prof.txt`, `e8t.prof.txt`, `e8u.prof.txt` (the last 2,220 s in three pieces). The unverified half was not run. |

**Rules that this study adds to the memory plan's §8.2.**

- A binary with entry counters in a hot leaf is not a clean binary: the counters in `std/hash.yo` tripled hashing's apparent cost.
- Function ids hash the absolute path of the checked tree, so a function-id map serves only runs on a tree at the path it was emitted from.
- Share of samples and share of instructions differ by subsystem: SipHash is about 3% of the time and several times that in instructions. State which one a number is.
- `YO_SPEC_REPORT=1` costs 1 GB and a hash-map update per evaluated node; never combine it with a profile or a memory number.
- An `LD_PRELOAD` sampler is inherited by every child the compiler starts (`sh`, `xargs`, `z3`). The first version reopened its output with `O_TRUNC` in each child and lost 15 minutes of E8's evaluation phases. `tools/cpu_sample2.so` removes its own variable from the environment after opening the file.
