# Should a `requires` clause over compile-time values be decided at the call, not at run time?

**Kind:** design question — an open decision, not a defect.

**Status:** DECIDED 2026-12-17 by [VERDICTS-121](../../plans/verdicts/VERDICTS-121.md) (adopted by the coordinator under the maintainer's standing delegation to Fable): option 2, stated by what the clause names: a `requires` that names no run-time value is decided when its instance is made, and `false` is E1109 at each call that fixes the compile-time arguments (a `generic` binder, a `comptime` parameter or a `::` constant counts). Registry row `MOJO_ADOPTION_CANDIDATES.MJ20`. Slot v0.2.92, fallback v0.2.93; it lands with the Roc F1 call-site note. Landed in v0.2.92: `check_decided_requires_for_call` raises E1109 at each call (`yo explain E1109`), checked by `tests/cli-cases/check-a-requires-over-compile-time-values-is-decided-at-the-call` and `tests/comptime.test.yo`. Originally: surfaced 2026-12-17 by the Mojo study (`plans/backlog/MOJO_ADOPTION_CANDIDATES.md` §5.4 and §8 F4, MJ20). Reproduced on `yo 0.2.89` (a stage 1 of `92858b5c8`) with this tree's `std`; the study's own claims were checked on develop `f61993440` with seed v0.2.89.

## The question

A `requires` clause whose every free name is a compile-time value at the call (a `generic` value binder, a `comptime` parameter) can be evaluated by CTFE for that instance. Today it is not: `yo check` accepts the program and the failure is a run-time assert. Should the call be refused at `yo check`, with the clause quoted?

## Evidence

Probe `c2c.yo`, a `generic` value binder:

```yo ignore
second :: (fn(generic(N : usize), a : &Array(i32, N), requires(N > usize(1))) -> i32)(a(usize(1)));
main :: (fn() -> unit)({
  a := [i32(7),];
  _ := second(&a);
});
export(main);
```

`yo check` accepts it (rc 0, this tree, 2026-12-17). `N` is 1 in the only instance, so the clause is the constant `false`. The study measured the compiled program ending with `requires failed: N > usize(1) (at c2c.yo:2:66)`, rc 134 (not re-run for this filing).

Probe `c2d.yo`, an explicit `comptime` parameter:

```yo ignore
pow2 :: (fn(comptime(n) : i32, requires(n >= i32(0))) -> i32)((i32(1) << n));
main :: (fn() -> unit)({
  _ := pow2(i32(-1));
});
export(main);
```

```text
error[E1102]: Integer overflow in compile-time evaluation: shift count -1 is out of range for i32 (0..32)
     --> tmp/mojo/c2d.yo:2:71
```

(followed by the standard-library "raised here" note and a note reading "in pow2, instantiated here"). The body's error is reported; the precondition the caller violated is never mentioned.

Mojo checks the same clause at the call and quotes it ("constraint declared here evaluated to False, expected '(n >= Int(0))'"). What Yo should not take from Mojo is its symbolic prover inside a generic body (the study, §5.4: a second, weaker prover).

## Options

1. **Leave it**: run-time assert, and the verifier's obligation under `yo verify`. No change.
2. **Evaluate the clause by CTFE at the call when every free name is compile-time** (the study's rule): `false` is an error at the call, with the note `comptime_assert` already prints ("in `second` with N = 1, instantiated here"); a clause that mentions a run-time value is unchanged. No new spelling, none removed.

## Recommendation

Option 2: decide at the call. It adds no surface; the one surface question is whether a program that always traps at a call may be refused, and it may (the study: *Judgment*, yes). A literal passed to a run-time parameter (`half(i32(-4))`, probe `m2`) stays the verifier's. Land it with the call-site note that Roc F1 (`issues/2026-12-17-a-failed-comptime-assert-in-a-comptime-function-names-no-call-site.md`) needs, so both use one mechanism.
