# A bound that names an origin of the callee inside another type ties nothing at the call

**Severity:** S1

**Status:** fixed in v0.2.98.

`where(S <: Sink(Option(&(str, q))))` lets `go` store a reference of its origin `q` in the `S` that it is lent. A call of `go` does
not know it: the caller's value keeps a reference that ends. Both borrow checkers accept the program, and AddressSanitizer reports a
heap-use-after-free (v0.2.96; v0.2.95 accepts it as well).

```yo
{ println } :: import("std/fmt");
{ String } :: import("std/string");
Sink :: (fn(comptime(T) : Type) -> comptime(Trait))(trait(put : (fn(self : &mut Self, v : T) -> unit)));
K :: (fn(comptime(T) : Type, where(T <: Copy)) -> comptime(Type))(struct(c : Option(T)));
impl(
  generic(T : Type),
  where(T <: Copy),
  K(T),
  Sink(T)(
    put : (fn(self : &mut Self, v : T) -> unit)({
      self.c = .Some(v);
    })
  )
);
go :: (fn(generic(S : Type, q : Origin), s : &mut S, v : &(str, q), where(S <: Sink(Option(&(str, q))))) -> unit)(s.put(.Some(v)));
main :: (fn() -> unit)({
  mut(k) := K(Option(&str))(c : .None);
  {
    b := String.from("hello heap string");
    r := b.as_str();
    go(&mut k, r);
  };
  match(k.c, .Some(.Some(s)) => println(s), _ => ());
});
export(main);
```

| What the callee is lent | v0.2.96 |
| --- | --- |
| `s : &mut S`, `where(S <: Sink(Option(&(str, q))))` | accepted, use after free |
| `s : &mut Impl(Sink(Option(&(str, q))))` | accepted, use after free |
| `s : &mut S`, `where(S <: Bag(Item := Option(&(str, q))))` | accepted, use after free |
| the same three with `&(str, q)` alone | the body is refused (E0923), and so are right programs (`issues/2026-12-30-a-value-that-borrows-is-refused-where-a-bound-names-the-origin-it-is-given.md`) |
| a member that gives one, `Give(Option(&(str, q)))` | the body is refused (E0923) |

## What to write instead

A type variable for what is given. The call then ties the two, and refuses the program above (E0911):

```yo ignore
go :: (fn(generic(S : Type, T : Type), s : &mut S, v : T, where(S <: Sink(T))) -> unit)(s.put(v));
```

## Root cause

`bound_flows` (`src/evaluator/loans/relate.yo`) reads what a bound's members take and give for the type variables of the
signature. An origin parameter that stands in the trait's arguments is not one of them. So nothing says at the call that what has the
origin `q` may be in `S` afterwards.

## Fix (v0.2.98)

`named_stores` (`src/evaluator/loans/ties.yo`) reads the origins that a bound names in what a member is given: in the trait's arguments, in what the bound
says an associated type is, and in the parameters of a function trait. For each one that the signature declares there is a flow into the positions of the
bounded value that can be written through, and into those of an `Impl(...)` parameter. A call makes it true (`_named_stores`, `loans/derive.yo`), and the
body knows it (`_enter_named_stores`, `yir-build/walk.yo`). In the `where` of an impl an origin parameter ties the parts of the type as a type variable does
(`_variable_edges`).

Tests: `tests/origins/unsound/origin-of-a-bound-*`; a `-pos` is right. `origin-of-a-bound-written-as-a-type*` are the form with a type variable.
