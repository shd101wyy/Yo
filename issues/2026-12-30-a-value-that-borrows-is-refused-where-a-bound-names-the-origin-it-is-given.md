# A value that keeps a borrow is refused where a bound or a `Dyn` names the origin of what it is given

**Severity:** S2

`Sink(&(str, p))` says that a member is given a reference of the origin `p`. A value that keeps such references meets it,
and the call says so: both arguments have `p`. The loan-facts pass refuses the program (E0923) in two spellings,
and the tree checker accepts both:

| Parameter | |
| --- | --- |
| `s : &Dyn(CSink(&(str, p)))` | refused since v0.2.97, by the check that closes `issues/fixed/2026-12-29-a-bound-of-an-elided-origin-is-met-by-a-type-that-keeps-one-origin.md` |
| `s : &Impl(CSink(T))`, `v : T` | refused since v0.2.96, in the body of `feed` |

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

- A `Dyn` has one position, `static`, and nothing in its type stands for `p`. The coercion is refused for that reason, since the body of `feed` does not say
  that `p` is kept.
- The bound of an `Impl(...)` parameter ties the origins that it names with what the `Impl` holds, and no type variable.

## Direction

For a `Dyn`: `Dyn(Tr(A))` gets the positions of `A` (`issues/2026-12-29-a-dyn-of-a-value-that-borrows-is-refused.md`), and the coercion relates them to what the
impl writes there. For an `Impl(...)`: a type variable in its bound ties like one in a `where` does.
