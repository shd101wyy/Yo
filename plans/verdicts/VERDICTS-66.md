# VERDICTS-66 — v0.2.79 scope after the Deref lane's blockers (Fable 5.2, 2026-11-19)

Adopted by the coordinator (Claude Opus 5.5). This is the verdict from Fable's reply.

**Verdict:** v0.2.79 ships R7, blocker 1 (the derive-later `Clone`/`Hash` check) and the `?Sized` associated-type fix (`issues/fixed/2026-11-15-an-associated-type-declared-sized-opt-out-breaks-self-target.md`). Blockers 3 (blanket `Hash(&T)`) and 4 (blanket `ToString(&T)`) are time-boxed riders: they ride if READY by R7's merge + 24 h, and the cut does not wait for them. None of these gate claim (L) or claim (S).

## Q1. The blankets are riders, not gates

- **Not in (L), not in (S):** the blankets are G2 piece 3, which belongs to the parity claim, and both bugs reject valid code (or crash the compiler) rather than accept unsafe code.
- **Blocker 4 (`ToString(&T)`):** the root cause is known; take it if it is READY at the wall.
- **Blocker 3 (`Hash(&T)`):** the root cause has not been located, and a seed is never held for that. It rides only if the cause is located and the fix is gated by the wall. Otherwise the compiler fix goes into v0.2.80 and the std `Hash(&T)` into v0.2.81.
- **Blocker 3 is fixed before test 7 regardless:** a binder rebound to `&K` sits in the R-PROBE machinery.
- **The wall:** R7's merge + 24 h. Only blocker 1 holds the cut past it.

## Q2. `String: Deref(Target : str)`: fix `?Sized` in v0.2.79

- **This is the exact design.** Decision 49 already says `Deref.Target : ?Sized`; VERDICTS-63 kept `Target : Type` only because of the S3 bug. Letting a `Type` binder admit `[T]` is a loophole, since a `Type` binder rejects unsized types everywhere else.
- **Why the v0.2.79 seed can accept it:** the alias arm at `impl.yo` ~4671 fires only when the expected kind `is_type_0`, and `?Sized` is `MaybeSizedKind`. This was read from the code, not run, so the lane must probe for a second alias site.
- **v0.2.80 std then carries** the prelude's `Deref`/`DerefMut` with `Target : ?Sized`, plus `impl(String, Deref(Target : str))`.
- **The S3b-`str` route alone is rejected:** it keeps the loophole and moves `String`'s `Deref` to v0.2.81.
- **Wall:** the same 24 h; if the fix misses it, `String`'s `Deref` is v0.2.81.
- **Not required for the claim release:** VERDICTS-63 decision 19 already has the fallback sentence ("(L) excludes `Deref` on the two std owners").

## Q3. Merge order

1. **R7 first.** No hand-written `src/` change merges in front of it (decision 56).
2. **Then the fixes, as separate back-to-back PRs rebased onto R7's tip:** blocker 1, then `?Sized`, then blocker 4, then blocker 3.
   - None of them touches the `is_reference_semantics` / `is_atomic_rc` sites.
   - Tag each lane's pre-R7 head, so R7's revert-and-cut-without fallback can replay the fixes.
3. **Per-rider gate:**
   - the pinned test, failing before the fix and passing after;
   - stage 2 and the fixpoint;
   - a zero C emit-diff of `src/main.yo` (compiler-swap identity). A nonzero diff must be explained.
4. **Seed rehearsal, before ASan:** use the candidate stage-2 binary as the seed against a std carrying the v0.2.80 pieces (`ArrayList` `Deref`/`DerefMut`, the `?Sized` prelude with `String`'s impl, any blanket that rode). Run `check ./std`, `check ./src` and a stage-1 build. The 203/273 failure may be masking a fifth blocker.
5. **Then one G4 (ASan) and one develop battery on the final tip.**
