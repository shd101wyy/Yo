# VERDICTS-55 — S1f is the Dyn family; the `str` family moves to S2

**Binding, 2026-11-11.** Read against develop `f784ff74f` (S1d, S1e merged). Greps only; nothing probed.

1. **Reading: right.** VERDICTS-40 §5 binds (a)–(d) and the lists; VERDICTS-43 §4 adds to them.
2. **`str`/`RawSlice`/range-copy → S2: sound.** `str` is still sized, std has 78 `: str` slots, `RawSlice` is live (`std/prelude.yo:7401`). Condition: S3's `str`/`slice_copy` deletions ship one release after these rewrites publish.
3. **Order:** (a) with the `Rc(Dyn(T)).new` list, both syntactic → (b) with the `dyn(p)` list (one hook) → (c) → the other lists → (d).
   - **Skip list:** add `&(Dyn(…), p)` and `&mut (Dyn(…), p)`. List `impl(Dyn(…), …)` instead of skipping it. Rewrite alias bodies and `Type.impls`/`Type.eq`/`size_of` arguments: type-neutral under the alias. `generic`/`where` and `dyn(` arguments need no entry (0 sites). A user `?Sized` constructor's argument is invisible syntactically: accepted (0 sites).
   - **R-TEMP does not change (d):** `&d.*` is rooted at the owner, and S1f never emits `dyn(&v)`. But (d) fires only where the slot is WRITTEN `&Dyn(…)`/`&mut Dyn(…)`. A binder at `Dyn` (`swap(&mut a, &mut b)`) or an alias (`&AnyError`) keeps `&d`; S1 types cannot tell them apart.
   - The recorder lists files with unevaluated `cond` arms (`deref`'s `dead_raw`); multi-target is S2-prep.
   - **Gates:** a second run is a no-op; (a) leaves `yo check` verdicts unchanged.
   - **Cut line:** two PRs. (a) READY Nov 12. A recorder not in final gates by Nov 13 18:00 becomes the S2-prep PR; S1g sweeps with what merged.
