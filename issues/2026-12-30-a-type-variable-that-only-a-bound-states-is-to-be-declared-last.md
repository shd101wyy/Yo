# A type variable that only a bound states has to be declared last, or the call is an internal error

**Severity:** S2 (a right program ends in E1301)

Found 2026-12-30 with the check of the v0.2.97 notes. v0.2.96 has it too.

```yo
{ println } :: import("std/fmt");
{ ArrayList } :: import("std/collections/array-list");
{ String } :: import("std/string");
H :: (fn(comptime(o) : Origin) -> comptime(Type))(struct(r : &(i32, o)));
Sink :: (fn(comptime(T) : Type) -> comptime(Trait))(trait(take : (fn(self : &mut Self, v : T) -> unit)));
Bag :: (fn(comptime(T) : Type) -> comptime(Type))(struct(c : Option(T)));
impl(
  generic(T : Type),
  Bag(T),
  Sink(T)(
    take : (fn(self : &mut Self, v : T) -> unit)({
      self.c = .Some(v);
    })
  )
);
feed :: (fn(generic(I : Type, A : Type, S : Type), it : I, s : &mut S, where(I <: Iterator(Item := A)), where(S <: Sink(A))) -> unit)({
  mut(i) := it;
  match(i.next(), .Some(a) => s.take(a), .None => ());
});
main :: (fn() -> unit)({
  x := i32(7);
  mut(l) := ArrayList(i32).new();
  l.push(x);
  mut(b) := Bag(i32)(c : .None);
  feed(l.into_iter(), &mut b);
  match(&b.c, .Some(h) => println(h), .None => ());
});
export(main);
```

```text
error[E1301]: internal compiler error: `take` in a generic body: the receiver has type `&mut Bag(i32)`, 1 reference(s) above the type parameter `S`, which is `i32` here.
```

`A` is stated by `I <: Iterator(Item := A)` alone, `I` and `S` by an argument each. The order of the three decides:

| `generic(...)` | |
| --- | --- |
| `S, I, A` and `I, S, A` | runs |
| `I, A, S` | E1301 at `s.take(a)`: `S` is what `A` should be |
| `A, S, I` and `S, A, I` | E1301 at `i.next()`: `I` is what `A` should be |
| `A, I, S` | E1301 at `i.next()`: `I` is what `S` should be |

With an `A` that an argument states (`a : A`), `generic(A, S)` runs.

## Root cause

Not established. The table reads as if the arguments that the call infers were kept in the order in which they were found, with `A` last, and given
to the variables by position. The error itself is raised in `src/evaluator/calls/function.yo`, which only notices it.

## What to write instead

Declare the variable that only a bound states last: `generic(I : Type, S : Type, A : Type)`.
