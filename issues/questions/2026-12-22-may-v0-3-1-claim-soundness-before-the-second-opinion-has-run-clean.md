# May v0.3.1's notes claim soundness (S) before the borrow checker's second opinion has run clean?

**Kind:** design question — an open decision, not a defect. Filed 2026-12-22 with the 0.3.x plan, from [`VERDICTS-130`](../../plans/verdicts/VERDICTS-130-the-borrow-checker-and-a-loan-facts-pass.md) §5, which names it "the one decision that is the maintainer's alone". It is a sentence about the product, so no adviser rules on it.

## The question

[`ROADMAP`](../../plans/ROADMAP.md)'s row for v0.3.1 lets the notes say claim (S), "safe code that the checker accepts has no memory-safety hole" ([`VALUES_AND_OWNERSHIP`](../../plans/reference/VALUES_AND_OWNERSHIP.md) §10), when `scripts/test7.sh` passes on the release candidate and no S1 is open at the tag.

[`VERDICTS-130`](../../plans/verdicts/VERDICTS-130-the-borrow-checker-and-a-loan-facts-pass.md) adds a second instrument in the same release: a loan-facts pass that judges every body independently of the checker, run nightly beside it (B3), with a ledger row for each disagreement. A disagreement of the kind "the checker accepts, the pass rejects" is a candidate hole. The audit classed 28 checker holes among the S1s filed in four days (2026-12-19 to 2026-12-22; its §2, by its own judgment).

Should the claim also wait for that instrument?

## The options

1. **The claim waits.** The notes say (S) only when, besides the two conditions above, the second opinion has run 14 nights with no unclassified disagreement and no open row "the checker accepts, the pass rejects". If B3 is late, the notes say "(S) pending the second opinion".
2. **The claim does not wait.** The notes say (S) on the present two conditions, and the second opinion is reported beside it when it exists.
3. **No claim in v0.3.1.** (S) is first said in the release where B4 lands and the pass decides.

## What each costs

- Option 1 ties a sentence of the notes to 14 nights of a job that does not exist yet (B1 and B2 are estimated at one lane-week each, B3 at three days; all three are judgment). It cannot hold the cut: v0.3.1 ships either way, with the longer or the shorter sentence.
- Option 2 rests the claim on the S1 list alone, and by the audit's §2 that list has grown in waves each time the accepted surface grew: 8 holes on 2026-11-06, 82 issue docs cited by the audit of 2026-11-11, 28 in the four days after N2.
- Option 3 is the most careful and gives up the one public sentence v0.3.1's theme is named for.

## Recommendation

Option 1, as the audit recommends: add "and the second opinion has run 14 nights with no unclassified disagreement" to the gate of (S), and say "(S) pending the second opinion" if B3 is late. The claim then rests on three things that share no code (the checker, the pass, and the sanitizer run over generated programs), and the release is not held by it.

Until the maintainer answers, ROADMAP's row keeps its present two conditions and points here.
