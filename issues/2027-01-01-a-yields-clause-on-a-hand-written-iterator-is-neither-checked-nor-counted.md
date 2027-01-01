# A `yields` clause on a hand-written iterator is neither checked nor counted

**Severity:** S2: a stated contract that the program breaks is accepted, runs to the end with exit 0, and no command says that
nothing checks it.

**Status:** open.

**Found:** 2027-01-01, by the pass over the `yo explain` texts for v0.3.0 (the entry of E0948).

## Reproducer

Every item after the first breaks the clause:

```yo
{ println } :: import("std/fmt");
Up :: struct(n : i32);
impl(
  Up,
  Iterator(
    Item : i32,
    next : (fn(self : &mut Self) -> Option(i32))({
      self.n = (self.n + i32(1));
      if(self.n > i32(3), .None, .Some(self.n))
    })
  )
);
mk :: (fn(ensures(yields(g, v => (v < i32(2))))) -> (g : Impl(Iterator(Item :: i32))))(Up(n : i32(0)));
main :: (fn() -> unit)({
  for(mk(), v => println(&v));
});
export(main);
```

```text
$ yo check up.yo             # nothing about the clause, exit 0
$ yo compile up.yo -o up && ./up
1
2
3
$ yo check up.yo --report    # the overflow check of `next`, and not the clause
contracts: 1 check(s): 0 proved (set e3b0c442), 1 not proved; every check still runs
```

A result of the type `Up` itself (`-> (g : Up)`) behaves the same.

## Root cause

The sites of a per-step clause are in the `gen` or the `coro` body the function ends in, and a hand-written iterator has none.
`issues/fixed/2026-12-13-a-yields-clause-nothing-checks-is-accepted-in-silence.md` left this shape to the verifier, which reported
the function outside its subset. No command runs that verifier any more, and the clause is not among the ones that the
`contracts:` line counts as `unchecked` (`DEFAULT_ON_VERIFICATION.D17`: no clause that nothing checks passes in silence).

## Fix

Either E0948, as the same clause on a hand-written coroutine is (the contract belongs on `next`), or one more `unchecked` in the
`contracts:` line. E0948 is the simpler rule for a reader: then every accepted `yields` clause is checked where it happens. The
E0948 entry of `yo explain`, which says that nothing checks such a clause, changes with it.
