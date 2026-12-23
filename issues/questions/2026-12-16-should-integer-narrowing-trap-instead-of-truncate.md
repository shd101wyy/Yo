# Should an integer narrowing conversion `T(x)` trap instead of truncating?

**Kind:** design question — an open decision, not a defect.

Touches: SAFE_MODE.traps

**Status:** OPEN — surfaced 2026-12-16 by the language-feature gap audit (`~/Workspace/Yo-wt/v0273/fable/AUDIT-2026-12-16-language-feature-gaps.md` §3, candidate N9). `plans/backlog/ADA_SPARK_LESSONS.md` §4 item 2 said "Whether `u8(x)` itself should trap would reverse `plans/backlog/SAFE_MODE.md:558`, so that belongs in a separate question" and planned the std methods for v0.2.75; neither the question nor the methods were filed or built. The methods are `issues/fixed/2026-12-16-integer-types-have-no-tryfrom-or-tryinto-impl.md`.

## The question

`u8(i32(300))` is 44, silently, in a language where `+` traps on overflow. Should `T(x)` between typed integers trap when the value does not fit `T`, with the old behaviour spelled out as `x.truncate(T)`?

## Current position, and where it is anchored

Truncation: `docs/en-US/SYNTAX.md`, "Literals" section: `g := u8(i32(300)); // OK: a conversion between TYPED integers truncates (g == 44)`, while the literal `u8(300)` is already E1102. The source is one sentence in `plans/backlog/SAFE_MODE.md` (lines 556 to 561), inside the float-to-int cast ruling: "Int→int narrowing stays truncation (implementation-defined in C, uniform in practice — document it)". It is not in `SAFE_MODE.traps` (`plans/DECISIONS.tsv`: "Index out of bounds, integer `/`/`%` by zero, `MIN / -1`, `+ - *` overflow, `-MIN` and an oversized shift trap with a location (rc 134) at every `-O`; wrapping is the explicit `wrapping_*`; float-to-int casts saturate"). So the one silent integer error left in the language has no decision row, only a justification by what C does.

## Why the premise changed

The justification was C's behaviour and the LLM prior, in a ruling about floats. Yo's own ladder says a lossy result is proven, typed or trapped (`docs/en-US/SYNTAX.md` "Arithmetic and Failure Semantics"). With the checked methods (the `TryFrom` doc above) a typed path exists, and with default-on verification (`plans/backlog/DEFAULT_ON_VERIFICATION.md`) a narrowing the verifier proves in range costs nothing at run time, so the trap is paid only where it is not proved. The audit also measured nothing here at run time: the claim `u8(i32(300)) == 44` is from the manual.

## Options

1. **Keep truncation, document it.** `T(x)` truncates; `TryFrom` and `x.narrow(T)` are the checked spellings. One sentence stays outside `SAFE_MODE.traps`.
2. **`T(x)` traps, `x.truncate(T)` wraps** (the audit's judgement; Swift's `Int8(x)` and Zig's `@intCast` against `@truncate`). A narrowing is a trap at every `-O`, with a location, in the rc 134 family. `yo fix` rewrites the sites the verifier cannot prove in range to `truncate` where the code relied on wrapping (hash and crypto code: 63 `wrapping_*` call sites in `std/crypto`, `std/rand` and `std/hash` already spell the arithmetic case).
3. **Add the methods only** and leave `T(x)` as is. Strictly additive, and the surprising spelling stays the shortest one.

## Recommendation

Adopt the methods now (`TryFrom`, `narrow`, `truncate`; 0.3.1, std only, option 3 as the first step) and take option 2 in a 0.3.x release, under the roadmap's rule for a breaking change (it read "before 0.4"; there is no v0.4.x, `plans/verdicts/VERDICTS-128-the-0-3-x-series.md`): `T(x)` traps, `x.truncate(T)` wraps, and `yo fix` migrates the unprovable sites. It is a behaviour change of every typed integer conversion in `src/` and `std/`, so it needs a migration plan and a census first (count the typed integer conversions the verifier proves in range and those it does not), and it adds `SAFE_MODE.traps` the clause "integer narrowing traps". Until the maintainer rules, the docs keep saying truncation.
