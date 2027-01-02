# Traits

Traits and `impl`: defining and implementing a trait, static methods,
associated types, coherence, calling an ambiguous method, `Impl(Trait)` types,
the subscript traits `Index`/`IndexMut`, and `Deref`. Trait objects (`Dyn`) are
in [TRAIT_OBJECTS.md](./TRAIT_OBJECTS.md); deriving impls is in
[DERIVE_TRAITS.md](./DERIVE_TRAITS.md).

## Defining and implementing traits

Traits define collections of functions and types that can be implemented for types. They work similarly to traits in Rust. Note that `impl` takes the receiver type as the first argument, followed by the trait implementation.

A trait is defined as a function that returns a `Trait` type containing field definitions.

```yo
// Define a trait (like a trait in Rust)
Summary :: trait(
  summarize : (fn(self : &mut Self) -> String)
);

Display :: trait(
  display : (fn(self : &mut Self) -> String),
  where(Self <: Summary) // Constraint
);

NewsArticle :: struct(
  headline : String,
  location : String,
  author : String,
  content : String
);

// Implement the Summary trait for NewsArticle
impl(
  NewsArticle,
  Summary(
    summarize : (
      self ->
        `${self.headline}, by ${self.author} (${self.location})`
    )
  )
);

// Implement the Display trait for NewsArticle
impl(
  NewsArticle,
  Display(
    display : (
      self ->
        `Headline: ${self.headline}\n`
    )
  )
);

// Pass in function
notify :: (fn(item : &mut NewsArticle) -> unit)({
  println(`Breaking news! ${item.summarize()}`);
});

// Generic function with trait constraint
notify2 :: (fn(generic(T : Type), item : &mut T, where(T <: Display)) -> unit)({
  println(`Breaking news! ${item.summarize()}`);
  println(`Breaking news! ${item.display()}`);
});
```

A trait declares its members, `name : Type`, and each `impl` gives them. A function or a constant may have a default, `(name : Type) ?= value`; an `impl` that does not write the member takes it:

```yo
Limited :: trait(
  Item : Type,
  (LIMIT : usize) ?= usize(8),
  (has_room : (fn(self : &Self, used : usize) -> bool)) ?= ((self, used) -> (used < Self.LIMIT))
);
Pool :: struct(id : i32);
Page :: struct(id : i32);
impl(Pool, Limited(Item : i32)); // Pool.LIMIT is 8
impl(Page, Limited(Item : u8, LIMIT : usize(4096)));
```

- An associated type has no default: each `impl` gives its own.
- A constant's default is one value for every type, so it does not name `Self`. A function's may.
- A constant of a generic `impl` may read the parameters of the `impl`, and each type has its own value: `LIMIT : size_of(T)` in `impl(generic(T : Type), Shelf(T), …)`.
- A constant that no `impl` may change is no member. Define it with `::` beside the trait.

A member that is written another way, `LIMIT := usize(8)` or `Item ?= i32`, is error E0646.

An `impl` takes, after its receiver:

- a member of the type itself, `name : value`;
- a trait with the members it gives, `Trait(name : value)`: `Trait()` when all of its members have
  defaults, and `Conv(i32)(...)` when the trait takes an argument;
- a negative impl of a marker trait, `!(Send)`;
- after `generic(...)`, the clauses `where(...)` and `duck(...)`.

Any other argument is error E0640, and so is a member given twice. In particular a member is
written with `:`; `name :: value` defines a name in a block or a module and gives an `impl` nothing. A
member the trait does not declare is E0602, and so is a trait entry that leaves out a member without a
default, an associated type included, in a generic `impl` as in any other.

A member written as a literal, such as `self -> ...`, takes its parameter types from the trait. A member may also be a function with its own signature, and that signature must be the trait's (E0602). In a generic `impl` the types are compared with the type variables in them: for a trait's `-> T` a member that returns `i64` does not fit, whatever `T` is at the calls. Only the receiver may differ, and only where every call through the trait still works:

| The trait declares | The member may take |
| --- | --- |
| `self : &Self` | `self : &Self`, or `self : Self` when the type is `Copy` |
| `self : &mut Self` | `self : &mut Self`, `self : &Self`, or `self : Self` when the type is `Copy` |

A call through the trait passes the borrow the trait declares. A member that takes `self : Self` there works on a copy, so for a type that is not `Copy` it is E0602, and a member that writes a receiver the trait lends read-only is E0908.

### Bounds

`<:` is the bound operator: `T <: Trait` reads "`T` implements `Trait`". Several bounds on one type are a tuple, `T <: (Clone, Hash)`, and a function trait is grouped, `F <: (Fn(x : i32) -> i32)`. A `where(...)` holds one bound, and a second bound is a second clause: `where(T <: Clone), where(U <: Hash)`. The form is the same in every `where(...)`: a function's, a type constructor's, a trait's, an impl's and a derive's. In a trait, `where(Self <: Shape)` declares a supertrait and `where(Self.Item <: Clone)` bounds an associated type; an impl's `where(...)` bounds the impl's own `generic(...)` binders.

A name's `:` gives it a type or a kind, never a trait. A binder's kind is `Type`, `?Sized`, `Type.Struct`, `Origin`, `Trait` or a type constructor's kind, and its bounds go in `where(...)`: Rust's `T: Clone + Hash` is `generic(T : Type), where(T <: (Clone, Hash))`. A value's type names one type, so a trait reaches it through `Impl(...)` or `Dyn(...)`:

| To | Write |
| --- | --- |
| require that a type implements a trait | `where(T <: Trait)` |
| ask whether it does (a compile-time `bool`) | `Type.impls(T, Trait)` |
| call the impl a type has for a trait | `(T <: Trait).m(a)` |
| take a value of one implementing type | `x : Impl(Trait)` |
| erase a value's type to the trait | `dyn(&x)`, a `&Dyn(Trait)`; `dyn(Box.new(x))`, a `Box(Dyn(Trait))` |

Yo has no subtyping. A bound never lets a `T` stand where a `Dyn(Trait)` is expected: `dyn(&x)` writes the conversion. `<:` never relates two types or two traits.

