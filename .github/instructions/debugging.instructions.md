---
description: "Use when debugging the Yo evaluator, C codegen output, or runtime issues. Covers gdb, debug print functions, and strategies for diagnosing compiler bugs."
---

# Debugging the Yo Compiler

## Probe before you fix

A mechanism that convincingly explains a symptom is wrong about half the time: five sound-looking explanations on this tree were each refuted by one gated print. A print costs one build; a wrong fix survives review and changes nothing.

1. **Probe before you fix.** Print at the predicate you believe decides, on BOTH a failing and a working case, and compare. A trace without a control is not evidence.
2. **When a probe is ambiguous, widen the probe; do not go back to reading.** When several sites could be the one, tag them all in one build (distinct `eprintln` markers) instead of bisecting by inference.
3. **A comment saying "Yo has no X" goes stale as the language grows.** Probe it with a 15-line `tmp/` file (`yo compile … --backend c --emit-c --skip-c-compiler`) before building a workaround on it.
4. **Do not count one signal twice** (two views of the same layer are one confirmation), and **a green exit code can mean "nothing ran"**: `yo compile` exits 0 on a body emitted as an abort stub, and `yo check` never runs codegen.

## Evaluator debugging

- Print helpers: `type_to_string` (`src/types/string.yo`), `ast_expr_to_string` (`src/expr.yo`), `value_to_string` (`src/value.yo`); `are_types_compatible` (`src/types/compatibility.yo`).
- `ExprInfo.value == .None` is a runtime value; `EvalValue.UnknownVal(ty, is_runtime_only)` is a compile-time value whose type is known but whose value is not.
- Use `yo check <path>` for type-error loops (no C is emitted).
- Faster debug-trace builds of the compiler: `yo compile src/main.yo --emit-chunks auto --jobs 16 --optimize 1 -o /tmp/yo-dbg` (host: a stage 1). Gate on a real `yo build --std-path ./std`.

## Swallowed definition-time errors (`YO_DEBUG_SWALLOW=1`)

Function and closure bodies are trial-evaluated at DEFINITION time; a failing trial is swallowed, so the body emits no diagnostic and codegen emits a `// Failed to transpile` abort stub. That is the most common cause of a hollow function. `YO_DEBUG_SWALLOW=1` shows which body failed and why:

| line | emitted by | covers |
| --- | --- | --- |
| `[trial] <pos>` / `[swallow] <err>` | `evaluator/calls/function-type.yo` | named `fn` bodies |
| `[anon-trial] <pos>` / `[anon-swallow] <err>` | `evaluator/values/anonymous-function.yo` | `=>` and `->` bodies, including every `io.async` closure |
| `[mat-default-swallow] <err>` | `evaluator/values/impl.yo` | per-impl materialization of a trait `?=` default |
| `[reeval-swallow] <err>` | `evaluator/calls/helper.yo` | a closure body re-evaluated at a specialization |
| `[kept] site=<s> code=<c> owner=<pos>` | each of the above | why the swallow was NOT re-raised: `dg`/`dgc` (generic fn/closure trial; error recorded against the body, waits for a call), `anon-abstract`/`anon-ct` (type-variable or `comptime(x)` parameters), `fn-fwd` (waits for a forward comptime fn), `reeval-concrete`/`reeval-abstract`, `mat-default` |
| `[ftt-stub] kind=<k> fn=<c name> site=<pos> spec=<b> recorded=<b>` | `codegen/functions/generation.yo` | a body emitted as an abort stub: `superseded` (dead generic original) or `value`/`unit` (live); `spec` = a requested specialization, `recorded` = its generic trial kept an error |

- A `[…swallow]` line belongs to the nearest `[…trial]` line above it. Output is large: `YO_DEBUG_SWALLOW=1 yo compile tmp/fixme.yo --backend c --emit-c --skip-c-compiler --optimize 2 2>swallow.txt; grep -n swallow swallow.txt | tail`.
- A specialization that reaches emission hollow with `spec=true recorded=true` fails the compile with the recorded error, noted at the requesting call. `scripts/soundness/swallow-census.sh` counts `[kept]` lines by site.
- `YO_DEBUG_LAZY=1` traces out-of-order evaluation: `[force] <def>` (`evaluator/context.yo`) per `::` definition or `impl` forced by a lookup miss; `[force-field] <type>.<member>` (`evaluator/values/impl.yo`) per sibling method forced inside its own impl (`plans/reference/LAZY_TOPLEVEL_BINDINGS.md`).

