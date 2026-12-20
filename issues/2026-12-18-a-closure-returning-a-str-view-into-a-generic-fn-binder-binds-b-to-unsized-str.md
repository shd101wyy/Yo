# A closure returning a `&str` view passed to a generic `FnMut(...) -> B` binds `B` to the unsized `str` (E0619)

**Severity:** S2 — the most common shape P-3 introduces, `xs.iter().map(s => s.as_str())` and `ys.iter().map(s => s.trim())`, is rejected with E0619, while the same closure in an explicitly `-> &str` slot (`Impl(FnMut(item : &String) -> &str)`) checks.

- Filed: 2026-12-18 from the N2 study (§5 item 3), lane `v91-strings`.
- Status: open. Reproduced on the v0.2.90 seed and on a stage 1 of `f40e838006` with this tree's std. A first patch
  (branch `v0291/strings` commit `a1309c9c76`: recording a projection body's reference type at `body_ty` in
  `src/evaluator/values/anonymous-function.yo`) was REVERTED after validation on the merged stage 1: it is
  evaluation-order dependent — at the closure's def-time eval (callee `ExprInfo` present) it bound `B := &str`
  through `map`'s env channel, but a later re-eval of the same literal (fresh func_id, no callee `ExprInfo`, so
  `projection_call_mode_of` returns `.None`) re-registered the body type as the pointee `str`, so the direct call
  (`take2((x : &String) => x.as_str())`) still fails E0619 and the stored closure's call inside `IterMap.next`
  yielded `str` where `Option`'s payload expected `&str` (E0601 at `std/prelude.yo`'s `.Some((self._f)(item))`).
  The durable version of this fix wants the projection's result slot read from a table that survives re-evals
  (`record_lowering`'s channel, not the per-eval `ExprInfo`), applied at every registration site the FuncVal's
  type flows from.

## Reproducer

`tmp/fixme.yo`:

```yo
{ println } :: import("std/fmt");
{ String } :: import("std/string");
{ ArrayList } :: import("std/collections/array-list");
main :: (fn() -> unit)({
  mut(ys) := ArrayList(String).new();
  ys.push(String.from("k1"));
  mut(n) := usize(0);
  for(ys.iter().map(s => s.as_str()), p => {
    n = (n + p.len());
  });
  println(&n);
});
export(main);
```

```text
error[E0619]: `str` is not `Sized`: `((ys.iter)().map)`'s type binder `B` needs a size, and an unsized type lives only behind a pointer (`&T`, `&mut T`, `*T`).
  --> tmp/fixme.yo:8:16
  |
8 |   for(ys.iter().map(s => s.as_str()), p => { n = (n + p.len()); });
  |                ^
```

Minimal form without `Iterator::map`:

```yo
{ String } :: import("std/string");
take2 :: (fn(generic(B : Type), f : Impl(FnMut(item : &String) -> B)) -> unit)(());
main :: (fn() -> unit)({
  take2((s : &String) => s.as_str());
});
export(main);
```

```text
error[E0619]: `str` is not `Sized`: `take2`'s type binder `B` needs a size, and an unsized type lives only behind a pointer (`&T`, `&mut T`, `*T`).
  --> tmp/fixme.yo:5:3
```

`take2((s : &String) => s.len())` checks; `take2((s : &String) => "x")` checks; the same closure against `Impl(FnMut(item : &String) -> &str)` checks (`take(...)`).

## Root cause

`Iterator::map` (`std/prelude.yo`) is `fn(generic(A : Type, B : Type, F : Type), self : Self, f : F, where(Self <: Iterator(Item := A), F <: (FnMut(item : A) -> B))) -> IterMap(Self, B, F)` — `B` is a `Type` binder, hence `Sized` (the E0619 text says so). The closure `s => s.as_str()` has no annotation and is typed against `F <: FnMut(item : &String) -> B` with `B` a fresh `SomeT`; `_fv_closure_arg_synth_type` (`src/evaluator/calls/function.yo:7893`) replaces that `SomeT` result with the closure's def-evaluated body type (`get_closure_body_type`), which for a projection body `s.as_str()` is `str` — the *place* type (`fn_result_is_ref` strips the reference: `anonymous-function.yo:2737` unwraps a `Pointer` body type to its pointee, and the body's type is the reference's pointee when the closure is not itself typed as a projection). Synthesizing `SomeT(B)` against `str` binds `B := str`, and the call then rejects the unsized type at the binder (`_reject_unsized_type_binder_arguments` in `src/evaluator/calls/helper.yo:6670`).

When the slot spells `-> &str` the closure's function type is a `Func` whose result slot is `&(str, ...)`; its body type (`&str`) is bound as `&(str, p)` and no unsized binder is created. The missing piece is that a closure whose body is a projection (`as_str()`, `trim()`, `&s(...)`) but whose expected result is a bare `Type` binder is synthesized from the *pointee*, not the reference: the body type should be the reference type the body expression has (`&(str, …)`), not the place's `str`.

## Fix direction

In `anonymous-function.yo` (the projection closure's `body_ty` handling at ~2725–2755), when the closure's result is a projection (`fn_result_is_ref`) and its `function_type` result is not spelled as a reference, use the reference-typed result of the body (the `&(str, o)` of `s.as_str()`) for `register_closure_body_type` rather than the pointee `str`, so the B binder binds `&str`. Check the `_ret` SomeT synthesis path (`_fv_closure_arg_synth_type`) and `IterMap(I, B, F)` with `B := &(str, p)` after the fix.
