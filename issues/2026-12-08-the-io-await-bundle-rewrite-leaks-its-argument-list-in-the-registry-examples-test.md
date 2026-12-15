# The `io.await` bundle rewrite leaks its argument list in the registry-examples test

**Severity:** S3 — a local `yo test tests/internal/diagnostics-registry-examples.test.yo` fails on a LeakSanitizer report of compiler allocations (about 62 KB in 1,400 allocations). CI runs with `YO_TEST_LEAK_VERDICT=0`, so CI does not see it.

Filed 2026-12-08 by lane v86-e5 (ERRORS_AS_VALUES E-5) while gating E-5b. The leak is on develop as well and is not caused by E-5.

## Reproducer

The test is the reproducer. It loads every `yo explain` example through `mm_load_file` with one compiler in one process:

```bash
yo build --std-path ./std
YO_STD=$PWD/std yo-out/x86_64-unknown-linux-gnu/bin/yo test tests/internal/diagnostics-registry-examples.test.yo --parallel 1 -v
```

The output, the same on develop `e02b4b9b1` (stage 1 of develop's `src/`) and on E-5b `f3cd5fb85`:

```
  ✗ every registry example reproduces its code, and every good example loads clean
    Memory leak detected:
    ==892619==ERROR: LeakSanitizer: detected memory leaks
    Direct leak of 4064 byte(s) in 127 object(s) allocated from:
    ...
    SUMMARY: AddressSanitizer: 63408 byte(s) leaked in 1407 allocation(s).
1 failed
```

E-5b's run reports 62,768 bytes in 1,393 allocations; it loads fewer examples because E0627 and E0932 are retired. No assertion fails; the only failure is the leak verdict. `YO_TEST_LEAK_VERDICT=0` makes the run pass.

*2026-12-15 (lane `v0290/p1b1b`):* on the v0.2.89 integration chain `707fca59c`, its own stage 1 reports 94,908 bytes
in 1,821 allocations (the test's assertion passes); the `p1b1b` head reports 94,732 bytes in 1,817, so the change is
not that lane's.

## Where the leak is allocated

The largest block is 127 direct leaks of 32 bytes. The test was rerun with `YO_KEEP_BATCH=1` and the frames were symbolized with `addr2line` against the kept batch binary, then each frame was matched to its C function. The allocation is the `ArrayList(AstExpr).push` buffer of `ra_args`, in `src/evaluator/calls/function.yo` (`_evaluate_function_call_unanchored`, the E-6a bundle rewrite):

```yo ignore
ra_args := args.clone();
ra_args.push(clone_expr_fresh_ids(&ra_recv));
...
ra_call := Rc.new(AstExprNode.FnCall(ra_id.*, Rc.clone(ra_fb.*), Rc.new(ra_args), ra_infix.*, Rc.clone(ra_tok.*)));
note_rewritten_node(&ra_call);
```

This code rewrites `io.await(f)` to `io.await(f, io)`. The indirect leaks of 56 and 32 bytes, about 125 objects each, are the `AstExprNode`s held by that list.

## Root cause (not yet confirmed)

`note_rewritten_node` stores `ra_call` in `g_rewritten_nodes` (`src/expr.yo`). That map is a global that is never cleared, so an entry still in it is reachable and would not be reported. The report therefore points at a node that was removed from the map. Either:

- **Overwritten entry not dropped.** An entry is replaced (`m.insert` on an id already present, when the same call is evaluated again). The returned old value `_old` is then dropped without dropping the `ArrayList` inside its `Rc`.
- **Node never stored.** The rewritten node's argument `Rc` is never stored at all.

The direct leak is the list buffer, not the `Rc` box. That suggests the box is freed without running its contents' drop. The next step is to count the `insert`s that return `.Some` in this test.

## Test

The test is `tests/internal/diagnostics-registry-examples.test.yo`, run without `YO_TEST_LEAK_VERDICT=0`. It fails before the fix and passes after.
