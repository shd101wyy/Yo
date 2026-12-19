# An ordinary callee's open frame refutes a true contract of a caller that owns a list

**Severity:** S2: `yo verify` refutes a correct function, and a build that proves its module fails. A caller that owns an `ArrayList` loses what it knew of the list at any call to a `runtime`-mode or `verify+` callee, though no callee can reach a list it was not passed.

Found by Fable's ruling on S6a's Q13 (`VERDICTS-S6A-Q11-14`, 2026-12-18) on `origin/v0291/s6a`. The defect predates S6a: on develop a `Pragma.VerifyOrAssert` module refutes `probe`, and S6a's flip makes every module's frame open.

## Reproducer

`tmp/fixme.yo` (`tests/spec/fixtures/valid/frame-owned-list-survives-a-call.yo` holds the same pair under `Pragma.Verify`):

```yo
pragma(Pragma.VerifyOrAssert);
{ ArrayList } :: import("std/collections/array-list");
{ println } :: import("std/fmt");

quiet :: (fn(n : i32, requires(n < i32(100)), ensures(r > n)) -> (r : i32))(n + i32(1));

probe :: (fn(xs : ArrayList(i32), requires(xs.len() == usize(0)), ensures(r == usize(0))) -> (r : usize))({
  _k := quiet(i32(1));
  xs.len()
});

main :: (fn() -> unit)({
  xs := ArrayList(i32).new();
  println(probe(xs).to_string());
});
export(main);
```

```text
$ yo verify tmp/fixme.yo
  refuted  fn@tmp/fixme.yo:6 [verify+]
    fn@tmp/fixme.yo:6/ensures#0: REFUTED  counter-example: ... __yo_frame1_xs = ...
```

The program prints `0`: the `ensures` holds.

## Root cause

`src/verifier/vc.yo`, `_callee_call_term`: a callee whose frame no run checks (`_callee_frame_open`: a `runtime`-mode or `verify+` function, a verify-mode function that calls one, or one outside the run's targets) havocked every list in the caller's scope after the call (`_frame_havoc_lists`), whether or not the call was passed it. The rule came from `issues/fixed/2026-10-23-the-call-site-frame-misses-a-list-reached-through-a-refcell-global.md`, whose premise was "every `ArrayList` is a reference", so a second handle could sit in a `RefCell` global. VALUES_AND_OWNERSHIP ended that: a list has one owner, the 2026-10-23 scenario is E0901 today, and with `.clone()` the stashed list is another list. `quiet` owns, borrows and receives nothing of `xs`, and the havoc rested on a change the program cannot make. Under S6a's flip every module is `verify+`, so every caller of every ordinary function was refuted the same way.

## Fix

DEFAULT_ON_VERIFICATION.D18: the frame of a call is its `&mut` arguments.

- `_callee_frame_open`, its classifier (`_frame_scan_open`, `_call_frame_open`, `register_frame_tasks` and its registries), `_frame_havoc_lists`, `_sort_holds_list`, the loop and branch scan's `#frame` mark and the `label_depth` subset error that existed for them are deleted. A trait member's call rebinds only its `&mut` arguments too.
- The rule that a walked body relates each list parameter it mutates with `old(...)` is deleted: it stated the same premise ("a caller keeps its pre-call knowledge"). A `&mut` argument is rebound at the call whatever the contract says, and a by-value list is the callee's own.
- The audit of the routes around the rule: a walked body reads no module-level global; a call through a closure or a function value is a subset error ("call to an uncontracted, untyped callee"); a `&mut` argument that is not a plain name is one already. One route was found open, `==` on a value of a type parameter, whose instance's `Eq` may read a shared cell. It is outside the subset now (D18's amendment, `issues/fixed/2026-12-18-a-generic-a-eq-a-is-proved-and-is-false-at-f64-nan.md`).
- The fixtures whose `ensures` holds at run time moved from `tests/spec/fixtures/negative/` to `valid/`: `frame-interior-mutation`, `frame-pattern-bound-list`, `frame-transitive`, `frame-unverified-import` (with their stash modules) and `dml-list-silent-mutation`. `frame-runtime-param-mutation` and `inout-call-frame` pass a `&mut` argument and stay refuted.

Test: `tests/internal/verifier-list-len.test.yo`, "a caller's own list survives a call that is not passed it", over `tests/spec/fixtures/valid/frame-owned-list-survives-a-call.yo` (both functions `ok`).
