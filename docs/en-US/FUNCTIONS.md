# Functions

Declaring and calling functions: parameter modes and references, named and
default arguments, `never`, generics and constraints, partial application, type
methods and `recur`. Closures are in [CLOSURES.md](./CLOSURES.md), traits in
[TRAITS.md](./TRAITS.md#defining-and-implementing-traits); what a call does to ownership is in
[OWNERSHIP_AND_BORROWING.md](./OWNERSHIP_AND_BORROWING.md).

## Function Declaration

Functions are declared using the `::` operator for compile-time definitions or `:=` for runtime values.

Module-level `::` definitions, `impl(...)` registrations and `derive(T, ...)` statements are order-independent: a function may call one defined later in the file, reference itself by name, or use a method whose `impl` or `derive` appears below it. Imports, pragmas and runtime globals stay in source order. See [Definition Order](./MODULES.md#definition-order).

```yo
// Function declaration with explicit type
// function type is written as fn(args...) -> return_type
add :: (fn(x : i32, y : i32) -> i32)(
  x + y // Function body
);
// A definition is a function type applied to a body
// The type may also come first and the body after it
comptime(add2) : (fn(x : i32, y : i32) -> i32);
add2 = _(x + y); // `_` here infers the function type from `add2`
// or define the function body with anonymous function
comptime(add3) : (fn(x : i32, y : i32) -> i32);
add3 = ((a, b) -> (a + b)); // Type inferred from usage. Can have different parameter names
// With explicit return type
multiply :: (fn(x : i32, y : i32) -> i32)({
  return(x * y); // Explicit return
});

// Last expression is the return value
divide :: (fn(x : i32, y : i32) -> i32)(x / y);

// Function can take `comptime` parameter and can return `comptime` value, like Type:
Point :: (fn(comptime(T) : Type) -> comptime(Type))({
  return(
    struct(
      x : T,
      y : T
    )
  );
});
I32Point :: Point(i32);
BoolPoint :: Point(bool);

p1 := I32Point(x : 3, y : 4);
p2 := BoolPoint(x : true, y : false);
```

## Parameter modes

| Parameter | The function gets | The call |
| --- | --- | --- |
| `x : T` | a value of its own: a copy when `T` is `Copy`, otherwise the caller's value, which moves | `f(x)` |
| `x : &T` | a reference it can read | `f(&x)` |
| `x : &mut T` | a reference it can read and write, and nobody else uses the place meanwhile | `f(&mut x)` |

Through a reference the value is read and written with `.*`; a field, a method and an element need none:

```yo
Counter :: struct(n : i32);
bump :: (fn(x : &mut i32) -> unit)({
  x.* = (x.* + i32(1)); // `x = …` without `.*` is error E0926
});
total :: (fn(c : &Counter, more : &i32) -> i32)(c.n + more.*);
```

References, what they freeze and how long they live are in
[OWNERSHIP_AND_BORROWING.md](./OWNERSHIP_AND_BORROWING.md#functions-and-parameters).

**The mode is part of the function type.** `fn(x : &mut i32) -> unit`, `fn(x : &i32) -> unit` and
`fn(x : i32) -> unit` are three types, and a function value fits only a slot with the same modes: a typed name, an
argument, a field, a result or a `dyn(...)`. A closure literal takes the modes of the slot it is written for. In a
function type every parameter has a label: `Fn(v : &T) -> R`, not `Fn(&T)`.

```yo
bump :: (fn(x : &mut i32) -> unit)({
  x.* = (x.* + i32(1));
});
(f : (fn(x : &mut i32) -> unit)) = bump; // OK
(g : (fn(x : i32) -> unit)) = bump; // error[E0601]: Incompatible types
```

One member may differ from its trait: a method declared with `self : &mut Self` may be implemented with
`self : Self` when the type is `Copy`. For any other type that is error E0602, because a call through the trait
passes a borrow and the member cannot take the value out of it.

A parameter's name cannot be assigned or lent `&mut`: bind it first, `mut(y) := x;`.

### Origins in a signature

A function that returns a reference, or a value that holds one, says with an **origin** what the result borrows
from: `&(T, p)` is a `&T` that points into `p`.

- **A parameter's name** is an origin: `-> &(i32, s)` borrows from `s`, and the caller may write the other
  arguments while the result lives. Without an origin, `-> &i32` may borrow from every reference parameter.
- **An origin parameter** is declared with the kind `Origin`, `generic(p : Origin)`. A function that is generic
  over origins alone is compiled once.
- **A union** is written as a tuple, `&(T, (p, q))`.
- **`static`** is the origin of what lives for the whole program: a literal, a `::` constant, an immutable
  module-level binding. `-> &(str, static)` keeps nothing borrowed.
- The body is checked against the result it declares: a reference to another parameter is E0923, and one to a
  local or to a by-value parameter is E0912.
- Origins other than `static` do not make types different: `fn(v : &(i32, p)) -> i32` is the type
  `fn(v : &i32) -> i32`.
- The result of a closure type, `Fn(s : &T) -> &U`, borrows from the arguments of the call. A closure that gives
  back a place it captured is E0923 there.

```yo
first :: (fn(generic(p : Origin), v : &(i32, p)) -> i32)(v.*);
sum :: (fn(generic(p : Origin, q : Origin), a : &(i32, (p, q)), b : &(i32, q)) -> i32)(a.* + b.*);
Pair :: struct(a : i32, b : i32);
first_of :: (fn(generic(p : Origin), s : &(Pair, p)) -> &(i32, p))(&s.a);
second_of :: (fn(s : &mut Pair) -> &mut(i32, s))(&mut s.b);
```

Types that hold references, and the rules of a borrow that is returned or stored, are in
[OWNERSHIP_AND_BORROWING.md](./OWNERSHIP_AND_BORROWING.md#returning-and-storing-references-origins).

### The operands of an operator

An operator is a method, and its trait says how it takes its operands. `==`, `<` and the other comparisons (`Eq`,
`Ord`) borrow both, so `a == b` keeps them. Arithmetic, bitwise and unary operators (`Add` to `Shr`, `Neg`,
`LogicalNot`, `BitNot`) take them by value, as in Rust: a `Copy` operand is copied and any other one moves, so
`s + t` ends both strings, where the template `${s}${t}` reads them. An impl writes the modes of its trait:

```yo
Money :: struct(cents : i64);
derive(Money, Copy, Clone);
impl(Money, Add(Money)(Output : Money, (+) : (fn(lhs : Self, rhs : Self) -> Self.Output)(Money(cents : (lhs.cents + rhs.cents)))));
impl(Money, Eq(Money)((==) : (fn(lhs : &Self, rhs : &Self) -> bool)(lhs.cents == rhs.cents)));
```

A trait whose method takes `self` by value (`Add`, `Neg`, …) has no `Dyn` form (E0614).

## Call-site borrow markers

A borrowed argument is marked at the call too, so `show(&s)` (a borrow) and `take(s)` (a move) read differently: `&x` lends `x` to a `&T` parameter and `&mut x` lends the place `x` to a `&mut T` one. A method receiver is written bare (`s.len()`), and so is a borrowed parameter or local borrow passed on (it already holds a borrow).

```yo
swap(&mut x, &mut y);
show(&s); // s stays usable
take(s); // moved
```

- A bare place passed to a `&T` or `&mut T` parameter is E0914, whose help names `&x` or `&mut x`, and so is a
  marker at a by-value parameter.
- Temporaries, literals, closures and the operands of an operator take no marker.
- A by-value parameter whose type is a type parameter takes `&x` too, and the type parameter is then a
  reference: with `id :: (fn(generic(T : Type), v : T) -> T)(v)`, `id(&x)` lends `x` and returns a reference to it.
- `&x` makes a reference and never a raw pointer. The address for unsafe code is `addr_of(x)`.

## Named arguments

Named arguments in Yo must be provided in the same order as they are defined in the function signature:

```yo
add :: (fn(x : i32, y : i32) -> i32)(x + y);

add(3, 4); // OK: Positional arguments
add(x : 3, y : 4); // OK: Named arguments in correct order
add(3, y : 4); // OK: Mixed (positional then named)
add(y : 4, x : 3); // error[E0615]: the labels are in another order than the parameters
```

## The `never` type

`never` is the type of an expression that does not complete: a call to a function declared `-> never`. It flows into every type, so a diverging arm fits whatever the other arms produce, and nothing else flows into `never`:

```yo
{ panic } :: import("std/assert");

die :: (fn(msg : &str) -> never)(panic(`fatal: ${msg}`.as_str()));

pick :: (fn(flag : bool) -> i64)({
  x := cond(flag => i32(3), true => die("unreachable")); // x : i32
  i64(x)
});
```

A `-> never` function whose body can complete is rejected (E0604).

The standard library's terminators are `-> never`: `std/assert`'s `panic`, `std/process`'s `exit`, and libc's `exit`, `_Exit`, `quick_exit` and `abort`. So `.None => panic("no value")` fits an arm that must produce a value.

## Default parameter values

Default parameter values can be defined using `?=` syntax:

```yo
create_user :: (fn(name : String, (age : i32) ?= i32(18)) -> User)(
  User(name : name, age : age)
);

create_user(name : `Alice`); // Uses defaults: age=18
create_user(name : `Bob`, age : i32(30)); // Explicit age
```

A default must be a **compile-time known value**: the compiler records it
once, where the function is defined, and passes that value whenever the
argument is omitted. What counts is whether the whole value is known, not
what the parameter's type is:

```yo ignore
(n : i32) ?= i32(18)                    // ✅ a literal
(alloc : Option(Allocator)) ?= .None    // ✅ a payload-free variant: only its tag, a constant
(alloc : Allocator) ?= Allocator.global() // ❌ holds the address of a global, fixed only at link time
(x : i32) ?= seven()                    // ❌ needs a call: error E1105 at the definition
```

Names in a default resolve where the function is defined, not where it is
called: a default `K` reads the defining module's `K` even when the caller
has a `K` of its own.

When the natural default needs runtime work, default to `.None` and decide in
the body. An omitted argument then reads as "not given" instead of as a
sentinel value:

```yo
greet :: (fn(name : &str, (greeting : Option(String)) ?= .None) -> String)(
  match(
    greeting,
    .Some(g) => `${g}, ${name}`,
    .None => `Hello, ${name}`
  )
);

greet("Ada"); // "Hello, Ada"
greet("Ada", greeting : .Some(String.from("Hi"))); // "Hi, Ada"
```

The caller writes `.Some(...)` explicitly: a `T` is not wrapped into
`Option(T)` automatically.

A default belongs to a declared name: a function definition, or an `extern`
declaration (`"C"` and `"Yo"` alike). A call of that name may leave the
argument out, and the compiler passes the default as an ordinary argument, so
a C function receives it like any other:

```yo ignore
extern("C", open_file : (fn(path : *u8, (flags : i32) ?= i32(0)) -> i32));

a := unsafe(open_file(p));                 // C: open_file(p, 0)
b := unsafe(open_file(p, flags : i32(2))); // C: open_file(p, 2)
```

A call through a function value, a field or a function-typed parameter passes
every argument. A default written where no call can use it is error E1107: in
the `fn` type of a parameter or a field, on a parameter of a trait method
requirement, and in a variadic signature (a variadic call cannot tell an
omitted argument from a variadic one). To a contract an omitted argument
is the default too: a callee's `requires` and `ensures` see its value.

### The caller's location

`source_location()` is the place where it is written, as a `SourceLocation`:
a prelude struct of `file : &(str, static)`, `line : u32` and `column : u32`
(both from 1). It is `Copy` and prints as `file:line:column`. `file` is the
path relative to the file's package root (`std/...` for the standard
library), or, for an entry file named by a relative path, the path as typed.

`caller_location()` is the place of a call. It is written only as the whole
default of a runtime `SourceLocation` parameter, and each direct call that
leaves the argument out passes its own file, line and column:

```yo
{ println } :: import("std/fmt");

check :: (fn(ok : bool, (loc : SourceLocation) ?= caller_location()) -> unit)(
  cond(ok => (), true => println(`check failed at ${loc}`))
);

main :: (fn() -> unit)({
  check(false); // prints the file, line and column of this call
});
export(main);
```

A wrapper reports its own caller by passing its `loc` on:

```yo ignore
check_positive :: (fn(n : i32, (loc : SourceLocation) ?= caller_location()) -> unit)(
  check(n > i32(0), loc)
);
```

The location is an ordinary run-time argument, so a generic helper is not
specialized per call site. A call through a function value, an `Fn` parameter
or a `Dyn` passes the argument explicitly, since a function type carries no
defaults. `caller_location()` anywhere else (a body, a constant, a `comptime`
parameter's default, a default that wraps it) is error E1108.

Std's `panic`, the `assert` family and `Option`/`Result` `unwrap`/`expect`
take exactly this parameter, so their failures name your call site; a helper
of your own reports its caller the same way by forwarding its `loc`.

## Generic function

You can use `generic` to define generic functions:

```yo
identity :: (fn(generic(T : Type), arg : T) -> T)(arg);

x := identity(12); // Type inferred: x: i32
y := identity(true); // Type inferred: y: bool
```

A type is an ordinary compile-time argument. `comptime` and `generic` differ in who supplies it:

| In the signature     | Who supplies `T`                                                        | A call         | In Lean 4    |
| -------------------- | ----------------------------------------------------------------------- | -------------- | ------------ |
| `comptime(T) : Type` | the caller writes it                                                    | `none_of(i32)` | `(α : Type)` |
| `generic(T : Type)`  | the compiler works it out from the other arguments or the expected type | `identity(12)` | `{α : Type}` |

```yo
none_of :: (fn(comptime(T) : Type) -> Option(T))(.None);

n := none_of(i32); // T = i32, written by the caller
```

A caller can still write a `generic` argument out, as `mk(generic(bool))` does below.

A generic body is type-checked when it is specialized: its result must match the declared
result type at every instantiation (`(fn(generic(T : Type), x : T) -> i32)(true)` is an E0604 at
the first call).

It is also checked once, at its definition, against its signature: a type variable provides only what
its `where(...)` bounds (and their supertraits) declare. An operator (`x + y` needs
`Add(T)(Output :: T)`, `x == y` `Eq(T)`, `x < y` `Ord(T)`), a method (`x.clone()` needs `Clone`),
`T.member` (`T.default()` needs `Default`) and a call of a function whose `where` requires a bound of
`T` each need the bound. No trait provides a field of `T`, a numeric conversion of a `T` value or
`T(...)`; an integer literal of type `T` is `T.from_int_literal(0)` under `T <: FromIntLiteral`. A use
no bound provides is error E0634, whether or not the function is called, and every such use of a body
is reported. `yo fix <path> --generic-bounds` writes the bounds it can name.

```yo
add :: (fn(generic(T : Type), x : T, y : T, where(T <: Add(T)(Output :: T))) -> T)(x + y);
```

A `duck(T)` clause, written beside `where(...)` and once for each binder, names a type binder whose
uses in the body are checked at each instantiation instead; the binder's `where` bounds still apply. It is accepted in a function's signature, a type constructor's and
an `impl` header (`impl(generic(T : Type), duck(T), Soa(T), ...)`). What it names must be a type binder
that signature declares: a `generic(...)` type binder or a `comptime(T) : Type` parameter. A value
parameter, a value or origin binder, an undeclared name, an empty `duck()` and a trait member's `Self`
are E0629. `duck` is contagious: a body checked at its definition cannot pass its own type variable to
a callee's `duck` binder (E0634); the caller names that variable in a `duck(...)` of its own. A blanket impl
over a `duck` binder (`impl(generic(U : Type), duck(U), U, ...)`) provides nothing to a body checked at
its definition: such a body declares the impl's trait as a bound (`where(T <: Tr)`), or, for an
inherent member, names its variable in a `duck(...)` of its own.

```yo
{ println } :: import("std/fmt");

size_twice :: (fn(generic(T : Type), x : &T, duck(T)) -> usize)(size_of(T) * usize(2));
Soa :: (fn(comptime(T) : Type, duck(T)) -> comptime(Type))(struct(a : T, b : T));

main :: (fn() -> unit)({
  n := i32(1);
  s := Soa(i64)(a : i64(1), b : i64(2));
  println(`${size_twice(&n)} ${s.b}`); // 8 2
});
export(main);
```

A type parameter stands for ONE type in a call, and the call's arguments, not their order,
decide it:

```yo
pair_same :: (fn(generic(A : Type), x : A, y : A) -> A)(x);
pair_same(i32(3), i32(4)); // A = i32
pair_same(String.from("a"), i32(2)); // E0601: A is String from argument 1 but i32 from argument 2

apply :: (fn(generic(T : Type), f : Impl(Fn(x : T) -> T), v : T) -> T)(f(v));
apply(x => (x + i32(1)), i32(3)); // 4 — the closure is checked after `v` fixed T = i32
apply(x => true, i32(3)); // E0604: the closure's body is bool, T is i32
```

Every argument is then checked against its parameter's type with the type parameters replaced, as if
the type were written out:

```yo
or_else :: (fn(generic(A : Type), x : Option(A), other : A) -> A)(match(x, .Some(v) => v, .None => other));
or_else(.Some(i32(1)), i32(2)); // 1
or_else(.Some("a"), i32(2)); // E0601: A is i32, so `x` takes an Option(i32)
or_else(i32(1), i32(2)); // E0601: an i32 is not an Option(i32)
```

A closure (`=>`) or function literal (`->`) argument is checked last, against the parameter type
the other arguments solved. A type parameter that appears only in the result is fixed by the
expected type; with none it is E0613:

```yo
mk :: (fn(generic(T : Type)) -> Option(T))(.None);
(x : Option(i32)) = mk(); // T = i32 from the annotation
y := mk(generic(bool)); // T = bool, explicitly
z := mk(); // E0613: cannot infer T
```

The argument of a trait gives a type parameter nothing: in
`hand :: (fn(generic(T : Type), s : &mut Impl(Sink(T))) -> Impl(FnMut(a : T) -> unit))` no argument has
`T` in its type, so `hand(&mut k)` is E0613 too. Write it, `hand(generic(i32), &mut k)`, or add a
parameter of type `T`.

Written type arguments stand for the parameters in order, in a method call as in a function call, and
`_` leaves one to be inferred. A written argument is never dropped: one that disagrees with what the
receiver or an argument fixes is E0601, and one more than the function has parameters is E0603:

```yo
{ assert } :: import("std/assert");
Slot :: (fn(comptime(T) : Type) -> comptime(Type))(struct(v : T));
impl(
  generic(T : Type),
  Slot(T),
  sizes : (fn(generic(A : Type, B : Type), self : &Slot(A), b : B) -> usize)({
    self;
    b;
    (size_of(A) * usize(100)) + size_of(B)
  })
);
main :: (fn() -> unit)({
  s := Slot(i64)(v : i64(1));
  assert(s.sizes(true) == usize(801), "both inferred");
  assert(s.sizes(generic(_, bool), true) == usize(801), "B written");
  assert(s.sizes(generic(i64, bool), true) == usize(801), "both written");
  // s.sizes(generic(bool), true) is E0601: the receiver makes A i64
});
export(main);
```

A `generic(...)` parameter does not take the name of a type parameter in scope (E0412): the one of the
`impl` around a member (`T` above), of the trait or type constructor around it, or of an outer generic
function. A type or a value defined at module level is not a type parameter, and a parameter may take its
name.

A `comptime(x) : T` parameter is specialized on its VALUE, so its argument must be known at
compile time — a literal, a `::` constant or the result of a comptime function. A runtime value is
an error:

```yo
scale :: (fn(comptime(factor) : i32, x : i32) -> i32)(factor * x);
scale(3, n); // OK
scale(i32.default(), n); // error[E1101]: Parameter `factor` is `comptime` and requires a compile-time argument
```

A generic function is a compile-time value: only a call instantiates it. Named bare where a run-time value goes (an
argument, `:=`, a struct field, a result, `dyn(...)`), it has no `T` yet. With an expected function type that is
E0601, whose help writes the closure that calls it; with none it is E0613. `::` keeps the name generic:

```yo
_len :: (fn(generic(T : Type), xs : &T) -> usize)(usize(7));
apply :: (fn(x : &i32, body : Impl(Fn(v : &i32) -> usize)) -> usize)(body(x));
apply(&x, _len); // E0601, help: pass a closure that calls it: `v => _len(v)`
apply(&x, v => _len(v)); // OK: the call instantiates `_len` at T = i32
h := _len; // E0613: cannot infer `T` of `_len`
g :: _len; // OK: `g` is the generic function itself
```

A function with an `Impl(...)` parameter, `(fn(f : Impl(Fn(a : i32) -> i32)) -> i32)`, is generic in that parameter:
each call makes a function for its argument's type. The same two errors and the same `::` apply to it. (An
`Impl(Future(...))` parameter is one pointer in every call and does not make a function generic.)

Each instantiation is specialized once, and a recursive call at an instantiation already in progress reuses it. A
function that recurses at a growing instantiation never reaches one in progress (`up` at `N` calling
`up(generic(N + 1), …)`, or `grow` at `T` calling `grow(Option(T).Some(v))`), so after 128 nested specializations of one function the call is E1106, naming the
first and the current instantiation. The count is per function, mutual recursion included, and has no flag. Recurse
at the same `T`, erase the growing part behind `Box(Dyn(Tr))`, or make a deep count a run-time parameter.

A `requires` clause that names only compile-time values (a `generic` binder, a `comptime` parameter, a `::` constant)
is decided when the call is compiled: `false` refuses the call (E1109), and `true` leaves no run-time check in the
instance. A clause that names a run-time parameter is checked at entry.

```yo
second :: (fn(generic(N : usize), a : &Array(i32, N), requires(N > usize(1))) -> i32)(a(usize(1)));
a := [i32(7), i32(8)];
second(&a); // OK: N = 2
b := [i32(7),];
second(&b); // error[E1109]: The `requires` clause `N > usize(1)` of `second` is false at this call with N = 1.
```

## Type constraints

You can use `where` clause to add type constraints on generic parameters:

```yo
add :: (fn(generic(T : Type), x : T, y : T, where(T <: Add(T))) -> T)(x + y);
```

`where` clause can specify multiple constraints:

```yo
compare_and_add :: (
  fn(
    generic(T : Type),
    x : T,
    y : T,
    z : T,
    where(T <: (Add(T), Eq(T)))
  ) -> T
)(
  cond(
    (x == y) => (x + z),
    true => (y + z)
  )
);
```

An associated-type binding in a bound binds a generic parameter: `A` below is fixed by the
argument's `Iterator` impl, so the body can use it, and the blanket combinators (`fold`, `map`,
`collect`, ...) can be called on the parameter. A bound may mention the parameter it constrains
(`A <: Add(A)`); it is checked once `A` is bound:

```yo
sum :: (fn(generic(I : Type, A : Type), it : I, zero : A, where(I <: Iterator(Item :: A)), where(A <: Add(A))) -> A)(
  it.fold(zero, (acc, x) => (acc + x))
);
total := sum(list.into_iter(), i32(0)); // A = i32
```

A parameter fixed only by an `Fn` bound's result (`J` in `where(F <: (Fn(item : A) -> J))`) is
bound from the closure argument's body type. When an associated type does not match, the error
says which one: `Type ArrayListIntoIter(String) does not implement required trait Iterator: its
associated type Item is String, not i32.`

### Bounds read off the type

The compiler answers a few bounds from the structure of a type, without an `impl`:

- `Send` and `Sync`: the value may move to, or be shared with, another thread
  ([PARALLELISM.md](./PARALLELISM.md)). A type over a raw pointer has neither until its author vouches for it with
  `unsafe(impl(T, Send()))`.
- `Escapable`: the value holds no reference, so it may outlive every borrow. A reference, a type that holds one, a
  closure that captures by `&` and a future that borrows are not `Escapable`. `Rc.new` and `Arc.new` ask for it, and a
  call that does not meet it is E0909.
- `TrivialDrop`: nothing runs when the value is dropped
  ([EXPLICIT_ALLOCATORS.md](./EXPLICIT_ALLOCATORS.md#trivialdrop-what-a-reset-may-forget)).

## Partial Application with `_`

Multi-parameter type constructors can be partially applied using `_` as a placeholder. This creates a new type constructor with reduced arity:

```yo
// Result has kind: (Type, Type) -> Type
// Partial application fixes one parameter:
IntResult :: Result(_, i32); // kind: Type -> Type
StrOkResult :: Result(&(str, static), _); // kind: Type -> Type
// Use like any type constructor:
(r : IntResult(bool)) = .Ok(true); // = Result(bool, i32)
(r2 : StrOkResult(i32)) = .Err(i32(404)); // = Result(&(str, static), i32)
```

Partial application works **only** on comptime functions (functions whose return type is `comptime`). It cannot be used on runtime functions.

```yo
// Type constructors (return comptime(Type)):
IntResult :: Result(_, i32); // kind: Type -> Type
// Comptime value functions (return comptime(i32), comptime(bool), etc.):
add :: (fn(comptime(x) : i32, comptime(y) : i32) -> comptime(i32))(x + y);
add1 :: add(i32(1), _); // fn(comptime(y) : i32) -> comptime(i32)
result :: add1(i32(2)); // 3
```

Partially applied type constructors can be used as HKT generic arguments:

```yo
IntResult :: Result(_, i32);
// IntResult has kind: Type -> Type, so it goes where a parameter
// `F : (fn(comptime(T) : Type) -> comptime(Type))` is expected (ADVANCED_TYPES.md)
```

## Type Methods

`impl(T, name : (fn(...) -> R)(body))` gives a type its methods. A method whose first parameter is `self` is called
on a value, `p.area()`; one without it is called on the type, `Point.new(...)`. `Self` is the type itself.

```yo
import("std/math"); // gives f64 its `sqrt`

Point :: struct(x : i32, y : i32);
impl(
  Point,
  origin : (fn() -> Self)(Self(x : 0, y : 0)),
  distance_from_origin : (fn(self : &Self) -> f64)(
    f64((self.x * self.x) + (self.y * self.y)).sqrt()
  ),
  move_by : (fn(self : &mut Self, dx : i32, dy : i32) -> unit)({
    self.x = (self.x + dx);
    self.y = (self.y + dy);
  })
);

mut(p) := Point.origin();
p.move_by(3, 4); // the receiver is written bare, and lent as the method asks
d := p.distance_from_origin(); // 5.0
```

The methods of a trait are called the same way once the type implements it ([TRAITS.md](./TRAITS.md)).

### Which method a call finds

`x.m()` looks at the methods named `m` and takes the first one whose receiver `x` can fill, in this order: `x` as it
is (`self : Self`), `x` lent (`self : &Self`, `self : &mut Self`), and, when `x` is a reference, what it refers to. So
`xs.into_iter()` on an owned list finds the method that takes the list by value and consumes it, and
`(&xs).into_iter()`, which starts at the reference, lends it.

- An inherent method wins over a trait's method at the same step. Two trait methods at one step are E0616: name the
  trait, `(C <: Tr).m(c)`.
- In a generic body, a value of type `T` has the methods of the bounds of `T` and no others, whatever the type of the
  call offers.
- **An impl may have a reference as its type.** `impl(C, Tr(...))`, `impl(&C, Tr(...))` and `impl(&mut C, Tr(...))`
  are three impls, and in the second `Self` is `&C`. An impl over `&C` beside a blanket impl that covers it is E0612.
- **Two references compare as what they refer to.** The prelude gives `Eq`, `Ord` and `Hash` to `&T` wherever `T`
  has them, and `std/fmt` does the same for `Display` and `Debug`. So `ra == rb` and `ra < rb` work on two references;
  a reference beside a value does not (`ra == c` is E0926), which is written `ra.* == c`.

### Calling a method through its type

A method can also be called on its type, with the receiver as the first argument: `Point.distance_from_origin(&p)` is `p.distance_from_origin()`. A generic type is called the same way, either with its type arguments written (`Rc(i32).clone(&b)`) or without them (`Rc.clone(&b)`). Without them, the type arguments are inferred from the first argument, which must itself be an instance of that type constructor, as Rust infers `Rc::clone(&w)`'s `T`. This works for any generic struct or enum, not only the prelude's wrappers.

A static method (one whose first parameter is not `Self`) infers them from its arguments instead: every argument whose parameter's declared type mentions the impl's type parameters binds them, so `Pair.make(i32(1), true)` is `Pair(i32, bool).make(i32(1), true)` and `Rc.new(x)` is `Rc(X).new(x)`. Nesting works (a parameter `xs : ArrayList(T)` given an `ArrayList(String)` binds `T := String`), and a literal binds its default type (`Rc.new(42)` is an `Rc(i32)`). A closure literal, an enum shorthand `.X`, a `dyn(...)` value and a defaulted argument bind nothing, and the type the call's result is expected to have never supplies them: `Rc.new(.None)`, a call with no arguments (`ArrayList.new()`) and a type parameter no argument mentions are E0613, whose help is to write the arguments (`Rc(Option(i32)).new(.None)`). Two arguments that bind one parameter to different types are E0601, and two impls the arguments both fit are an ambiguous E0613. For a method whose first parameter is `Self` (`self : &Self`, `lhs : &Self`), a first argument that is not an instance of the constructor is E0613, and the message names the argument's type.

The receiver may be labeled like any argument (`Pair.first(self : p)`), and the constructor may be module-qualified (`m.Pair.first(p)`). The match is by constructor identity, so a constructor whose body applies another one is a constructor of its own: for an alias `IntPair :: (fn(comptime(B) : Type) -> comptime(Type))(Pair(i32, B))` or a partial application `Pair(i32, _)`, a value built as `IntPair(u8)` is a `Pair(i32, u8)`, which `Pair.first(q)` and `IntPair(u8).first(q)` accept and `IntPair.first(q)` rejects with E0613.

```yo
Pair :: (fn(comptime(A) : Type, comptime(B) : Type) -> comptime(Type))(
  struct(a : A, b : B)
);
impl(
  generic(A : Type, B : Type),
  Pair(A, B),
  first : (fn(self : Self) -> A)(self.a),
  make : (fn(a : A, b : B) -> Self)(Self(a : a, b : b))
);

p := Pair.make(i32(1), true); // static: A := i32, B := bool, from the arguments
a := Pair.first(p); // A := i32, B := bool, from the receiver `p`
w := Rc.new(i32(5));
c := Rc.clone(&w); // Rc(i32).clone(&w)
```

### Associated constants

An `impl` may declare a plain value member beside its methods. It is read off the type, and a generic body can read it off a type parameter. A trait can declare one as well: the integer types carry `MIN`, `MAX` and `BITS` through the `Integer` trait (`u8.MAX`, `i16.MIN`, `u64.BITS`).

A constant declared as a TRAIT member can also appear in a type position of a signature, such as an `Array` length, computed or bare; the projection is resolved for each instantiation. An inherent constant does not resolve in that position, which is why the prelude declares `BYTES`, the length behind `to_be_bytes`, through its `ByteWidth` trait.

```yo
{ println } :: import("std/fmt");

Grid :: struct(w : i32, h : i32);
impl(Grid, CELL_PX : i32(16)); // a value member beside the methods

// A generic body reads the constant off a type parameter.
bits_of :: (fn(generic(T : Type), x : T, where(T <: Integer)) -> u32)(T.BITS);

// Declared through a trait, a constant can also size an `Array`.
Width :: trait(WIDTH : usize);
impl(u8, Width(WIDTH : usize(1)));
impl(u32, Width(WIDTH : usize(4)));
pad :: (fn(generic(T : Type), x : T, where(T <: Width)) -> Array(u8, T.WIDTH * usize(2)))(
  Array(u8, T.WIDTH * usize(2)).fill(u8(0))
);

main :: (fn() -> unit)({
  println(Grid.CELL_PX); // 16
  println(`${u8.MAX} ${i16.MIN} ${bits_of(u64(0))}`); // 255 -32768 64
  println(pad(u32(7)).len()); // 8
});
export(main);
```

## Local definitions

A function defined inside another function's body,
`name :: (fn(...) -> R)(body)`, is a compile-time item: one function with no
environment, whether it is bound with `::` or `:=`. Its body sees module-level
names, the compile-time names of the enclosing scope (a `comptime` parameter, a
`generic(...)` binder, an earlier local `::` constant or type) and its own
parameters. It does not capture the enclosing function's run-time parameters
and locals: naming one, to read it or to write it, is E0408, even when a
module-level binding has the same name. Pass the value in as a parameter, or
write a closure, which captures by value: `f := Impl(Fn(...) -> R)(body)`.

```yo
scale_then_add :: (fn(comptime(n) : i32, k : i32) -> i32)({
  times_n :: (fn(x : i32) -> i32)(x * n); // `n` is compile-time: visible
  add_k := Impl(Fn(x : i32) -> i32)(x + k); // `k` is run-time: a closure captures it
  add_k(times_n(k))
});
```

```yo ignore
outer :: (fn(k : i32) -> i32)({
  bump :: (fn() -> i32)(k + i32(1)); // E0408: `k` is a parameter of `outer`
  bump()
});
```

A block's statements are ordered, so a local definition is visible from its own
line on. Its body is the exception: a function defined with `::` calls itself by
name, as a module-level one does, and the name means the local function even
when the module defines one of the same name further down. A name bound with
`:=` is not in scope in its own initializer; such a function uses `recur`
(below). Local functions that call each other are declared first and assigned
after:

```yo
parity :: (fn(k : i32) -> bool)({
  comptime(is_even) : (fn(n : i32) -> bool);
  comptime(is_odd) : (fn(n : i32) -> bool);
  is_even = _(cond((n == i32(0)) => true, true => is_odd(n - i32(1))));
  is_odd = _(cond((n == i32(0)) => false, true => is_even(n - i32(1))));
  is_even(k)
});
```

## recur

A `::` function, at module level or in a block, calls itself by name, and a
module-level one calls another function of its module by name;
this is ordinary recursion and needs no special form:

```yo
fact :: (fn(n : i32) -> i32)(
  cond(
    (n <= i32(1)) => i32(1),
    true => (n * fact(n - i32(1)))
  )
);
```

`recur` names the enclosing function literal itself. Use it in an anonymous
function, which has no name to call. Inside an `io.async` lambda, `recur`
names the lambda, not the outer function. `recur` is an ordinary call: Yo
guarantees no tail-call elimination for `recur` or for any call, so a deep
recursion can exhaust the stack, and a loop that must run in constant stack is
written with `while`. In a closure, `recur` calls the closure
itself over the same captures, so an `FnMut(...)` closure's state is shared by
every level. A closure typed `FnOnce(...)` with a capture list cannot `recur`
(E0913): its one call consumes it and owns its captures.

```yo
(fn(x : u32, acc : u32) -> u32)(
  if(
    x == 1,
    then : acc,
    else :
      recur(x - 1, acc * x)
  )
);
```

### How deep a call can go

Every call that has not returned keeps a frame on the stack of its thread, and
a stack does not grow past its size:

| Thread | Stack |
| --- | --- |
| The one that runs `main` | what the system gives the process's main thread: usually 8 MiB on Linux (`ulimit -s`) and macOS. On Windows, a thread of its own with 1 GiB |
| One the program starts: a `Thread`, a `ThreadPool` worker, `spawn_blocking` | 2 MiB; 1 MiB on Windows |
| WebAssembly | 1 MiB; `--cflags "-sSTACK_SIZE=<bytes>"` changes it |

On x86_64 a small function takes about 100 bytes a call without optimization
and 16 to 50 bytes with `--optimize 2`. Without optimization that is about
85,000 calls deep in a stack of 8 MiB, and 20,000 in one of 2 MiB. A function that formats text or returns a large
value takes a few kilobytes. Dropping a long linked list of boxes is a recursion
too, one call for each node, and so are its `clone`, its `==` and its `Debug`.

When a stack is used up the program ends. On Linux and macOS it says which one
it was:

```text
stack overflow in the main thread, whose stack has 8 MiB
help: a root module that declares `main_stack_size :: usize(...)` runs main on a stack of that many bytes
```

Text from outside the program does not choose the depth of std's parsers:
`json.parse` and `toml.parse` refuse arrays and objects or tables that nest more
than 128 deep, and `Regex.new` groups that do, each with the error
`NestedTooDeep(limit, pos)`. 128 levels fit every stack of the table.

Recursion without a bound you know is better a loop over an `ArrayList`, which
grows on the heap. When the recursion is right and needs more room, the root
module, the file given to `yo compile` or named as `root` in `build.yo`, asks
for it:

```yo
main_stack_size :: usize(268435456); // 256 MiB

depth :: (fn(n : u64) -> u64)(
  if(n == u64(0), u64(0), u64(1) + depth(n - u64(1)))
);
main :: (fn() -> unit)({
  _levels := depth(u64(1000000));
});
export(main);
```

`main` then runs on a thread with that stack, and so **not** on the process's
main thread, which some libraries of a system ask for (a window on macOS). The
size is address space: memory is used only as the calls go deeper. The
environment variable `YO_MAIN_STACK_MB` replaces the size, in mebibytes, for
such a program only (on Windows, for every program). The declaration is a `usize` above 0 in the root module;
in an imported module or a library it is an error (E0969). In a test file it
holds for the file's tests. WebAssembly ignores it.