The wrong spellings are errors where they are written. A bound in a kind slot is E0624: `where(T : Trait)`, `generic(T : Trait)`, `generic(T : (A, B))`, `generic(T <: Trait)`, `trait(Item : Trait, ...)`, and a right side that is not a trait (`T <: Circle`, with `Circle` a struct). `yo fix` rewrites `where(T : Trait)` to `<:`, and moves a bound out of a binder's kind slot in two passes: the bound into a `where(...)` of the signature, then the kind `Type`. A trait as a value's type is E0625: `a : Trait`, `a : &Trait`, `-> Trait`, `(x : Trait) = v`, `struct(v : Trait)`. A trait constructor names its argument, `where(T <: Eq(T))`; `where(T <: Eq)` is E0603. A member read off the bare trait is E0628, called or not: `View.view(c)`, `f := View.view`, `Default.default()`. The trait lists requirements and names no implementation; write `(C <: View).view(c)` (`(T <: View).view(t)` in a generic body, `(&C <: View).view(t)` for `t : &C`) or call the method on the value, `c.view()`. The help writes the qualified call from the first argument's type and `yo fix` applies it. `Self.X`, `T.X` and `(T <: Tr).X` are reads off a type and stay valid; `Drop.drop(x)` is E0915.

### Static trait methods

A trait method with no `self` parameter is a static method. Call it on an implementing type (`Point.make(...)`), or on a type parameter the trait constrains (`T.make(...)`). Constructor-style traits are written this way; `FromJson`'s `from_json(v)` is one.

```yo
{ println } :: import("std/fmt");

// A trait method without `self` is a static (constructor-style) method.
Make :: trait(make : (fn(n : i32) -> Self));

Point :: struct(x : i32, y : i32);
impl(Point, Make(make : (n -> Point(x : n, y : n))));

Meters :: struct(v : i32);
impl(Meters, Make(make : (n -> Meters(v : (n * i32(1000))))));

// Called on the type, or on a type parameter in a generic body.
build :: (fn(comptime(T) : Type, n : i32, where(T <: Make)) -> T)(T.make(n));

main :: (fn() -> unit)({
  p := Point.make(i32(3));
  m := build(Meters, i32(2));
  println(`${p.x} ${p.y} ${m.v}`); // 3 3 2000
});
export(main);
```

### Integer literals in a generic body: `FromIntLiteral`

A literal does not take the type of a type parameter, so a generic body writes one through the prelude trait `FromIntLiteral`:

```yo ignore
FromIntLiteral :: trait(
  from_int_literal : (fn(comptime(value) : comptime_int) -> Self)
);
```

The ten integer types, `f32` and `f64` implement it. `T.from_int_literal(0)` in a body bounded by `where(T <: FromIntLiteral)` is `0` as a `T`. The value is a compile-time parameter checked against the instantiated type's range, so `T.from_int_literal(300)` with `T = u8` is E1102, reported in the body with an `instantiated here` note at the call.

```yo
{ println } :: import("std/fmt");

// `T.from_int_literal(0)` is the literal `0` as a `T`.
clamp_to_zero :: (fn(generic(T : Type), x : T, where(T <: (Ord(T), FromIntLiteral))) -> T)({
  zero := T.from_int_literal(0);
  cond((x < zero) => zero, true => x)
});

main :: (fn() -> unit)({
  println(`${clamp_to_zero(i32(-5))} ${clamp_to_zero(u8(7))} ${clamp_to_zero(f64(-2.5))}`); // 0 7 0
});
export(main);
```

### Associated types in a trait's `where` clause

A trait declares an associated type before the members that name it (`Item : Type` first, then `next : (fn(...) -> Option(Self.Item))`). Its `where` clause may use its own projections to constrain a DIFFERENT type, as `IntoIterator` does with `where(Self.IntoIter <: Iterator(Item :: Self.Item))`. It may not bind an associated type of `Self` itself to one of `Self`'s own projections:

```yo
Source :: trait(Item : Type, pull : (fn(self : &mut Self) -> Option(Self.Item)));

// error: Expected type for associated type constraint "Item", got: (Self.Item)
Peekable :: trait(
  Item : Type,
  peek : (fn(self : Self) -> Option(Self.Item)),
  where(Self <: Source(Item :: Self.Item))
);
```

Both of these are accepted:

```yo
Source :: trait(Item : Type, pull : (fn(self : &mut Self) -> Option(Self.Item)));

// Constrain `Self` without binding its associated type...
Rewindable :: trait(
  rewind : (fn(self : &mut Self) -> unit),
  where(Self <: Source)
);

// ...or constrain a different associated type through `Self.Item`.
Pullable :: trait(
  Item : Type,
  Iter : Type,
  source : (fn(self : Self) -> Self.Iter),
  where(Self.Iter <: Source(Item :: Self.Item))
);
```

### Coherence: one impl per type and trait

A type implements a trait at most once, in the whole program. Each of these is error E0612:

- a second `impl(P, Summary(...))`, in the same module or another one;
- an impl of a trait that an imported module or the prelude already implements for that type,
  such as `impl(i32, Display(...))`;
- a generic impl together with another impl of the same trait that shares a type with it, in either
  order: `impl(generic(T : Type), G(T), Summary(...))` beside `impl(G(i32), Summary(...))` or
  `impl(generic(T : Type), G(Option(T)), Summary(...))`, and `H(T, i32)` beside `H(i32, T)`, which
  share `H(i32, i32)`. One generic impl overlaps itself in the same way: `From(X)` and `From(Y)` for
  `Either(X, Y)` are one impl twice for `Either(i32, i32)`.

A type may implement a generic trait once for each argument: `impl(P, Tag(i32)(...))` beside `impl(P, Tag(bool)(...))`.
A `Dyn(Tag(bool))`, a bound `S <: Tag(bool)` and `(P <: Tag(bool)).tag(&p)` each call the member of the second. Two
impls that differ only in an origin are the same impl twice (E0612).

A trait impl stands in the module that declares the trait, in the one that declares the type, or in the one
that declares a type argument of either. Anywhere else it is error E0643:

```yo ignore
// money.yo
{ String } :: import("std/string");
Money :: struct(cents : i64);
impl(Money, Display(...));          // fine: this module declares Money
impl(i64, From(Money)(...));        // fine: Money is a type argument of From(Money)
impl(Box(Money), Summary(...));     // fine: Money is a type argument of Box(Money)
impl(String, Default(...));         // E0643: std declares both String and Default
```

Whoever asks whether a type implements a trait names both, and so imports the modules that declare them. An impl that
stands there is seen by everyone who can ask, whatever the order of the imports, and two libraries cannot bring the same impl
into one program. A type that no module declares (`i32`, a tuple, a bare `T`) does not count, and `derive(P, ...)` follows the same
rule. To implement a foreign trait for a foreign type, declare a type of your own that holds the value
(`Title :: newtype(text : String)`) and write the impl for it. Methods without a trait (`impl(P, m : ...)`) may
stand in any module. Negative impls and `Drop` impls stand in the type's module only (E0641).

