# A local `::` function cannot see the enclosing function's parameters or locals

**Severity:** S2 — a valid program is rejected (E0401 "Variable … not found") when a `::` definition written inside a block body reads a parameter or a local of the enclosing function. The same body written as a capturing closure is accepted, and a local `::` definition that reads a **module-level** name is accepted, so the failure is specific to the enclosing frame. The workaround is to rewrite the definition as a typed capturing closure (`(f : Impl(Fn(…) -> …)) = ({ … }(…) => …)`), which stores the same body in a different slot and changes what the value is.

- Filed: 2026-12-03, finding 2 of the SICP feasibility audit (`plans/backlog/SICP_IN_YO.md`). Found while writing SICP §1.1.7's internal definitions (`good-enough?` / `improve` / `sqrt-iter` inside `sqrt`) in their natural form.
- Status: open.
- No duplicate: `issues/` holds no doc about block-level `::` scoping. The nearest neighbours are about the *order* rules of module-level definitions (`plans/reference/LAZY_TOPLEVEL_BINDINGS.md`), not about which frame a block-level definition is evaluated in.

## Reproducer

`issues/repros/2026-12-03-a-local-definition-cannot-see-the-enclosing-parameters-or-locals.yo`:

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

Expected: both assertions hold.

## Output

v0.2.82 seed, 2026-12-03:

```text
error[E0401]: Variable "k" not found.
  --> …/2026-12-03-a-local-definition-cannot-see-the-enclosing-parameters-or-locals.yo:7:26
  |
7 |   bump :: (fn() -> i32)((k + i32(1)));
  |                          ^
help: did you mean "?"?
help: run `yo explain E0401` for more information
yo: error: check: 1 file(s) failed evaluator coverage
```

With the first function removed, the same error fires for `n` at line 12, so it is not about parameters alone.

What does work, so the report is not overstating the gap:

- a local `::` **function** that reads a **module-level** name — accepted and runs;
- a local `::` binding (`a :: i32(2)`) read by a **later** local `::` function — accepted and runs;
- a **backward** reference to an earlier sibling (`double` then `quad` calling `double`) — accepted and runs;
- recursion inside a local `::` function **via `recur`** — accepted and runs;
- the same body as a typed capturing closure — accepted and runs.

What does not work, beyond the enclosing frame:

- a **forward** reference to a later sibling (`even` calling `odd` declared below it) — E0401, so a local definition is not order-independent the way a module-level one is (`plans/reference/LAZY_TOPLEVEL_BINDINGS.md`);
- a **self-reference by name** (`fact` calling `fact`) — E0401; the spelling is `recur`, consistent with `docs/en-US/FUNCTIONS.md`'s advice for anonymous bodies.

That second group is a separate, arguably intended limitation (block statements are evaluated in order, as `docs/en-US/MODULES.md` says of module statements), and is listed here only so the fix for the enclosing frame is not mistaken for a fix for it.

## Root cause (first pass)

The tick for a block body (`evaluate_begin`, `src/evaluator/exprs/begin.yo`) pushes a fresh frame; when the statement is a `::` definition, the definition's body is evaluated in the environment **at the point of the definition**, and that environment carries the block's own bindings and the module's, but not the enclosing *function's* parameters — those live in the function's call frame, which the block frame's parent chain does not include (an `anonymous-module`/block scope is parented to the module env, not to the call frame). The evaluator's own behaviour confirms the shape: a module-level name resolves, a sibling defined earlier in the same block resolves, and the enclosing function's names do not.

That same call frame is exactly what a closure's capture record is built from, which is why the closure spelling works: the closure is evaluated by the same block, but its capture resolution reads the enclosing frame by a path the `::` definition path does not use.

The fix direction is therefore to make a block-level `::` definition evaluate its body in the block's frame **whose parent is the enclosing call frame**, exactly as a closure literal in the same position does — the evaluator already has that environment; the `::` path is passing a different one. If the language does not intend block-level `::` definitions to close over the enclosing frame (see the question below), the fix is instead a diagnostic at the definition that says so and names the closure form, so E0401 stops pointing at an innocuous identifier.

## Open question

Which is intended? Two coherent answers, and the plan doc picks one:

1. **Close over it** (lexical scoping, as every expression in the block already does): the definition sees the enclosing frame, and the diagnostic above disappears. This is what makes SICP §1.1.7's internal definitions writable in their natural form, and what a reader of the block expects.
2. **Do not close over it** (a block-level `::` definition is a compile-time item, like a module-level one, and compile-time items do not depend on run-time frames): then E0401 is correct in kind and wrong in message, and the fix is a dedicated diagnostic naming the closure form.

Option 1 is the recommendation: the block's other statements are all lexically scoped to the enclosing frame, and a reader has no way to tell that `bump :: (fn() -> i32)((k + 1))` is the one construct in a block body that does not close over `k`.

## Test

The reproducer becomes a case in `tests/local-functions.test.yo` (new file, or the nearest existing block-scoping test). It fails at `yo check` before the fix and passes after it, and a second case pins the "module-level name and sibling definitions still resolve" half so the fix does not turn the block frame into the module frame.
