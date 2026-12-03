# A local `fn` definition silently reads a shadowed module-level name, and is a bare E0401 otherwise

**Severity:** S2 — an invalid program is accepted and reads a different variable than the one in scope: a `fn` definition written in a block body that names a parameter or local of the enclosing function reads the **module-level** binding of the same name when there is one (`101` and `501` where a reader expects `8`). When there is none, the program is rejected with a bare E0401 "Variable … not found" that does not name the rule or the closure form.

- Filed: 2026-12-03, finding 2 of the SICP feasibility audit (`plans/backlog/SICP_IN_YO.md`). Found while writing SICP §1.1.7's internal definitions (`good-enough?` / `improve` / `sqrt-iter` inside `sqrt`) in their natural form. Rewritten the same day after the design ruling: the non-capture is by design, the bug is the silent rebinding and the missing diagnostic.
- Status: **fixed** 2026-12-03 (branch `v0284/e0408`): option 2 below, the new diagnostic E0408. See "Fix".
- No duplicate: `issues/` holds no doc about block-level `::` scoping. The nearest neighbours are about the *order* rules of module-level definitions (`plans/reference/LAZY_TOPLEVEL_BINDINGS.md`), not about which names a block-level definition sees.

## Reproducer

`issues/repros/2026-12-03-a-local-fn-definition-silently-reads-a-shadowed-module-level-name.yo`, the rejected shape:

```yo
{ assert } :: import("std/assert");

outer_param :: (fn(k : i32) -> i32)({
  bump :: (fn() -> i32)(k + i32(1));
  bump()
});
outer_local :: (fn() -> i32)({
  n := i32(7);
  bump :: (fn() -> i32)(n + i32(1));
  bump()
});
main :: (fn() -> unit)({
  assert(outer_param(i32(7)) == i32(8), "param");
  assert(outer_local() == i32(8), "local");
});
export(main);
```

`issues/repros/2026-12-03-a-local-fn-definition-silently-reads-a-shadowed-module-level-name-shadowing.yo`, the silent shape (module-level `k` and `late` exist):

```yo
{ println } :: import("std/fmt");

k :: i32(100);
outer :: (fn(k : i32) -> i32)({
  bump :: (fn() -> i32)(k + i32(1));
  bump()
});
outer2 :: (fn() -> i32)({
  late := i32(7);
  bump :: (fn() -> i32)(late + i32(1));
  bump()
});
late :: i32(500);
main :: (fn() -> unit)({
  println(outer(i32(7)));
  println(outer2());
});
export(main);
```

Expected: E0408 at each of the two uses, in both programs. The `->` anonymous literal already has a dedicated rejection ("A regular function (using ->) cannot capture outer runtime variables: k.", `src/evaluator/values/anonymous-function.yo`); the `(fn(...) -> R)(body)` form falls through to E0401.

## Output

v0.2.82, 2026-12-03, the rejected shape:

```text
error[E0401]: Variable "k" not found.
  --> issues/repros/2026-12-03-a-local-fn-definition-silently-reads-a-shadowed-module-level-name.yo:9:25
  |
9 |   bump :: (fn() -> i32)(k + i32(1));
  |                         ^
help: did you mean "?"?
help: run `yo explain E0401` for more information
yo: error: check: 1 file(s) failed evaluator coverage
```

With the first function removed, the same error fires for `n`, so it is not about parameters alone. The `help: did you mean "?"?` line is a separate defect, filed as `2026-12-03-the-e0401-did-you-mean-help-suggests-operator-names.md`.

The silent shape passes `yo check` and, compiled and run, prints:

```text
101
501
```

What is accepted today, so the report does not overstate the gap:

- a local `fn` definition that reads a **module-level** name (no enclosing local or parameter of that name);
- a `comptime` parameter, a `generic(...)` binder, and earlier local `::` constants and types of the enclosing scope;
- a **backward** reference to an earlier sibling definition;
- recursion inside a local `fn` definition **via `recur`**;
- the same body as a closure: `bump := Impl(Fn() -> i32)(k + i32(1))` is accepted and runs.

The `:=`-bound form `bump := (fn() -> i32)(k + i32(1))` fails exactly as the `::` form does: the rule belongs to the `fn` literal, not to `::`.

Two further limits of block-level definitions are **not** part of this issue: no forward reference to a later sibling (declare, then assign: `tests/fn.test.yo:641`), and no self-reference by name (filed separately as `2026-12-03-a-local-fn-definition-cannot-call-itself-by-name.md`).

## Root cause

The run-time bindings are removed on purpose, not mis-parented. `_build_def_time_body_env` takes `strip_outer_runtime`, "outer RUNTIME locals are invisible to a regular (non-closure) fn", and `_share_def_time_frames(env, strip)` keeps only frame 0 plus `is_compile_time_only` and `is_module_level` bindings (`src/evaluator/calls/function-type.yo`, set from `ctx.is_evaluating_function_body_or_async_block.is_some()`). Name resolution then falls through to frame 0, which finds the module-level binding of the same name (the silent shape), or to a miss (E0401). The rule is pinned by `tests/fn.test.yo` (`comptime_expect_error(x + a, "Variable \"a\" not found"); // a `fn` literal does not capture`) and stated in `.github/instructions/yo-syntax.instructions.md` and `pack/context.md`. What is missing is the check that notices the shadowed run-time binding.

