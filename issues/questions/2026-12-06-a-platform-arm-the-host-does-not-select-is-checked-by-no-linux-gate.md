# A platform arm the host does not select is checked by no Linux gate

**Kind:** design question — an open decision, not a defect: `cond` is right to
evaluate one arm; what is missing is a gate for the other one.

**Found**: 2026-12-06, in the v0.2.85 campaign's integration dry run. A branch
whose `check ./src` was green (272 of 272 files, with the seed and with the
tree's stage 1) held a two-argument `write_string` in the Windows arm of
`main`'s `_relink_default_yo`. **Status**: OPEN — that line is fixed; the gate
is not.

## Symptom

The same wrong call, once per arm of a platform condition (the file is
`tmp/arm-probe.yo`, so the line numbers below are the block's):

```yo
{ write_string } :: import("std/fs");
{ Path } :: import("std/path");
{ platform, Platform } :: import("std/process");
{ println } :: import("std/fmt");
{ String } :: import("std/string");

windows_arm :: (fn(io : Io) -> unit)({
  if(platform == Platform.Windows, {
    io.await(write_string(Path.new("x.txt"), "hi"));
  }, {
    println(String.from("unix arm"));
  });
});

linux_arm :: (fn(io : Io) -> unit)({
  if(platform == Platform.Windows, {
    println(String.from("windows arm"));
  }, {
    io.await(write_string(Path.new("x.txt"), "hi"));
  });
});

export(windows_arm);
export(linux_arm);
```

`yo check` of that file on a Linux host (the v0.2.84 seed and a stage 1 built
with it agree):

```
error[E0603]: Argument count mismatch: expected 3, got 2
   --> tmp/arm-probe.yo:19:14
yo: error: check: 1 file(s) failed evaluator coverage
```

Line 19 is the unix arm of `linux_arm`. The call on line 9, in the Windows
arm, is not reported: with `linux_arm` removed the file checks green (rc=0,
`evaluator OK`).

## Why

`platform` is the HOST's platform: `platform :: __yo_process_platform()`
(`std/process/index.yo`). `if(...)` becomes `cond(...)` at parse time, and
`cond` evaluates only the arm its compile-time condition selects. That is the
property which lets one source name an API that exists on one platform only.
On Linux every `Platform.Windows` and `Platform.Macos` arm — the two
`if(platform == ...)` forms and the arms of `match(platform, ...)` alike — is
therefore never evaluated: no type check, no argument count, no coverage.
`--target` does not change it: the condition does not read the target triple.

## Consequence for the gates

Every gate that runs on Linux is blind to a changed line inside such an arm:
the seed's and the tree's `yo check`, `yo compile`, the `tests/internal` files
(they evaluate the worktree's `src/`), the cli-cases and the language tests.
Only `native.yml`'s macOS and Windows legs evaluate those arms, and a pull
request does not run `native.yml` (`AGENTS.md`: PRs do not run it;
`gh workflow run native.yml --ref <branch>` does). A slip there passes every
Tier 1 gate and fails develop's native battery after the merge.

The campaign's slip came from where the tools cannot look either: a lane
converted that await by hand because `yo fix --future-io-row` does not find a
site in an arm the host never evaluates
(`issues/fixed/2026-12-06-yo-fix-future-io-row-leaves-an-await-in-an-arm-the-host-never-evaluates-and-reports-nothing.md`),
and dropped the io-builtin's own `io` argument instead of the await's second
one.

## Recommendation

- **Now, with no compiler change: a flipped-condition check for a diff that
  touches a platform arm.** In a scratch copy of the tree invert the platform
  conditions (every `platform == Platform.X` to `!=` and the reverse, in one
  pass, so that an arm and the definitions it alone selects are chosen
  together) and run `yo check` on the changed files on the Linux host: the arm
  the host never takes is then the one it takes. A scan of the diff for changed
  lines inside such an arms decides when it is needed; in the v0.2.85 campaign
  one arm qualified. Add it to Tier 1 for those diffs, beside dispatching
  `native.yml` on an integration branch before it merges.
- **The durable fix: `check` evaluates as another host.** `__yo_process_platform()`
  returns an override (`yo check ./src --host-platform windows`, and the same
  for `macos`), so every condition selects as that host would, the arm and the
  definitions only it can see together. `check` evaluates and needs nothing
  from the real host for that; the CI Linux job can then run the three.
  Evaluating *every* arm unconditionally is not enough on its own: an arm may
  name a definition that exists only under its own condition.
