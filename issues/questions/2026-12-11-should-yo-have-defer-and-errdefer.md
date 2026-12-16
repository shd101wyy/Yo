# Should Yo have `defer` and `errdefer`? (Zig Z1)

**Kind:** design question — an open decision, not a defect.

**Status:** OPEN — surfaced 2026-12-11 by the audit of GitHub #2406 (`plans/verdicts/VERDICTS-108-audit-issues-2401-2406.md` §7.3). `ZIG_ADOPTION_CANDIDATES.md` Z1's verdict is "adopt `defer`; `errdefer` with `try`", written 2026-10-10 when `try` was ruled but not landed. `try(expr)` landed in v0.2.83. Neither form appears on the ROADMAP, in `POST_VBD_PLAN.md` or in `ERRORS_AS_VALUES.md`: the trigger fired and nothing is scheduled.

## What happens

There is no `defer` (no keyword in `src/parser.yo` or `src/expr.yo`; no macro in `std/prelude.yo`). Cleanup of a resource with a type is `Drop` (RAII on a move-only value). That does not cover the ad-hoc cleanup Zig's `defer` is for: restore a flag, unlock something that is not a guard value, log on exit, undo a partial mutation, or the half-built state `errdefer` cleans up, which has no type of its own.

Z1's argument cites machinery that has since changed: it names `Dispose` and `_ScopeGuard` (both gone: `Drop` is the trait, and `std` has no `_ScopeGuard`), `unwind` for effect handlers (`ctl` and `unwind` are deleted, `plans/reference/ERRORS_AS_VALUES.md` E-5), V3b Generation B (a VALUES_BY_DEFAULT phase that has closed) and `try`, "ruled, not landed" (landed in v0.2.83). The premise that a std `Defer` cannot be a stored closure because a closure with `mut` captures is second-class (decision 38 A) is a claim of that plan and is not re-checked here. The scope-exit machinery Z1 would reuse exists: `FunctionGenerationContext.emitted_deferred_drop_ids` (`src/codegen/exprs/return.yo`) keeps each drop to one emission across the early-return paths.

## Options

1. **Neither.** Cleanup is `Drop` on a value that names what is to be undone: a guard struct whose `Drop` restores the flag. Explicit, one mechanism, no new scope rule.
2. **`defer(body)` only.** A statement the compiler lowers into the scope-exit machinery, the body a non-escaping closure that may hold `mut` borrows of the scope's locals, run in reverse declaration order before the scope's drops. Exit by fall-through, `return`, `break`, `try` and `await` inside the scope are the tests; a panic must not run it (Zig's rule). Medium: evaluator scope rules, codegen on every exit path, async state machines.
3. **`defer` and `errdefer`.** Option 2 plus "run when this scope is left by a `try` that propagated". It is the cleanup of partially built state, Zig's main use. It adds a second scope-exit kind and a verifier obligation (the proof must follow the `try` exit, E-1v).

## Recommendation

Option 1 until a measured need, and decide after 0.3. The 0.3 surface is frozen at v0.2.90 and is full; `defer` is additive, so nothing is lost by waiting. A `defer` also hides an action at a distance (explicit over implicit, the maintainer's principle) where a guard value names it, and `Drop` already gives the verifier a function to reason about. Revisit when a program in `src/`, `std/` or an example repo hand-writes the restore-on-every-exit pattern more than a few times, or when the evals corpus (AGENT_ONLY_POSITION A2) shows a model failing to place cleanup on every exit path. If it is taken up, option 3 is the shape to design (its `errdefer` is the piece `Drop` cannot express), and `ZIG_ADOPTION_CANDIDATES.md` Z1's text is rewritten on the then-current machinery.
