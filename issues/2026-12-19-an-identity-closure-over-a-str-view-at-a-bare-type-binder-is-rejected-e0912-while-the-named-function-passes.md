# An identity closure over a `&str` view at a bare type binder is rejected E0912, while the named function and the explicit-slot closure pass

**Severity:** S3 — a valid pass-through shape over P-3's lazy iterators, `s.split(",").map(p => p)`, is rejected with the wrong rule attached, while the identical pass-through spelled as a named function or against an explicitly reference-typed slot checks.

- Filed: 2026-12-19, lane `v91-strings` (found while validating P-3's views; the N2 study's §5 did not list it).
- Status: open. Reproduced on the v0.2.90 seed over this tree's std (lazy `split`) and expected on any binary, since the marking it turns on predates P-3; not fixed by the bug-3 patch (the identity body is an atom, so no projection path fires).

## Reproducer

`tmp/fixme.yo`:

```yo
{ String } :: import("std/string");
main :: (fn() -> unit)({
  s := String.from("a,b");
  for(s.split(",").map(p => p), x => {
    if(x.len() == usize(0), { return(()); });
  });
});
export(main);
```

```text
error[E0912]: Cannot return a value holding `p`: the origin names a local of this function, and a result may name only origin parameters or reference-typed parameters' places.
  --> tmp/fixme.yo:4:29
  |
4 |   for(s.split(",").map(p => p), x => {
  |                             ^
help: build the result over a parameter's place, or return an owned value
```

The same pass-through checks when it is not a closure literal at a bare binder:

```yo
ident :: (fn(s : &str) -> &str)(s);                 // named function: passes
take :: (fn(f : Impl(FnMut(item : &String) -> &String)) -> usize)(42);
take((x : &String) => x);                           // explicit reference slot: passes
```

## Root cause

A closure literal's parameters are bound in `src/evaluator/values/anonymous-function.yo` (~line 2027) with

```yo
if(fn_result_is_ref(&function_type) || fn_param_is_ptr_borrow(&function_type, rp_i), {
  rp_vp.*.set_is_parameter(true); ...
});
```

Against `map`'s bound `F <: FnMut(item : A) -> B`, the closure's function type before its body is synthesized spells the result as the fresh `SomeT(B)` — not a reference — and the parameter slot `&(str, p)` is not a pointer borrow either, so `p` is bound without `is_parameter`. The body `p` then evaluates to the parameter's value, whose origin root is the parameter binder itself; the body's return audit (`return_check`'s roots walk in `src/evaluator/utils.yo`, ~17137) resolves `p`, sees `is_parameter() == false` and not module-level, and raises E0912 through the local-root arm — the arm whose text says the origin names "a local of this function", which is wrong for a closure's borrow-slot parameter.

A named function's binders are marked parameters unconditionally at binding (`calls/function-type.yo`'s def-time env builder "with `is_ref`/`is_parameter` set so the flow-soundness check recognises them"), and at an explicit reference slot the closure's function type already spells the reference result at binding time — which is why both pass. The bug-3 fix (recording a projection body's reference type at `body_ty`) does not reach this case: the identity body is an atom, `projection_call_mode_of` returns `.None`, and the failure is the parameter marking, not the synthesized body type.

## Fix direction

Key the closure literal's parameter marking on the parameter's own slot (`t_slot_is_borrow(&rp_ty)`) as the named-function binder does, or teach the return audit's root walk that a root at a closure literal's borrow-slot parameter is a reference-typed parameter (the named-function arm's rule). Sound: the result transparently passes the parameter's origin through, exactly what a named `-> &str` function's elided-origin result already allows; the origin that flows into the binder `B` is the iterator piece's (the underlying string's), never the closure's frame. This is checker surface VERDICTS-58 decision 9 held back, so it wants its own failing test and an adversarial pass (a closure that roots its result at a parameter AND captures a local must still be rejected) before it lands.
