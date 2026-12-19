# Should an obligation refuted by literal folding in a contract-less function keep its guard?

**Kind:** design question — an open policy choice, not a defect. Filed 2026-12-19 by the `v91-aorte` lane
from the GLM-5.4 review of the call-requires fix (`~/Workspace/Yo-wt/v0273/notes/v91-aorte-review.md`, item 2).

## The question

D6 (`plans/backlog/DEFAULT_ON_VERIFICATION.md` §2.1) keeps the run-time guard of a refuted automatic
obligation in a function with no contract because "some caller could pass a bad value" is not a bug in that
function. When the obligation's goal constant-folds to `false` (`VcObligation.pre = Some(PreRefuted)`), no
caller can pass a good value: the violation holds on every path. The predicate in `_emit`/`guarded` does
not read `folded`/`pre`, so such an obligation is still reported as a kept guard (`ok`).

## The two shapes as evidence

Both on the `v91-aorte` binary (`yo-aorte`, 2026-12-19), outside a package with a baseline file.

The division (S6a's D6, before this lane): `x / u32(0)` in a function with no contract:

```yo
divide_zero :: (fn(x : u32, y : u32) -> u32)(x / u32(0));
```

`yo verify`: rc=0, `ok — 1 guard(s) kept`, `divisor-nonzero: REFUTED (folded)` with hint
`requires(u32(0) != u32(0))`.

The call (this lane's D6 widened): `safe_div(i32(1), i32(0))` in a function with no contract:

```yo
safe_div :: (fn(x : i32, y : i32, requires(y != i32(0)), ensures(r == (x / y))) -> (r : i32))(x / y);
bad :: (fn() -> i32)(safe_div(i32(1), i32(0)));
```

`yo verify`: rc=0, `ok — 2 guard(s) kept`, `requires#0: REFUTED (folded)` with hint
`requires(i32(0) != i32(0))`, and the callee's own `divisor-nonzero` kept with `requires(y != i32(0))`.
`safe_div(i32(1), i32(0))` against the `yo-m5` (S6a) binary was rc=1, `requires#0: REFUTED (folded)`.

## Root cause

`VcObligation.pre` is `Some(PreRefuted)` for a goal that constant-folded to `false`, and `_discharge` sets
`VerifyFnObligation.folded`; neither `automatic` (`src/verifier/vc.yo:2098`), `guarded`
(`src/verifier/driver.yo:1670`) nor the manual's D6 section reads `folded`/`pre`. So a violation that holds
for every argument is treated like a violation a caller could avoid.

## Recommendation

Make a folded refutation in a contract-less function fail (`!d.folded` in D6's `guarded`, and say so in the
manual and the plan's D6 table): no caller can make the call safe, and a hint nobody can write
(`requires(i32(0) != i32(0))`) is not advice. Do it for D6's own sites (division, shift, subscript) and
calls together in one change, so the two shapes stay alike. That touches every index guard's `guarded`
predicate, so it is its own PR, not part of the S6a follow-up.