A method belongs to the instances that the impl's `where(...)` admits: with `impl(generic(T : Type), where(T <: Copy), G(T), show : ...)`,
`g.show()` on a `G(String)` is E0610, and the error names the impl and the bound.

Yo has no specialization, so a more specific impl does not override a general one. Two instantiations of a
generic trait are different traits (`Eq(String)` and `Eq(str)`), and so are two values of a trait's or a
type's argument (`Grid(T, usize(3))` and `Grid(T, usize(4))`).

Bounds keep two impls apart only when no shared type can meet them: `impl(generic(T : Type), where(T <: Bound), T, Summary(...))`
stands beside `impl(generic(T : Type), G(T), Summary(...))` while no impl gives any `G(T)` the trait
`Bound`, and an impl that does is E0612, wherever it is written. Two impls with one receiver and two
bounds (`where(T <: A)` and `where(T <: B)` over one `G(T)`) are E0612, since a later type may meet both.

Two inherent impls may cover one type when they define different members. A member that both define is
E0612 as well: `impl(generic(T : Type), G(T), m : ...)` beside `impl(G(i32), m : ...)`.

An inherent blanket impl, one whose receiver is a bare type variable
(`impl(generic(T : Type), where(T <: Bound), T, m : ...)`), defines `m` on every type that meets
`Bound`, and a generic body whose bounds entail `Bound` calls it. Each of these is E0612 too, in
either order:

- a second inherent blanket impl defining `m` whose bounds entail the first's, or the first's
  entail its own (every receiver of the narrower impl meets the wider one);
- a concrete inherent `m` (`impl(P, m : ...)`) on a type that satisfies `Bound`;
- an `m` that one of the impl's own `where` traits, or their supertraits, declares.

Two inherent impls over one receiver, blanket or not, whose bounds are unrelated may both define `m`: `std`'s `Iterator` and
`Stream` combinators both define `map`. A call is ambiguous only on a receiver that meets both
bounds, and the ambiguity is an error at that call, never the impl registered first: a concrete
receiver's `x.m()` is E0616, naming both impls, and a generic body whose bounds entail both is
E0634. An inherent member has no qualified form, so the remedy is a receiver that meets one bound,
or a member renamed in one impl.

### Trait Method Disambiguation

When a type implements multiple traits that define methods with the same name, `where` clause constraints determine which trait's method is used:

```yo
T1 :: trait(get_number : (fn(self : Self) -> i32));
T2 :: trait(get_number : (fn(self : Self) -> i32));

Point :: struct(x : i32, y : i32);
derive(Point, Copy, Clone);
impl(Point, T1(get_number : (self -> self.x)));
impl(Point, T2(get_number : (self -> self.y)));

// Implicit dispatch — where(T <: T1) constrains self.get_number() to T1's method
use_t1 :: (fn(generic(T : Type), self : T, where(T <: T1)) -> i32)({
  return(self.get_number()); // Returns self.x (10)
});

// Explicit dispatch — (T <: T2).method(self) syntax
use_t2 :: (fn(generic(T : Type), self : T, where(T <: T2)) -> i32)({
  return((T <: T2).get_number(self)); // Returns self.y (20)
});

point := Point(10, 20);
use_t1(point); // 10
use_t2(point); // 20
```

A body whose bounds are both traits selects neither: `x.get_number()` under
`where(T <: (T1, T2))` is E0616, whatever the order of the bounds or of the
impls, as it is on a `Point`. So is a static member, `T.make()`. The qualified
form names the trait. Bounds of two parameters do not meet: with
`where(T <: T1), where(U <: T2)`, `t.get_number()` is `T1`'s and `u.get_number()`
is `T2`'s, also when `T` and `U` are one type.

A constant and an associated type follow the same rule: under `where(T <: T1)`,
`T.K` is `T1`'s `K`, and so is `Self.K` in a default of `T1` or in an `impl` of
it. On a type, `Point.K` is the type's own constant, else the one its traits
agree on; where two of them give it different values it is E0616, and
`(Point <: T1).K` names the trait.

A type's own method comes before a trait's of the same name: with
`impl(Point, get_number : ...)` beside the two above, `p.get_number()`,
`Point.get_number(p)` and `Self.get_number(self)` call that one, and
`(Point <: T1).get_number(p)` the trait's. A body inside an `impl` reads the same
candidates as code outside it, wherever the members stand: in `T2`'s impl for
`Point`, `self.get_number()` is E0616, and `(Self <: T2).get_number(self)` is
the member of that impl.

A name that goes through a type parameter means the bound's member, whatever the
type declares itself: under `where(T <: T1)`, `T.get_number(x)` and
`x.get_number()` call `T1`'s on a `Point` too, and so do `Self.get_number(self)`
and `self.get_number()` in a default of `T1`. A member of a supertrait of the
bound is reached the same way.

## A trait as an interface: handlers and contracts

