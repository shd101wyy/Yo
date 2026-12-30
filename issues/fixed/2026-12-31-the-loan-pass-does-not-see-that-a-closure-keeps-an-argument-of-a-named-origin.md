# The loan-facts pass does not see that a closure keeps an argument of a named origin

**Severity:** S2: the pass alone accepts a use after free. No user can reach it while both checkers must accept: the tree
checker refuses every closure that stores its argument. It has to be repaired before the tree checker is deleted
(`plans/backlog/LOAN_FACTS_PASS.md` §8.5).

**Found:** 2026-12-31, by the attack programs on the merge of the pass-alone repairs with the repair of a bound's
associated type.

## Reproducers

`tests/origins/unsound/closure-state-behind-one-lend.yo`, `closure-state-behind-a-lend-used-again.yo` and
`closure-state-behind-two-lends.yo`, listed in `tests/origins/BOTH-REFUSE.tsv`. The first:

```yo ignore
// expect: E0923
// `k` keeps a view in its state that it was given through `h`, a closure that hands on what it is given; `k` is called after the
// view's owner is gone.
{ println } :: import("std/fmt");
{ String } :: import("std/string");
hand :: (fn(generic(q : Origin), f : &mut Impl(FnMut(a : &(str, q)) -> unit)) -> Impl(FnMut(a : &(str, q)) -> unit))({ f : &mut f.* }(a : &(str, q)) => f(a));
run :: (fn(generic(p : Origin), text : &(str, p)) -> unit)({
  (mut(k) : Impl(FnMut(a : &(str, p)) -> unit)) = ({ last : Option(&(str, p)).Some(text) }(a : &(str, p)) => {
    match(last, .Some(t) => println(t), .None => ());
    last = .Some(a);
  });
  {
    s := String.from("hello heap string");
    mut(h) := hand(&mut k);
    h(s.as_str());
  };
  k("end");
});
main :: (fn() -> unit)(run("x"));
export(main);
```

`YO_BORROW_FACTS=pass yo check` accepts all three. With both checkers each is E0923 at `last = .Some(a)`.

## Cause

A closure of type `FnMut(a : &(str, q))` may keep `a` in its state. At a call of a closure (`_call_by`,
`src/evaluator/loans/derive.yo`) the argument flows into the slot, and nothing says that what the slot holds may be in what
the closure holds. In the second program `s` therefore never reaches `h`.

In the first and the third, `k` is reached through `h`. Until the repair of 2026-12-31 a closure made over a lent closure was
one with it (an equality), and two of the three were refused for that, right programs with them. Now what a call writes
into the second goes back to the first (`_written_back`), and a closure's call is not counted among the writes.

## What was tried

`_closure_keeps`: at a closure call each position of an argument that the closure's type gives a declared origin flows into
what the closure holds, as a write. All three programs are refused, and so is a right one: the literal
`{ f : &mut f.* }(a : &(str, q)) => f(a)`. In its body `f` holds the origin `captures.1`, and nothing says that it holds `q`. For a
parameter the signature says so (`named_stores`), and each caller makes it true. In an instance the type of a capture
names the caller's origin and not `q`, so `named_stores` finds nothing there.

## Fix (v0.2.99)

A call of a closure puts each argument position that the closure's type gives a declared origin into what the closure
holds, as a write (`_closure_keeps`, `src/evaluator/loans/derive.yo`). Who has to know it, and who makes it true:

- The body of a literal knows, for each origin that it names and each captured closure, that the closure holds the
  origin; what it used of this is asked of the body around it (`StoresAsked.origins`), which makes it true where the literal
  is made (`_fill_slot`). So `{ f : &mut f.* }(a : &(str, q)) => f(a)` is right.
- A function with `F <: FnMut(item : A)` knows that its `F` may hold an `A`, also where it takes the `F` by value, and each
  call makes that true (`bound_flows`, `loans/relate.yo`). What an `A` holds comes from the parameter whose associated type it is, also
  where only the result names `A` (`find`), and where the bound that says so is not kept (`_unsaid_types`).

The programs above are refused by both checkers now. The place differs, so they are `code` rows of `DISAGREEMENTS.tsv`.
Beside them: `closure-keeps-its-argument-in-a-lent-list`, and the right ones `closure-state-behind-a-lend-pos` and
`closure-given-what-an-iterator-holds-pos`.
