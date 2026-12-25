# Two safe-code refusals have no error code, and one advises `pragma(Pragma.AllowUnsafe)`

**Severity:** S3 — both refusals are correct, but neither can be looked up with `yo explain`, and the second teaches a pragma that is scheduled for deletion.

- Filed: 2026-12-17 from the Austral study (`plans/backlog/AUSTRAL_ADOPTION_CANDIDATES.md` §9, F3).
- Status: fixed. The first refusal is gone with the rule that made it (UA-B, VERDICTS-133, v0.2.94: the compiler follows no raw pointer, and an `Io` keeps its two words private). The second is E1001 since UA-A (v0.2.93) and names `unsafe(...)`; the pragma it advised is deleted (UA-B). Tests: `tests/raw-pointer-handle-flow.test.yo`, `tests/cli-cases/io-native-safe-code`.
- Reproduced 2026-12-17 on the tree binary `yo 0.2.89` (a stage 1 of `92858b5c8`).
- Related: an uncoded raw-pointer error is a known class (`issues/2026-11-25-for-over-a-collections-iter-reports-an-uncoded-raw-pointer-error-at-a-desugar-temporary.md`). The second text is also for the `Pragma.AllowUnsafe` deletion sweep (UA-B of `plans/verdicts/VERDICTS-112-delete-allow-unsafe.md`; `plans/ROADMAP.md` v0.2.94).

## Reproducers

Probe `c1_stash.yo` (`tmp/fixme.yo`): a module-level `Option(Io)` assigned from a function that was handed an `Io`.

```yo
{ yield_now } :: import("std/async/waker");

(mut(G) : Option(Io)) = .None;

init :: (fn(io : Io) -> unit)({
  G = .Some(io);
});

later :: (fn() -> unit)({
  g := G;
  match(
    g,
    .Some(io) => {
      io.await(yield_now(io));
    },
    .None => ()
  );
});

main :: (fn(io : Io) -> unit)({
  init(io);
  later();
});
export(main, init, later);
```

`yo check tmp/fixme.yo --std-path ./std` (the kebab-case file-name warning of the probe name is left out):

```text
error: Assigning to 'G' (type 'Option(Io)') a value that carries a raw pointer in its representation; the value must be rooted in storage that outlives 'G'. The assigned expression is not flowable:
  .Some(io)
  --> tmp/c1_stash.yo:8:7
  |
8 |   G = .Some(io);
  |       ^
yo: error: check: 1 file(s) failed evaluator coverage
```

Probe `c4_native.yo`: a function with no `Io` parameter asks for the thread's own.

```yo
{ yield_now } :: import("std/async/waker");

quiet :: (fn() -> unit)({
  io := Io.native();
  io.await(yield_now(io));
});

main :: (fn() -> unit)({
  quiet();
});
export(main, quiet);
```

```text
error: Calling the runtime extern '__yo_io_native' is not available in safe code. Runtime entry points are the implementation of std's wrappers (std/thread, std/fs, ...) and do not keep the invariants those wrappers keep — call the std API instead. A file that genuinely needs the raw entry point declares 'pragma(Pragma.AllowUnsafe);' at the top.
  --> tmp/c4_native.yo:5:11
  |
5 |   io := Io.native();
  |           ^
yo: error: check: 1 file(s) failed evaluator coverage
```

Neither has an `error[E....]` head or a `help: run yo explain` line.

## Root cause

Both messages are built without a code: the first at `src/evaluator/exprs/assignment.yo:3357` (`viol_msg` of the module-level assignment's flowability check; its siblings at `assignment.yo:1155`, `:2500` and `begin.yo:2183` are also uncoded), the second at `src/evaluator/calls/function.yo:14021` (the safe-code gate on a runtime extern). The second's trailing sentence names `pragma(Pragma.AllowUnsafe)`, which `PROVED_BY_DEFAULT` P3 deletes before the 0.3 freeze.

## Fix direction

Give the raw-pointer flowability family one code with one `yo explain` page, and the runtime-extern gate another. The runtime-extern text ends with what is true after UA-B (the std wrapper to call, or an `unsafe(...)` wrap when the pragma is gone), so it does not need rewriting twice.

## Test

Lands with the fix: two `tests/cli-cases/` cases (one per fixture above) whose goldens carry the codes, and an `yo explain` case per page.
