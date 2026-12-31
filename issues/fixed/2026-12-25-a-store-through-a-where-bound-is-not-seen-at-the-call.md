# A store through a `where` bound is not seen at the call

**Severity:** S1 (a safe program reads freed memory; `yo check` accepts it)

**Status:** Fixed in v0.2.96: the loan-facts pass decides (`plans/backlog/LOAN_FACTS_PASS.md` §8.5, item 2) and refuses it. Tests: `tests/origins/facts/review/where-bound-fnmut-store.yo` (E0912), `tests/origins/facts/review/where-bound-sink-store.yo` (E0911).

Reproducer: `issues/repros/2026-12-25-where-bound-store.yo`.

```yo
{ println } :: import("std/fmt");
{ String } :: import("std/string");
Hold :: (fn(comptime(T) : Type) -> comptime(Type))(struct(kept : Option(T)));
Sink :: (fn(comptime(R) : Type) -> comptime(Trait))(trait(take : (fn(self : &mut Self, arg : R) -> unit)));
impl(
  generic(T : Type),
  Hold(T),
  Sink(T)(
    take : (fn(self : &mut Self, arg : T) -> unit)({
      self.kept = .Some(arg);
    })
  )
);
feed :: (fn(generic(S : Type, R : Type), s : &mut S, r : R, where(S <: Sink(R))) -> unit)(s.take(r));
main :: (fn() -> unit)({
  mut(c) := Hold(&String)(kept : .None);
  {
    a := `seven ${i64(7)} seven seven seven seven`;
    feed(&mut c, &a);
  };
  match(c.kept, .Some(r) => println(r.clone()), .None => println("none"));
});
export(main);
```

`yo check` gives no error with v0.2.93 and with a compiler built from develop
6a1502a126 plus the YIR families. The program built with
`--optimize 0 --sanitize address` (v0.2.93) reports `stack-use-after-scope`,
a read of 24 bytes in the variable `a`.

The same store called directly, `c.take(&a)` in place of `feed(&mut c, &a)`, is
refused (E0911).

## Root cause

`feed` has two type variables, `S` and `R`, and its parameter types relate them
by nothing. The bound `S <: Sink(R)` does: at the call `S := Hold(&String)` and
`R := &String`, and the impl that satisfies the bound is over one `T`, so what
`r` holds may be in `s` after the call.

- Tree checker: it accepts the call; which rule should have read the bound is
  not looked into.
- Loans pass: `src/evaluator/loans/derive.yo` instantiates the callee's
  variables one by one and does not read the bounds of its function type.
  Measured on the combined tree 0840a1a91f (`YO_BORROW_FACTS=1 YO_YIR=all`, the
  program reduced to `i64` and no imports): the pass accepts it, as it accepts
  the control with `a` declared outside the block.

A bound over a function trait is the same: with `F <: (FnMut(arg : R) -> unit)`
the pass accepts `apply(&mut g, &b)`, where `g` stores its argument.

The pass is where it gets fixed; no rule is added to the tree checker.

## Beside it, fixed

In the loans pass a direct call of the member had the same fault, measured:
with `YO_BORROW_FACTS=1` on the combined tree 0840a1a91f, `c.take(&a)` gave
`checker=E0911 pass=ACCEPT`. It is fixed in `_trait_signature`
(`src/evaluator/yir-build/calls.yo`): a member that names a binder of the impl
keeps the impl's signature.
