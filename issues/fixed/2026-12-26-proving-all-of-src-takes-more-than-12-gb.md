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
| `yo check ./src --report` (Linux, 2026-12-26, 0454cd98b6 with time marks) | stopped after 6,921 of 14,065 functions | 12.2 GB |

## Reproduce

```bash
/usr/bin/time -v yo check ./src --std-path ./std --report
```

## Where the memory goes

Sampled every 3 to 15 s, with a mark at each step (0454cd98b6 and the measuring commits on top of it):

- **The peak is before the first proof.** While `src` is evaluated and lowered, the process grows to 6.8 GB, and then twice within three minutes
  of CPU time jumps up, the second time to 12.3 GB, for less than a minute each. Then it is back at 7 GB.
- **The proofs keep nothing.** Over the 6,921 functions the process stays between 7.1 and 9.3 GB.
- Taking the 39,041 kept bodies (2.9 million statements) added 0.5 GB, because the list was copied. Since #2786 it is moved.
- A plain `yo check ./src` ends at 5.7 GB and has no such jump. So lowering the bodies and keeping them costs about 1 GB, and the jump comes on top.

## Cause

**Of the jump** (2026-12-27): the validator of lowered bodies. Six stack traces of a run above 7.7 GB were all in `validate` and `report_v8`,
most of them in `_solve_forward` (`src/yir/validate.yo`), which kept a set of bits for every statement, each as wide as three bits a local
(rule V6) or a bit a place and variant (V7, V8). That is statements times locals, and one body is very large: `decode_named_entity` and
`lookup_emoji` of markdown-yo, which `src` uses, are one `match` over all names each, about 200,000 statements. The entity table alone shows it:

| `yo check entities.yo` (16c4404729) | Peak memory |
| --- | --- |
| no body lowered | 347 MB |
| every body lowered (`YO_YIR=all`) | 3,209 MB |

**Of the rest**: the growth from 5.7 to about 7 GB while `src` is evaluated and lowered is the kept bodies and is not explained further.

## Fix of the jump

A state is kept for the first statement of each run of statements alone, and a set is a tree of shared nodes (`src/yir/bits.yo`): a copy shares
them, and what a branch costs is what it changes. `tests/internal/yir-growth.test.yo` compares a body with one of twice the branches.
With it the entity table takes 406 MB, every body lowered. `yo check ./src --report` stayed at 8.6 GB in a run that was stopped after 3 hours
of CPU time, before its end: the memory is no longer what stops it, the time is.