### The reported error is not always the first

After a swallowed trial, a later pass over the now-hollow body can raise a DERIVED error through the real error path (the `.Err` a fallible evaluator function returns since ERRORS_AS_VALUES E-4d), pointed at correct code (`issues/fixed/contracted-ghost-fn-called-from-runtime-reports-a-unify-error.md`). Tells:

- A `[swallow]` whose message is a deliberate rejection, followed by an unrelated error: the rejection is the answer.
- A `[trial]` with no matching post-trial marker (`[flow-post]` for the `function-type.yo` site): something after the trial threw for real; look there.
- `check` reports the rejection and `compile` does not: suspect a sentinel key collision. A failed evaluation returns `make_err_expr()` and callers test "no ExprInfo"; ids start at 1 and `expr_info_table_set` refuses id 0 for that reason. A sentinel must never be a key real data can occupy. To find which handler ate an error, instrument every `throw : (...)` handler at once; `src/` installs none since E-4d, so there the `[swallow]` lines above are the trace.

### Other `YO_DEBUG_*` channels

- `YO_DEBUG_CTFE` / `YO_DEBUG_CTFE2`: CTFE call failures. `YO_DEBUG_DISPATCH`: method dispatch. `YO_DEBUG_BIND=<name>`: type-variable binding.
- `YO_DEBUG_RRE=1`: return-type re-evaluation, `[rre] callee=… hkt=… resolved_ret=…`. On E0613 for a call whose `T` should come from a closure, `hkt=T` means no forall binding reached the re-evaluation.
- `YO_DEBUG_FRESHEN`: per-call freshening of a generic callee's forall binders (`before-ids=` / `after-ids=`). Identical ids mean the freshening fired and changed nothing: `substitute` matches a `SomeT` on (name, frame_level) and the declaration's `forall_types` entry carries a different level.
- `YO_DEBUG_PARAMCHECK`: `[param-check] declared=… final=…`. Only a callee with no `FuncVal` (an `extern`, a builtin) goes through `try_to_call_function_with_arguments` → `check_if_function_parameter_matches_argument`; a Yo callee binds its own parameters in `evaluate_function_call`'s FuncVal arm (`[abstract-spec]`). "The same call with a Yo callee works" says nothing about the extern route. A `final` still naming the callee's binder means the re-evaluation lost a binding (`issues/fixed/a-generic-extern-called-from-a-generic-impl-member-fails-its-trial.md`).
- `YO_DEBUG_BORROW_MASK=1`: `[borrow-all]` lines, for a "Strict borrow: … may mutate" error on a method that only reads. An unresolvable call (an indirect call through a function-pointer field) counts as mutating everything.
- `YO_DEBUG_ASYNC_LAYOUT=1`: per `io.async` block, each closure parameter's declaration sites and each captured local's id, site and whether it got a state-machine field.
- `YO_DEBUG_AWAIT_GRAPH=1`: when the command ends, the evaluator's await graph (`src/evaluator/async/await-analysis.yo`, `plans/reference/ALLOCATION_FREE_ASYNC.md` AFA-1): `yo: await-graph instances=… task_awaits=… static=… (…%) io=… other=… sync_awaits=… … cycles=…`, then `yo: await-graph cycle: <site> <site> …` per cycle (its sites sorted; the cycles and the `=2` lines are sorted too). Each await site counts once; `static` awaits an `io.async` instance, `io` an I/O operation, `other` an erased or unresolved future. `=2` also lists every await site that is not static with its operand type.
- `YO_DEBUG_RECURSION_CLIQUES=1`: per verify batch (`verify_and_strip_tasks`), the mutual-recursion cliques `register_recursion_cliques` (`src/verifier/vc.yo`) stored: `yo: recursion-cliques tasks=N cliques=K`, then `yo: recursion-clique: <fid> <fid> …` per clique in stored order (members in task order, cliques by their first member). Diff it across two binaries to show a change to the prepass kept its result.
- `YO_DEBUG_OPERATOR_LOWERING=1`: per operator call on a primitive operand, `operator: <file>:<row>:<col> <op> builtin __yo_op_*` (lowered to the C operator) or `… impl body` (the resolved impl runs as a call). Only a method whose body is that builtin applied to its parameters, directly or through a forwarding method, takes the C operator (`_operator_call_runs_builtin`, `src/codegen/exprs/generation.yo`).
- `YO_DEBUG_BODY_SUMMARY=1`: `[body-summary] <module> offered=N summarized=M` (see below).
- `YO_CHECK_RECORDS=1`: at every site where the C emitter decides a fact the evaluator also records (`src/lowering-records.yo`), compares the two and aborts on a difference; `=list` prints `[record-differs]`, `[record-exempt]` and `[record-agrees]` lines and goes on (`src/codegen/utils/record-check.yo`). A `drop` that differs is a scheduled drop the emitter left out for no known cause: a likely leak.
- `YO_DEBUG_CAPTURE=1`: the closure-capture pipeline (below).
- `YO_DEBUG_SELF_PATTERN_CHECK=1`: at a generic impl's receiver match (`fmg_spec_ty`, `src/evaluator/values/impl.yo`), substitutes the receiver pattern without the `Self` binding and prints `[self-pattern-mismatch] pattern=… receiver=… keys_equal=… exact=…/… got_key=… recv_key=…` when its `type_key` or exact compatibility (both ways) differs from the receiver's. Zero lines over `check ./src` and `check ./std` is the invariant that one instance has one key however it was presented (`plans/reference/TYPE_IDENTITY.md`, "Recursive types").
- `YO_AUDIT_VARIABLE_TY=1` (a check, no build; the seed carries it): `[variable-ty] mode mismatch: <pos> <name> stored <slot type>` where a reference binding's stored mode is not the mode `variable_is_mut_borrow` gives it (`exprs/identifer-and-operator.yo`). Run it on a failing file and on a working twin: the lines that only the failing file prints name the binding whose mode the access checks misread (it confirmed `issues/fixed/2026-11-29-a-capture-list-closure-copies-the-referent-of-a-shared-reference-it-captures-by-value.md` on the seed). `check ./src` and `check ./std` print no line: a loan-less reference binding (a capture-list entry, or `y := unsafe(&p.*);` through a raw pointer) has its mode read from its slot (`issues/fixed/2026-11-29-in-an-allowunsafe-file-a-local-borrow-of-a-place-behind-a-dereference-is-read-as-a-mut-borrow-by-variable-is-mut-borrow.md`).

