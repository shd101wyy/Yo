# The loans pass reads no tie between the type variables of a `where` bound

**Severity:** S2 (an unsound accept of a pass that decides nothing yet)

Status: open. Found 2026-12-25 beside the unsound accept of
`tests/origins/unsound/spelled-holder-trait-method-store.yo`. Read from the
code; the program below has not been run through the pass.

The body's form names a callee's signature as its definition writes it, and
binds each type variable at the call. Two variables are two sets of origin
positions. A `where` bound can join them, and nothing says so:

```yo ignore
Hold :: (fn(comptime(T) : Type) -> comptime(Type))(struct(kept : Option(T)));
Sink :: (fn(comptime(R) : Type) -> comptime(Trait))(trait(take : (fn(self : &mut Self, arg : R) -> unit)));
impl(generic(T : Type), Hold(T), Sink(T)(take : (fn(self : &mut Self, arg : T) -> unit)({
  self.kept = .Some(arg);
})));
feed :: (fn(generic(S : Type, R : Type), s : &mut S, r : R, where(S <: Sink(R))) -> unit)(s.take(r));
main :: (fn() -> unit)({
  mut(a) := i64(7);
  mut(c) := Hold(&i64)(kept : .None);
  feed(&mut c, &a);
  a = i64(9);
  println(`${match(c.kept, .Some(r) => r.*, .None => i64(0))}`);
});
```

At `feed(&mut c, &a)`, `S := Hold(&i64)` and `R := &i64`. The impl that
satisfies `S <: Sink(R)` is over one `T`, so the origin in `S` is the origin in
`R`, and `c` holds a loan of `a` after the call. The signature alone relates
`S` and `R` by nothing.

A direct call of the member had the same fault, measured: with
`YO_BORROW_FACTS=1` on the combined tree 0840a1a91f, `c.take(&a)` in place of
`feed(&mut c, &a)` gives `checker=E0911 pass=ACCEPT`. It is fixed in
`_trait_signature` (`src/evaluator/yir-build/calls.yo`): a member that names a
binder of the impl keeps the impl's signature.

## Root cause

`src/evaluator/loans/derive.yo` instantiates the callee's variables one by one
and does not read the bounds of its function type. A bound `S <: Tr(R)` has to
be resolved to the impl that satisfies it, and the header's shared binders
(`Hold(T)`, `Sink(T)`) equate the positions of what `S` and `R` are bound to.

## What decides today

The tree checker. The fixed-origin form of the program (`Keep(p)` with
`Sink(&(i64, p))`) is refused at the bound, E0602.
