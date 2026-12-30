# A value that keeps a borrow is refused where a bound or a `Dyn` names the origin of what it is given

**Severity:** S2

`Sink(&(str, p))` says that a member is given a reference of the origin `p`. A value that keeps such references meets it,
and the call says so: both arguments have `p`. The loan-facts pass refuses the program (E0923) in each of these spellings,
and the tree checker accepts all of them:

| Parameter | Refused since |
| --- | --- |
| `s : &Dyn(CSink(&(str, p)))` | v0.2.97, by the check that closes `issues/fixed/2026-12-29-a-bound-of-an-elided-origin-is-met-by-a-type-that-keeps-one-origin.md` |
| `s : &S`, `where(S <: CSink(&(str, p)))` | v0.2.96, in the body of `feed` |
| `s : &Impl(CSink(&(str, p)))` | v0.2.96, in the body of `feed` |
| `s : &Impl(CSink(T))`, `v : T` | v0.2.96, in the body of `feed` |

```yo
{ println } :: import("std/fmt");
{ String } :: import("std/string");
{ Cell } :: import("std/sync/cell");
CSink :: (fn(comptime(T) : Type) -> comptime(Trait))(trait(put : (fn(self : &Self, v : T) -> unit)));
C :: (fn(comptime(T) : Type, where(T <: Copy)) -> comptime(Type))(struct(c : Cell(Option(T))));
impl(
  generic(T : Type),
  where(T <: Copy),
  C(T),
  CSink(T)(
    put : (fn(self : &Self, v : T) -> unit)({
      self.c.set(.Some(v));
    })
  )
);
feed :: (fn(generic(p : Origin), s : &Dyn(CSink(&(str, p))), v : &(str, p)) -> unit)(s.put(v));
main :: (fn() -> unit)({
  b := String.from("hello heap string");
  k := C(&str)(c : Cell(Option(&str)).new(.None));
  w := b.as_str();
  feed(dyn(&k), w);
  match(k.c.get(), .Some(s) => println(s), .None => ());
});
export(main);
```

## What to write instead

Both of these are accepted, and the help of the error names the first:

```yo ignore
feed :: (fn(generic(S : Type, T : Type), s : &S, v : T, where(S <: CSink(T))) -> unit)(s.put(v));
feed :: (fn(generic(p : Origin), s : &C(&(str, p)), v : &(str, p)) -> unit)(s.put(v));
```

## Root cause

A bound's trait arguments tie type variables (`bound_flows`, `ties_of`) and no origin variable: `p` in `CSink(&(str, p))` is not
related to what `S` or the `Impl` holds, so the body cannot know that `p` goes into it. A `Dyn` has one position, `static`, and
nothing in its type stands for `p`. The coercion is refused for that reason, since the body of `feed` does not say that `p` is kept.

## Direction

For a bound: an origin parameter in a trait's argument ties like a type variable does. For a `Dyn`: `Dyn(Tr(A))` gets the
positions of `A` (`issues/2026-12-29-a-dyn-of-a-value-that-borrows-is-refused.md`), and the coercion relates them to what the
impl writes there.
