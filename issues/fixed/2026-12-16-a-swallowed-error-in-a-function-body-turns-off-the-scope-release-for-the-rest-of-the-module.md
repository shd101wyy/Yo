# A swallowed error in a function body turns off the scope release for the rest of the module

**Severity:** S3 — no body evaluated after the first swallowed one is released: its envs stay alive, and every test after that point in a file runs codegen on live envs, so a scope-release bug cannot fail there.

**Fixed:** 2026-12-28. The depth goes back and the body's records are released before its error leaves `evaluate_begin_expression`.

Found while fixing
`issues/fixed/2026-12-16-a-record-destructure-after-an-await-in-an-async-body-binds-a-c-local-the-reads-never-see.md`
(2026-12-16): its regression cases failed as a standalone program and as a small test file, and passed when
appended to `tests/async-await.test.yo`.

## Reproducer

`issues/repros/2026-12-16-a-swallowed-error-in-a-function-body-turns-off-the-scope-release.test.yo`. Run it
with a compiler that still has the destructure bug (the v0.2.89 seed):

```bash
yo test issues/repros/2026-12-16-a-swallowed-error-in-a-function-body-turns-off-the-scope-release.test.yo --std-path ./std --parallel 1
```

The file holds a trait `_FvCounter` whose default `twice` returns an `io.async` (copied from
`tests/async-await.test.yo`), a generic impl of it, and the destructure case after them.

- The run prints `✓ zzdestr`: the destructure bug is hidden.
- With the trait and impl deleted, or moved below the test, it prints `✗ zzdestr`.
- With only the default `twice` deleted, it also prints `✗ zzdestr`.

`YO_DEBUG_SWALLOW=1` shows what `twice` adds: its def-time trial is swallowed.

```text
[anon-swallow] error[E0912]: Cannot return a value holding `self`: the origin names a local of this function, and a result may name only origin parameters or reference-typed parameters' places.
   --> issues/repros/2026-12-16-a-swallowed-error-in-a-function-body-turns-off-the-scope-release.test.yo:12:11
[kept] site=dgc code=E0912 owner=issues/repros/2026-12-16-a-swallowed-error-in-a-function-body-turns-off-the-scope-release.test.yo:11:10
```

`YO_SCOPE_RELEASE=shadow` agrees. The header reports `released=48859 … mismatch=2` with the default and
`released=49041 … mismatch=4` without it. The two extra mismatches are the destructure's (`name=a`), which
the release then checks.

In `tests/async-await.test.yo` the first such trait is `_FvCounter`, at line 2330. A `{ a, b } := p` after an
await placed after it passed on the v0.2.89 seed; the same case placed before it failed.

## Root cause

Confirmed on 2026-12-28 with an image of evaluated std (`plans/backlog/COMPILE_TIME.md` §5): the log of bodies to be released
held 312,111 records when std was evaluated.

`evaluate_begin_expression` (`src/evaluator/exprs/begin.yo`) raises the depth around an outermost function
body, and releases the body when it ends:

```yo ignore
sr_saved_depth := scope_release_depth();
…
scope_release_set_depth(sr_saved_depth + usize(1));
sr_r := try(_evaluate_begin_expression_impl(expr, env_in, ctx, variables_to_add, is_evaluating_function_body_begin_block));
…
scope_release_set_depth(sr_saved_depth);
if(sr_saved_depth == usize(0), {
  scope_release_body(sr_mark, &sr_entry);
});
```

The comment there says the depth is "restored, not decremented, so a throw past this frame cannot pin it".
That holds for a nested body, whose enclosing frame restores its own saved depth. It fails for the
outermost body. When that body throws, `try` returns before the restore, and the depth stays at 1. A
trial that swallows the error (a trait default's def-time trial, `[kept] site=dgc`) carries on with the
depth at 1. Every later outermost body then sees `sr_saved_depth == 1`: it is logged and never released.
Only the next module walk resets the depth (`anonymous-module.yo`, `scope_release_set_depth(usize(0))`).

The infos it logs are also never truncated from `g_scope_log_infos` until an enclosing release runs.

## Fix direction

Restore the depth on the error path too: bind the result, restore the depth, then `try` it. Then decide
what the failed body's logged infos get, either released with the body or truncated.

Turning the release back on for these bodies exposes every test after the first swallowed trial in each
file to the release path. Run the full language suite with the fix, and expect release bugs that this
issue hid to surface.

## Regression test

`tests/cli-cases/a-failed-body-gives-its-scopes-back` compiles one program twice, with the trait before the other functions
and after them, and compares the counts of released records that `YO_SCOPE_RELEASE=shadow` prints. Before the fix they are
23,403 and 23,510.
