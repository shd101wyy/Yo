# An await of an `unsafe(...)`-wrapped call is not fused

**Severity:** S3: the program is right, but each such await runs its callee's `io.async` block as a future of its own instead of in the caller's frame.

- **Status:** fixed in the PR that lands VERDICTS-112 Generation A (v0.2.93). In v0.2.92 the form is legal and rare; the sweep of that PR writes it in std's own I/O awaits.
- **Found:** 2026-12-23, by the CLI case `a-scoped-child-costs-no-cell` on the swept tree: `embedded_starts` 6 to 8, `fused_awaits` 5 to 3.

## Reproducer

`tests/cli-cases/async-await-fusion-through-unsafe`: `e.await(unsafe(read_through(p, e)))`, where `read_through` is a single-await wrapper. `YO_DEBUG_FUSION=1` printed `no io.async wrapper callee`.

## Root cause

The evaluator records a fusion verdict on the call (`record_await_fusion_candidate`). `fused_await_site` (`src/codegen/exprs/async.yo`) and `_report_await_fusion` (`src/codegen/async/state-machine.yo`) looked it up under the await's operand, which is the `unsafe(...)` node.

## Fix

Both read the operand through `ast_expr_strip_unsafe`. The wrap shares its operand's `ExprInfo`, so the lowering is the one the bare call gets.
