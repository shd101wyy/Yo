# Who proves the checks of std in a user's program?

**Kind:** design question — a cost against a promise; it would amend DEFAULT_ON_VERIFICATION D10, a decision of the maintainer.

Touches: DEFAULT_ON_VERIFICATION.D10, PROOF_KERNEL.K-D11

## The question

A build proves the checks of its own package and of no dependency, std included (D10; `_prove_kept_bodies`, `src/cli.yo`). A check goes only
when it is proved in the same build. So when proved checks are erased by default (S6b, v0.3.2), a user's program loses its own checks and
keeps std's: the bound of `xs(i)` inside `ArrayList`, the overflow checks of `String`. The plan has a step for this (SAFE_MODE_5B Phase 3), which
is not started, and says nothing about who pays for the proofs. Raised by issue #2910, finding 7.

## What is known

- A program needs the proofs of the std bodies that it reaches, not of all of std. That is still a lot. A test of 15 lines that counts
  words in a `HashMap(String, usize)` reaches 999 checks, all but a few of them std's; 495 are proved, and `yo test --prove-checks`,
  which proves std's bodies too, takes 161 s of CPU time instead of 23 s (2026-12-29, one core, compiler of v0.2.97's second batch).
- All of std (2026-12-27, one core): 495 s for 2,889 distinct obligations, of which the search is 342 s and the kernel's check of the finished
  proofs 63 s.
- Bodies are lowered once per instance. A proof made for std's own instances serves a user's `ArrayList(User)` only where the
  obligation has the same text. How often that is so is not measured.

## Options

1. **Nobody.** std's checks stay in every user's program. The release says "of your package".
2. **The user's build searches.** The first build after an upgrade pays for it. No file ships.
3. **The release ships std's proofs**, in the form of the result cache (PROOF_KERNEL §11.7). The user's kernel checks each one that the program
   needs, and nothing new is trusted. What has no proof in the file keeps its check, or is searched for if its package asks.

## Recommendation

**1 for v0.3.2, then 3**, as a step of its own after the result cache exists, and only if two measurements hold: checking the proofs a program
needs adds at most 10% to its first build (the number §2 of SERIES_0_3 uses), and at least half of the std obligations in the example
projects have their text in the file. Not 2: it is a cost each user pays again for work that CI has done.

The set stays the same on two machines (K-D11), because the file is part of the compiler's version.
