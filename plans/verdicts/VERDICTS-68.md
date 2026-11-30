# VERDICTS-68 — viewing an Io-bundled future as bundle-less (Fable 5.2, 2026-11-19)

Adopted by the coordinator (Claude Opus 5.5). Question file: `issues/questions/2026-11-19-a-future-viewed-as-bundle-less-runs-with-a-zeroed-io.md` (branch `v0280/io-1a`).

**Decision:** option A, unconditional, in v0.2.80 as its own PR. No shape key, no option B.
- Delete the `Io` exemption: a bundled future is never viewed as bundle-less.
- `Future(T)` stays the type of a future that reads no bundle (a raw `IoFuture`), and it still flows into any bundle.

## Why not shape-keyed

- Every seed already accepts the spelling `Impl(Future(T, Io))`.
- A dormant rule would ship untested in the v0.2.80 seed.
- IO-1c would then have to delete it as scaffolding.

## Why v0.2.80

The rule has three enforcement paths, and a path it misses becomes a segfault once `Io` is read (IO-1b). Landing it one release early lets the suite and the example repos find holes cheaply. Fallback: the identical PR lands first in v0.2.81, stacked under the prelude flip, and is never shape-keyed.

## The PR

- **Checker:** remove `is_prelude_io_struct` from `future_view_drops_a_bundle` and from the `flat_e_types.len() == 0` arm in `src/types/compatibility.yo`, and fix the comment there. Check the enforcement paths: the `_compat_impl` pre-check, the `FutureTraitT` arm, and the per-call `Impl` binding in `src/evaluator/calls/helper.yo`.
- **std:** about nine signatures — `sleep`, `Interval.tick`, `yield`, `Mutex.lock`, `Mutex.with_lock`, and `send`/`recv` on both channel types. Let the compiler enumerate them.
- **Also swept:** tests, about ten cli fixtures (read each golden diff), both doc languages, the pack, `.github/instructions`.

## Diagnostic

Keep E0605 and extend its text: "…The future's body takes its `io` from the effect bundle, and `Future(unit)` names no bundle: an await or spawn through it would inject nothing. Name the bundle: `Impl(Future(unit, Io))`."
- **Repair:** when the expected type is a written annotation and the dropped bundle is exactly the prelude's `Io`, `yo fix` inserts `, Io`.
- **Hint only:** at an await that passes a non-`Io` bundle for such a future, suggest passing the `Io` as the bundle.

## Tests

- **The IO-1a PR:** adds nothing for this. It keeps the `tests/async/effect_bundle.test.yo` "an Io-bundled future can still be viewed as Future(T)" test untouched.
- **The rejection PR:**
  - flips that test to `comptime_expect_error`;
  - adds negatives for the return-position view, the parameter view, a `Dyn(Future(T))` slot, spawn through the view, and a generic `R` (`with_lock`);
  - adds positives for an `IoFuture` flowing into `Future(T, Io)`, and a struct-bundle task awaiting `sleep(d, ctx.io)` with `ctx.io` as the bundle.

## Claim (S)

v0.2.80's claim is unaffected: with the four-field prelude, nothing reads the zeroed `Io`. v0.2.81's claim depends on this rule, so IO-1b should audit every site that starts a future without `set_bundle`.

## Housekeeping

Record the verdict in the question file, and replace the plan's "Open for IO-1b" bullet.
