# The parser internal test reads a token member through its `Rc` handle, so the file does not compile (E0623)

**Severity:** S3. One test file of the compiler's own suite does not compile, so none of its 102 tests ran. No compiler or std behaviour is wrong.

Found 2026-11-29 while gating VERDICTS-78 Q3 PR 2 (lane v81-display-pr2) on develop `cd1d85ea4`.

## Error

`yo test ./tests/internal/parser.test.yo --parallel 1` (tree-built binary):

```text
error[E0623]: `t` has type `Rc(TokenData)`, which has no member "value"; its payload `TokenData` has one. `.` does not read through a handle.
   --> ./tests/internal/.yo_selftest_batch_1340619_1_0.yo:27:108
   |
27 | _d47_marked :: (fn(name : &(AstExpr)) -> bool)(begin(t := ast_expr_token(name), is_mut_binding(&(t), &(((t.value).(*))))));
   |                                                                                                            ^^^^^
help: write `t.*.value`: `t.*` names the payload (`yo fix` applies this)
help: run `yo explain E0623` for more information
yo: error: test: ./tests/internal/parser.test.yo — 0 of 100 tests in this batch ran: the batch failed to compile (exit != 0).
```

The source line is `tests/internal/parser.test.yo:1244`, in `_d47_marked`: `is_mut_binding(&t, &t.value.*)`.

## Root cause

VERDICTS-73 F1 (#2119, `d7b564754`) spelled this line `&t.*.value.*`. VERDICTS-78 Q3 PR 1 (#2147, `cd1d85ea4`) turned it back into `&t.value.*`.

PR 1 was developed stacked on the F2 branch, where this file still had F2 leftovers. One of its commits changed the line back to that branch's text, as part of "leave tests/internal's F2 leftovers to the F2 lane". After F2 landed, PR 1 was rebased onto develop, where F1 had already fixed the line. The rebase reapplied that commit's diff, and the result was the unstarred spelling. `git log -S'is_mut_binding(&t, &t.value.*)'` lists `cd1d85ea4`.

PR 1's re-gate after the rebase ran the language tests it had changed, cli-diff and the checks, but not `tests/internal/parser.test.yo`. `yo check ./src` does not read test files. So the regression went into develop unnoticed.

## Does develop's CI catch it

Yes. The "Compiler internal tests (tests/internal, self-hosted differential shard N)" jobs run every `tests/internal` file under `/tmp/yo-stage1`. That binary is built from the tree's own `src/` and `std/`, so it reports E0623 here.

- The `test.yml` run on `cd1d85ea4` (46166762662) was cancelled when a newer push superseded it.
- The run on `7995dd202` (46167688047) was still in progress when this was found.

So the failure had not been reported yet. It was not missed.

## Fix

`yo fix` gives the repair: `&t.*.value.*`. It is the file's only E0623 site.

## Test

The file itself is the test. Before the fix, it compiles none of its tests. After the fix, `yo test ./tests/internal/parser.test.yo --parallel 1` runs all 102 tests, and all of them pass.