The type spelled on the literal decides: `fn(...) -> R` is one C function pointer, `Copy`, with no room for an environment, so a captured `k` would change the binding's type. `::` inside a block already means "compile-time value" (`n :: (k + i32(1))` is "Expected compile-time value"). Codegen emits a local item as a top-level `static inline` C function, so re-parenting the block frame, the first idea, would pass `yo check` and then emit a C function that names an undeclared local.

## Decision

Option 2: a `fn` definition does not close over the enclosing function's run-time names, and the missing diagnostic is added.

1. The rule is the `fn` literal's and already stated and tested; the closure twin `f := Impl(Fn(...) -> R)(body)` captures by value and is the spelling for a capturing local function.
2. Option 1 (close over it) would make a function the one `::` binding allowed to hold run-time state, would need a second ownership discipline (a by-value capture, or an implicit borrow capture the capture-list design rejects), and codegen emits no environment for an item.
3. A diagnostic on the lookup miss is not enough: it must run on name resolution, because the shadowed-module-name shape never misses.

New code **E0408** ("A `fn` definition cannot capture outer runtime variables: k."), fired on a name read or written in a nested definition's body that resolves lexically, at the definition site, to a run-time parameter or local of an enclosing function. It covers the miss (today's E0401), the silent rebinding to a module-level name, and the write `x = v` to an enclosing local; the `->` literal's existing rejection gains the same code; no `yo fix`, since there are two candidate repairs (pass the value as a parameter, or write a closure). No program that means what it says changes meaning; shapes like the second reproducer become errors with no deprecation window.

## Fix

E0408 (`E_FN_DEFINITION_CAPTURES`, `src/diagnostics.yo`, with its two-language `yo explain` entry) is raised by name resolution:

- `FuncOrAsyncBlockCtx` (`src/evaluator/context.yo`) carries a `FnDefSite` while the body of a `fn` definition written in a function body is evaluated: the definition-site scope, unstripped (the caller's live frames, since the body is evaluated at the definition; for a definition inside another one, the outer site's frames for the shared prefix and the middle body's own frames above it), the caller's frame count and its innermost frame's id. `create_function_body_evaluation_context` inherits it, so a closure or block inside the item's body is checked too; `calls/function-type.yo` sets it for the concrete body evaluation and the deferred-generic trial, and clears it for the forward-declaration re-run (whose caller env is the fill site, not the definition).
- `fn_definition_capture` (context.yo): a name the stripped body env found in the definition's own frames is never a capture. Otherwise (a miss, a hit in a stripped copy of a caller frame, before a miss forces a pending module-level definition) the name is looked up in the definition-site scope; a run-time binding there that is not the one found is the capture. The stripped frames share `Variable` handles with the caller's, so the comparison is by variable id.
- `raise_fn_definition_capture` (`exprs/identifer-and-operator.yo`) raises it for a read; `exprs/assignment.yo` calls it for a write `x = v`. The definition is marked unemittable (`mark_fn_unemittable`) unless the error is caught by a `comptime_expect_error` argument, whose expression is not emitted.
- E0408 joins the swallow classes a definition-time trial re-raises (`_hard_swallow_classes`), so a generic local item and a closure inside one report it.
- The `->` literal's existing rejection ("A regular function (using ->) cannot capture outer runtime variables") carries E0408 too.

Both reproducers are E0408 at each use now; the shadowing one no longer compiles to the program that printed `101` and `501`.

## Test

`tests/fn.test.yo`, the "function scope" arm of "Test simple functions": the rejections (a local read, a parameter read, the write `w = i32(12)`, a `:=`-bound `fn` literal, a definition two deep reading both the outer and the middle function's parameter, a generic local item, a closure inside the item's body, and the shadowing shape through a parameter, with the module-level `fn_scope_k` above the test), each as a `comptime_expect_error` on the E0408 text, and the acceptances that must not regress (a `comptime` parameter, a `generic(...)` binder, a local `::` constant and type, the item's own parameter named like the enclosing one, a compile-time local of a middle function shadowing an outer run-time one), each called and asserted. Before the fix the rejections fail on their text (E0401's "Variable … not found") and the shadowing case fails because nothing is raised. Two cli-cases pin the code, the position and the help line: `tests/cli-cases/check-fn-definition-reads-an-enclosing-local` (a parameter, the first reproducer) and `tests/cli-cases/check-fn-definition-reads-a-shadowed-module-level-name` (a local shadowing a module-level binding bound below the function, the second reproducer's `late`; before the fix it passed `check`). The local-shadowing shape cannot be a `yo test` arm: a test batch binds every module-level name before the bodies run, and a `:=` local may not shadow a module-level binding the module already holds ("variable shadowing is not allowed"). For the same reason a module-level name whose namesake `:=` local is bound after the definition cannot be written at all.
