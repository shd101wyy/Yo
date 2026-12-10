# The P-1 getter sweep raises the allocation count of `check src/main.yo` by 6.4%, and the extra calls explain under a fifth of it

**Severity:** S3 — a compile-time cost with no wrong output: `check src/main.yo` makes 370M more allocation calls after #2371, which put develop's evaluator work ratchet within reach of its +5% ceiling (it failed at `7d93bd037` and `acbe87e5e`, +5.3%, and passes again at `231ff12e0`, +4.39%)

**Found:** 2026-12-10, attributing develop's ratchet failure in battery 48458761476 (the v87-fixdev lane).

## What was measured

Develop battery counts of `check src/main.yo` (`scripts/bootstrap/eval_work_ratchet.sh`; both runs agree in each), against the baseline 5,912,245,043:

| Head | Run | Count | Step |
| --- | --- | ---: | --- |
| d0d014b32 | 48252508416 | 5,821,116,783 | -1.5% |
| 6fd6298e4 | 48262283118 | 6,191,379,839 | +6.36%: #2369, #2370 (docs), **#2371 (P-1, getters lend)**, #2372 (docs) |
| cf28ef9c6 | 48424973558 | 6,191,379,049 | flat (the v0.2.86 cut) |
| 286741545 | 48452660381 | 6,225,511,861 | +0.55%: the v0.2.87 batch (#2378–#2385, RV-6 #2387); the ratchet fails |
| acbe87e5e | 48469658874 | 6,227,986,296 | fails (+5.34%) |
| 231ff12e0 | 48487907191 | 6,171,845,805 | -0.9% (RM-3 #2394, #2395, #2396); passes (+4.39%) |

The only step is #2371. Its count is the checker's work on the new source, not a change in the checker: CI's stage-2 C of d0d014b32 and of 6fd6298e4, each rebuilt on the C library's malloc (the job's method, local box), give the same count on the same tree, to the call:

| binary \ tree | d0d014b32 | 6fd6298e4 |
| --- | ---: | ---: |
| d0d014b32 | 5,821,944,281 | 6,192,276,288 |
| 6fd6298e4 | 5,821,944,281 | 6,192,276,288 |

## What it is not

#2371 rewrote about 6,500 call sites in `src/` from one call to two (5,961 `.cloned()` and 516 `.copied()` added after `.get(i)`/`.last()`). Synthetic files measured with the same binaries (allocation calls per site, over a `xs.len()` site as the zero):

| shape (40 to 400 sites) | before (`get_cloned`, `get`) | after (`.get(i).cloned()`/`.copied()`) |
| --- | ---: | ---: |
| one function, one `ArrayList(String)` | 200 | 2,030 |
| one function, each site on its own local list | 2,200 | 5,200 |
| `HashMap(String, String)`, each site on its own local map | 2,100 | 6,800 |
| one site per distinct element type (40 struct types) | 61,000 per type | 123,000 per type |

At these rates the 6,500 sites cost about 20-30M calls, and a few hundred new `Option(&T)` element types another 20M or so: well under a fifth of the 370M step.

## Root cause

Not pinned. The step is in what the checker does with #2371's source (src/ and the 27 std files it changed), and it does not reproduce in small files. The next step is a sampling allocation profile of ONE binary over both trees (an `LD_PRELOAD` backtrace every 16381st call, as in #2148): emit the stage-2 C of 6fd6298e4 with `--line-directives`, build it on libc malloc with `-gline-tables-only`, sample `check src/main.yo` in the d0d014b32 and 6fd6298e4 trees, and diff the per-function totals.

## Status

Open. The ratchet's baseline was not moved: develop passes again at 231ff12e0, with 1.0 percentage point to the ceiling.
