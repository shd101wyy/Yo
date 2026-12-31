# The verifier pins a `&mut` argument whose borrow a non-generator result carries past the call

**Severity:** S1. An unsound `ok`: a false postcondition can be proved (a verifier soundness hole). Reached on
2026-12-15 by a program (see "Reached").

**Status: FIXED** (`v0290/s1-vpin`): a call whose result may keep the borrow of a `&mut` parameter is a `subset-error`.

Found 2026-12-14 by the second reader of `v0289/g15b`'s soundness fixes (`630789675..5c66fb965`), finding F1, and its lane's
DESIGN QUESTION 6. g15b closed the generator case (a call to a generator function with a `&mut` parameter is a subset error,
`issues/fixed/2026-12-14-*`); the gate fires only when the call's result is typed as a generator
(`src/verifier/vc.yo` `_callee_call_term`: `if(callee_gen || gen_type_info_of(&info.ty()).is_some(), {`).

## The hole

A callee with a `&mut` parameter whose result carries that borrow past the call — a struct with a `&mut` field of the
parameter's origin, `gen(...).map(...)`, a `Box(Dyn(Iterator))`, an `Option` of a generator — is not gated. The consumer's walk
havocs the argument at the call, pins it with the callee's `ensures`, and nothing havocs it again when a later call (or a
`drop`) writes through the carried borrow. Sibling site: `_bound_member_call_term` (`vc.yo`) returns before the gate.

