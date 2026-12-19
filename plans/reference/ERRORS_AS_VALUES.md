# Errors as values: `ctl` and `unwind` are deleted

**Status: Landed: v0.2.81–v0.2.87 (E-0a to E-6c-2, §3 and §5); moved from
`backlog/` to `reference/` on 2026-12-16. Adopted 2026-11-28.** Decided by VERDICTS-96 (Fable 5.2)
and adopted by the maintainer the same day: "Yes lets adopt the final verdict
for algebraic effect." The plan is VERDICTS-94's E-0a to E-5 with VERDICTS-96
§6's five amendments. It supersedes
[`CAPABILITIES_AND_HANDLERS`](../archive/CAPABILITIES_AND_HANDLERS.md)
(VERDICTS-95's "keep and make correct", adopted and superseded on the same
day). E-0a, the adoption PR that wrote this plan, E-0b and E-0c (v0.2.82) and E-1
and E-1v (v0.2.83) are done; E-2's tool and evals landed in v0.2.83; its pilot and measurement are on parked branches. E-3
landed in v0.2.84; E-4c, E-4c-2 and E-4d (`src/` takes no handler) land in v0.2.85. E-5
(`ctl` and `unwind` deleted) lands in v0.2.86 in two PRs, E-5a (tests and std stop using
handlers) and E-5b (the feature, its docs and its issues). E-6c is split
across the seed: E-6c-1 (v0.2.86) reads a future's `io_offset` from the body's
parameter slot (landed, #2364), and E-6c-2 (v0.2.87, branch `v0287/e6c2`)
deletes the row. The
verdicts and their probes are in the coordinator's directory
(`VERDICTS-94.md`, `VERDICTS-95.md`, `VERDICTS-96.md`; `v94-probes/`,
`v95-probes/`, `v96-probes/`); the fact base is `origin/develop` `06c6306f3`
and the released v0.2.80.

## Why `ctl` and `unwind` are removed

The maintainer's three concerns (2026-11-28): the mechanism "introduces too
much complexity, might be hard for verification, and having two ways of
handling error/exception make our std inconsistent". Each has a measurement
behind it.

1. **What the mechanism is.** Capability parameters plus one checked non-local
   exit. A handler's `return(v)` is a C `return` from an ordinary function, and
   `unwind(v)` is a thread-local flag, a value buffer and a test after every
   call that may unwind. No continuation is ever captured, and a handler cannot
   hold state. The resuming half has no user in `std/` or `src/` (0 resuming
   handlers; `ResumableException` has 0 uses), and the largest Yo program
   outside the compiler, `markdown-yo`, uses none of it. What the compiler and
   std use is an exception mechanism: all 96 handlers in `src/` are bound to
   `Exception` (VERDICTS-94 §1, §2).
2. **Complexity.** About 7,100 effect-only lines, 2.2% of `src/`. About 2,600
   of them serve `unwind` alone: the flag protocol, drops on unwind paths,
   frame-bound escape checks, unwind through async state machines and the task
   abort registry. A hello-world emits 26 flag tests (VERDICTS-94 §3). About 60
   fixed issues name the mechanism and 9 are open, and probing found ten new
   defects in two days (VERDICTS-89's four, VERDICTS-94's F1–F4, VERDICTS-95's
   F5 and F6); VERDICTS-96's F8 is an eleventh. Keeping it sound takes 8
   PRs for the core and 13 in full, and keeps about 5,000 lines
   (VERDICTS-95 §3.1, §3.2). Every "keep" option keeps the exception half,
   which is where the cost is (VERDICTS-96 §2.1).
3. **Verification.** A contract describes the value the caller receives.
   `unwind` hands a value to a different function than the one that was
   called, so no contract sees it. In VERDICTS-96's probes `v02` and `v03` a
   verified caller proves an index and a divisor from the contract of a
   function whose handler unwinds a value that breaks it, and the proved check
   fails at run time. That is F8, a false proof
   (`issues/fixed/2026-11-28-a-run-time-ensures-is-skipped-by-an-early-return-or-an-unwind.md`).
   The `Result` twin (`v04`) puts the failure in the value the `ensures`
   already describes: a wrong recovery is refuted with the counter-example
   `Err(11)` and the right one proves. VERDICTS-94's pair `p09`/`p09b` shows
   the same: a `Result` contract proves and its negation is refuted, while the
   `exn : Exception` twin is outside the verifier's subset. Proving a
   function that takes a handler needs lever L2 (about 1,000 verifier lines)
   for the normal path only; its failure path and its installer stay outside
   (VERDICTS-96 §2.2).
4. **std consistency.** std has two error mechanisms: 236 signatures fail
   through a handler and about 195 through a `Result`, and 14 functions are
   exported twice to bridge them (`parse`/`parse_exn`, `decode`/`decode_exn`,
   `to_utf8`/`to_utf8_exn`, …). The rule that splits them, STD_API_AUDIT D1,
   sorts by where a function sits (the `io` path throws, a pure transform
   returns `Result`), not by how it fails, so the two meet wherever a program
   reads and then parses. The seam has needed rules of its own: a stream puts
   its failure in the item, `ASYNC_LINES_NEEDS_A_NONTHROWING_READ` exists
   because `Reader` throws, and an unwound task's error is lost at
   `JoinHandle.await` (VERDICTS-96 §2.3; VERDICTS-94 §5). After the deletion
   there is one way: a failure is `Result(T, TypedError)`, an absence is
   `Option(T)`.
5. **What was weighed and rejected** (VERDICTS-96 §4; VERDICTS-95 §5).
   - *Keep as is:* two open S1s and a claim ("algebraic effects") that is half
     true.
   - *(d) keep and make correct* (VERDICTS-95's rank 1): 8–13 PRs to buy a
     sound version of a mechanism whose only capability beyond `Result` plus a
     closure has 5 users, all in tests. Its value depended on (e), and errors
     would still move to `Result` in its own expected path.
   - *(e) real handlers on AFA frames:* a research project (H-0 to H-4, 10–12
     lane-weeks, 50% to land by v0.2.90) that reuses about 1,000 of today's
     7,100 lines and stays outside the verifier's subset. Its one clear gain,
     generators, needs frames and not `ctl`, and is a question of its own.
   - *(b2) exceptions only* (`ctl(...) -> never` plus `unwind`): keeps about
     4,700 lines, the drop class and the two-mechanism seam. It stays the
     fallback if the pilot reopens the decision (§4).
6. **What Yo keeps over Rust** (VERDICTS-96 §3). The verifier sees every
   failure path, because a failure is an arm of the result the contract
   describes. Capabilities stay explicit interface values (`io : Io`,
   allocators by argument, no ambient authority, `yo effects`); they never
   depended on `ctl`. Comptime, the toolchain written for models (coded
   diagnostics, `yo fix`, the pack), origins without lifetime annotations and
   allocation-free async without `Pin` are unchanged. Generators are a separate
   question after AFA-7
   (`issues/questions/2026-11-28-generators-on-frames.md`). Being like Rust in
   error handling costs nothing: `Result` and `?` are what models write most.
7. **What would reopen the decision** (VERDICTS-96, "what would change my
   mind"):
   - the pilot: after one repair round, stage-2 `check ./src` is still more
     than 10% slower or larger, or `-O0 check ./src` no longer fits the default
     stack. The candidate is then (b2);
   - a program the maintainer wants within ten releases that needs a handler
     which keeps its continuation, and that a generator or a closure cannot
     express. Neither audit found one;
   - handlers put back as the product's first differentiator, above the
     verifier;
   - L-1 showing that an early exit with live temporaries is as defect-prone as
     the unwind path was. `return` inside a `match` arm ships today, so this is
     not expected.

Related: [`STD_RUST_ALIGNMENT`](../backlog/STD_RUST_ALIGNMENT.md) (L-1, `try(expr)`, is
E-1), [`ALLOCATION_FREE_ASYNC`](../backlog/ALLOCATION_FREE_ASYNC.md) (AFA-3 ports no
unwind; AFA-7 follows E-5),
[`IO_INTERFACE_AND_STD_RUNTIME`](IO_INTERFACE_AND_STD_RUNTIME.md) (`Io` as an
interface value; the effect row, E-6),
[`DEFAULT_ON_VERIFICATION`](../backlog/DEFAULT_ON_VERIFICATION.md) (S5's exit paths are
E-1v), [`SELF_VERIFICATION`](../backlog/SELF_VERIFICATION.md) (lever L2 withdrawn),
[`SPEC_AND_PROOF`](SPEC_AND_PROOF.md) (the false-proof rules F8 joins),
[`POST_VBD_PLAN`](../backlog/POST_VBD_PLAN.md) (the release map).

## 1. The target

After E-5 (VERDICTS-94 §4 (c)):

- **Failure:** `Result(T, E)`. std uses a real error enum (`IoError`,
  `NetError`, `TlsError`, `HttpError` and 22 more exist; `NetError` leaves
  the list with F-3 of the E-3d ruling), `AnyError` where no one enum covers a
  function; `src/` uses `AnyError`. `try(expr)` propagates.
- **Absence:** `Option(T)`, unchanged.
- **Capabilities:** `io : Io` (an interface value since IO-1b), allocators by
  argument, a user capability as a closure or a record of functions. No `ctl`,
  no `unwind`, no control-bound types.
- **Async:** `Impl(Future(Result(T, E)))` and `try(io.await(f))`, spelled so
  by the whole tree since E-6b; E-6c deleted the row from the type, so a
  future is `Future(T)` or `Future(T, p)` with `p` an origin. An error survives a
  `spawn`: the `JoinHandle` yields the `Result`.
- **Divergence:** `panic` and `never`, unchanged. A panic ends the process in every thread and task; no join observes one (VERDICTS-121).
- **`yo effects`** stays and reports `io`, the allocator and `fallible` (a
  `Result` result) from signatures.

A contract over a move-only `Result` matches through a borrow,
`ensures(match(&result, .Ok(q) => (q.* <= x), .Err(_) => true))`: a `match`
on `result` itself consumes it (decision 26, E0901; seen while filing F9).

## 2. The migration

The rewrite is type-directed, and the compiler already computes its condition
(`_call_may_unwind`). `yo fix --errors-as-values` did it from E-2 to E-4d
(VERDICTS-94 §4 (c)) and is **retired**: E-4d's census found no definition left
in `src/` for it to convert, so `src/fix-errors-as-values.yo`, its
`--errors-as-values` and `--callers` options, its two cli-cases and its two
paragraphs in `ERROR_DIAGNOSTICS.md` (both languages) are deleted. What it
could not do, every shape fixed by hand in E-3c and E-4a–d, is recorded in
`issues/retired/2026-12-05-yo-fix-errors-as-values-drops-a-tuple-tails-parens-omits-the-adapters-import-and-misses-an-rc-receivers-method.md`.

| Today | After |
| --- | --- |
| a parameter `exn : Exception` | dropped; the result `T` becomes `Result(T, E)` |
| a tail value `e` | `.Ok(e)` |
| `exn.throw(x)` | `return(.Err(x))` |
| `f(a, exn)` | `try(f(a))` |
| `h := Exception(throw : (e -> unwind(V))); r := f(a, h)` | `r := match(f(a), .Ok(v) => v, .Err(e) => return(V))` |
| `-> Impl(Future(T, IoExn))`, `e.io.await(f, IoExn(io : e.io, exn : h))` | `-> Impl(Future(Result(T, E), Io))`, `try(io.await(f, io))` |

A catch site becomes a `match` that sees the locals, because a handler is
capture-free today (`src/build-runner.yo`'s `read_dir` site):

```yo ignore
// today: the handler sits in a wrapper block so that its unwind has a frame to end
swallow := Exception(throw : (_e -> unwind(ArrayList(DirEntry).new())));
e.io.await(read_dir(Path.new(owned_dir.clone()), e.io), IoExn(io : e.io, exn : swallow))

// after: the recovery is at the call
match(io.await(read_dir(Path.new(owned_dir.clone()), io), io), .Ok(entries) => entries, .Err(_) => ArrayList(DirEntry).new())
```

**No flag day.** The two styles interoperate today (VERDICTS-94 `p07`,
ASan-clean), so each directory converts alone and the fixpoint gates each step:

- top-down, a converted function keeps its body and adds one line,
  `exn := Exception(throw : (e -> unwind(.Err(e))));`;
- bottom-up, an unconverted caller writes
  `match(new_f(a), .Ok(v) => v, .Err(e) => exn.throw(e))`.

**The tool's three invariants** (VERDICTS-96 §5). The migration must not
create the shapes of F1, F5 and F8 while the mechanism still exists:

1. the adapter binds one handler first and passes only that one to a call, so
   no statement passes a local handler together with another handler (F1);
2. no adapter is emitted inside a `Drop` impl (F5);
3. no adapter is emitted in a function that carries a contract clause (F8).

E-4's gate re-runs VERDICTS-96's census on every PR (§4).

**The tool as built (E-2; a record, the tool is deleted at E-4d — read it in
the past tense).** `yo fix <paths> --errors-as-values [--callers <path>]...`
(`src/fix-errors-as-values.yo`) converts the definitions in
`<paths>` and adapts their calls there and under `--callers`. The evaluator
resolves every call (a callee is known by its definition's file and body
offset, so methods, imports and generic calls resolve as `check` sees them);
the rewrite is a text edit over the lexer's tokens, then `yo fmt`. Beyond the
table:

- a definition that only passes its handler on to converted callees converts
  with them; one whose handler is never used drops it and keeps `T`;
  fallibility is a fixed point over the converted set;
- the error type is `AnyError` (`src/`'s rule; E-3 narrows std's by hand, and
  `try` from a typed error into `AnyError` needs a `From` impl it does not have
  today);
- an async definition's `(e : IoExn)` becomes `(e : Io)`; `e.io` is `e`, and
  `e.exn` or a bare `e` passed to a still-unconverted callee goes through the
  adapter (`e_exn`, and `e_bundle := IoExn(io : e, exn : e_exn)` as a place
  when a borrowing future needs one, E0910);
- a catch handler whose every use is converted becomes the `match` of the table
  and its binding goes; otherwise it stays, each converted call throws through
  it (`.Err(e) => h.throw(e)`), and in a converted frame its `unwind(v)`
  becomes `unwind(.Ok(v))` (E-4a);
- `recur(...)` in a converted definition's own frame is a call of that
  definition (E-4a);
- a handler literal written at a call, `Exception(throw : (p -> body))`, whose
  body neither unwinds nor returns, becomes that call's `.Err(p) => body` arm
  (E-4b);
- an own `throw` statement followed by more statements in its block ends the
  block as `return(.Err(x))`, and the dead statements after it go (E-4b);
- it leaves alone, and lists with the reason: a trait member (an impl must
  match its trait), a definition with a contract clause (invariant 3), more
  than one `Exception` parameter, a `-> never` or named result. Invariant 2
  holds by construction (a `Drop` member is a trait member);
- it reports, with the location, the sites that need a hand edit, and exits 1
  after writing the rest unformatted: a `spawn` of a now-fallible future, a
  handler named inside a template string, a call it resolved but did not
  reach, and a call that would pass the adapter beside another handler
  (invariant 1).

**Seed gating.** `try` lands in the compiler one release before `std/` and
`src/` use it (L-1's split). E-5 needs no seed: by then the tree no longer
names what it deletes.

## 3. The PRs

VERDICTS-94 §7's E-0a to E-5 stand, with VERDICTS-96 §6's five amendments:

1. **No mechanism fixes.** E-0b is not "fix F1–F4"; it is the contract fix
   for F8.
2. **The pilot measures; it no longer decides at 3%.** A miss leads to a
   repair round in the lowering; only a second miss above 10% reopens the
   decision.
3. **`try` ships provable.** The verifier work is a named PR, E-1v, so a
   contracted function that uses `try` is in the subset the day std uses it.
4. **AFA-3 carries no unwind into embedded frames.** An `io.async` body that
   names a handler type, in its row or in a literal, keeps today's cell
   lowering, the fallback AFA-3 already keeps for cycles. K-8 is not built;
   AFA-7 deletes the fallback after E-5. E-6 is decided (drop the row; E-6a–c
   below), so AFA-5 declares `BoxFuture(T)`. AFA-3 embeds only bodies whose row
   is exactly `Io`; any other row takes the cell fallback until AFA-7.
5. **std takes typed errors at E-3** where one existing error enum covers a
   function, `AnyError` elsewhere. `src/` takes `AnyError`.

| PR | Release | Seed | Content | Size, lane | Gate beyond Tier 1 |
| --- | --- | --- | --- | --- | --- |
| **E-0a** | v0.2.81 | no | This plan, the edits of VERDICTS-96 §8, F8–F10 filed. Markdown and `issues/` only | S | refs check; fmt |
| PR A | v0.2.81 | no | VERDICTS-89 PR A (E0627) as it stands: the last mechanism fix | — | its own |
| PR B | — | no | VERDICTS-89 PR B: closed 2026-11-28 by maintainer decision, without merging (the fall-through it rejects goes with `ctl` at E-5; `issues/retired/2026-11-27-a-generic-resume-handler-that-falls-through-aborts-the-process-with-no-message.md` stays open until then) | — | — |
| **E-0b** | v0.2.82 | no | **Landed.** A contracted body's `ensures` is asserted on every `return(...)`; an `ensures` on a function that installs an unwinding handler is an error (E0932, at the `unwind` one function literal deep). F8, F10 | S–M, lane E | VERDICTS-96 `v01`–`v03`, `v09`, `v11`, `v12` as fixtures (`tests/contracts-every-return.test.yo`, the `contracts-runtime-*early-return*` and `contracts-ensures-unwinding-installer` cli-cases) |
| **E-0c** | v0.2.82 | no | **Landed.** The dead effect code deleted (about 1,300 lines of `src/`, 480 of `tests/internal/`): `effect-analysis.yo` and its types with the never-written `ExprInfo.effect_analysis`, `EvidenceParameter` / `get_evidence_parameters` with the never-set `current_evidence_params`, `_module_type_contains_ctl_field`, and the write-only `EvalContext` fields `is_control_function_type`, `has_control_function_implicit_params`, `is_inside_given_handler`. The evaluator's `given` evidence (`FuncValData.evidence_params`) is live and stays | S | emit-diff identity |
| **E-1** | v0.2.83 | A | **Landed.** L-1, the `try(expr)` builtin, with VERDICTS-94 §6's additions: inside a closure or an `io.async` body it returns from that body; `try` on `Option`; the error conversion through `From` by value. The evaluator expands it to a binding of the operand and a `match` whose failure arm is an ordinary `return(...)` (`src/evaluator/builtins/try.yo`), so the early-exit drops and E-0b's `ensures` check apply unchanged; the conversion is the prelude-internal `__yo_try_from`. E0934 (the operand or the enclosing result is not a `Result`/`Option` of the same kind, or no enclosing body) and E0935 (no `From`) | M | `tests/try.test.yo`; the `contracts-runtime-try-early-return`, `try-operand-not-result-or-option` and `try-error-not-convertible` cli-cases |
| **E-1v** | v0.2.83 | no | **Landed.** Verifier: an early `return` (and so `try`) is an exit path that owes the `ensures` (`ensures#N@row:col` per `return`; `--proved-checks erase` drops an `ensures` assert only when every exit proved it); a `match` arm walks under its own test and the earlier arms' negations; F9; a `Box(Dyn(...))` (`AnyError`) is an opaque sort and `dyn(Box.new(e))` an opaque value; a call the evaluator expanded is walked as its recorded expansion, which is how `try` reaches the walk | M, lane E | VERDICTS-96 `v04`–`v07` as `tests/spec` fixtures (`valid/early-return-ensures.yo`, `result-forward-user-enum.yo`, `result-any-error.yo`, `match-arm-path.yo`; `try-ensures.yo`; `negative/early-return-violates-ensures.yo`); a contracted function using `try` proves (`valid/try-ensures.yo`) |
| **E-2** | v0.2.83, on a dev-built compiler | — | **The tool and the evals landed** (§2, "The tool as built"; §4, "The evals"); the pilot and the measurement are on parked branches. `yo fix --errors-as-values`. The pilot as prepared PRs: `std/fs`, `src/build-runner.yo`, `src/lsp/` (about 40% of the handler installs, with async). The measurement (§4). The evals: the same tasks written in both styles, as input to the pack | L | §4 |
| **E-6a** | v0.2.84, the AFA lane, with AFA-4 | A | Drop the future's effect row, step 1: both spellings are accepted. `Future(T)` means row `Io`; E0605 "Name the bundle" fires only for other rows; `io.await(f)` and `io.spawn(f)` inject the receiver; the `BoxFuture` builtins take one type parameter. `yo fix` rewrites `Future(X, Io)` → `Future(X)` and `a.await(f, b)` → `b.await(f)` (`--future-io-row`); the `fix-names-a-futures-io-bundle` migration and its cli-case are deleted. Built in AFA-4a (`v0284/afa-4`). Decision: `issues/fixed/2026-11-28-does-future-keep-an-effect-row.md` | M | tests; cli-cases; cli-diff |
| **E-6b** | v0.2.85, with AFA-5/6 | B | The tool migrates std, `src/`, tests, docs (both languages) and the pack to the one-argument forms. The prelude's `BoxFuture(T)` is AFA-5b's. A test that passed a handler through a future's row has no row to pass, and a block cannot capture a handler (it is control-bound): a wrapper that threw returns a `Result` and its callers use `try`; a test whose only subject was the row is deleted | M | develop's battery; cli-diff |
| **E-3** | v0.2.84 | B | **Landed, as stacked PRs by area:** E-3a the synchronous throwers (the encoding and JSON `*_exn` twins deleted; `crypto/random`, `signal`, `net/addr`'s parsers return a typed `Result`; `From(X)` into `AnyError` for each error they return; landed, #2255), E-3b `fs`/`process`/`term`/`IoError.check` return `Result(_, IoError)` (landed, #2274), E-3c `net`/`tls`/`http` (a socket operation returns `IoError`; `NetError` keeps `DNSFailed` and `Other` for one release; landed, #2275), E-3d the `io` traits and the docs (`Reader`, `Writer`, `Seek`, `copy`, `BufReader` and `BufWriter` fail with `IoError`; `read_exact` on a short stream is `IoError.UnexpectedEof`; `File.flush` is renamed `sync_all`; `ERROR_HANDLING.md` rewritten, the handlers page shrunk; ruling `e3d-io-traits-ruling`, 2026-12-04). std flips: no `exn` parameter, `Result(T, TypedError)`, `Future(Result(T, E), Io)`; the `*_exn` twins deleted; std no longer uses `IoExn`, which stays exported with `Exception` while `src/` uses it. Tests, cli-cases, docs and the pack in the same series; `src/`'s std call sites adapted by the tool. It does not wait for a pilot miss's repair: std's cost is not the compiler's | L | develop's battery; cli-diff; `markdown-yo` rebuilt |
| **E-4a–d** | v0.2.84–85 | B | `src/` by directory: lsp, doc, formatter (E-4a); build, manifest, resolver (E-4b); codegen (E-4c); the drivers above the evaluator (E-4c-2: `main.yo`, `module-manager.yo`, `init.yo`, `check-watch.yo`, `context-command.yo`, `unsafe-report.yo`, `public-safe-report.yo`, `fix-errors-as-values.yo`, `fix-future-io-row.yo`, `verifier/z3.yo`, and the caller-less leaf `naming-checker.yo`); the evaluator with what it calls with its own handler, the parser, the lexer, `expr.yo` and `types/` (E-4d). The top-down adapter first, then the tool removes `exn` beneath it. Directory sweeps in announced windows (154 of 273 files change). **E-4a** (branch `v0284/e4a-2`): 29 definitions in `src/lsp/`, `src/doc/`, `src/doc-command.yo` and `src/formatter.yo` return a `Result`; five keep the top-down adapter for a callee a later E-4 or E-3d converts (the lexer, the parser, the module manager's loader twice, `BufReader`). **E-4b** (branch `v0284/e4b-build`): 97 definitions in `src/build-runner.yo`, `manifest.yo`, `resolver.yo`, `fetch.yo`, `lock-file.yo`, `cache.yo`, `install-command.yo`, `version-cache.yo`, `version.yo` and `pkg-config.yo` drop their `Exception` (87 return a `Result`); five keep the top-down adapter for a callee a later E-4 converts (the module manager's loader, twice; the verifier's solver fetch, twice; main's in-process compile callback). `load_manifest` and `resolve_import_roots` return `Result(_, AnyError)`; the build steps (`compile_artifact`, `run_executable`, `run_verify_step`, `run_test_suite`) and the tag queries keep a nested `Result(Result(_, String), AnyError)`, whose inner `Err` is a failed step or an unreachable remote that the caller records or codes. No E-4 PR adds a use of `IoExn`; the PR that takes `git grep -lw IoExn -- src tests` to zero deletes the struct and its export from `std/error.yo`. **E-4c** (branch `v0285/e4c-codegen`): `src/codegen/` has 7 definitions with an `Exception`, and all 7 return `Result(_, AnyError)`: `compile_module`, `raise_codegen_error` and the dispose synthesis (`collect_dispose_methods`, the three `_synthesize_and_register_*dispose` and `_eval_and_register_rc_method`). The emitters record their errors in `g_codegen_error` and take no handler, so nothing beneath them changes; `compile_module` passes the recorded error on with `try(raise_codegen_error())` after each emission phase. `_eval_and_register_rc_method` keeps one top-down adapter for the parser's `generate_expr_from_code` and the evaluator's `evaluate_expression_raw` (E-4d); `main`'s `run_compile` adapts bottom-up until E-4c-2 converts it. **E-4c-2** (branch `v0285/e4c2-drivers`): the drivers above the evaluator, 107 definitions in `main.yo`, `module-manager.yo`, `init.yo`, `check-watch.yo`, `context-command.yo`, `unsafe-report.yo`, `public-safe-report.yo`, `fix-errors-as-values.yo`, `fix-future-io-row.yo`, `verifier/z3.yo` and the caller-less leaf `naming-checker.yo`, drop their `Exception` (104 return `Result(_, AnyError)`); `main`'s root handler is `_run_main` + `_exit_on_error`, and `InProcessCompileFn` returns `Result(bool, AnyError)`. Nine top-down adapters stay, each for a callee E-4d converts: four in `main.yo` (`collect_module_deps`, `run_compile`, `_module_has_inline_tests`, `run_test`) and `formatter.yo`'s `_fmt_parse_gate` for the parser; `formatter.yo`'s `_format_yo_source_impl` and `fix-future-io-row.yo`'s `_fr_append_template_bodies` for the lexer; `mm_load_prelude_file` for the evaluator; and E-4c's `_eval_and_register_rc_method` for both. The adapters E-4a, E-4b and E-4c left for this group's callees are gone, and so are the two E-3d made unnecessary (`_copy_code_spill_into`, `run_watch_once`). No two-argument `Future(` and no two-argument `await` remains in `src/`: the seven async definitions E-6b left to this lane return `Impl(Future(Result(X, AnyError)))`. The codegen fix of `issues/fixed/2026-12-06-a-try-in-a-cond-arm-drops-a-local-twice-when-a-sibling-arm-moves-it.md` (branch `v0285/fix-try-arm-drop`) stops a `try` that is an arm's value from freeing a sibling-moved local twice; the parser's two clone-instead-of-move sites STAY through v0.2.85 — the release's compiler is built by the v0.2.84 seed, which still emits the double drop, and a `try` beside a moving arm is unsafe in the final arm anyway (`issues/fixed/2026-12-07-a-return-nested-in-a-cond-s-final-arm-leaks-the-local-a-sibling-arm-moved.md`, it leaked there; fixed in v0.2.86, so the clones can go once the seed carries both fixes). **E-4d** (branch `v0285/e4d-evaluator`, on E-4c-2's head): 679 definitions in `src/evaluator/`, `src/parser.yo`, `src/lexer.yo`, `src/expr.yo` and `src/types/` take no `Exception`: 676 return `Result(_, AnyError)`; three dropped the parameter and kept their result type (`compute_compile_time_signature`, `_make_comptime_info`, `_bind_some_type`). One run of the tool with `--callers` over the other `src/` files and `tests/internal/` made 15,765 edits in 154 files (2707 s user, 6.09 GB). By hand: the 30 calls the tool reported (a defaulted trailing parameter); the 22 top-down adapters the run left in the group; the three function-type aliases `EvaluateExprRawFn`, `PromoteIndexPlacesFn` and `EvaluateFnBodyFn` with their dispatchers (a `::` definition whose value is a function TYPE has no body for the tool); `spec_trap` in the evaluator's specialization check; a tuple tail (`.Ok((call, out))`); the last five handler installs in `src/`, the adapters earlier PRs left for these callees: the lexer's in `fix-future-io-row.yo`'s `_fr_lex`, `mm_load_file`'s, and the three `quiet` handlers of `main`'s update check and relink, each an early return now (`mm_load_file` still stashes the failure and answers its failed outcome); the `Exception` import, gone from 146 files (ten of E-4b's and E-4c-2's files change by that line alone); about 180 comments that described a handler, a capture-free `->` body or an `unwind` the file no longer has. One shape the conversion writes is a codegen defect: a `try` that is the value of a `cond`/`match` arm drops a local of the enclosing function twice on its error path when a sibling arm moves it (fixed in the tree by `v0285/fix-try-arm-drop`, above; the v0.2.84 seed that builds v0.2.85 still has it), which made the parser answer a parse error with a SIGSEGV: `parse_primary` and `parse_primary_end` clone their token where an arm moved it. A second seed defect constrains the spelling: the v0.2.84 seed never generates a `unit`-typed enum constructor argument (`issues/fixed/2026-12-07-a-unit-typed-enum-constructor-argument-is-not-generated.md`, fixed in the tree in v0.2.85), so a stage 1 built from the converted tree ran none of the 38 checks the conversion had written as `.Ok(try(f(...)))` (22, `f` returning `Result(unit, AnyError)`) or `.Ok(if(c, { ... }))` (16): it accepted a write through a `&` binding and a closure capturing a `ctl` value (`issues/fixed/2026-12-07-after-e-4d-a-comptime-trial-no-longer-observes-an-error-raised-in-a-function-bodys-definition-time-evaluation.md`). Those checks return the callee's result itself (`f(...)`) or run the `if` as a statement before `.Ok(())`, and no `.Ok(...)`/`.Some(...)` argument in `src/` has type `unit` (`.github/instructions/yo-design.instructions.md`). **The tool is retired** (§2). No definition the tool must leave alone exists in `src/`: no trait member, no contract clause, no `-> never` or named result takes an `Exception` | L | fixpoint; a time and RSS row per PR; the census zeros (§4) |
| **E-5** | v0.2.86 (v0.2.85 if E-4d is early) | no | Delete `ctl`, `unwind`, `Exception`, `ResumableException` (and `IoExn`, if no E-4 PR has), the control-bound rules, the flag protocol, the value buffer, the unwind catch in state machines, the registry's unwind half and `tests/algebraic-effects.test.yo`. `ctl` and `unwind` become ordinary unbound names with no special help. The open mechanism docs move to `issues/retired/`. Docs (en-US and zh-CN): `FORMAL_VERIFICATION.md` and `ERROR_HANDLING.md` gain a section "One kind of exit" stating the rule as current design: a function leaves only through its own `return` (and `try`, which is one), so its `ensures` covers every value a caller receives; that is why a failure is a `Result` value and why a handler cannot end its caller (rationale: item 3 of "Why `ctl` and `unwind` are removed" above, VERDICTS-96 §2.2, [`LEXICAL_HANDLERS`](../backlog/LEXICAL_HANDLERS.md) §7.6); `ALGEBRAIC_EFFECTS.md` is deleted | M | fixpoint; a C-size and stage-2-time table; a hello-world has no flag test |
| **E-6c-1** | v0.2.86, the last PR, after E-5 and AFA-7 | no | **Landed** (#2364): the seed preparation for E-6c-2. A future type's vtable `io_offset` is read from the body's parameter slot (an `Io`, or a struct's `Io` field: `_slot_io_offset`, `src/codegen/exprs/async.yo`), not from the future's row; and the flowability check pairs `io.await`/`io.spawn`/`io.spawn_scoped`'s arguments in dispatch order (`io_call_args`), so with the `Io` as the trailing `io : Io` parameter `handles.push(e.spawn(f))` stays flowable. *Why the split:* the v0.2.85 seed reads `io_offset` from the row, so it checks a row-less prelude but miscompiles it: every `io.async` block gets `io_offset = (size_t)-1`, `__yo_future_set_io` writes nothing, and the body runs with a zeroed `Io` (a spawn plus a join, compiled by the seed against E-6c-2's std, exits with SIGSEGV; patching the emitted C's three `io_offset`s to the parameter slot makes it print the result). No prelude spelling satisfies both a seed that needs the row and a tree that rejects one | S | the fixpoint; `tests/async/effect-bundle.test.yo` "a spawned task finds its Io in its parameter slot"; this stage 1 compiles and runs the spawn probe against E-6c-2's std |
| **E-6c-2** | v0.2.87, once `SEED_VERSION` is v0.2.86 (E-6c-1 in the seed) | C | **Built** (branch `v0287/e6c2`, from `v0286/e6c-full`): bucket B is deleted (src −3,113/+414 lines): `FutureTraitT` has no row; the prelude's `__yo_io_await`/`__yo_io_spawn`/`__yo_io_spawn_scoped` take `fut` and a trailing `io : Io` that the evaluator fills with the receiver at every call, so `io.await(f, e)` is E0603 counting the receiver; `Future(T, E)` gets the origin message on the second argument; the future vtable is `{resume, cancel_pending, io_offset}`; the bundle checks, the `Io.io` identity projection, `yo fix --future-io-row` and `yo effects`' future entries go; the two bundle issues move to `issues/retired/`. Rebased onto develop (after E-6c-1, AFA-7, GCM-2 and the getter sweep) and gated on a seed proxy, develop's stage 1 at E-6c-1; the gates rerun with the v0.2.86 seed once it is published. The plan as written: bucket B is deleted (about 2,100 lines): the row leaves the future type and the prelude signatures; `set_effect` and `bundle_size` go. `Future(T, E)` gets the origin message moved to the second argument, `io.await(f, e)` the ordinary argument-count error. The two bundle issues move to `issues/retired/` | M | fixpoint; develop's battery |

*Judgment* (VERDICTS-96 §6): 7–8 lane-weeks in all, most of it gate time.

## 4. Gates

**The pilot (E-2).** Measured against the base, each on stage 2:

| Measure | Target |
| --- | --- |
| `check ./src` wall time | within +3% |
| `check ./src` RSS | within +3% |
| `yo.c` size | within +3% |
| `-O0` `check ./src` | fits the default stack |

- **A miss** (any row above +3%): one repair round in v0.2.84 on the lowering,
  first the temporaries of `try` at `-O0` and the return of a `Result` by
  value. E-3 proceeds meanwhile.
- **A second miss above +10%, or the `-O0` stack:** the decision reopens with
  (b2) as the candidate (reason 7 above). Between +3% and +10% after the repair
  round, the plan continues and the cost is recorded.

**The evals (E-2, 2026-12-02).** Six small tasks (parse a port, sum a list
stopping at the first failure, look up and parse a key, recover from one
failure kind and pass the others, count failures without stopping, an async
file read), each solved as one program by a model (Sonnet, two runs per style)
against a frozen std: the handler style on develop's std, the values style on
the pilot's converted `std/fs` (`Result`, `try`, `match`). Each run read the
pack and its own style's brief, compiled until the output matched, and logged
every attempt. The five synchronous tasks, written by hand in both styles, are
`tests/errors-as-values-styles.test.yo`.

| Run | Attempts | Failures from the error style | Functions | Lines |
| --- | --- | --- | --- | --- |
| handlers 1 | 6 | 2: a handler cannot capture (`default`, `exn`); E0604, `unwind` leaves the function, not the block | 18 | 194 |
| handlers 2 | 6 | 1: a handler cannot capture | 16 | 188 |
| values 1 | 7 | 0 | 9 | 180 |
| values 2 | 2 | 0 | 10 | 195 |

The values runs met no error-style failure; their attempts went to std's
surface (`indices`, `String.bytes(i)`) and `&str` comparison. Both handler runs
hit the capture-free handler on "recover from one failure kind": the handler
cannot see `default` or rethrow through `exn`, so each wrote a helper that
unwinds with `(i64, Option(AnyError))` and a caller that downcasts, a `Result`
by hand. Every catch needs a frame of its own, so the handler programs have
almost twice the functions. For the pack (E-3): `try(io.await(f(x, io), io))`
and `.Err(.Missing(_)) => ...` were written right the first time from the
pack; three of four runs did not know a one-element array is `[x,]` (now in
the pack; `issues/2026-12-02-a-one-element-array-literal-is-read-as-a-slice-type-with-no-hint-of-the-trailing-comma.md`).

**The census (E-4a–d).** Each PR re-runs VERDICTS-96's census scripts
(`v96-probes/scripts/`) over the tree and expects, in `src/` and `std/`:

| Shape | Expected |
| --- | --- |
| statements that pass a local handler together with another handler (F1) | 0 |
| `Drop` impls that install a handler or unwind (F5) | 0 |
| definitions with a contract clause and an `unwind(` (F8; `tests/` too) | 0 |
| uses of `IoExn` in `src/` (`git grep -nw IoExn -- src`, comments excluded) | falls to 0; baseline 64 at E-3d (after E-4a and E-4b) |

The baseline on `06c6306f3`: 97 handler installs and 152 uses in `src/`, 1 and
1 in `std/`, and the three zeros. The installs fall to 0 as each directory
converts; E-5 starts when they are 0 in `src/` and `std/`.

E-4d's head: F1 0, F5 0 and F8 0 in `src/` and `std/` (one F8 line in `src/`
is the text of a diagnostic), 0 handler installs in `src/`, no `IoExn` in
`src/`'s code (the remaining lines are comments). `IoExn` and `Exception` stay
in `std/error.yo`: `tests/` still uses `IoExn` (ERRORS_AS_VALUES §3, the E-4
row). The census scripts are not in the repository: they are
`v96-probes/scripts/` of the VERDICTS-96 fact base
(`~/Workspace/Yo-wt/v0273/fable/v96-probes/`), and E-5's gate needs them
carried to wherever that lane works.

## 5. Release placement

| Release | Errors as values | ALLOCATION_FREE_ASYNC | Verification |
| --- | --- | --- | --- |
| v0.2.81 | E-0a; PR A | AFA-0 | SPEC_AND_PROOF PR 1a, 1b; DEFAULT_ON_VERIFICATION S2 |
| v0.2.82 | E-0b; E-0c | — | E-0b is lane E's |
| v0.2.83 | E-1; E-2 | AFA-1, AFA-2 | E-1v; `logic` and `lemma` |
| v0.2.84 | E-3; E-4a, E-4b; E-6a | AFA-3 with no unwind in embedded frames; AFA-4 | S3 starts on modules E-3 has converted |
| v0.2.85 | E-4c, E-4c-2, E-4d; E-6b | AFA-5, AFA-6: std's async files change once more, after E-3 | — |
| v0.2.86 | E-5; E-6c-1; the generators decision (moved from v0.2.88 on 2026-12-01; taken 2026-12-08, VERDICTS-100: gen adopted) | AFA-7, after E-5 | — |
| v0.2.87 | E-6c-2 (needs the v0.2.86 seed, which carries E-6c-1) | — | — |

- **v0.2.81 does not slip:** E-0a is documents, and PR A is ready.
- **Against AFA.** If E-5 slips past AFA-7, AFA-7 waits for it. If the AFA
  lane finds the cell fallback costs more than porting today's catch as it is,
  it ports; either way nothing new is designed for `unwind` in the embedded
  protocol. *Judgment:* 65% that the fallback is the cheaper one.
- **Against the verifier.** S3 proves std bodies after SPEC_AND_PROOF PR 4,
  which is E-3's release, so a std contract is written once, against a `Result`
  signature, and S3 writes no contract on an `exn`-taking function.
  DEFAULT_ON_VERIFICATION S5's "exceptions as exit paths" is "early return as
  an exit path", E-1v. SELF_VERIFICATION's lever L2 is withdrawn; the 13.7% of
  `src/` signatures that take `Exception` are served by E-4.

## 6. In-flight work and the open records

| Item | Decision (VERDICTS-96 §5) |
| --- | --- |
| VERDICTS-89 PR A (E0627) | Merge in v0.2.81. It closes an S1 in shipped compilers by rejecting programs, is evaluator-only and emit-identical, and files the `-> never` issues and the parked question. It moves the S1 doc to `issues/fixed/2026-11-25-a-generic-ctl-handler-cannot-resume-with-a-value-at-any-type.md` |
| VERDICTS-89 PR B (no fall-through) | Closed 2026-11-28 by maintainer decision, without merging; the branch `wip/v0281-ctl-resume-b` is kept for the record. Its issue stays open and retires with E-5 |
| F1–F7 | Not fixed. Each doc says so and moves to `issues/retired/` with E-5. A census finds no statement in `src/` or `std/` that can reach F1, F4 or F5; F2, F3 and F6 need a program that moves a handler out of its frame. A user program on v0.2.81–85 can still meet F1 or F5, and the roadmap withholds the soundness claim while an S1 is open |
| F8 | Fixed in v0.2.82 as a contract fix (E-0b) |
| F9 | Fixed by E-1v (v0.2.83) |
| F10 | Fixed by E-0b, which rewrites the same wrapper |
| The other open mechanism issues | Documented only; retired with E-5: the Windows heap corruption (S2), the unwinding closure's temp (S2), the unwound task's locals (S2), the conditional-unwind leak (S3), the shared-cell diagnostic (S3). The two bundle issues retire with E-6c-2. E-3 removes the throwing `fs` path the Windows issue needs |
| `issues/fixed/2026-10-24-a-construction-passed-to-an-unknown-effect-callee-escapes-the-borrow-assert.md` (S1) | Not a mechanism issue: "effect" there is the mutation summary. Fixed by lane A |
| VERDICTS-89 findings 2 and 3 (`-> never`) | General bugs, fixed on their own as filler: finding 2 reproduces with a plain `fn(code : i32) -> never` value in statement position (VERDICTS-96 `v08`). Their docs arrive with PR A; the doc of finding 2 records that it is not `ctl`-only |
| The parked question "a non-resuming operation is `ctl` returning `never`" | Answered "not adopted: the operation is deleted". It arrives with PR A and moves to `issues/retired/` once PR A has merged |
| `issues/questions/`: operation contracts, by-value rows with `ctl` handlers, a test whose unwind escaped | Retired in E-0a, each with its answer |
| `issues/retired/with-lock-and-with-permit-cannot-see-an-unwind.md` | Answered in E-0a (with errors as values `with_lock` sees `f`'s `Result`); retired in E-3d, which updated the two code comments that cite its path (`std/sync/semaphore.yo`, `tests/sync/semaphore.test.yo`) |

Filed with this plan:

- F8 (S1): `issues/fixed/2026-11-28-a-run-time-ensures-is-skipped-by-an-early-return-or-an-unwind.md`;
- F9 (S2): `issues/fixed/2026-11-28-a-verified-function-that-passes-on-a-callees-result-with-a-user-error-enum-gets-a-solver-error.md` (fixed by E-1v);
- F10 (S2): `issues/fixed/2026-11-28-a-bare-variant-at-a-block-tail-is-not-inferred-when-the-function-has-an-ensures.md`;
- E-6: `issues/fixed/2026-11-28-does-future-keep-an-effect-row.md`;
- generators: `issues/questions/2026-11-28-generators-on-frames.md`; the design is [`GENERATORS`](../backlog/GENERATORS.md) (VERDICTS-97).

## 7. Docs and naming

Two rules, both the maintainer's: never "algebraic effects", and docs describe
only the current language (VERDICTS-96 §7).

- **E-0a.** README: "Explicit capabilities and async/await". ROADMAP
  positioning: "adds explicit capabilities, comptime and a built-in verifier".
  `ALGEBRAIC_EFFECTS.md` keeps its file name until E-5 (a rename now is two
  renames in four releases); its title becomes "Handlers: `ctl` and `unwind`"
  and its first paragraph says what is true. The docs describe `ctl` and
  `unwind` accurately and say nothing about removal. The pack is unchanged:
  std's `io` path takes `exn` until E-3, and `try` does not exist before E-1.
  Agents are steered by `yo-design.instructions.md` (no new `exn` parameter or
  `ctl` type) and `AGENTS.md`.
- **E-3.** `ERROR_HANDLING.md` is rewritten around `Result`, `try`, the `Error`
  trait, `From` and `AnyError`; the pack's error and async sections follow; the
  handlers page shrinks to the language feature.
- **E-5.** The handlers page is deleted in both languages, with no history
  section. `CAPABILITIES.md` holds what is still true: a signature is its
  capability list, a callee cannot use what it was not handed, and `yo effects`
  reads it without bodies. README: "Explicit capabilities: I/O, allocation and
  failure are in every signature (`io : Io`, an allocator argument, a
  `Result`), and `yo effects` reports them." `ctl` and `unwind` get no E0401
  help (a help line for a removed feature is history), unless the evals show
  models writing `unwind`.
