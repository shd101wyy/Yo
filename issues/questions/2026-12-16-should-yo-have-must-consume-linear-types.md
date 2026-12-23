# Should Yo have must-consume (linear) types?

**Kind:** design question — an open decision, not a defect.

Touches: VALUES_AND_OWNERSHIP.45, VALUES_AND_OWNERSHIP.2

**Status:** OPEN — surfaced 2026-12-16 by the language-feature gap audit (`~/Workspace/Yo-wt/v0273/fable/AUDIT-2026-12-16-language-feature-gaps.md` §3 and §5, candidate N3). The audit ranks it third of ten and recommends investigating it in 0.3.x and building it in 0.4. No plan owns it; the catalogue entry is `plans/backlog/LANGUAGE_FEATURE_CANDIDATES.md` "2026-12-16 gap audit (Fable)".

## The question

Should a type be able to say "a value of me may not be dropped: every path out of the block that owns it must move it", so that "you must call `commit` or `rollback`" is a type error with a repair that names the consumers?

```yo ignore
Txn :: struct(_id : u64);
impl(Txn, MustConsume()); // no implicit drop: every path out of the owner's block moves it
commit :: (fn(t : Txn, io : Io) -> Impl(Future(Result(unit, DbError))))(…);
```

## Current position, and where it is anchored

Rejected twice, by sentence and not by a decision row (neither rejection is a row of `plans/DECISIONS.tsv`):

- `plans/backlog/REFERENCES_AND_ORIGINS.md` §6, line 1056: "Austral's regions: adopted in modified form — declared and explicit; its linear types stay rejected (affine moves + `Drop` are lighter)".
- `plans/archive/ATS_LESSONS_BEYOND_INDEXED_TYPES.md` line 36 ("Yo decided against linear types (RC + `Dispose` + `own` is the model …)") and line 88 ("Linear types `vtype` / `absvtype` … affine: `own` moves (E0901), E0907 for path-dependent moves, RAII `Dispose`; no must-use" → "**take must-use, not linearity** (§3 A2)").

What Yo has instead: a move-only value with `Drop` run automatically once (`VALUES_AND_OWNERSHIP.45`; a type with neither `Copy` nor `Clone` is move-only, `VALUES_AND_OWNERSHIP.2`). One type is already must-consume by a special case: a `ScopedJoinHandle` that is not "consumed on every path out of its block" is E0938 (`src/diagnostics.yo`, `E_SCOPED_TASK_NOT_JOINED`), beside E0617 (a dropped `Result` or future) and decision A1 (a future is awaited once).

## Why the premise changed

Both rejections were written when the language had `unwind`, effect `throw` and compile-time reference counting, and linearity is hardest exactly there: an unwinding exit drops every live local. All three are gone: `plans/reference/ERRORS_AS_VALUES.md` E-5 removed every non-local exit (a function leaves only through its own `return`, `try` being one), and VERDICTS-70 removed the counting. `Dispose`, named in the ATS text, is gone too (`Drop` replaced it).

The cost of the current answer is visible in std: `Drop` cannot fail, take an argument or await, so `File`'s `Drop` calls `IO_file.close_sync(self._fd)` and discards the result behind a runtime `_is_closed` flag (`std/fs/file.yo`, the `Drop` impl of `_FileState`). A transaction, a lock handle with an explicit release, or a protocol step that must be finished cannot be expressed as "the compiler refuses a drop".

## Options