Shape (the second reader's):

```yo ignore
// producer, no verify pragma (its ensures runs as an assert and holds)
f :: (fn(buf : &mut i32, ensures(buf.* == i32(5))) -> Writer(buf))({ buf.* = i32(5); Writer(buf)(r : buf) });
drain :: (fn(generic(p : Origin), w : Writer(p), ensures(true)) -> unit)({ w.r.* = i32(-1); });
// consumer, pragma(Pragma.Verify)
use_it :: (fn(ensures(r == i32(5))) -> (r : i32))({ mut(x) := i32(0); drain(f(&mut x)); x });
```

## Reproducer

Not yet reached by a running program on 2026-12-14: the holder shape above stops first at
`issues/fixed/2026-12-14-an-ensures-on-a-function-returning-a-mut-holder-is-e0912-on-the-hidden-result.md` (E0912 on the contract
wrapper's hidden result), and `gen(...).map(f)` in an `Impl(Iterator)` result stops at E0613 (the closure type cannot be
inferred). Once the E0912 bug is fixed, the holder shape above is the reproducer; the v0.2.88 seed already proves the
generator analogue `use_elsewhere` (see the S1-a doc), which shows the walk's behaviour.

## Fix direction

Gate on the result's origin, not its type: a call whose result type carries an origin naming a `&mut` parameter (or whose
callee's signature lets the result hold one) is outside the verifier's subset (a subset error), or the walk havocs the
argument at every later call that receives the carried value. Cover `_bound_member_call_term` too.

## Test

A negative proof fixture under `tests/spec/fixtures/negative/` with the shape above: `subset` (not `ok`).

## Reached (2026-12-15)

Unsound, not a wrong rejection. On the stage 1 of develop `239c917dc` (built by the v0.2.88 seed), with a producer
whose `ensures` cannot run (it calls a `logic` function, so no assert is spliced, the wrapper binds no hidden result and
nothing reads `buf` after the result took it) and that is `assumed()` (its body is outside the subset). The clause is
true when `f` and `g` return. `tmp/fixme.yo`, now `tests/spec/fixtures/negative/mut-param-borrow-kept-by-result.yo`:

```yo
pragma(Pragma.VerifyOrAssert);
{ println } :: import("std/fmt");
Writer :: (fn(comptime(p) : Origin) -> comptime(Type))(struct(r : &mut(i32, p)));
is_five :: logic((fn(v : i32) -> bool)(v == i32(5)));
f :: (fn(buf : &mut i32, ensures(is_five(buf.*)), assumed()) -> Writer(buf))({
  buf.* = i32(5);
  Writer(buf)(r : buf)
});
drain :: (fn(generic(p : Origin), w : Writer(p), ensures(true)) -> unit)({
  w.r.* = i32(-1);
});
use_holder :: (fn(ensures(r == i32(5))) -> (r : i32))({
  mut(x) := i32(0);
  drain(f(&mut x));
  x
});
g :: (fn(buf : &mut i32, ensures(is_five(buf.*)), assumed()) -> &mut(i32, buf))({
  buf.* = i32(5);
  buf
});
use_projection :: (fn(ensures(r == i32(5))) -> (r : i32))({
  mut(x) := i32(0);
  w := g(&mut x);
  w.* = i32(-1);
  x
});
main :: (fn() -> unit)({
  println(use_holder());
  println(use_projection());
});
export(main);
```

```text
$ yo verify tmp/fixme.yo --std-path ./std        # stage 1 of 239c917dc
  assumed  fn@tmp/fixme.yo:5 [verify+] — contracts assumed — body outside the verifiable subset (assumed()); contract satisfiable
  subset   fn@tmp/fixme.yo:9 [verify+] — cannot verify: parameter outside the integer/bool/array subset
  ok       fn@tmp/fixme.yo:12 [verify+] — 1 obligation(s) proved; rests on assumed: fn@tmp/fixme.yo:5
  assumed  fn@tmp/fixme.yo:17 [verify+] — contracts assumed — body outside the verifiable subset (assumed()); contract satisfiable
  ok       fn@tmp/fixme.yo:21 [verify+] — 1 obligation(s) proved; rests on assumed: fn@tmp/fixme.yo:17
```

`use_holder` and `use_projection` return -1. On develop the binary keeps their asserts (a proof that rests on an
assumption nothing checks at run time is kept even under `--proved-checks erase`), so the run aborts with
`ensures failed: r == i32(5)`; on the v0.2.88 seed, which erased them, it printed `-1` twice. The verdict is false either
way. The issue's holder shape with a run-time `ensures` (`ensures(buf.* == i32(5))`) is still E0912 on the hidden result
(`issues/fixed/2026-12-14-an-ensures-on-a-function-returning-a-mut-holder-is-e0912-on-the-hidden-result.md`), and the
projection shape is a raw-pointer error on it
(`issues/fixed/2026-12-15-an-ensures-on-a-function-returning-a-reference-is-a-raw-pointer-in-safe-code.md`).

## Fix

`_callee_call_term` (`src/verifier/vc.yo`) models a call as one step: it rebinds a `&mut` argument to a fresh term and
assumes the callee's `ensures` about it, which is the argument's final state only if nothing the call hands back can
still write it. G15b closed that for a generator result; the gate looked at the result's TYPE (a generator), not at
what it holds. The gate now reads the callee's signature: `_mut_param_kept_by_result` finds a `&mut` parameter whose
borrow the declared result may keep, either because the result's origin covers it (`_result_origin_roots`, the rule
O7's impl check already uses: a spelled origin naming the parameter or an origin its type spells, or an elided one,
O2's union of the reference parameters) or because the result holds an opaque `Impl(...)` value anywhere (an
`Option(Impl(Iterator))` included), whose elided origin is every reference parameter (GENERATORS G7). Such a call is
outside the subset: "a call whose result may keep the borrow of the `&mut` parameter 'buf' (a write through it after
the call returns reaches the argument, which the walk does not follow)". `_bound_member_call_term` applies the same
rule to a bound's member over its `member_ty` (no program reaches it through a projection today: such a
generic body is not walked at all, `issues/fixed/2026-12-15-a-generic-body-that-calls-a-bound-members-projection-carries-no-type-information.md`). A result that keeps only another parameter's borrow (`-> &(i32, s)`)
is not affected. The generator gate stays first, with its own message.

Test: `tests/internal/verifier-negative.test.yo` ("a call whose result may keep a `&mut` parameter's borrow is outside
the subset; one that keeps another parameter's is proved") over the fixture: `use_holder` and `use_projection` are
subset errors, and `use_other` (whose callee `sel` returns `-> &(i32, s)`) stays `ok` with `YO_TEST_Z3=1`.

Found while probing: `issues/fixed/2026-12-15-a-generator-functions-result-does-not-keep-its-mut-arguments-loan.md` (S1,
the borrow checker's side of the same gap; fixed by `v0290/gen-loan`), the raw-pointer doc above, and the generic-body doc above (S3).
