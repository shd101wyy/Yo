# Should an error carry a return trace? (Zig Z2)

**Kind:** design question — an open decision, not a defect.

**Status:** OPEN — surfaced 2026-12-11 by the audit of GitHub #2406 (`plans/verdicts/VERDICTS-108-audit-issues-2401-2406.md` §7.3). `ZIG_ADOPTION_CANDIDATES.md` Z2's verdict is "adopt together with `try`", written when `try` was ruled but not landed; `try(expr)` landed in v0.2.83, and nothing is scheduled. Z2 is not in the ROADMAP, `POST_VBD_PLAN.md` or `ERRORS_AS_VALUES.md`.

## What happens

An `Err` propagated by `try` loses every intermediate site: the error that surfaces at `main` names where it was made, not the chain of functions it crossed. `Error.source` (`std/error.yo`) is a manual chain of causes, which is not the same thing (a cause is a value the author wrote in; a trace is the sites the error passed through). No trace machinery exists (grep: nothing for "return trace" in `src/`, `std/`, `docs/`). Z2's design: in `-O0` and `--sanitize` builds (or under a switch), every `try` that propagates pushes `(file, line)` onto a ring attached to the error value; an unhandled `Err` reaching `main`, and `expect`/`unwrap` on an `Err`, print the ring; nothing in optimized builds. Its last sentence ("algebraic-effect `throw` sites get the same hook") is void: `ctl` and `unwind` are deleted (`plans/reference/ERRORS_AS_VALUES.md` E-5).

The panic-site plan changes what a trace is made of. [#2403's `SourceLocation`](../../plans/backlog/COMPTIME_METAPROGRAMMING_AUDIT.md) (C6, adopted 2026-12-11; the compiler half in v0.2.88) is a `(file, line, column)` value, and a trace is a list of them. JAI `J1` (a compiler-emitted call chain) wants the same machinery for stack traces on every target.

## Options

1. **No trace.** Errors carry a chain of causes (`Error.source`) and the author adds context where it helps.
2. **A `try`-site trace, debug builds only,** as Z2 states it, over `SourceLocation`: the ring attaches to the `AnyError` box or to a `Result`-side slot. The open questions are where the ring lives (a thread-local, a field of the error), what a `Result(T, E)` with a concrete `E` does (it has no box to hold the ring), and the cost in a state machine's frame.
3. **A general call chain** (J1), with return traces as a consumer. Larger, and covers panics and leak reports too.

## Recommendation

Option 2 after 0.3, designed together with J1 so the two share one `SourceLocation` list and one switch. It is the more valuable of this question's pair under errors as values: Zig's own claim is that it is the single best debugging feature of an error-value language, and `try` removed the one place a stack trace came from (an unwinding handler). It must not start before `caller_location()` (v0.2.88) and std's `loc` adoption (v0.2.89) have landed, since it builds on them, and the 0.3 freeze (v0.2.90) is full. Decide the concrete-`E` question first: a trace that only attaches to `AnyError` is a partial answer a reader will mistake for a full one. Z2's text in `ZIG_ADOPTION_CANDIDATES.md` is rewritten on the then-current machinery when it is taken up.
