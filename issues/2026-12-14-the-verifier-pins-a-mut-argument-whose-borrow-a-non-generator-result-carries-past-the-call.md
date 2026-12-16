# The verifier pins a `&mut` argument whose borrow a non-generator result carries past the call

**Severity:** S1. An unsound `ok`: a false postcondition can be proved (a verifier soundness hole). Derived from the code;
not yet reached by a program (see "Reproducer").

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
