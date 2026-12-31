# A forward-referenced module global read under `!` is E0610 on the `!`, not the E0906 it masks

**Severity:** S2 — a valid-looking definition whose body or contract calls, under `!`, a later-defined function that reads a module-level runtime global declared after the caller is rejected with a misleading `E0610 No matching call found with arguments: !(…)` at the caller instead of the true `E0906 forward reference to "g"` at the global's use. The workaround is trivial (declare the global above the caller, or drop the `!`), and the error is a rejection of an ordered statement, not a miscompile, so the blast radius is bounded: a developer sees the wrong diagnostic and has to bisect by hand. Found while staging `T TrivialDrop` (`v0291/arena-t`: `type_is_trivial_drop` at `src/types/utils.yo:1204` above `type_contains_rc_cell_or_move_only` at `:3074`); it cost one lane a 40-minute stage-1 build and the workaround was to move the function below its callee (`e6af7660b5`).

**Status:** OPEN.
**Found:** 2026-12-19 on `origin/v0291/arena-t` at `3d7819baf3`, reproduced on `origin/develop` `429ffd0717`; v0.2.90 seed (`~/Workspace/Yo-wt/v91-seed090/bin/yo`) and the stage-1 `yo-m5` (`~/Workspace/Yo-wt/v91-s6a-logs/bin/yo-m5`).

## Shape

A top-level definition's body or contract calls, under a `!`, a function defined LATER in the same module, and that callee's body reads a module-level runtime global (`(g : T) = v` — an ordered statement, not a `::` definition) declared AFTER the caller. The lazily forced callee raises `E0906 forward reference`, which gets swallowed by the `!` overload dispatch's per-candidate trial; the dispatcher reports `E0610 No matching call found` at the `!` instead.

## Reproducer

`issues/repros/2026-12-19-an-ordered-global-read-under-a-unary-not-is-e0610-not-e0906.yo`:

```yo ignore
a :: (fn(x : i32) -> bool)(!b(x));
(g : bool) = true;
b :: (fn(x : i32) -> bool)(g);
```

`yo check` prints (seed and yo-m5, identical apart from the path):

```text
error[E0610]: No matching call found with arguments:
!(b(x))
  --> issues/repros/2026-12-19-an-ordered-global-read-under-a-unary-not-is-e0610-not-e0906.yo:1:28
  |
1 | a :: (fn(x : i32) -> bool)(!b(x));
  |                            ^
help: run `yo explain E0610` for more information
```

The same program with the calls in body/contract but WITHOUT `!` reports the real error, at the global's use:

```yo ignore
a :: (fn(x : i32) -> bool)(b(x));
(g : bool) = true;
b :: (fn(x : i32) -> bool)(g);
```

```text
error[E0906]: forward reference to "g" (bound at line 2) — imports, pragmas and runtime bindings are evaluated in order (only `::` definitions and `impl` registrations are order-independent); move that statement above this use
  --> tmp/control-no-not.yo:1:28
  |
1 | a :: (fn(x : i32) -> bool)(b(x));
  |                            ^
help: run `yo explain E0906` for more information
  note: `b` (line 2) was evaluated here because it is referenced before its definition in the source
```

And the same program with the global declared above the caller checks clean on both binaries:

```yo ignore
(g : bool) = true;
a :: (fn(x : i32) -> bool)(!b(x));
b :: (fn(x : i32) -> bool)(g);
```

`YO_DEBUG_SWALLOW=1` on the failing reproducer shows the swallowed cause underneath the E0610:

```text
[var-miss] name=g env_module=…/repro.yo frames=5
[swallow] error[E0401]: Variable "g" not found.
  --> …/repro.yo:3:28
[flow-post] out=0 pending=true fwd=false
[swallow] error[E0610]: No matching call found with arguments:
!(b(x))
  --> …/repro.yo:1:28
```

The two controls together are the whole picture: `!` is an ordinary `Call`-tuple overload module (`std/prelude.yo:655`), and its candidate trial evaluates `b(x)` as the argument; forcing `b` from `a`'s position (line 1) runs `b`'s body before the ordered global at line 2 exists, so the lookup raises E0906, and the overload dispatcher's `_trial_call_overload_candidates` collects the trial errors and discards them, emitting the generic E0610.

