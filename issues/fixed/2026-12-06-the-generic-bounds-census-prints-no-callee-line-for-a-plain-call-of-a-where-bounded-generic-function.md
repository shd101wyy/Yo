# The generic-bounds census prints no `callee` line for a plain call of a `where`-bounded generic function

**Severity:** S3 — `YO_DEBUG_GENERIC_BOUNDS=census` (a developer instrument, GCM-1c) under-reports its `callee` class: a generic body's plain call of a function whose `where` requires a bound of the passed type variable prints nothing, so the count GCM-2 sizes its sweep with is a lower bound for that class.

**Found:** 2026-12-06, lane v85-gcm1c, with the stage 1 of `a57aff7f8` (seed v0.2.84). **Status:** FIXED (GCM-2, `v0286/gcm2-compiler`).

## Reproducer

`issues/repros/gcm1c-census-callee-class-plain-call.yo`:

```bash
YO_DEBUG_GENERIC_BOUNDS=census yo check issues/repros/gcm1c-census-callee-class-plain-call.yo --std-path ./std
```

The file checks clean (rc 0). Its own `[gb]` lines are two:

```text
[gb] class=copy verdict=missing member=param recv=T bounds=Clone via=- resolved=0 direct=1 site=…:20:22 owner=…:19:68
[gb] class=method verdict=bound member=clone recv=T bounds=Clone via=Clone resolved=1 direct=1 site=…:21:10 owner=…:19:68
```

Four `class=callee` lines are missing: `verdict=missing` at `c_missing`'s call (T declares no `Clone`),
`verdict=bound` at `c_bound`'s, `verdict=duck` at `c_duck`'s and `verdict=bound` at the call in
`c_order` (line 20). The two lines that do print bracket the call in `c_order`: the copy at its argument
and the method after it, so the trial was recording when the call was evaluated.

A `callee` site prints only when the call is resolved through the method path: over `std` the census
prints 11 `callee` lines, all in `std/prelude.yo` (static-method callees such as `Self.from_raw(cell)`
under `where(V <: Escapable)`).

## Analysis

Inside a definition-time trial a plain call of a generic function takes the inline FuncVal arm's
runtime-return branch (`_evaluate_funcval_runtime_call`, `src/evaluator/calls/function.yo`): with
`YO_DEBUG_SWALLOW=1` the call prints `[abstract-spec] … trial=true` and reaches no `[s9-init]`. The
census has two `callee` hooks: `validate_where_constraints_for_call` (`calls/helper.yo`, also called
from that arm) and the runtime-call branch itself, right after the call's foralls are bound. Both end in
`gbc_callee_site` (`src/evaluator/utils.yo`), which prints unconditionally once it decides the site is
recorded; neither printed. The cause is one of three, not pinned apart (each needs an instrumented
build):

1. `get_func_where_constraints` is empty under the callee's FuncVal id for this definition form (a `::`
   binding of a `fn(...)` type applied to a body), so the hook never looks the argument up.
2. The where entry's `lhs_label` is not the name `fa_bound_names` carries, so the argument type is
   never found.
3. `ctx.currently_specializing_function` is set while the call is evaluated; `gbc_recording` reads that
   as "a specialization re-evaluating another body" and returns before printing.

The method path (`x.clone()`, `Self.from_raw(cell)`) reaches `try_to_call_function_with_arguments`'s
Step 8b with the caller's context, where the first hook prints.

## Prepared patch (unbuilt)

The patch (`gcm1c-census-callee-class-wip.patch` under `issues/patches/`, deleted when it landed) covered the three causes:

- `gbc_callee_site` keeps its own recording rule: a `callee` site is recorded whenever the type variable
  it passes is one the trial frames recorded (`g_gbc_binders`), whatever `ctx.currently_specializing_function`
  says; a specialization of another body binds its variables to concrete types, which are not type
  variables. The `indirect` listing keeps the common rule.
- The runtime-call hook reads the callee's where-traits off the per-function table and, when that table
  has nothing under its id, off the bounds of the callee function type's own forall binders (a binder's
  bounds live on its SomeT).
- The argument's type is taken by name off the call's bound foralls and, failing that, from the binder's
  binding in the callee's environment.

To land it: build, run the reproducer (the four `callee` lines), then assert them in
`tests/internal/generic-bounds-census.test.yo`, whose fixture already holds `callee_missing` and
`callee_bound` (the test asserts today's output: no `callee` line), and re-run the census over std, src
and the tests: the plan's `callee` row (`plans/backlog/GENERIC_CONTRACT_MODEL.md`, "The census") is a
lower bound until then.

## Resolution (2026-12-08, GCM-2)

Cause 1. The per-function where table (`get_func_where_constraints`) never held a
`generic(T : Type)` binder's bounds: `evaluate_function_type` collected each forall parameter's
entries from `forall_params[].ty`, which is the binder's annotation (`Type`), not its SomeT, so
every generic function's entry was empty and both `callee` hooks found nothing to check. The
collection now reads the frame's binding of the label, as it already did for `comptime(T) : Type`
parameters (`src/evaluator/types/function.yo`). The runtime-call hook reads the callee's where-traits
off that table and its `duck` binders off the SomeTs of its registered function type, and
`gbc_callee_site` records a site whose type variable the trial recorded whatever
`ctx.currently_specializing_function` says (the patch's other two points).

With the stage 1 of the fix the reproducer prints its four `callee` lines, and
`tests/internal/generic-bounds-census.test.yo` asserts `callee_missing` (missing), `callee_bound`
(bound) and `blanket_chain` (bound through a blanket trait impl). The same table feeds
`validate_where_constraints_for_call`'s marker check, the overload selector's where-trait ids, and
the deferred trial's stamped binders, which were empty for the same reason.