A trait is also how a function takes a capability it has no type for: the
trait is the interface, an operation is a method, and a **handler** is a value
of a type that implements it, passed as a parameter
([CAPABILITIES.md](./CAPABILITIES.md#handlers)). The receiver is part of the
interface: `self : &mut Self` changes the handler's state and lends it
exclusively for the call, `self : &Self` may be called by several holders. An
operation answers by returning; one that can fail returns a `Result`.

A member's `requires` and `ensures` are the interface's contract. A caller
relies on the contract, never on an implementation, and each `impl` answers
for it: its member asserts the clauses at run time ([FORMAL_VERIFICATION.md](./FORMAL_VERIFICATION.md#trait-contracts-variance--inheritance)).

```yo
{ assert } :: import("std/assert");

// An interface is a trait. Its contract is the `requires` and `ensures` of its
// members; `count` is an observer: the contract reads it.
Counter :: trait(
  count : (fn(self : &Self) -> i64),
  tick : (fn(self : &mut Self, requires(self.count() < i64(1000)), ensures(self.count() == (old(self.count()) + i64(1)))) -> unit)
);

// Each impl member that declares no clause inherits the trait's.
impl(
  i64,
  Counter(
    count : (fn(self : &Self) -> i64)(self.*),
    tick : (fn(self : &mut Self) -> unit)({
      self.* = (self.* + i64(1));
    })
  )
);

// A handler is taken as a bounded type variable, `Impl(Counter)` or `&mut Dyn(Counter)`.
twice :: (fn(generic(C : Type), c : &mut C, where(C <: Counter), requires(c.count() < i64(10)), ensures(c.count() == (old(c.count()) + i64(2)))) -> unit)({
  c.tick();
  c.tick();
});

main :: (fn() -> unit)({
  mut(n) := i64(3);
  twice(&mut n);
  assert(n == i64(5), "3 + 2");
});
export(main);
```

- A member an `impl` writes as a function literal and gives no clause
  inherits the trait's clauses and asserts them at run time, whether it is
  called directly, through a bound or through a `Dyn`. A named function bound to
  a member declares its own, and one that declares none is E0633. So is a member
  that states a `requires` and leaves out the `ensures` its trait states.
- A member with a `self : &Self` receiver, a result and no clause that a clause
  of the same trait reads is an **observer**: it names state behind `self`.
  Each implementation of one is a single expression with a value on every path
  (E0637 otherwise).
- A trait object (`&Dyn(Counter)`) and a bounded type variable are called the
  same way: the member's contract holds for every handler.

## Impl Types

`Impl(TraitName)` creates a type representing any type that implements the specified trait(s). This is similar to `impl Trait` in Rust.

### Basic Usage

```yo
// Define a trait
Id :: trait(
  id : (fn(self : Self) -> Self)
);

// Function accepting any type implementing Id
use_id :: (
  fn(
    generic(T : Type),
    value : T,
    where(T <: Id)
  ) -> T
)({
  return(value.id());
});

// Implement Id for i32
impl(
  i32,
  Id(
    id : (
      self -> {
        println(`i32: ${self}`);
        return(self);
      }
    )
  )
);

// Use it
result := use_id(42); // Prints "i32: 42", returns 42
```

### Impl as Return Type

`Impl` can be used in return types for static dispatch:

```yo
RetI32 :: trait(
  return_i32 : (fn(self : &mut Self) -> i32)
);
impl(bool, RetI32(return_i32 : (self -> cond(self.* => i32(1), true => i32(0)))));
impl(i32, RetI32(return_i32 : (self -> self.*)));

// `Impl(Trait)` is STATIC dispatch: every path must return the SAME concrete
// type, which the compiler infers. Returning `bool` from one arm and `i32` from
// another does not compile.
get_value :: (fn(use_bool : bool) -> Impl(RetI32))({
  cond(
    use_bool => return(i32(1)),
    true => return(i32(42))
  );
});

// To return DIFFERENT concrete types from different arms, erase to `Dyn`:
get_any :: (fn(use_bool : bool) -> Box(Dyn(RetI32)))({
  cond(
    use_bool => return(dyn(Box.new(true))),
    true => return(dyn(Box.new(i32(42))))
  );
});
```

**Important**: Each return path must return a concrete type, not different types that happen to implement the same trait.

The common case is an iterator. A function that returns
`Impl(Iterator(Item :: T))` writes its body as a `gen` block, with no struct
and no `Iterator` impl ([GENERATORS.md](./GENERATORS.md)); std's
`HashMap.keys()`, `HashMap.values()`, `Regex.find_iter` and `error_chain` are
written so.

`Impl(...)` is the whole result, never a part of it: only then does a caller
know its type. `-> Option(Impl(Tr))`, `-> Result(Impl(Iterator(Item :: T)), E)`
and `-> Tuple(Impl(Fn() -> i32), i32)` are error E0644. Inside another type,
write a type that has a name:

```yo
{ println } :: import("std/fmt");
// error E0644: -> Option(Impl(Fn() -> i64))
adder :: (fn(a : i64, b : i64) -> Option(Box(Dyn(Fn() -> i64))))(.Some(dyn(Box.new({ a, b }() => (a + b)))));
// A function that captures nothing is a function pointer.
seven :: (fn() -> Option(fn() -> i64))(.Some(() -> i64(7)));
// A type variable may be such a type: the call names it.
wrap :: (fn(generic(T : Type), v : T) -> Option(T))(.Some(v));
main :: (fn() -> unit)({
  match(adder(i64(1), i64(2)), .Some(f) => println(&f()), .None => ()); // 3
  match(seven(), .Some(f) => println(&f()), .None => ()); // 7
  (five : Impl(Fn() -> i64)) = (() => i64(5));
  match(wrap(five), .Some(f) => println(&f()), .None => ()); // 5
});
export(main);
```

An iterator is `Box(Dyn(Iterator(Item :: T)))`, a future `BoxFuture(T)`. A parameter follows the same rule:
`q : Option(Impl(Tr))` is E0644, and `generic(T : Type), q : Option(T), where(T <: Tr)` takes the same values.
A parameter may be a reference to one, `v : &Impl(Tr)`. A result may not, `-> &Impl(Tr)` is E0644: a function that gives back
a reference it was given names the type, `fn(generic(T : Type), v : &T, where(T <: Tr)) -> &T`.
So do a local, `(o : Option(Impl(Tr))) = v`, and a value, `ArrayList(Impl(Tr)).new()` (E0644): write the type of what goes in,
`ArrayList(type_of(v)).new()`.

### Impl with Multiple Traits

```yo
Speak :: trait(
  speak : (fn(self : Self) -> unit)
);

Run :: trait(
  run : (fn(self : Self) -> unit)
);

// Type must implement both Speak and Run
perform :: (
  fn(
    generic(T : Type),
    actor : T,
    where(T <: (Speak, Run))
  ) -> unit
)({
  actor.speak();
  actor.run();
});
```

## Index Trait

The `Index` trait provides a unified interface for accessing elements of a collection by index. Any type that implements `Index` can use the familiar `value(index)` call syntax, making custom collections behave just like built-in arrays and slices.

### Overview

```yo
// Built-in arrays and custom types use the same syntax:
(arr : [i32 ; 3]) = [i32(10), i32(20), i32(30)];
v := arr(usize(1)); // 20
(mut(list) : ArrayList(i32)) = ArrayList(i32).new();
list.push(i32(42));
first := list(usize(0)); // 42
```

### The Index Trait

The `Index` trait and its write half `IndexMut` are defined in the prelude and are available to all Yo programs:

```yo
Index :: (fn(comptime(Idx) : Type) -> comptime(Trait))(
  trait(
    Output : ?Sized,
    (has_index : (fn(self : &Self, idx : &Idx) -> bool)) ?= ((self, idx) -> true),
    index : (fn(self : &Self, idx : Idx, requires(self.has_index(&idx), "index out of bounds")) -> &Self.Output)
  )
);
IndexMut :: (fn(comptime(Idx) : Type) -> comptime(Trait))(
  trait(
    Output : Type,
    index_mut : (
      fn(self : &mut Self, idx : Idx, requires(self.has_index(&idx), "index out of bounds")) -> &mut Self.Output
    ),
    where(Self <: Index(Idx))
  )
);
```

- **`Idx`**: The index type (e.g., `usize`, or a custom key type), taken by value.
- **`Output`**: An associated type specifying the element type. `Index` and `IndexMut` of the same index type agree on it.
- **`has_index`**: Whether `idx` names an element. `index` and `index_mut` state it as a `requires`, so a bad index stops the program at the call with `requires failed: self.has_index(&(idx)): index out of bounds`. A function that indexes can pass the duty to its caller: `requires(c.has_index(&i))`. An impl that does not write it keeps the default, which is `true` and states no bound; what its `index` does with a bad index is then its own body's. Its body is a function of the receiver and the index alone, with no effect (E0637).
- **`index`**: A read projection: it borrows the container shared and yields the element's place.
- **`index_mut`**: A mutable projection: it borrows the container exclusively and yields the element's place for writing.

```yo
// Read: calls index, then reads the place
v := collection(idx);
// Write via call-syntax assignment: calls index_mut, writes the place
collection(idx) = val;
// Address-of: calls index_mut, returns the place's address
p := addr_of(collection(idx));
```

### Reads and writes: `Index` and `IndexMut`

Element access is split in two, as in Rust.

- **Which method a subscript calls.** `x(i)` read as a value calls `index`. Every write calls `index_mut`: `x(i) = v`, a field of the element (`x(i).f = v`), a nested element (`grid(i)(j) = v`), a `self : &mut Self` method on the element (`x(i).push(v)`), a `&mut` argument (`f(&mut x(i))`), `addr_of(x(i))`, and a `&mut` local borrow of it. A read-modify-write such as `x(i) = (x(i) + 1)` is a read and then a write. Yo has no compound assignment operator.
- **Read-only elements.** A type that implements `Index` without `IndexMut` has read-only elements, and a write through `x(i)` is a compile error naming the missing `IndexMut`.
- **A writable receiver.** `index_mut` takes `self : &mut Self`, so writing `x(i)` through a read-only borrow of `x` (a `x : &T` parameter) is E0908.
- **`IndexMut` needs `Index`.** A type with `IndexMut(Idx)` implements `Index(Idx)` too, whose `has_index` is the bound of both.
- **One `Output`.** `Index` and `IndexMut` of the same index type must agree on `Output`.
- **`Deref` and `DerefMut` are chosen the same way.** `w.*` on an owner (`Array(T, N)`, a user type over a `[T]`) is the place its `deref` projection yields, and every write through it calls `deref_mut` instead; a type with `Deref` and no `DerefMut` has a read-only `.*` ([Dereference](#dereference)).

#### Projections

`index` and `index_mut` are **projections**: functions whose result is a borrow, `-> &T` or `-> &mut T`. A projection yields one place. Its result expression is that place written with the borrow sigil of its result type:

```yo ignore
Trio :: struct(a : i32, b : i32, c : i32);
impl(
  Trio,
  Index(usize)(
    Output : i32,
    index : (fn(self : &Self, idx : usize) -> &Self.Output)(
      cond(
        (idx == usize(0)) => &self.a,
        (idx == usize(1)) => &self.b,
        true => &self.c
      )
    )
  )
);
impl(
  Trio,
  IndexMut(usize)(
    Output : i32,
    index_mut : (fn(self : &mut Self, idx : usize) -> &mut Self.Output)(
      cond(
        (idx == usize(0)) => &mut self.a,
        (idx == usize(1)) => &mut self.b,
        true => &mut self.c
      )
    )
  )
);
t := Trio(a : i32(1), b : i32(2), c : i32(3));
t(usize(1)) = i32(20); // index_mut
assert(t(usize(1)) == i32(20), "index");
```

The rules a projection follows:

- **The place is reached from a borrow parameter.** The place is rooted at one of the projection's own `&`/`&mut` parameters, through field steps and element accesses. A local, a temporary, a by-value parameter or a module-level binding is rejected, because its storage ends with the call. A `-> &mut T` projection's place is rooted at a `&mut` parameter.
- **The sigil matches the result.** A `-> &T` projection writes `&place`, and a `-> &mut T` one writes `&mut place`. A reference binding is also a result: `x` for a parameter `x : &T` is the reference itself (the result is a reference slot, so the bare read is the reference, exactly as `&x.*` is), with the same root and origin checks. A call of another projection is a result too: `r.get()` or `bump(h)` is the reference that call returns, lent on exactly as `&r.get()` is, so its arguments must be rooted at this projection's borrow parameters. A `&mut` binding may be returned as `&T`; a `&` binding cannot be returned as `&mut T`.
- **Raw-pointer places.** Inside `unsafe(...)` the place may be a raw-pointer dereference (`unsafe(&p.add(i).*)`), and the result may be the raw pointer `*T` itself. This is the form std's buffers use.
- **ABI.** A projection's `&T` parameters are passed by pointer (a `&T` parameter is passed by value elsewhere), so the place it returns is the caller's.
- **Calling a projection directly.** A projection is also an ordinary function or method, called by name: `t.index(i)`, `Trio.index(&t, i)`, `first(&t)`. A function value of a projection type is called the same way: a `fn(s : &T) -> &U` parameter or field, or an `Impl(Fn(s : &T) -> &U)` or `Dyn(Fn(s : &T) -> &U)` holding a named projection or a closure whose body yields `&place`. The call's result is the place itself, never a copy:
  - as an operand it is read through (`t.index(i) + 1`);
  - as a receiver it is lent (`n.name(0).len()`, `n.name_mut(0).push_str("!")`), and a subscript on it indexes the place (`g.index_mut(0)(2) = v`);
  - as the argument of a `&T` or `&mut T` parameter it is lent as written (`f(t.index(i))`);
  - `r := t.index(i)` binds a local borrow, `&` or `&mut` as the result is, live until its last use. `(v : T) = t.index(i)` copies the value out instead;
  - a `&mut` projection's call is the left of `=` (`t.index_mut(i) = v`, or `t.index_mut(i).* = v`).
- **The result's roots.** The place lies in the call's borrowed arguments, the receiver included (a `&mut` projection's place lies in its `&mut` arguments). While a binding of the result is live, a `&` result freezes them (no write or move), and a `&mut` result allows no access to them except through the binding (E0911). The binding never leaves the function (E0912), and a projection call whose borrowed argument is a temporary cannot be bound.
- **Read projections are read-only.** Writing a `&` projection's place, calling a `self : &mut Self` method on it, or lending it to a `&mut` parameter is E0908. A `&mut` projection's call needs a writable receiver, as any `&mut self` method does.
- **A projection may yield another projection's result** (`&g.index(i).a`, `&mut g.index_mut(i).b`) when that call's borrowed arguments are rooted at its own borrow parameters. A `-> &mut T` projection yields only a `&mut` projection's place.

### Implementing Index

#### Basic Implementation

```yo
MyArray :: struct(data0 : i32, data1 : i32, data2 : i32);

impl(
  MyArray,
  Index(usize)(
    Output : i32,
    // The bound: `index` and `index_mut` check it before their bodies run.
    has_index : (fn(self : &Self, idx : &usize) -> bool)(idx.* < usize(3)),
    index : (fn(self : &Self, idx : usize) -> &Self.Output)(
      cond(
        (idx == usize(0)) => &self.data0,
        (idx == usize(1)) => &self.data1,
        true => &self.data2
      )
    )
  )
);
// Without this impl, `arr(i)` reads but `arr(i) = v` is a compile error.
impl(
  MyArray,
  IndexMut(usize)(
    Output : i32,
    index_mut : (fn(self : &mut Self, idx : usize) -> &mut Self.Output)(
      cond(
        (idx == usize(0)) => &mut self.data0,
        (idx == usize(1)) => &mut self.data1,
        true => &mut self.data2
      )
    )
  )
);

// Usage:
(arr : MyArray) = MyArray(i32(10), i32(20), i32(30));
assert(arr(usize(0)) == i32(10), "should be 10");
assert(arr(usize(1)) == i32(20), "should be 20");
```

#### Generic Implementation

For generic types like `ArrayList(T)`, use `generic` in the impl. std's buffers yield a raw pointer into the buffer, and the `IndexMut` impl repeats the clause and the body with `self : &mut Self` and `-> &mut Self.Output`. The bound is in `has_index`, and the clause is the trait's, restated with a text of its own:

```yo
impl(
  generic(T : Type),
  ArrayList(T),
  Index(usize)(
    Output : T,
    has_index : (fn(self : &Self, idx : &usize) -> bool)(idx.* < self._length),
    index : (fn(self : &Self, idx : usize, requires(self.has_index(&idx), "ArrayList: index out of bounds")) -> &Self.Output)(
      match(
        self._ptr,
        .Some(_ptr) => unsafe(_ptr.add(idx)),
        .None => panic("ArrayList: index on empty list")
      )
    )
  )
);
```

### Address-of Optimization

When you write `addr_of(collection(idx))`, the compiler detects this pattern and avoids the dereference step. Instead of generating:

```c
// Without optimization (hypothetical):
T temp = *Index_index(&collection, idx);
T* result = &temp;  // ← dangling pointer!
```

It generates:

```c
// With optimization:
T* result = Index_index(&collection, idx);  // ← direct pointer
```

This is critical for correctness — the pointer remains valid and points directly into the collection's storage. You can use it for mutation:

```yo
(mut(list) : ArrayList(i32)) = ArrayList(i32).new();
list.push(i32(100));

// Mutate via call-syntax assignment
list(usize(0)) = i32(999);
assert(list(usize(0)) == i32(999), "should be 999");
```

### Range Slicing

An array takes a range with `..` (exclusive end) or `..=` (inclusive end) as its index. The range is a place of type `[T]`, so `&arr(a .. b)` is a `&[T]` over the array's own elements, borrowed from it. An end past the length is clamped to it:

```yo
(arr : [i32 ; 5]) = [i32(10), i32(20), i32(30), i32(40), i32(50)];

// Exclusive range: elements at indices 1, 2, 3
s := &arr(usize(1) .. usize(4));
assert(s.len() == usize(3), "length is 3");
assert(s(usize(0)) == i32(20), "first element is 20");

// Inclusive range: elements at indices 1, 2, 3
s2 := &arr(usize(1) ..= usize(3));
assert(s2.len() == usize(3), "length is 3");
assert(s2(usize(0)) == i32(20), "first element is 20");

// A range of a view is a view of the same elements; `to_owned` copies them out
sub := &s(usize(0) .. usize(2));
assert(sub.len() == usize(2), "two elements");
(owned : ArrayList(i32)) = sub.to_owned();
assert(owned(usize(1)) == i32(30), "a copy");
```

The `..` and `..=` operators produce `Range(usize)` and `RangeInclusive(usize)` types, which are defined in the prelude:

```yo
Range :: (fn(comptime(T) : Type) -> comptime(Type))(
  struct(start : T, end : T)
);

RangeInclusive :: (fn(comptime(T) : Type) -> comptime(Type))(
  struct(start : T, end : T)
);
```

`unsize(&arr)` is the view of a whole array, and a range of it works the same way:

```yo
(arr : [i32 ; 5]) = [i32(10), i32(20), i32(30), i32(40), i32(50)];
whole := unsize(&arr); // &[i32]
middle := &whole(usize(1) .. usize(4)); // &[i32]: elements 1, 2, 3 of `arr`
assert(middle.len() == usize(3), "three elements, no copy");
```

### Built-in vs. Trait-based Indexing

An element of an array (`[T; N]`) uses built-in indexing that generates direct C array access (`arr.data[idx]`).

Everything else uses the Index trait: a range of an array, `[T]`, and collections like `ArrayList`. The dispatch order is:

1. Built-in array indexing (if the callee is `[T; N]` and the argument is no range)
2. Index trait dispatch (looks up `Index(type_of(arg))` impl on the callee type)
3. Regular function call

### Inline with Operators

Index expressions work seamlessly with operators. The result is auto-dereferenced before being passed to operators:

```yo
(arr : [i32 ; 3]) = [i32(10), i32(20), i32(30)];

// Comparison
assert(arr(usize(0)) == i32(10), "works with ==");
assert(arr(usize(0)) < arr(usize(1)), "works with <");

// Arithmetic
sum := (arr(usize(0)) + arr(usize(1)));
assert(sum == i32(30), "works with +");
```

### Standard Library Implementations

The following standard library types implement the `Index` trait:

#### ArrayList(T) — `Index(usize)`

```yo
(mut(list) : ArrayList(i32)) = ArrayList(i32).new();
list.push(i32(42));
v := list(usize(0)); // 42
list(usize(0)) = i32(99); // mutate in place
```

#### HashMap(K, V) — `Index(K)`

```yo
(mut(map) : HashMap(i32, i32)) = HashMap(i32, i32).new();
map.insert(i32(1), i32(100));
v := map(i32(1)); // 100
map(i32(1)) = i32(999); // mutate in place
// map(i32(99))                 // panics: key not found
```

Requires `K <: (Eq(K), Hash)`.

#### BTreeMap(K, V) — `Index(K)`

```yo
(mut(map) : BTreeMap(i32, i32)) = BTreeMap(i32, i32).new();
map.insert(i32(5), i32(500));
v := map(i32(5)); // 500
map(i32(5)) = i32(77); // mutate in place
// map(i32(99))                 // panics: key not found
```

Requires `K <: Ord(K)`.

#### Deque(T) — `Index(usize)`

```yo
(mut(d) : Deque(i32)) = Deque(i32).new();
d.push_back(i32(10));
d.push_back(i32(20));
v := d(usize(0)); // 10
d(usize(0)) = i32(555); // mutate in place
```

O(1) random access, correctly handles ring buffer wrapping.

#### String — `Index(usize)`, read-only

`String` implements `Index(usize)` with `Output : u8` and no `IndexMut`: `s(i)` reads the byte at offset `i` and requires `i < s.len()`, like `byte_at(i)`.

```yo
(s : String) = `Hello`;
b := s(usize(0)); // u8(72) — the byte ('H'); panics past the end
c := s.get_byte(usize(9)); // .None — the checked form
```

`s(i) = b` is a compile error naming the missing `IndexMut`: a write of one byte could leave invalid UTF-8 behind. Rust's `String` has no writable byte index either. For character-level access, use the `chars()` iterator. A range `&s(a..b)` is a `&str` borrowed from the string; it and every other string index (`substring`, `find`, …) are byte offsets — see [STRINGS.md](./STRINGS.md) for the full contract.

### Error Handling

`[T]`, `ArrayList`, `Deque`, `String` and `JsonValue` (by position) state their bound in `has_index`, so an index out of bounds is a failed `requires` and stops the program with exit code 134. A map by key keeps the default and panics on a missing key. For checked access that returns `Option(&T)`, use the `get` method on `ArrayList`:

```yo
(mut(list) : ArrayList(i32)) = ArrayList(i32).new();
list.push(i32(42));

// Panics on OOB:
// v := list(usize(99));  // ← panic!
// Safe access:
match(
  list.get(usize(99)),
  .Some(v) => println(`got: ${v}`),
  .None => println(`not found`)
);
```

## Dereference

The prelude's `Deref` trait names the place `w.*` stands for, and
`DerefMut` is its write half:

```yo ignore
Deref :: trait(Target : Type, deref : (fn(self : &Self) -> &Self.Target));
DerefMut :: trait(Target : Type, deref_mut : (fn(self : &mut Self) -> &mut Self.Target));
```

They are chosen as `Index` and `IndexMut` are: a read of `w.*` calls `deref`,
while a write, a `&mut` lend, a `self : &mut Self` receiver and `addr_of` call
`deref_mut`. A type with `Deref` and no `DerefMut` has a read-only `.*`, and
the two impls share one `Target`.

`x.*` is the only dereference: a reference's referent, a raw pointer's
pointee, a handle's payload, an owner's `deref` view. `Deref` and `DerefMut`
define `.*` and nothing else. Three rules name the implicit steps that stay:

- **Reference transparency.** `.` reaches what the receiver's own type names.
  `&T` and `&mut T` are transparent for it — they name no members, and no
  impl can give them any — so a field read, a method call and an index call
  read through any number of them without `.*`, in every receiver form: a
  binding, a field, a call result, a temporary. Every user-defined
  indirection — a `Deref`/`DerefMut` type, a raw pointer, an owner —
  requires the written `.*` (E0623 below). A whole-value read, borrow or
  write of a reference still spells `.*` (E0926) for a named binding, and no
  coercion turns `&&T` into `&T`.
- **Receiver auto-borrow.** A method receiver follows its slot's declared
  mode: `x.m(...)` passes `x` to `self` as the impl declares it — a by-value
  receiver consumes (or copies, `Copy`), a `&Self` slot lends `x` read-only
  for the call, and a `&mut Self` slot lends it exclusively until the call
  returns. A receiver that is itself a reference value needs no borrow: the
  reference is the slot's value. The written form `(&x).m(...)` /
  `(&mut x).m(...)` means the same call. The declared mode is the contract;
  `yo context <type> <method>` prints it.
- **Twin selection by written context.** `x.*` and `x(i)` in a read position
  dispatch `deref` / `index`; the mut twin is selected exactly when the
  written syntax sends a write or an exclusive lend through the place — an
  assignment target, a `&mut` argument or receiver, `addr_of` — and by
  nothing else. The twins share one `Target` / `Output`, and a type with
  only the read twin is read-only (E0908).

`Box`, `Rc` and `Arc` are **handles**: `w.*` is the payload their pointer
names, read natively, and their `deref` is `&self.*.*`. `Rc` and `Arc` have
no `DerefMut`, because their payload is read-only through the handle. A
payload member is written with one star per layer:

```yo
Point :: struct(x : i32, y : i32);
impl(Point, norm1 : (fn(self : &Self) -> i32)(self.x + self.y));
p := Rc.new(Point(x : 3, y : 4));
assert(p.*.x == 3);
assert(p.*.norm1() == 7);
pp := Rc.new(Rc.new(Point(x : 1, y : 2)));
assert(pp.*.*.y == 2); // one star per handle
mut(b) := Box.new(Point(x : 3, y : 4));
b.*.x = 5; // a place: only Box has DerefMut
assert(b.*.norm1() == 9);
```

- **A payload member read with `.` alone is error E0623.** Its help spells
  the whole chain (`pp.*.*.y`, `x.*.*.value`), and `yo fix` inserts the
  stars:

  ```yo expect=E0623
  Point :: struct(x : i32, y : i32);
  impl(Point, norm1 : (fn(self : &Self) -> i32)(self.x + self.y));
  main :: (fn() -> unit)({
    p := Rc.new(Point(x : 3, y : 4));
    n := p.norm1();
  });
  export(main);
  ```

  ```text
  error[E0623]: `p` has type `Rc(Point)`, which has no member "norm1"; its payload `Point` has one. `.` does not read through a handle.
  help: write `p.*.norm1(...)`: `p.*` names the payload (`yo fix` applies this)
  ```

  When no type in the chain has the name, the error says so:
  ``No field "z" on Rc(Point). `p` is a Rc(Point); its payload Point has no
  field "z" either.`` (E0406; E0610 for a method).
- **`w.clone()` is the handle's own `clone`**, in and out of a generic body:
  a second handle for `Rc` and `Arc`, a new cell for `Box`. `Rc.clone(w)` is
  the same call, and `w.*.clone()` is the payload's.
- **A handle is a value in its own right.** `.` never reads through a handle
  (E0623), and std implements for `Box(T)`, `Rc(T)` and `Arc(T)`, over
  `T : ?Sized`, the traits whose meaning is the payload's value: `Display`,
  `Debug`, `Eq`, `Ord`, `Hash`. Each is a declared impl bounded on `T`.
  Every other member of the payload is reached through `.*`. So `${err}` and
  `println(&err)` print an `err : Box(Dyn(Error))`, two `Arc` handles
  are equal when their payloads are, a handle sorts, keys a map and `cmp`s as
  its payload does, and a second impl of one of these traits for a handle is
  E0612:

  ```yo
  { assert } :: import("std/assert");
  { Display, Formatter, println } :: import("std/fmt");
  { Error } :: import("std/error");
  Point :: struct(x : i32, y : i32);
  impl(Point, Display(fmt : (fn(self : &Self, f : &mut Formatter) -> unit)(f.write(&`(${self.x}, ${self.y})`))));
  MathError :: enum(DivisionByZero);
  impl(MathError, Display(fmt : ((self, f) -> f.write(&`Division by zero`))), Error());
  main :: (fn() -> unit)({
    p := Rc.new(Point(x : 3, y : 4));
    println(`p = ${p}`); // p = (3, 4): the Rc renders as its payload
    a := Arc.new(i32(2));
    assert((a == Arc.new(i32(2))) && (a < Arc.new(i32(3))), "by payload");
    (err : Box(Dyn(Error))) = dyn(Box.new(MathError.DivisionByZero));
    println(`Error: ${err}`); // Error: Division by zero
  });
  export(main);
  ```
- **Callee position.** `h.*.items(i)` indexes the payload's `items`, and
  `h.*.f(x)` calls a payload field that holds a function.
- **A reference to a handle takes two stars.** `x : &Box(Node)`, such as a
  `for(&xs, x => …)` element or a `match(&self.next, .Some(b) => …)`
  binding, reaches the payload as `x.*.*.value`: the first star is the
  reference's, the second the handle's. The idiomatic forms are the `Box(n)`
  pattern (`.Some(Box(n)) => n.total()`) and `x.as_ref().value`.
- **Raw pointers.** `q.*.x` reads a field of the pointee of `q : *P`,
  inside `unsafe(...)`; `q.add(1)` is the pointer's own method.
- **Places.** On a `Box`, a payload member is a place: `b.*.x = v` and a
  `&mut self` call such as `b.*.items.push(v)` write the payload. Through an
  `Rc` the same spellings are E0919 (below): an `Rc` has no `DerefMut`, so
  its payload is read-only through the handle. Outside `unsafe(...)`, a write through an `Arc` is likewise
  rejected (`a.*.n = v`, `a.*.bump()` with `self : &mut Self`): mutate an
  `Arc`'s payload through a `Mutex` or an atomic.
- **Outside the prelude, `Deref` needs an unsized `Target`.** A `Deref` or
  `DerefMut` impl outside the prelude is accepted when its `Target` is
  `[T]`, `str`, a `Dyn(...)` or a tail-unsized struct. A sized `Target` and
  an open type variable are error E0622: a wrapper over a sized payload
  exposes it through its own fields and methods.
- **The whole payload as a reference: `as_ref`.** `Rc`, `Box` and `Arc`
  have `as_ref : (fn(self : &Self) -> &T)`, Rust's name: `h.as_ref()` lends
  the payload where a `&T` is wanted, such as an argument to a `&T`
  parameter (`takes_point(p.as_ref())`), and `Rc.as_ref(h)` is the same call
  through the type. Pass the result straight to a call or bind it first
  (`q := p.as_ref(); q.clone()` is the payload's `clone`).

**Owners.** Every other `Deref` type is an owner of unsized content, whose
`.*` is the place its `deref` projection yields. `Array(T, N)` is one in the
prelude and `ArrayList(T)` one in std, both with `Target : [T]` and
`DerefMut`, so `&list.*` lends a list's elements as a `&[T]`. A user type
over a `[T]` is one too:

```yo
{ assert } :: import("std/assert");
Ring :: struct(items : Array(i32, 3));
impl(Ring, len : (fn(self : &Self) -> usize)(usize(30)));
impl(Ring, Deref(Target : [i32], deref : (fn(self : &Self) -> &Self.Target)(&self.items.*)));
impl(Ring, DerefMut(Target : [i32], deref_mut : (fn(self : &mut Self) -> &mut Self.Target)(&mut self.items.*)));
count :: (fn(xs : &[i32]) -> usize)(xs.len());
main :: (fn() -> unit)({
  mut(r) := Ring(items : Array(i32, 3)(1, 2, 3));
  v := &r.*; // r.deref(): a view rooted at r
  assert(count(v) == usize(3));
  assert(r.len() == usize(30)); // Ring's len
  assert(r.*.len() == usize(3)); // the view's
  assert(!r.*.is_empty()); // a member only the view has
  w := &mut r.*; // r.deref_mut(): exclusive while w lives
  assert(count(w) == usize(3));
});
export(main);
```

- `&w.*` is `w.deref()`, `&mut w.*` is `w.deref_mut()`, and anywhere else
  `w.*` is that call's place. The view borrows the owner, so while it is
  live the owner cannot be written, moved or lent `&mut` (E0911).
- `r.len()` above is `Ring`'s and `r.*.len()` the view's. `r.is_empty()` is
  E0623: only the view has `is_empty`, and `r.*` names the view.
- **Nothing else dereferences.** A `&Ring` does not fill a `&[i32]`
  parameter: `count(&r)` is E0601, whose help names `count(&r.*)`. An
  operator operand is never dereferenced (`h.* + 1`). Indexing and iteration
  are not either: `h(i)` on `h : Rc(ArrayList(T))` is E0606, whose help
  names `h.*(i)`, and `for(&h, …)` is E0623, whose help names
  `for(&h.*, …)`.