## Root cause

`_try_expand_call_overload` (`src/evaluator/calls/function.yo`) trials every candidate's argument list via `_trial_call_overload_candidate` and collects each trial's `AnyError` into `trial_errs`. `_trial_call_overload_candidates` treats ANY error from a candidate trial as "this candidate does not match", and when no candidate succeeds the dispatcher reports `E0610 No matching call found with arguments: …`. Only `_moved_operand_trial_error` (E0901) is lifted out of `trial_errs` and re-raised. An `E0906` (or any other forced-definition error, e.g. `E0401 Variable "..." not found.` under `!`) is not lifted; it is swallowed and replaced by E0610. The callee's own definition-time error (the E0906 produced by `force_pending_def` while evaluating the argument expression in the trial) is not the candidate's parameter mismatch, so treating it as a rejection is wrong. Every operator `Call` tuple in the prelude behaves this way: `!(b(x))`, `-b(x)` (measured: the same E0610 at the `-`), and `~b(x)` when their operand is a lazily forced call that fails.

The shape is not specific to `src/types/utils.yo`: in `utils.yo` the order dependency is real by rule 6 — a definition at line 1204 forced `type_contains_rc_cell_or_move_only` whose transitive body reached `g_fnmut_capture_struct_ids`, a runtime global declared at line 2196 — and the `!` in that body turned the E0906 into a bewildering E0610 at line 1210. Moving the function below its callee (`e6af7660b5`) is the workaround; the bug is that the diagnostic does not name the forward reference (or the forced definition's note).

## Workaround

Declare the module-level runtime global above the caller (the ordered statement must precede any definition that can force code reading it), or drop the `!` to see the real E0906 (or move the caller below the callee, as `e6af7660b5` did).

## Related

- `issues/2026-11-03-an-error-in-a-lazily-forced-callee-under-a-unary-not-is-reported-as-e0610-at-the-caller.md` — the same dispatcher masking with an E0914 missing-`&` error two calls down. That doc records the symptom and a fix direction; this doc adds the E0906 shape (an ordered module global reached through a lazy force, the case that broke the `v0291/arena-t` stage-1 build at `3d7819baf3`) and a standalone reproducer. Fixing the dispatcher per either doc's recommendation closes both.

## Recommendation

In `_try_expand_call_overload` / `_trial_call_overload_candidates` (`src/evaluator/calls/function.yo`), after all candidates fail, propagate a non-candidate-parameter trial error like E0906 forward reference (and E0401 unbound-name inside a forced callee) by re-raising it instead of E0610: the argument expression's failure to evaluate is the error, not a type mismatch against the `Call` candidates. The existing `_moved_operand_trial_error` pattern is the template — a helper selecting a trial error whose primary diagnostic is outside the candidate signature (`E_FORWARD_REFERENCE`, or code E0401) in user code, and `try(raise_flow_violation(...))` before the E0610 return. Regression tests: the reproducer above (`yo check` names E0906 at the `g` use), plus the no-`!` control unchanged, in a cli-case (the error is in a top-level definition, not inside a test body). This is a diagnostics fix only and does not change evaluation order or accepted programs.

## Any error in the operand is masked (2026-12-23)

The trial swallows every error of the operand, not only E0906. Here `xs.get(i)` is an `Option(&Option(i32))`, so the inner pattern needs an enum and the match is E0609; under `!` it is E0610 at the `!` (v0.2.92):

```yo ignore
f :: (fn(xs : &ArrayList(Option(i32)), i : usize) -> bool)({
  return(!match(xs.get(i), .Some(.Some(_)) => true, _ => false));
});
```

```text
error[E0610]: No matching call found with arguments:
!(match((xs.get)(i), .Some(.Some(_)) => true, _ => false))
```

Without the `!`: ``error[E0609]: Pattern .Some needs an enum value to match against, but this position has type &Option(i32)``.
