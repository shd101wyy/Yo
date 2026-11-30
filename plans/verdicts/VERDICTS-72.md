# VERDICTS-72 — Option 1, widened: `__yo_` is the compiler's namespace, and no file outside std may bind a name in it (Fable 5.2, 2026-11-21)

Status: the verdict as delivered. Adoption is the coordinator's and the maintainer's.
Fact base: the question doc on `origin/v0280/extern-dce` at `90af58745`; the develop compiler built from `df9927b92` (`Yo-wt/cut-g4-final`) and the v0.2.78 seed; 15 probes in `v72-probes/` (`p1`–`p15`). Nothing in the repository was edited.

## Position

Adopt option 1, but as a rule about the NAME. The `extern` member is one binder kind of several, and the others are hijacked the same way today, in safe files:

| Probe | Program (no pragma unless said) | Result (develop compiler; p1, p2, p12 and p14 the same on the seed) |
| --- | --- | --- |
| p1 | the question's `extern("Yo", __yo_incr_rc : …)` | declaration ignored, E0604 |
| p2 | `__yo_incr_rc :: (fn(x : i32) -> i32)(x + i32(1));` then `__yo_incr_rc(i32(1))` | accepted, prints `()` |
| p14 | `__yo_errno :: (fn() -> i64)(i64(7));` then `__yo_errno()` | accepted, prints `0` (codegen emits `errno`) |
| p11 | a parameter `__yo_incr_rc : (fn(x : i32) -> i32)`, called | the builtin runs, E0604 |
| p5, p7 | `extern("c", __yo_errno : …)`, `c_include("<stdlib.h>", __yo_incr_rc : …)` (pragma) | accepted by `check`; name-matched anyway |
| p4, p8 | `extern("Yo", __yo_made_up : …)`; `__yo_errno` with a wrong signature (pragma) | accepted by `check`, C compile error |

- Option 2 (a list) fails on p14: `__yo_errno` is matched by name in codegen, not in the evaluator's dispatch, so the list would need both tables and would drift.
- Option 3 is rejected: user code would rebind RC primitives that compiler-synthesized code in the same module calls.
- The prefix already has this meaning in codegen: `_register_extern_fn_callee` (`src/codegen/functions/collection.yo`) emits no prototype for a `"Yo"` member that starts with `__yo_` (p4).

## The rule

A name that starts with the five bytes `__yo_` may not be BOUND by source text outside the std tree.