### The generic-bounds census (`YO_DEBUG_GENERIC_BOUNDS=census`)

The same hooks raise error E0634 in `check`, `compile`, `build`, `test` (its compile children)
and the LSP (GCM-3): a `missing` site whose receiver is one of the trial's own binders (`op`,
`method`, `field`, `smember`, `ctor`, `conv`, `callee`), a member two blanket impls provide, and a
checked type variable passed to a callee's `duck(...)` binder. The `copy` class stays the census's
alone. The error does not stop the trial (`emit_deferred_error`, `src/diagnostics.yo`): every site is
collected, and `mm_eval_entry_exprs` fails the entry with them, std's and a dependency's included.
There is no switch to turn it off; `YO_DEBUG_GBC_TRACE=1` prints one `[gbc-call]` line per generic
call the check reads and one `[gbc-callee]` line per bound it judges there.

Sizes the sweep of `plans/reference/GENERIC_CONTRACT_MODEL.md` (GCM-1c; its counts and its per-class
fidelity are that plan's "The census" measurements): where a generic body uses a type variable that
none of its declared bounds provides. With the knob on, every definition-time trial of a body pushes a
frame (`gbc_push_frame`, `src/evaluator/utils.yo`, section "The generic-bounds census") that records the
signature's type binders with the bounds they declare, and each site the trial reaches where a type
variable is used prints one line:

```text
[gb] class=<op|method|field|smember|ctor|conv|copy|callee> verdict=<bound|missing|duck|indirect> member=<m> recv=<type> bounds=<declared> via=<the bound|-> resolved=<n> direct=<0|1> site=<file:line:col> owner=<file:line:col>
```

- `verdict` is the census's own, not the trial's. `missing`: no declared bound, nor a supertrait of one,
  provides the member (`op`, `method`, `field`, `smember`), or the declared bounds do not entail the
  trait a `copy` (needs `Copy`) or a `callee` (the callee's `where`) requires. `T(...)` (`ctor`) and a
  numeric conversion of a type variable's value (`conv`) are `missing` by rule: no trait provides
  either. `bound`: a bound provides it, named in `via`. `duck`: the binder is in a `duck(...)` clause
  (skipped and counted). `indirect`: a `callee` site whose argument is a type built from a type
  variable; not judged.
- `direct=1`: the receiver IS the type variable, judged against its declared bounds. `direct=0`: a
  type built from one (a method on an `Option(T)` value); whether that needs `T`'s bounds is the
  method's own `where`, so the table counts it apart and judges nothing.
- `resolved` is what the evaluator found at the site. A `bound` line with `resolved=0` is a correctly
  bounded use the trial cannot resolve today.
- `op` is a binary operator with a type variable operand. A unary one (`-x`, `!x`) fails the trial at
  its bare operator callee and prints from that failure, so `resolved` is 0 there by construction; when
  the operand's type is not resolved yet the line names no type variable (`recv=` is empty) and the
  script counts it apart (`untyped`).
- `copy` rides on the copy audit (`YO_AUDIT_COPY_TRAIT`'s hold-and-judge): a store of a variable of a
  type variable's type that a later read needs.
- `callee` judges both a plain call and a call resolved through the method path: the callee's
  where-traits come off its per-function table (`get_func_where_constraints`), which holds a
  `generic(T : Type)` binder's bounds since GCM-2, and its `duck` binders off the SomeTs of its
  registered function type.
- `owner` is the site of the outermost trial on the stack: the signature a `duck` clause goes on.
- With the knob off and the check off (`yo doc`, `yo fix` without `--generic-bounds`) nothing is
  computed, printed or changed: every hook reads one module-level bool.
- `YO=<stage-1> OUT=<dir> bash scripts/soundness/generic-bounds-census.sh [./std ./src ./tests]` runs
  the census (the tests as `check --test-bodies`, 25 files per process) and prints the table: sites by
  class and verdict, the signatures with a missing-bound site (the `duck` candidates) and the files
  with the most. `REPORT_ONLY=1` reprints it from the saved lines.

## Evaluator facts that mislead

- **A struct's `id` does not contain its name**: `struct_decl_<module stem>_<anchor>_r<row>c<col>` (`stable_position_id`, `src/utils.yo`). Recognize a std type by `name` plus the module-stem prefix.
- **Which predicate makes a definition defer** (body checked per call): `should_defer_ft` (`src/evaluator/calls/function-type.yo`), reading `type_contains_some_type_for_codegen_param`, not `get_all_some_types`.
- **`check` gives each module its own ExprInfo table and drops it at module end** (`compile` and `test` share one). A walk over another module's body reads the memo `summarize_function_bodies` (`src/evaluator/effects/mutation-summary.yo`) took at that module's end. A `check`-only E0906 "never evaluated" on code `compile` accepts means a body was not summarized (`YO_DEBUG_BODY_SUMMARY=1`). The table's drop reaches the specialization cache too: a specialization minted by an earlier module and served to a later one has no body stamp there, so its result's resolution is read from the cache entry (`SpecializedFunctionCache.body_result`); `specialized_body_type` (`src/evaluator/calls/helper.yo`) is the read every call-result bridge goes through, and a new bridge takes it too. A verdict that differs between `yo check` and `yo compile` at a call of a generic callee lost a stamp this way (`issues/fixed/2026-12-05-d3-misses-a-dropped-join-future-when-std-async-made-the-same-scoped-handle-instance-first.md`).
- **`Variable.is_module_level` means a RUNTIME global** (`g := …`); a `::` function has it `false`. A module's definitions are `finished_walk_for(module).defs`.
- **A func id does not name one body**: `stable_func_id(module, row, column)` survives a `--watch`/LSP re-evaluation that mints a new body. Key per-function memos by the body's `ExprId` too.
- **Environment frames**: `variable.frame_level` is the defining frame index; a function type's captured env is its definition-site env (minus the parameters frame); an impl's definition env is captured AFTER the generic frame is popped. `_reject_runtime_write_of_comptime_binding` (`src/evaluator/exprs/assignment.yo`) compares `frame_level` against the body's `eval_env` frame count to detect "declared outside this body", so a frame-count mismatch between the two envs gives false positives there.
- **A capture-list entry stored as a pointer field has two kinds**, and a reader of a capture's mode must serve both. A borrow (`{ r : &p }`) records its outer place (`BorrowCaptureOuter`, `borrow_capture_outer`); a reference copy (`{ r }`, `{ c : r }` of a reference binding, R-CAP-1) has none and is marked `is_reference_capture_binding`. Both bind `is_ref`, whose flags alone read as `&mut`; the mode is in the binding's slot type. `variable_is_mut_borrow` (`src/evaluator/utils.yo`) is the one predicate: a receiver's mode, a `match` mode and E0926's text read it. Never derive a reference binding's mode from `is_ref()` / `is_imm_borrow()` yourself.

## Traps in the evaluator and codegen

- **A tree walk over evaluated code must follow `ExprInfo.lowered_to` for lowered calls**: `try`, the clone and cast lowerings, a rewritten assignment, a `match` arm's test and the borrow pin record the nodes codegen emits there (`record_lowering` writes the durable `g_lowerings` table, `lookup_lowering` reads it when a re-evaluation overwrote the node's `ExprInfo`); the call keeps its own head in the AST, and only the recorded lowering shows the branches and carries their deferred dup and drop lists (`issues/fixed/where-constraints-arraylist-96b-leak.md`).
- **A single-expression begin block shares its AST node id with its tail expr**: the epilogue must concat, not replace, the tail's deferred lists; drop emission is idempotent through `FunctionGenerationContext.emitted_deferred_drop_ids`, never list removal.
- **A parameter is bound in three places** (`_build_def_time_body_env`, `_evaluate_funcval_runtime_call`, `check_if_function_parameter_matches_argument`). A `generic(...)` function defers its body to call time, so a new binding site must mirror the def-time binder's `own` flags; a leak reproducing only through a generic callee is this before it is codegen (`issues/fixed/dyn-box-dispose-is-emitted-with-an-empty-body.md`).

## `YO_DEBUG_CAPTURE=1`: the closure-capture channels

stderr only:

- `[cap-fb]` (`exprs/identifer-and-operator.yo`): each FunctionBody-arm capture classification (name, frame found at, ctx frame count, stamped level, inner verdict, env top-frame ids).
- `[cap-track]` (`context.yo`): `track_variable_usage` gate decisions (re-found frame, own-param exclusion, compile-time-only flag).
- `[cap-enr]` (`utils/closure.yo`): enrichment input per name.
- `[cap-reg]` / `[fid-src]` (`function-value.yo`): capture-struct registrations and fid→source-key mints.
- `[fbctx-closure-call]` / `[fbctx-fnty-rp]` / `[fbctx-fnty-flow]` (`calls/closure-type.yo`, `calls/function-type.yo`): which site created a FunctionBody context.

A name `inner=false` in `[cap-fb]` that survives `[cap-track]`, appears in `[cap-enr]` and misses the `[cap-reg]` field list was dropped at capture-struct creation; a name missing from `[cap-track]` was never tracked (classifier); `cto=true` in `[cap-track]` against a runtime binding is a mis-classified UnknownVal argument.

## Codegen and generated C

- **Two C types for one Yo type** (clang: `initializing '__yo_t_A' with an expression of incompatible type '__yo_t_B'`, same layout): `type_key` (`src/types/type-key.yo`) is history-dependent (`g_tk_visited` renders a seen node id-only; `g_struct_cfid_keys` poisons a shared id to `!AMBIG`). Print the `type_key` of each collected type whose `type_to_string` matches (gated `eprintln` at the top of `collect_type`, `src/codegen/types/collection.yo`) and diff the keys token by token; the differing token names the nested type whose rendering split.
- **`YO_SCOPE_RELEASE`**: `compile` releases a body's recorded envs at scope exit and answers codegen name lookups from records (rules in `c-codegen.instructions.md`). `=off` keeps every env: right with `off`, wrong by default means a record is missing or wrong. `=shadow` checks each `scope_variables` answer against the records and prints `[scope-release] ... mismatch=N` and `[scope-release-kind] <count> <kind>` (`sv`, `rec`, or `fallback`). Branch `wip/scope-release-sitetag` (one commit; rebase it) tags each call site with `file:line`.
- **`yo compile -v` prints every C-compiler invocation** (`Compiling with: <cc> <argv…>`); `yo test -v` forwards it. Grep it to prove a flag (a sanitizer, an include path) reached cc.

### Which printer wrote a function: `YO_EMIT_VIA`

`yo compile` writes a function's C from its lowered body (`src/codegen/yir/`), and from the tree emitter where the printer has no text for all of it (`YO_EMIT_VIA=auto`, the default). `yir` makes a function the printer leaves an error; `tree` asks for the tree emitter alone. When the knob is set to `auto` or `yir`, or `YO_EMIT_REPORT=1` is, stderr gets `[emit] yir: printed N of M` and one line per reason: `left check: 201, alone 88` is 201 bodies that hold a `check`, 88 of which hold nothing else that is missing. `YO_EMIT_REPORT=1` adds a line for each body: printed, or each reason it was left.

To tell which emitter a miscompile belongs to, compile under both. In the C, a printed body names its locals `__yo_l<N>` and its labels `__yo_s<N>`, after the locals and statements of `YO_YIR=dump:<name>`.

### Leaving proved checks out: `YO_ERASE_PROVED_CHECKS`

`--proved-checks erase` (PROOF_KERNEL step KE) is refused, whatever prints the C, until its gate is met: a wrong proof would take a check out of a program. `YO_ERASE_PROVED_CHECKS=1` lets the compiler's own tests and the runs of that gate use it. **A program built with it may lack a check that would have failed**, so nothing else is built that way. The variable goes away when the setting becomes public. The CLI case `compile-refuses-to-erase-proved-checks` holds the refusal. Opening the setting is its own decision; the default printer has no say in it.

A change to how `match` is lowered or printed: `python3 -I scripts/match-fuzz.py --yo <binary> --std-path ./std --seed <n> --seconds 600`. It writes random `match` programs (or-patterns at any depth, guards, ranges, owned and lent values, values known at compile time), computes each answer itself and runs them through the tree printer, the YIR printer and LLVM with the address sanitizer. `--seed <seed> --programs 1` makes a failing program again.

### The LLVM backend: `YO_BACKEND`

A user chooses it with `--backend llvm` (`docs/en-US/INSTALL.md`), which goes before the variable. The variable is for work on the compiler: it alone has `auto`, it prints the `[emit] llvm:` counts without `YO_EMIT_REPORT=1`, and it does not refuse `--emit-c`, `--line-directives` or `--sanitize undefined` (`src/backend.yo`, `src/backend-options.yo`).

`YO_BACKEND=auto` writes a function as LLVM IR where the LLVM printer (`src/codegen/llvm/`) has all of its lowered body, and leaves every other one to C; `llvm` makes a function it leaves an error; `c` is the default. The program is then the chunked C and the IR beside it, compiled by the same clang: `<output>_ir.ll`, or units `<output>_ir000.ll`, … (`src/codegen/llvm/units.yo`), as many as `--emit-chunks` says, and with no number asked one for each 8 MiB of IR. `--cc` must be clang, and a wasm target stays on C. `YO_EMIT_REPORT=1` prints which functions came from IR and why each other one did not (`[emit] llvm: …`), and what the C compiler did not say of a header (`[emit] llvm: asked of C: …`): the layout of a type, and whether a function returns twice, which keeps its caller in C. The answers come from the C compiler (`src/codegen/llvm/probe.yo`), so under `--skip-c-compiler` a clang must still be what `--cc` names. A wrong answer that `YO_BACKEND=c` does not give is in one of the printed functions.

### One value with two types: E1511 and `YO_BODY_TYPES`

Before a body is printed, by either printer, `src/codegen/yir/agree.yo` compares each value with the place it goes to and each call with the function that is really called. E1511 is a fault of the evaluator (a wrong instance, most often) that LLVM would have built without a word. `YO_BODY_TYPES=report` writes every finding to stderr as `[types] <file>:<line>:<column>: …` and goes on, so that clang can be asked about the C of the same program (`--backend c`).

### Naming `yo_id_…` frames: `YO_DEBUG_FN_ORIGIN=1`

Emitted C names are position hashes (`yo_id_<hash><occurrence>`). With `YO_DEBUG_FN_ORIGIN=1` every definition is preceded by `/* yo-origin <module>:<line> <c name> */`; `scripts/bootstrap/fid_name_map.py fresh.c fidmap.tsv` turns those into `fidmap.tsv` (`<c name>\t<file>:<line>\t<name>`) for `sample` profiles and rc-event reports.

### Measuring and profiling evaluator work (Linux)

These are the tools of `plans/backlog/EVALUATOR_PERFORMANCE.md`. All of them are in `scripts/bootstrap/`, and each header gives its usage. Measure a clean binary: the stage-2 C, emitted by a tree-built stage 1 and recompiled with `clang -O2 -I scripts/bootstrap/libc_mimalloc` (the work ratchet's glibc-malloc rebuild; see the `memory-ratchet` job). To get names as well, emit that C with `YO_DEBUG_FN_ORIGIN=1`, which only adds C comments. Do not put entry counters in a hot leaf: they stop inlining and inflate that leaf (in the study, they tripled hashing's apparent cost).

- **How much work: `insn_count.c`.** `insn_count <out|-> <cmd…>` counts the user-space instructions of a command, its threads and its children. It calls `perf_event_open` directly, in place of `perf stat -e instructions:u`, because this box has no `perf`. If no PMU is visible it exits 125 without running the command. On a loaded box, instruction counts can be compared between runs; seconds cannot.
- **The gate: `eval_work_ratchet.sh`.** One `check src/main.yo` run gives both numbers. The allocation-call count is exact within one directory and is gated everywhere. The instruction count is gated only where a PMU is visible, against `check_src_main_instructions_u` in `memory-ratchet.tsv`, ±`INSN_TOL_PCT`. Without a PMU (GitHub's runners) the instruction leg prints `SKIP` and never fails. The instruction baseline belongs to one box and one directory: the count follows the checked tree's path, its length (about 0.09% a character) and its letters (up to 0.2% between directories of one length). So take the two legs of an A/B in one directory, state the directory beside a count, and never subtract one lane's count from another's (`issues/2026-12-19-the-evaluators-work-follows-the-checkout-path-module-keys-are-absolute-file-strings.md`). A change that removes a scan that allocates nothing moves only the instruction count.
- **The CI report: `eval_insn_report.sh <yo>`.** It runs callgrind and reports `Ir` for `check` of `scripts/bootstrap/eval-work/empty.yo` (the prelude) and of `small.yo` (String, ArrayList, HashMap, fmt). It runs in the `memory-ratchet` `rss` leg, writes to the job summary and never fails. `KEEP=<dir>` keeps the callgrind outputs; `cgmap.py <out> fidmap.tsv --inclusive` replaces their `yo_id_…` names with Yo names.
- **Where the time goes: `cpu_sample.c`, then `prof.py`, then `cats.py`.** `cpu_sample.so` is an `LD_PRELOAD` sampler: a per-thread CPU-time timer takes a `backtrace()` for each sample. Use a 10 ms period for `check src/main.yo`. `prof.py SAMPLES <binary> fidmap.tsv` prints tables by leaf function, by first `src/` frame, and inclusive. `cats.py SAMPLES` groups the same stacks into categories (hashing, the allocator, specialization, trait resolution, …) and lists the callers of each hot family. Its category table names functions as they were on 2026-12-17, so a row that reads 0% has probably lost a renamed function.
- **Samples, instructions and allocation calls rank work differently.** SipHash is about 3% of the CPU samples and several times that share of the instructions. The CTFE memo scan was 25.8% of the CPU and 3.5% of the allocation calls. Say which metric a number is.

### Leaks

- Reproducing an RC leak and writing a test that observes one: `testing.instructions.md` ("Writing a test that observes a LEAK"). LeakSanitizer does not work on macOS arm64; use `leaks --atExit -- ./repro_bin` ("0 leaks for 0 total leaked bytes" = clean).
- RC-dispose bugs: the last `__yo_decr_rc` (from `Rc`'s/`Arc`'s `Drop` impl) drops the payload's fields only when `header->type_id != 0`; check that the constructor stamps a dispose id and `__yo_dispose_dispatch` has a case that drops the fields (`issues/fixed/ref-enum-missing-dispose-leak.md`).
- Leak roots: `scripts/bootstrap/alloc_site_census_t.py IN.c OUT.c dump.txt "<Type>" --rc-events` keeps each root's first and last 8 refcount events, plus `rc_event_report.py`.
- **An object referenced from everywhere** (an `ExprInfoTable`, an `Environment`): `--rc-balance` instead keeps each object's NET refcount change per call site, folding disposed objects into a "freed" histogram (the control) and survivors into "live". `rc_balance_report.py dump.txt <bin> fidmap.tsv` sums both per function: the missing release is in the function whose live net is positive while its freed net is about 0 (`issues/fixed/a-closure-typed-slot-never-releases-its-captures.md`).

## GDB and hangs

- `gdb ./a.out` on the generated C (C11, no GNU extensions). With `ptrace_scope=1`, `gdb -p` is refused: start under gdb (`gdb -batch -ex run -ex "thread apply all bt" --args …`; the nix shell has gdb), or sample a spinning thread with `perf record -e cpu-clock -g -t <tid>`.
- **A compiler that prints its result and then spins is a double free until shown otherwise.** mimalloc's release build leaves a cycle in a page free list and the thread-exit walk never ends. Recompile the emitted C against glibc malloc (`clang … -I scripts/bootstrap/libc_mimalloc`) and run under gdb: it dies at the bad `free`.
- **A CLI golden with `rc=124` is not evidence of a slow case.** If its kept stdout reaches the summary, the run finished and the process did not exit; a larger `timeout=` only waits longer.

## Workflow

- Limit output with `| head` / `| tail`; redirect long-running commands to a file (`&> out.txt`).
- **Never `git stash` in a worktree**: worktrees share the stash list with the main checkout, so `stash pop` can apply a peer's stash. Compare states with file copies (a copied `std/` must sit in a directory named `std`, or the prelude is not recognized).
- **Bisecting a regression**: confirm the test passes on `origin/develop` in a throwaway worktree (`git worktree add $HOME/Workspace/Yo-wt/bisect origin/develop`), then `git bisect` and read the first bad diff. Put debug info in error messages, not `println`: the test runner captures each test binary's stdout.
- **Editor errors on `.yo` files** come from the installed `yo lsp`, which can lag the tree; trust `yo check` with the tree binary. Rebuild the extension with `cd vscode-extension && npm run package`.

## Design docs for context

- Drop glue and the cell runtime: `c-codegen.instructions.md` ("Drop glue and the cell runtime")
- Async/await: `docs/en-US/ASYNC_AWAIT.md`; parallelism: `docs/en-US/PARALLELISM.md`; capabilities and handlers: `docs/en-US/CAPABILITIES.md`
- Low-level sys module: `docs/en-US/STD_SYS_MODULE.md`
- Reference cycles (they leak; `Weak` breaks them): `docs/en-US/MEMORY_SAFETY.md`, `docs/en-US/WEAK.md`
