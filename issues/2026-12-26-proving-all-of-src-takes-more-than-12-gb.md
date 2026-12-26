# Proving the checks of all of `src` takes more than 12 GB

**Severity:** S3 — `yo check ./src --report` needs more memory than many machines have; the command proves only on
request, and no verdict is wrong. It blocks proving by default.

## What was measured

| Command | CPU | Peak memory |
| --- | --- | --- |
| `yo check ./std` (Linux, 2026-12-26, 0454cd98b6) | 183 s | 0.6 GB |
| `yo check ./std --report` (the same) | 1,810 s | 2.2 GB |
| `yo check ./src` (Mac, 2026-12-26) | 491 s | 5.9 GB |
| `yo check ./src --report --proofs-to <file>` (Linux, 2026-12-26) | stopped at 2 h 21 min, not finished | 12.5 GB when it was stopped |

The last run also had `--proofs-to`, which keeps every theorem's text until the end, so it is not known how much of the
12.5 GB a run with `--report` alone takes.

## Reproduce

```bash
/usr/bin/time -v yo check ./src --std-path ./std --report
```

## Cause

Not known yet. The question is whether memory grows with the number of functions proved, that is, whether something is
kept from one function to the next: the lowered bodies are kept on purpose (a caller reads its callee's), and the
prover's terms should not be.

## Next

Measure without `--proofs-to`, with the resident size after each function, and split it into the evaluator's part, the
kept bodies and the prover's part.
