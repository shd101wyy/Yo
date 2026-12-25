# `check` counts every file after a failed one as failed

**Severity:** S3 — the summary of a `yo check` of several files is wrong after the first failing file: a later
file that evaluates without an error is counted as failed (`0/2 file(s) passed`). The exit code is already
non-zero, and the diagnostics name the right file.

**Found:** 2026-12-25 by the `ir-spine` lane, beside
`issues/fixed/2026-12-25-check-refuses-a-caller-of-a-function-of-a-file-named-earlier-on-the-command-line.md`.

## Reproducer

```yo
// bad.yo
Counter :: struct(n : i32);
bump :: (fn(c : &mut Counter) -> unit)({
  c.n = (c.n + i32(1));
});
main :: (fn() -> unit)({
  a := Arc.new(Counter(n : i32(4)));
  bump(&mut a.*);
});
export(main);
```

```yo
// plain.yo
one :: (fn() -> i32)(i32(1));
export(one);
```

With v0.2.93:

```text
$ yo check bad.yo plain.yo
error: Cannot pass a mut argument rooted in atomic object 'a' (type Arc(Counter)) outside `unsafe(...)`: the callee may write through that mut parameter. […]
  --> bad.yo:7:14
  load     fn@bad.yo:4 [verify+] — the body did not load, so nothing runs it: body's definition-time evaluation failed (swallowed at load): error: Cannot pass a mut argument […]
yo: error: check: 2 file(s) failed evaluator coverage
check: plain.yo — evaluator OK
check: 0/2 file(s) passed

$ yo check plain.yo bad.yo
error: Cannot pass a mut argument rooted in atomic object 'a' (type Arc(Counter)) outside `unsafe(...)`: the callee may write through that mut parameter. […]
  --> bad.yo:7:14
yo: error: check: 1 file(s) failed evaluator coverage
check: plain.yo — evaluator OK
check: 1/2 file(s) passed
```

`plain.yo` imports nothing of `bad.yo`. It is reported `evaluator OK` and counted as failed.

## Root cause

Not traced. The `load … the body did not load` line is the report of a body whose definition-time evaluation
failed; it is printed for `bad.yo`'s `main` only when a file follows `bad.yo`, which suggests that the list of
bodies that did not load is not cleared between the files of one `check`, and that a file judged with such a
body in the list is counted as failed.