1. **Keep affine types plus `Drop`.** Nothing changes; the E0938 special case stays a special case. Protocols that must finish are runtime-checked or a documented convention.
2. **A `MustConsume` marker, first version only** (the audit's §5 shape). The rule is E0938's, generalized: a value of such a type is moved on every path out of the block that owns it, and a path that drops it is an error whose help lists the functions that take the type by value. Consuming is passing it by value or destructuring, which `_` privacy limits to the declaring module (E0405). The type may not implement `Drop`. The first version refuses the three hard cases: a must-consume type fills a type variable only where it is declared `generic(T : ?Drop)` (mirroring `?Sized`, decision 49), with `Option`, `Result`, `Box` and tuples opted in; a must-consume local may not be live across an `io.await` in a body that can be aborted (the shape of E0942 for borrows across `yield`); and not live across a `yield` in `gen` or `coro`. A panic needs no rule (it ends the process). E0938 becomes a declaration on `ScopedJoinHandle`.
3. **Full linearity** (every generic may take a linear type, aborts and unfinished generators handled by cleanup obligations). Austral's and Linear Haskell's position. Larger than option 2 and not recommended: it re-imports the non-local exit machinery E-5 removed.

## Amendment 2026-12-17: the Austral study corrects option 2's details (AU1 to AU6)

[`AUSTRAL_ADOPTION_CANDIDATES.md`](../../plans/backlog/AUSTRAL_ADOPTION_CANDIDATES.md) §5.1 checked option 2 against Austral's linear types and against the tree, and finds that four details of option 2 are wrong while its direction stands. This document keeps option 2 as the shape and replaces these details; the `## Recommendation` below keeps its direction (investigate in 0.3.x; the build has no release since 2026-12-22), and the first steps below now include probing the corrected rules.

- **The marker is an auto trait, not `?Drop`.** `Drop` is the trait of types that have a destructor, so every type variable is already "maybe not `Drop`", and a model trained on Rust reads `T : Drop` as "has a destructor". The study's shape: an auto trait `Discard`, derived by containment like `Send`; a type opts out with `impl(Txn, !Discard())` and a generic relaxes the default with `generic(T : ?Discard)`, as `?Sized` does. The name is open; the shape is not.
- **A must-consume type may implement `Drop`.** Option 2's "may not implement `Drop`" contradicts the precedent: `ScopedJoinHandle` is dropped only by the abort walk, which aborts the child (`src/evaluator/utils.yo:3752`), and `File` has the same pair in std (`close(io)` consumes, `Drop` calls `close_sync`). For a `!Discard` type `Drop` means "abandoned", and the compiler calls it from one place only: the walk that releases an aborted task's frame.
- **The abort rule is E0938's own, not "never live across `io.await`".** Every `io.async` body can be aborted, a scoped child included, so the audit's rule refuses a second scoped child and a transaction whose statements await. Measured: a `ScopedJoinHandle` live across an `io.await` checks clean on the release candidate, because the abort walk drops it. The corrected rule: live across `io.await` only if the type implements `Drop`; a type with no `Drop` keeps the audit's rule. Live across `yield` in `gen` or `coro` stays refused, with or without `Drop`, because a consumer's `break` out of a `for` is an ordinary exit that the generator's text cannot see.
- **Consuming by destructuring.** Destructuring a `Drop` type is E0901 today (measured), so a `!Discard` value destructured in its declaring module consumes it and does not run `Drop`; outside the module `_` privacy already refuses it (E0405).
- **`try` is a cost the audit did not name.** A must-consume value live at a `try` is an error at the `try` (measured: E0938 there), because `try` is a `return`. The repair is to consume before the `try`, to match on the `Err` and consume there, or to put the protocol behind a closure door. `drop(x)`, an assignment over a place and a temporary dropped at the end of its statement are the same error.
- **E0938 becomes a declaration, but E0909 stays.** The handle is also second-class (never returned, stored or passed by value), which a general must-consume value is not; the exit rule becomes the declaration and E0909 remains a separate rule of the handle.

The study ranks N3's neighbours too: a panic ends the process (decided 2026-12-17: [VERDICTS-121](../../plans/verdicts/VERDICTS-121.md), [the panic-semantics question](../fixed/2026-12-17-does-a-panic-in-a-thread-end-the-process-or-propagate-at-the-join.md)), which is what lets the rule need no panic clause.

## Recommendation

Investigate option 2 in 0.3.x; do not decide it now (the 0.3 surface is fixed at the v0.2.94 freeze, and this adds surface). It read "build it in 0.4": there is no v0.4.x (`plans/verdicts/VERDICTS-128-the-0-3-x-series.md`), so a build has no release until a verdict adopts it and `plans/ROADMAP.md` names one. The first steps are cheap and decide whether a design doc is worth writing:

- Read `E_SCOPED_TASK_NOT_JOINED`'s implementation (`src/diagnostics.yo:584`, raised from `src/evaluator/utils.yo`) and state what keys it to one type.
- A census of std types whose `Drop` discards a `Result` or blocks (`std/fs/file.yo`, `std/net/tcp.yo`, `std/net/udp.yo`, `std/fs/temp.yo`) and of types documented as "call `x` before dropping".
- Ten probes of the v1 rule against E0938 today, with a `ScopedJoinHandle` as the stand-in.
- Write a design doc only if the census finds more than a handful of types.

If adopted it adds rows to `VALUES_AND_OWNERSHIP` (the drop rule 45 gains "unless the type is must-consume") and retires E0938 as a one-type special case. A `File` redesign around `close(self, io)` as the only way out is an API ruling for later, not part of the feature. The verifier needs no rule and gains something: AV12's linear ghost state could reuse the same checker.
