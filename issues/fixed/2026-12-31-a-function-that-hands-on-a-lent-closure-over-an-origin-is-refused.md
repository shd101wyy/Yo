# A function that hands on a lent closure whose parameter names an origin is refused

**Severity:** S3 (a right program is refused)

**Found:** 2026-12-30 by lane borrow-A; both checkers refuse it, each for a reason of its own.

## Reproducer

```yo
{ println } :: import("std/fmt");
hand :: (fn(generic(q : Origin), f : &mut Impl(FnMut(a : &(str, q)) -> unit)) -> Impl(FnMut(a : &(str, q)) -> unit))({ f : &mut f.* }(a : &(str, q)) => f(a));
view :: (fn(generic(q : Origin), f : &mut Impl(FnMut(a : &(str, q)) -> unit)) -> Impl(FnMut(a : &(str, q)) -> unit))(hand(f));
run :: (fn(generic(p : Origin), text : &(str, p)) -> unit)({
  (mut(k) : Impl(FnMut(a : &(str, p)) -> unit)) = ({ last : Option(&(str, p)).Some(text) }(a : &(str, p)) => {
    match(last, .Some(t) => println(t), .None => ());
    last = .Some(a);
  });
  {
    mut(h) := view(&mut k);
    h(text);
  };
  k("end");
});
main :: (fn() -> unit)(run("x"));
export(main);
```

The loan-facts pass, at the call `hand(f)` in `view`:

```text
error[E0923]: This makes the origin inside `f`'s pointee and the result's origin one origin, and nothing says they are: an origin behind a `&mut`, or in a cell, is invariant, since a reference of one could be stored there and read as the other.
```

The tree checker, at `last = .Some(a)`: "`a`'s origin is the literal's per-call parameter, which a later call cannot
name", though the parameter's type names `p`.

## Cause

In the pass: the `q` of a closure trait's parameter in a result `Impl(FnMut(a : &(str, q)) -> unit)` is not known to be
the `q` of the function, so the call of `hand` ties what is behind `f` to an origin that nothing declares.

## What to write instead

Lend the closure to a literal where it is called, `({ &mut k }(a : &(str, p)) => k(a))`, instead of to a function that
returns one: the pass accepts that. As long as the tree checker decides too, the state has to be an owned value
(`Option(String)`), because it refuses `last = .Some(a)` in every form.

`mut(h) := hand(&mut k)`, without `view`, is refused by the pass as well, at `k("end")` (E0911, "`k` borrows `k` with
`&mut`"): the call puts the loan of `k` into the origin that the closure's parameter names, which outlives `h`.

Its wrong twin, where a view that has ended is kept by the closure's state, is
`tests/origins/unsound/closure-state-behind-two-lends.yo` and has to stay refused.

## Fix

Fixed in v0.2.100. The refusal was the tree borrow checker's, which is deleted; the loan-facts pass accepts the program, and it runs clean under the address sanitizer.

Test: `tests/origins/accepted/a-function-that-hands-on-a-lent-closure-over-an-origin-is-refused.yo` (`scripts/origins-unsound.sh`).
