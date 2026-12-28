# A closure whose parameter is spelled with an outer origin takes a reference to a local

**Severity:** S1 (a safe program reads freed memory; `yo check` accepts it)

**Status:** Fixed in v0.2.96: the loan-facts pass decides (`plans/backlog/LOAN_FACTS_PASS.md` §8.5, item 2) and refuses it. Tests: `tests/origins/facts/review/closure-param-outer-origin-store.yo` (E0912).

Reproducer: `issues/repros/2026-12-25-named-param-closure-store.yo`.

```yo
{ println } :: import("std/fmt");
{ String } :: import("std/string");
Slot :: (fn(comptime(p) : Origin) -> comptime(Type))(struct(kept : Option(&(String, p))));
apply :: (fn(generic(F : Type, R : Type), f : &mut F, r : R, where(F <: (FnMut(arg : R) -> unit))) -> unit)(f.*(r));
fill :: (fn(generic(p : Origin), s : &mut Slot(p)) -> unit)({
  (mut(g) : Impl(FnMut(arg : &(String, p)) -> unit)) = ({ s }(x : &(String, p)) => {
    s.kept = .Some(x);
  });
  b := `inner ${i64(7)} seven seven seven seven`;
  g(&b);
});
main :: (fn() -> unit)({
  mut(c) := Slot(static)(kept : .None);
  fill(&mut c);
  match(c.kept, .Some(r) => println(r.clone()), .None => println("none"));
});
export(main);
```

`g` stores its argument in a `Slot(p)`, which its parameter type
`&(String, p)` allows. The call `g(&b)` lends `b`, a local of `fill`, at the
origin `p`, which outlives the call of `fill`. It must be refused.

`yo check` gives no error with v0.2.93 and with a compiler built from develop
6a1502a126 plus the YIR families. The program built with
`--optimize 0 --sanitize address` (v0.2.93) reports `stack-use-after-return`,
a read of 24 bytes. Through a bound, `apply(&mut g, &b)` with
`F <: (FnMut(arg : R) -> unit)`, the result is the same.

An elided parameter is judged: `tests/origins/unsound/h2b-closure-bound-fnmut.yo`
(a closure that stores its `v : &Rc(X)`) is refused with E0923.

## Root cause

In the tree checker, not looked into further: the literal's body is allowed to
store the argument because its parameter spells `p`, and no call of the closure
checks its argument against `p`. No rule is added there. The loans pass, which
replaces it, decides.

Measured on the combined tree 0840a1a91f with `YO_BORROW_FACTS=1 YO_YIR=all`,
the programs reduced to `i64` and no imports: the pass refuses `g(&b)`
(E0912 at `fill`) and accepts the same program with `b` declared in the caller.
It accepts `apply(&mut g, &b)`, which is the bound of
`issues/fixed/2026-12-25-a-store-through-a-where-bound-is-not-seen-at-the-call.md`.
