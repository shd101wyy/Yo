# `--report` leaves out the asserts of a body the prover skips

**Severity:** S3

**Fixed** (v0.2.99): a skipped body lists its calls of `assert` by the rule that the walk uses
(`_is_user_assert`). Test: `asserted_wrong` in `tests/prove-yir/not-tried.yo`.

When the prover does not follow a body at all, `--report` lists the body's
`ensures`, overflow and other checks as `runs (not tried: …)`, but not its calls of
`assert`. The counts in the line `contracts:` are too low by as many. A check
that is not listed is never taken for proved, so nothing is erased by it.

```yo
{ assert } :: import("std/assert");
f :: (fn(p : u32, ensures(r > u32(9))) -> (r : u32))({
  unsafe(asm("nop"));
  assert(p < u32(7), "with asm");
  p + u32(1)
});
main :: (fn() -> unit)({
  _s := f(u32(1));
});
export(main);
```

`yo compile a.yo --report --skip-c-compiler`, with the compiler of 22ac95aef5:

```
a.yo:2:29: f: ensures: runs (not tried: the prover does not know what inline assembly does)
a.yo:5:6: f: overflow: runs (not tried: the prover does not know what inline assembly does)
contracts: 2 check(s): 0 proved (set e3b0c442), 2 not proved; every check still runs
```

Expected: a third row, `f: assert: runs (not tried: …)`, and `3 check(s)`.

The same happens in the body of a task, a generator or a coroutine for as long as the
prover skips those.

## Root cause

`body_obligations` (`src/verifier/yir/gen.yo`) collects the `.Check` statements of a
body for which `skip_reason` has an answer. A call of `assert` is not a `.Check`
statement but a call, which only the walk (`_user_assert`) turns into an obligation,
and there is no walk of a skipped body.

## How it was found

`scripts/proved-checks-fuzz.py` with generated tasks, generators and coroutines:
"the check at … failed and is not in the report" (seed 30007).