- (a) FFI members: every member label of `extern(...)`, both ABIs (`"Yo"` and `"c"`), and of `c_include(...)`. The check is on the member label, so `{ __yo_errno : e } :: extern("Yo", __yo_errno : …)` is rejected too.
- (b) Every other user-written binder: `::`, `:=`, `(x : T) = …`, parameters (closure parameters included), pattern and destructuring bindings, import renames.
- Uses are not covered. Calling a builtin by name without declaring it (`__yo_build_*` in a build file, `__yo_comptime_list_*`, the tests' `__yo_incr_rc(x)`) stays as it is.
- `pragma(Pragma.AllowUnsafe)` does not unlock it. `src/`, `tests/` and fetched dependencies are user code and get no exemption.
- The std tree is `is_std_module_path(&tok.module_path.*, &ctx.std_path)` (`src/evaluator/memory-safety.yo`), plus `auto-generated://`. It absolutizes both sides lexically, so it accepts the as-typed entry spelling and the `file://<abs>` demand-loaded spelling. Do not copy the existing gate's `module_path.ends_with("std/prelude.yo")`: a user file `x/std/prelude.yo` passes that.
- Inside std nothing changes. The prelude deliberately declares 9 names the evaluator also dispatches (`__yo_comptime_*_index*`, `__yo_process_arch`, `__yo_process_platform`), so there is no "never both" clause for std.
- (b) must see only names the user wrote. The compiler mints `__yo_tpl_N` (parser), `__yo_self`, `__yo_pat_s` and `__yo_contract_result` into user modules with the user's module path. Distinguish them by a written-versus-minted fact on the token, never by an allowlist of names.

## Diagnostic

- **E0407**, `E_RESERVED_NAME`. The name band is E03xx–E05xx; E0401–E0406 are taken and E0407 is free on develop and on all twelve `origin/v0280/*` branches.
- Register it in four places: the constant in `src/diagnostics.yo`, the classifier arm in `src/error.yo` (`_coded`), the bilingual entry in `src/diagnostics-registry.yo`, and the `tests/cli-cases/explain-list` golden. `tests/internal/diagnostics-registry.test.yo` enforces completeness.
- The existing uncoded error of `is_reserved_builtin_binding_name` (`"consume" names a builtin…`, p15) is the same family and takes E0407 as well.
- Text, anchored at the member or binder token: `"__yo_incr_rc" starts with \`__yo_\`, the compiler's namespace: a name there is a compiler builtin or a runtime symbol the compiler owns, so this declaration could never be what a call reaches.` Help: `delete it and call the std API for the facility, or give your own symbol its own name.`
- No `yo fix` repair. The sweep is 10 files and there is no compatibility window.

## Release and seed

- (a) lands in **v0.2.80**, as one PR after `v0280/extern-dce`, with no generation split. The seed never has to accept anything new: the tree only removes declarations and adds std functions the seed can compile.
- That PR sweeps `src/`: `__yo_errno` in `src/main.yo`, `src/manifest.yo` and `src/verifier/z3.yo`, and `__yo_io_cleanup` in `src/main.yo`. std gains the two exports they need (an errno read beside `std/sys/errors`, and the I/O backend teardown). Both symbols are in every seed's runtime.
- It also sweeps `tests/`: `arc.test.yo`, `debug-allocator.test.yo` and `process/command.test.yo` are white-box runtime tests and move beside the std module they test (std's sibling `*.test.yo` files are in the std tree); `c-include-module-value.test.yo` and `extern-unsafe-wrap.test.yo` switch their example off `__yo_thread_self`; the two cli-case fixtures with invented `__yo_take_*` / `__yo_probe_*` members are renamed and re-recorded.
- (b) uses the same code and lands in v0.2.80 if the written-versus-minted fact is ready, otherwise v0.2.81. It needs no split either: std is exempt, the survey found no such binder in `src/` outside its FFI blocks, and `yo check ./src` under the gate is the proof.
- **VERDICTS-70 correction.** Its clone probe (`extern("Yo", __yo_incr_rc : (fn(cell : *void) -> *void))`) never used that declaration; the builtin ran. Row 12 is unaffected by this rule because the prelude is in std. But the declaration becomes real only when the evaluator's `BF_YO_INCR_RC` arm is deleted. Until the seed carries that deletion, std must discard the call's result (`consume(__yo_incr_rc(…))`) and never bind or return it.

## Tests

1. A cli-case for the question's program: rc 1 and E0407 at the member token.
2. `tests/reserved-yo-namespace.test.yo`, one rejected row per form: the `"Yo"` member that is a dispatched builtin, one that names no symbol, the `"c"` member, the `c_include` member, the rename form. Each row sits in a file that declares `pragma(Pragma.AllowUnsafe)`.
3. Rows that must still pass: `extern("Yo", add : …)` for a user library, `extern("c", getpid : …)`, an undeclared builtin call, and members named `__yox`, `_yo_x` and `__YO_X`.
4. The std tree under both spellings: `yo check ./std` with and without `--std-path`, a std file as the entry, and a user file that imports `std/crypto/random`. One look-alike: a project file at `./std/x.yo` that is not the std root is rejected.
5. For (b): p2, p14, p11, a local `:=`, a pattern binding and an import rename are rejected. The canaries pass: a template string, a struct-pattern `match`, an `ensures` contract and a `self` method in a user file.
6. `tests/internal/diagnostics-registry.test.yo` and the `explain-list` golden. cli-diff is in this PR's Tier 1 because std and diagnostics text change.

## Also found, to file (not ruled here)

- **S1 candidate.** `b := __yo_rc_own(a)` in a safe file is a heap-use-after-free under ASan on both binaries (p12). `issues/fixed/2026-10-22-the-rc-release-builtins-are-callable-outside-unsafe.md` left `__yo_rc_own` ungated as non-destroying. It belongs behind `is_destroying_builtin_call_capable`, with the other ownership builtins, until VERDICTS-70 deletes it. `__yo_incr_rc(r)` in a safe file leaks (p6).
- **S2.** The ordinary-binder hijack (p2, p14, p11) needs its own issue doc; rule (b) is its fix.
