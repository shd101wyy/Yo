# Ownership and Borrowing

Yo manages memory without a garbage collector and without hidden sharing.
Every value has one owner, the last use of a value moves it, a copy is either
a bitwise copy of a `Copy` type or an explicit `.clone()`, and the compiler
destroys a value when its owner goes away. References (`&T`, `&mut T`) let
code use a value without owning it; their types carry an **origin**, the set
of places they point into, and the compiler checks every use against it, as
Rust's borrow checker does. Two names reach one object only through `Rc(T)`
or `Arc(T)`, and the type says so.

This page is the user guide to those rules. Every complete example on it
compiles and runs; every rejected example is marked with the error code the
compiler reports. `yo explain <code>` prints the full text of a diagnostic.

Read it in order the first time. Everything up to
[Async and threads](#async-and-threads) is what ordinary code needs;
[The finer rules](#the-finer-rules) and what follows it are for looking up.

## The model in one screen

- **Every value has one owner.** A local, a field, an element or a parameter
  owns what it holds. When the owner goes away, the value is dropped.
- **A binding is immutable unless it says `mut`.** `x := v` can be read,
  lent with `&` and moved. Reassigning it, lending it `&mut`, calling a
  `self : &mut Self` method on it or writing one of its fields needs
  `mut(x) := v` (E0917).
- **The last use of a value moves it.** `y := x`, passing `x` by value,
  storing it, capturing it and returning it move `x`. A later use is E0901.
- **Copies are explicit**, written `x.clone()`, except for `Copy` types
  (integers, floats, `bool`, references `&T`, and the types you
  `derive(T, Copy, Clone)`), which copy bit for bit.
- **References are spelled.** `x : &T` lends a value read-only, `x : &mut T`
  lends it exclusively, and the call site says the same thing: `f(&x)`,
  `f(&mut x)`. A reference is a value: it can be bound, returned, stored in a
  struct field, a tuple or an `Option`, and captured by a closure. Its type
  carries its origin, so the compiler knows what it points into.
- **Sharing is visible in the type.** `Rc(T)` (one thread) and `Arc(T)`
  (several threads) are the only reference-counted values. Their payload is
  read-only through the handle; shared mutation goes through `RefCell(T)`,
  `Mutex(T)` or an atomic inside it.

```yo
{ assert } :: import("std/assert");

Point :: struct(x : i32, y : i32);
derive(Point, Copy, Clone);
Token :: struct(id : i32); // neither Copy nor Clone: move-only

show :: (fn(p : &Point) -> i32)(p.x + p.y); // borrows
redeem :: (fn(t : Token) -> i32)(t.id); // takes ownership

main :: (fn() -> unit)({
  p := Point(x : i32(1), y : i32(2));
  q := p; // Copy: a bitwise copy, p stays usable
  s := show(&p); // lent read-only, p stays usable
  t := Token(id : i32(7));
  n := redeem(t); // t's last use: moved into redeem
  assert((q.x + s + n) == i32(11), "p was copied and lent, t was moved");
});
export(main);
```

## Ownership and moves

### Moves happen at the last use

There is no move operator. A binding, a by-value argument, a store into a
field or element, a capture and a return each move a value that is not
`Copy`, and the compiler reports any use after the move:

```yo ignore
t := Token(id : i32(7));
r := redeem(t); // moved here
s := t.id; // error[E0901]: use of moved value: `t`
```

The help names the repair that fits the type: `derive(T, Copy, Clone)` for
plain data, `x.clone()` for an explicit-copy type, and `x : &T` in the callee
when the callee only reads.

### Three kinds of type

| Kind | Which types | `y := x` while `x` is used later |
| --- | --- | --- |
| **`Copy`** | integers, floats, `bool`, `char`, `unit`, `&T`, function pointers; a struct, enum or newtype with `derive(T, Copy, Clone)`; tuples, arrays and records whose parts are all `Copy` | a bitwise copy |
| **explicit-copy** | implements `Clone` but not `Copy`: `String`, the collections, `Box(T)`, `Rc(T)` and `Arc(T)` handles, and types containing them | E0901; write `x.clone()` |
| **move-only** | implements neither `Copy` nor `Clone`, or implements `Drop`: `Token` above, a file, a lock, a thread handle, and any type holding one | E0901; there is no copy |

A type that is not `Copy` moves at its last use, whichever of the other two
kinds it is. The only difference is whether `x.clone()` exists.

### `Copy`

A named type copies implicitly only if it implements `Copy`, and `Copy`
requires `Clone`:

```yo
Point :: struct(x : i32, y : i32);
derive(Point, Copy, Clone);
```

- `derive(T, Copy)` without `Clone` is E0602: the compiler never writes the
  `Clone` impl for you.
- Every field must be `Copy`, and the type must not implement `Drop`.
- Tuples, arrays, records and closures have no declaration to annotate: each is
  `Copy`, and `Clone`, exactly when all its parts are. A closure's parts are its
  captures, and a `&mut` capture is neither.
- A hand-written `Clone` impl on a `Copy` type is an error: the clone of a
  `Copy` type is the bitwise copy.
- `String`, the collections, `Box`, `Rc`, `Arc` and every `Drop` type are
  never `Copy`.
- In generic code, `where(T <: Copy)` also gives `T <: Clone`.

A generic type derives under a bound, so that `Pair(i32)` copies implicitly and
`Pair(String)` is cloned:

```yo
Pair :: (fn(comptime(T) : Type) -> comptime(Type))(struct(a : T, b : T));
derive(generic(T : Type), where(T <: Clone), Pair(T), Clone);
derive(generic(T : Type), where(T <: Copy), Pair(T), Copy);
```

Leaving `Copy` off plain data is a choice: a token that must stay unique, an
index into a table, or a large array can stay move-only.

### Explicit copies

`x.clone()` makes an independent copy. For `String` and the collections it
copies the buffer:

```yo
{ assert } :: import("std/assert");
{ String } :: import("std/string");

main :: (fn() -> unit)({
  mut(s) := String.from("hi");
  t := s.clone(); // an independent copy of the buffer
  s.push_str(" there");
  u := s; // s's last use: a move
  assert(t.len() == usize(2), "t did not see the push");
  assert(u.len() == usize(8), "u owns the written buffer");
});
export(main);
```

A shared handle is copied with `Rc.clone(&r)` or `Arc.clone(&a)`, which makes
a second handle to the same object ([Heap and sharing](#heap-and-sharing)).

### Move-only values and resources

A lock, a file, a socket or a thread handle cannot be copied. A type is
move-only when it implements `Drop`, implements neither `Copy` nor `Clone`,
or holds such a value in a field, payload, tuple, array or capture.

- Lending is free: `f : &File` and `m : &mut Mutex(T)` move nothing.
- A move-only type may still implement `Clone`; then `x.clone()` is its copy.
- To share a resource, say so in the type: `Arc(Mutex(T))`, `Rc(RefCell(T))`.

std's resources are such values: `File`, `TempDir`, `TempFile`, `Watcher`, the
sockets and listeners, `TlsStream`, `HttpClient`, `Child` and its pipes, `Thread`
and the locks of `std/sync`. Dropping one releases it: the descriptor is closed,
the temporary file removed, the watch stopped, the thread detached. Their methods
take `self : &Self`, so a function that only uses a file takes `&File`. A wrapper
such as `BufReader(File).new(f)` takes `f` by value and owns it; `into_inner()`
gives it back.

### No partial moves

A field that is not `Copy` cannot be moved out of a value (E0901): the field
is part of its holder. Instead:

- copy the field: `p.name.clone()`;
- move the whole value apart: `{ name, age } := p`, or `match(p, { name, age } => …)`;
- borrow it: `&p.name`, `{ name, age } := &p`, `match(&p.name, …)`.
- swap something else in, with `std/mem`: `replace(&mut p.name, v)` stores `v`
  and returns the old value, `take(&mut p.name)` leaves the type's `Default`, and
  `swap(&mut a, &mut b)` exchanges two places.

### Mutable bindings

Where a binding is declared decides its lifetime; `mut(...)` around the name
decides whether it can be written:

| Spelling | Meaning |
| --- | --- |
| `x := v`, `(x : T) = v` | an immutable local or module-level binding |
| `mut(x) := v`, `(mut(x) : T) = v` | a mutable one |
| `x :: v` | a compile-time constant; a write at run time is E0918 |
| `thread_local(mut(st)) := v` | a thread-local mutable global |
| `.Some(mut(v))`, `{ a, mut(b) } := pair` | per name in a pattern or destructuring |

`mut` gates four writes: reassignment, a `&mut` lend (`&mut x`, `&mut x.f`, a
`&mut x` capture), a `self : &mut Self` call and a field or element write.
Writing through a reference is not writing the binding, so `a := &mut p.x;
a.* = i32(10)` needs `mut(p)`, not `mut(a)`. Parameters take no `mut`: a
body that writes one rebinds it, `mut(y) := x`.

## Drops

A value is dropped when its owner stops holding it. A drop frees a buffer,
runs a `Drop` impl, or decrements an `Rc`/`Arc` count.

- **Scope end.** Owned locals that were not moved are dropped when their
  scope ends.
- **Early exit.** `return`, `try` and `break` drop what the exited scopes
  still own.
- **Reassignment.** `x = v` drops the old value of `x` right after the store.
  `previous := (x = v)` keeps it instead. When the type can hold a reference,
  reading the value of the assignment is E0923: use `replace(&mut x, v)`.
- **Moved in some arms.** A value moved in some arms of a `cond` or `match`
  is dropped at the end of the others, so it is gone on every path. There is
  no run-time drop flag.
- **Loops.** The ways out of a loop (each `break`, and the condition turning
  false) must agree: a value moved on some of them and not on others is
  E0907. Record what the loop found and move the value once, after the loop.
  So is a value moved before the loop that an iteration leaves with a new value:
  the first iteration would find nothing to drop, and the next one would.
- **Temporaries.** A value that no binding holds is dropped at the end of its
  statement ([Temporaries](#temporaries)).

### `Drop`

`Drop` runs exactly once, when the single owner drops the value: first
`drop`, then the fields.

```yo
{ println } :: import("std/fmt");

Fd :: struct(n : i32);
impl(
  Fd,
  Drop(
    drop : (fn(self : &mut Self) -> unit)({
      println(`close ${self.n}`);
    })
  )
);

main :: (fn() -> unit)({
  a := Fd(n : i32(1));
  b := Fd(n : i32(2));
  drop(a); // prints "close 1": a ends here
  println("end of main");
}); // prints "close 2": b is dropped at the end of its scope
export(main);
```

- A `Drop` type is move-only and never `Copy`.
- The impl stands in the module that declares the type; anywhere else it is
  E0641. A struct of your own that holds the value takes the impl instead.
- `drop` takes `self : &mut Self`: it may take a field out or reset it, and
  the fields that drop after it see what it left.
- `drop(x)` ends a value before its scope does: the prelude function moves
  `x` in, and the value is dropped when the call returns.
- Calling the destructor by hand (`x.drop()`) is E0915: it would run a second
  time, on a value that is still live.
- Unsafe code that owns a value through a raw pointer destroys it in place
  with `drop_in_place(p)`
  ([MEMORY_SAFETY.md](./MEMORY_SAFETY.md#destroying-a-value-in-place-drop_in_place)).

## Functions and parameters

### Three parameter modes

| Parameter | Meaning | The call |
| --- | --- | --- |
| `x : T` | by value: a copy for a `Copy` type, a move otherwise | `f(x)` |
| `x : &T` | a read-only reference | `f(&x)` |
| `x : &mut T` | an exclusive read-write reference | `f(&mut x)` |

- A by-value parameter is the callee's own value. The callee may write it
  (after rebinding it `mut`), store it or return it, and drops it otherwise.
- The mode is part of the function type: `fn(x : &i32)` and `fn(x : i32)` are
  different types.
- Receivers use the same spellings: `self : &Self` reads, `self : &mut Self`
  mutates, `self : Self` consumes the receiver. A method call lends or moves
  its receiver without a marker.

```yo
{ assert } :: import("std/assert");

Counter :: struct(n : i32);
impl(
  Counter,
  get : (fn(self : &Self) -> i32)(self.n),
  bump : (fn(self : &mut Self) -> unit)({
    self.n = (self.n + i32(1));
  }),
  finish : (fn(self : Self) -> i32)(self.n)
);

main :: (fn() -> unit)({
  mut(c) := Counter(n : i32(0));
  c.bump(); // the receiver is lent &mut
  v := c.get(); // the receiver is lent &
  last := c.finish(); // the receiver is moved: c is not usable afterwards
  assert((v == i32(1)) && (last == i32(1)), "bumped once");
});
export(main);
```

### The call site marks the borrow

A named place passed to a reference parameter carries the parameter's sigil:
`&x` for `x : &T`, `&mut x` for `x : &mut T`. A bare `x` passes by value.

```yo
{ assert } :: import("std/assert");

bump :: (fn(n : &mut i32) -> unit)({
  n.* = (n.* + i32(1));
});
peek :: (fn(n : &i32) -> i32)(n.*);

main :: (fn() -> unit)({
  mut(x) := i32(1);
  bump(&mut x); // x is 2
  y := peek(&x); // x stays usable
  assert((x == i32(2)) && (y == i32(2)), "written through the &mut");
});
export(main);
```

- A mismatch is an error, never a conversion (E0914): a bare `x` to a `&T`
  parameter, `&x` to a by-value one, `&x` to a `&mut T` one. The rule holds
  for `Copy` types too, so the marker always tells the truth.
- A by-value parameter whose type is a reference takes the lend: a field
  `r : &X` of a constructor, and a parameter typed by a type binder
  (`v : T`, `Impl(Tr)`). There `&x` is an argument of type `&X`, so it makes
  `T` `&X`: `id(&x)` lends `x`, and its result borrows `x` as long as it
  lives. When another argument already made `T` a value type, `&x` is E0914.
- No marker is needed for a method receiver (nor for the first argument of a call
  through a generic type's bare name, `Rc.clone(h)`), a temporary, a literal, a
  closure literal, an operator operand, or a reference passed whole (`f(r)`
  with `r : &T`).
- `&x` is only ever a reference. A raw pointer is `addr_of(x)`, in unsafe
  code.

```yo ignore
y := peek(x); // error[E0914]: Parameter "n" is a `&` borrow (`n : &T`): lend `x` with `&x`.
```

### `.*` reads and writes through a reference

A reference is a value of its own type, `&T`, not the `T` it points to.
`r.*` names the referent: `r.*` reads it, `r.* = v` writes it through a
`&mut T`. Operators never look through a reference, so `n + i32(1)` with
`n : &i32` is E0926; write `n.* + i32(1)`.

Field access, method calls and indexing look through references by
themselves: `r.x`, `r.len()` and `r(i)` need no `.*`.

### Operators

An operator's trait fixes how it takes its operands, so operands carry no
marker. `==` and the comparisons (`Eq`, `Ord`) borrow both operands, so
`a == b` keeps them. Arithmetic, bitwise and unary operators take their
operands by value: a `Copy` operand is copied and any other operand moves.

### Returning values

A function returns an owned value, which moves out to the caller. A
reference into a local of the function cannot be returned: the local's
storage ends with the call (E0912). Return the value, or a reference rooted
at one of the function's own reference parameters
([origins](#returning-and-storing-references-origins)).

```yo ignore
get :: (fn() -> &i32)({
  x := i32(1);
  y := &x;
  return(y); // error[E0912]: Cannot return the local borrow `y`
});
```

## References

### Local borrows

`y := &place` borrows a place read-only, `y := &mut place` borrows it
exclusively. A place is a local, a parameter, or a field path rooted at one.

```yo
{ assert } :: import("std/assert");

Point :: struct(x : i32, y : i32);

main :: (fn() -> unit)({
  mut(p) := Point(x : i32(3), y : i32(4));
  a := &mut p.x;
  b := &mut p.y; // sibling fields borrow independently
  a.* = i32(10); // writes p.x
  b.* = i32(20); // writes p.y
  assert((p.x == i32(10)) && (p.y == i32(20)), "both writes landed in p");
});
export(main);
```

`&T` is `Copy`: `a := r; b := r;` gives two references to the same place.
`&mut T` is not: binding it to another name moves it, so there is never more than
one usable `&mut` to a place. To use `m` again later, **reborrow** it:
`a := &mut m.*` borrows the place while `a` lives. Passing `m` to a `&mut T`
parameter reborrows it for the call, and `m` stays usable.

```yo
main :: (fn() -> unit)({
  mut(x) := i32(1);
  m := &mut x;
  a := &mut m.*; // a reborrow: m is usable after a's last use
  a.* = i32(2);
  m.* = i32(3);
  b := m; // a move: m is not usable after this
  b.* = i32(4);
});
export(main);
```

The other cases are in [Moving and reborrowing a `&mut`](#moving-and-reborrowing-a-mut).

### A borrow lives until its last use

A reference is live from where it is made to its last use, not to the end
of its scope. "Last use" is read along the paths the program can take: a
borrow is live at a statement when some path from there reaches a use of it.
While it is live, its place is **frozen**:

- under `&`: the place, every place inside it and every place containing it
  are neither written nor moved;
- under `&mut`: none of those places is accessed at all, except through the
  reference.

```yo ignore
mut(x) := i32(1);
y := &x;
x = i32(2); // error[E0911]: Cannot write `x` here: `y` borrows `x` with `&` and is still live
z := y.*; // ... because y is used here
```

Moving the write after `z := y.*` makes the program legal: `y` is dead by
then. A few more rules decide liveness:

- A use in one arm of an `if`, `cond` or `match` does not freeze the place in
  the others, in whichever order the arms are written.
- An assignment adds a borrow and ends none: after `r = &b`, `h = .Some(&b)` or
  `h.r = &b`, the place that `r` or `h` borrowed before stays frozen too, until the
  last use of `r` or `h`.
- A loop that uses a reference made before it keeps it live for the whole loop,
  because the next iteration uses it again.
- A value the loop body takes from a holder before it stores into that holder
  (`n := last;` at the top, `last = .Some(s.as_str())` at the bottom) holds,
  from the second iteration on, what the store put there: writing `s` while
  `n` is live is E0911.
- A reference made from another reference keeps its source live as long as
  itself.
- A value that holds a reference (a struct, a tuple, an `Option`, a closure)
  is live, and freezes what it borrows, until the value's own last use.
- Two references conflict only if one place is a prefix of the other.
  Sibling fields are independent: `&mut s.left` beside `&mut s.right`.
- A `&` reference through an `Rc` or `Arc` (`r := &h.*.x`) borrows the handle:
  `h` cannot be moved, reassigned or dropped while `r` lives.

### A `&` reference is read-only

Assigning through a `&T`, passing it to a `&mut T` parameter, calling a
`self : &mut Self` method on it, or taking `&mut` of a place under it is
E0908, whatever the callee does with the place: the signature says `&mut`. So a
method that only reads takes `self : &Self`. A `&mut` reference behind a `&` (a
`&mut T` field or element reached through it) is read-only too.

```yo ignore
reset :: (fn(p : &Point) -> unit)({
  p.x = i32(0); // error[E0908]: Cannot write `p.x`: `p` is a `&T` parameter, a read-only borrow of the caller's value.
});
```

### Two-phase borrows and argument overlap

A call's arguments are evaluated in order. A place an argument lends (`&x`,
`&mut x`, a borrowed receiver, an operand its operator borrows) is borrowed
from the moment that argument is evaluated until the call returns. So:

- A later argument may **read** the place: `xs.push(xs.len())` and
  `f(&mut a, a.len())` are accepted. This is Rust's two-phase borrow.
- A later argument may not **move** the place, assign to it or lend it
  `&mut` (E0910): in `sync(&mut a, eat(a))` the callee would see `a` after
  `eat` consumed it. Compute such an argument before the call:
  `n := eat(a.clone()); sync(&mut a, n)`.
- A `&mut` reference passed whole lends what it refers to, as a written
  `&mut` does. With `x : &mut P` and `next_id : (fn(p : &mut P) -> usize)`,
  both `set(x, next_id(x))` and `x.items.push(next_id(x))` are E0910,
  whatever `next_id` returns. Compute it first:
  `id := next_id(x); x.items.push(id)`.
- What a later call lends is what its signature says. A helper
  `(fn(x : &mut P) -> &mut T)` lends all of `x`, even when it returns only
  `x.b`, so `f(&x.a, helper(x))` is E0910 and `f(&x.a, &mut x.b)` is accepted.
- Two places one call lends may not overlap when one of them is lent `&mut`
  (E0910): `s.push_str(s.as_str())`, `f(&mut p, &p.name)` and `swap(&mut x, &mut x)`
  are rejected, because the callee would write one while reading the other.
  Two `&` lends may overlap, and disjoint fields are independent
  (`f(&mut p.a, &p.b)`). Copy one side first:
  `t := s.clone(); s.push_str(t.as_str())`.

## Taking values apart

Destructuring and `match` take their source as a call takes an argument: a bare
value is consumed, `&x` and `&mut x` borrow it.

### Destructuring

A destructuring takes its source the way a `match` takes its scrutinee:

| Source | The names |
| --- | --- |
| `{ a, b } := p`, `p` an owned local, a by-value parameter or a temporary | own their fields: `p` is moved, and a later use of it is E0901 |
| the same, `p` of a `Copy` type | copies of the fields; `p` stays usable |
| `{ a, b } := &p`, `{ a, b } := &mut p` | borrow their fields, `a := &p.a` (`&mut`), read with `a.*` |
| `{ a, b } := r`, `r` a reference | borrow through `r`, in its mode |

A part no name binds (`_`, a field the pattern leaves out) is dropped at the
binding of a moved value. A field (`{ a, b } := p.f`), an element or a
dereference (`r.*`) is not destructured by value (no partial moves), and
neither is a type with a `Drop` impl, whose destructor would be skipped: both
are E0901. A `mut(b)` name of a moved value owns its field; a `mut(b)` name of
a borrow is a reference binding that can be re-pointed. `&` lends a place, so
`{ a, b } := &make()` is E0927: bind the value first (`t := make();`), then
destructure `t` or `&t`.

```yo
{ String } :: import("std/string");
{ assert } :: import("std/assert");
Account :: struct(name : String, balance : i64);
owner :: (fn(a : Account) -> String)({
  { name, balance : _ } := a; // `a` is moved; `balance` drops here
  name // owned: it moves out
});
main :: (fn() -> unit)({
  mut(acc) := Account(name : String.from("ann"), balance : i64(7));
  {
    { balance } := &mut acc; // borrows `acc.balance`
    balance.* = i64(9);
  };
  assert(acc.balance == i64(9), "written through the borrow");
  assert(owner(acc) == String.from("ann"), "moved apart");
});
export(main);
```

### Pattern matching

A `match` takes its scrutinee the way a parameter takes its argument:

| Scrutinee | Bindings |
| --- | --- |
| an owned value or a temporary that is not `Copy` | consumed; the selected arm's bindings own their parts |
| `match(&x, …)` | `&` references; `x` stays usable |
| `match(&mut x, …)` | `&mut` references: `v.* = …` writes `x` |
| a reference `r` (`match(r, …)`) | references in `r`'s mode, into `r`'s referent |
| a `Copy` value | copies |

```yo
{ assert } :: import("std/assert");

Token :: struct(id : i32);

main :: (fn() -> unit)({
  o := Option(Token).Some(Token(id : i32(1)));
  a := match(&o, .Some(t) => t.id, .None => i32(0)); // borrows: o stays usable
  b := match(o, .Some(t) => t.id, .None => i32(0)); // consumes o
  mut(n) := Option(i32).Some(i32(2));
  match(
    &mut n,
    .Some(v) => {
      v.* = (v.* * i32(3)); // writes the payload in place
    },
    .None => ()
  );
  assert((a == b) && (n.unwrap_or(i32(0)) == i32(6)), "borrowed, consumed, written");
});
export(main);
```

- A later use of a consumed scrutinee is E0901, whose help names
  `match(&x, …)`.
- Guards see the bindings as references; the move happens when an arm is
  selected.
- A field, an element or a module-level binding that is not `Copy` cannot be
  matched by value (no partial moves): write `match(&x.f, …)`.
- `match(&r, …)` on a reference `r` is E0926: the marker is redundant, write
  `match(r, …)`.
- A `&mut` payload reached through a `&` scrutinee (`match(&x, …)`, a `&T`
  reference matched bare) binds as a `&` reference to its referent: writing
  through it, or storing it in a `&mut` slot, is E0908. A borrowing
  destructuring through a `&` source binds a `&mut` field the same way.
- `.Some(mut(v))` under a borrowed scrutinee binds a copy of the part, so the
  part must be `Copy`; any other is E0901. Write `.Some(v) => { mut(w) := v.clone(); … }`.

## Element access and iteration

`xs(i)` is a place: it reads an element in read position and writes it on the
left of `=`, with no copy of the container.

```yo
{ assert } :: import("std/assert");
{ ArrayList } :: import("std/collections/array-list");

main :: (fn() -> unit)({
  mut(xs) := ArrayList(usize).new();
  xs.push(usize(10));
  xs(usize(0)) = usize(99); // writes the element in place
  v := xs(usize(0)); // a Copy element: copied out
  xs.push(xs.len()); // the argument reads xs before push lends it
  assert((v == usize(99)) && (xs(usize(1)) == usize(1)), "in place");
});
export(main);
```

- A `Copy` element is copied out by `xs(i)`. `xs.get(i)` lends it as
  `Option(&T)` and returns `.None` out of bounds; `.copied()` or `.cloned()`
  turns the lend into an owned `Option(T)`. An element that is not `Copy` is
  cloned with `xs.get(i).cloned()`, borrowed with `r := xs.index(i)`, or
  written in place with `r := xs.index_mut(i)` (or `xs(i).f = v`).
- `xs.get_mut(i)`, `xs.first_mut()` and `xs.last_mut()` lend one element as
  `Option(&mut T)`, the checked form of a write through an index. `Deque` has
  `get_mut`, `front_mut` and `back_mut`, and the maps have `get_mut(&key)`.
- To take an element out, use a method that leaves the collection whole:
  `xs.pop()`, `xs.remove(i)`, `xs.take(i)` (leaves `T`'s default) or
  `replace(&mut xs(i), v)` from `std/mem`.
- `&xs(i)` is not a place you can bind (E0927); borrow an element with
  `xs.index(i)` or through the borrowed `for` below. As the result of a
  block or an arm, `&xs(i)` and `&mut xs(i)` lend the element:
  `into := if(c, &mut xs(i), &mut rest)`.

### Iteration

- `for(&xs, x => …)` borrows `xs` and binds each element as a `&` reference.
  The body may read `xs` but not write it.
- `for(&mut xs, x => …)` borrows `xs` exclusively; `x` is a `&mut` reference
  into the element, so `x.* = …` writes it in place. The body cannot name `xs`
  at all (E0911): `xs.push(v)`, `xs.len()` and a nested loop over `xs` are
  rejected while the loop holds it.
- A plain `for(xs, x => …)` takes `xs` by value and consumes it.

```yo
{ assert } :: import("std/assert");
{ ArrayList } :: import("std/collections/array-list");

main :: (fn() -> unit)({
  mut(xs) := ArrayList(i32).new();
  xs.push(i32(1));
  xs.push(i32(2));
  for(&mut xs, x => {
    x.* = (x.* * i32(2)); // doubles each element in place
  });
  (mut(total) : i32) = i32(0);
  for(&xs, x => {
    total = (total + x.*);
  });
  assert(total == i32(6), "2 + 4");
});
export(main);
```

To grow or read a collection while walking it, walk its positions instead:
`for(xs.indices(), i => …)` with `xs(i)`. Maps take `for(&m, (k, v) => …)`
and `for(&mut m, (k, v) => …)`; the key is read-only in both. `HashSet`,
`BTreeSet` and `PriorityQueue` have only the read walk, because writing an element in place
would break their order. A collection held in an `Rc` is walked through the
handle's payload, `for(&h.*, x => …)`.

## Heap and sharing

| Type | Meaning | A copy | Threads |
| --- | --- | --- | --- |
| `Box(T)` | a uniquely owned heap cell; for recursion and stable addresses | `b.clone()`, a deep copy | as `T` |
| `Rc(T)` | shared on one thread, counted | `Rc.clone(&r)`: a second handle to the same cell | never `Send` |
| `Arc(T)` | shared across threads, atomically counted | `Arc.clone(&a)` | `Send` and `Sync` when `T` is both |
| `Weak(T)`, `ArcWeak(T)` | a handle that does not keep the payload alive | `Weak.clone(&w)` | as its strong handle |

`Box.new(v)`, `Rc.new(v)` and `Arc.new(v)` move `v` into a new cell; an
`alloc : .Some(a)` argument places the cell in allocator `a`
([EXPLICIT_ALLOCATORS.md](./EXPLICIT_ALLOCATORS.md)).

### `Box`

```yo
{ assert } :: import("std/assert");

Tree :: enum(Leaf(v : i32), Node(l : Box(Self), r : Box(Self)));

sum :: (fn(t : &Tree) -> i32)(
  match(
    t,
    .Leaf(v) => v.*,
    .Node(l, r) => (sum(&l.*.*) + sum(&r.*.*)) // l.* is the Box, l.*.* its payload
  )
);

main :: (fn() -> unit)({
  t := Tree.Node(Box.new(Tree.Leaf(i32(1))), Box.new(Tree.Leaf(i32(2))));
  assert(sum(&t) == i32(3), "1 + 2");
});
export(main);
```

A `Box` is part of its owner's value: writing through it is a plain write,
and dropping the owner frees it.

- **Access.** `b.*` is the payload: `b.* = v` replaces it, `b.*.field` and
  `b.*.method()` reach its members. A pattern looks through a box with `Box(p)`.
- **Copies.** A `Box` is never `Copy`. `b.clone()` is a new cell with a clone of
  the payload, in the allocator `b` lives in; it needs `T <: Clone`, so a box of
  a move-only value is move-only.
- **Moving the payload out.** `b.into_inner()` consumes the box, frees the cell
  and returns the payload.
- **Traits.** `==`, the order, the hash and the text of a box are its payload's.
- **Size.** A `Box` and an `Option(Box(T))` are one pointer, and the cell is the
  payload alone. A box of an unsized payload (`Box(Dyn(Trait))`, `Box([T])`) is
  two words.

### Sharing: `Rc`, `Arc`, `RefCell`, `Mutex`

A second handle to an `Rc` or an `Arc` is spelled, `Rc.clone(&h)`, and the value is
dropped with its last handle. Other handles may read the payload, so it is
read-only through each of them: `h.*.n = v` is E0919. To write a shared value, put
it in a cell that guards its accesses:

```yo
{ assert } :: import("std/assert");
{ RefCell } :: import("std/sync/refcell");

main :: (fn() -> unit)({
  count := Rc.new(RefCell(i32).new(i32(0)));
  other := Rc.clone(&count); // a second handle to the same cell
  other.*.with_mut(v => {
    v.* = (v.* + i32(1)); // checked at run time: no other access is running
  });
  assert(count.*.with(v => v.*) == i32(1), "both handles see the write");
});
export(main);
```

A member of the payload is reached through `.*`: `h.*.len()`. `h.len()` is E0623,
because `.` alone reads only the handle's own members.

- [SHARED_OWNERSHIP.md](./SHARED_OWNERSHIP.md): when to share, `Rc`, `RefCell`,
  `Cell`, and the ways to write an `Rc` that has one handle.
- [ARC.md](./ARC.md) and [THREAD_SAFETY.md](./THREAD_SAFETY.md): sharing between
  threads, `Arc(Mutex(T))`, the atomics.
- [WEAK.md](./WEAK.md): a handle that does not own, for a parent pointer. A cycle
  of `Rc` handles without one is never freed.
- [TRAIT_OBJECTS.md](./TRAIT_OBJECTS.md): `Box(Dyn(Trait))` owns a value of an
  erased type, `Rc(Dyn(Trait))` shares one, and `&Dyn(Trait)` borrows one.

## Closures

### Capture lists

A closure names what it captures, and how, in a list before its parameters:

| Entry | Meaning |
| --- | --- |
| `x` or `x : e` | a by-value field: a copy, or a move of an owning value |
| `&y`, `name : &place` | a read-only reference to a place |
| `&mut z`, `name : &mut place` | an exclusive reference to a place |
| `s2 : s.clone()`, `n : s.len()` | an ordinary by-value field computed at the literal |

```yo
{ assert } :: import("std/assert");

main :: (fn() -> unit)({
  mut(total) := i32(0);
  k := i32(10);
  (i32(1) .. i32(4)).for_each({ &mut total }(x) => {
    total.* = (total.* + x); // writes the caller's total
  });
  (add : Impl(Fn(x : i32) -> i32)) = ({ k }(x : i32) => (x + k)); // k is copied in
  assert((total == i32(6)) && (add(i32(1)) == i32(11)), "1 + 2 + 3, and 1 + 10");
});
export(main);
```

- The list is exhaustive: the body may name only the listed captures and
  module-level items. `{}()` captures nothing.
- A capture-list reference is judged as the same `&y` / `&mut z` argument
  would be: a `&mut` capture needs a `mut` place, and the places a closure
  borrows are frozen while the closure lives (E0911 for an access that
  conflicts with a capture).
- Without a list, a closure captures the locals its body names. Spell the
  list when the closure should borrow (`{ &y }`, `{ &mut z }`) or when a
  copy should be explicit (`{ s2 : s.clone() }`).
- A closure that holds a reference is checked like any value that holds one:
  it may be bound, called, lent, and passed by value to an `Impl(FnOnce(...))`,
  `Impl(Fn(...))` or generic `F` slot, and returned only when what it borrows
  outlives the function. Returning it over a local is E0912; storing it in a
  field or a `Dyn`, naming it as a type argument, or passing it to a slot
  carrying `Escapable` or `Send` is E0909.
- A `&mut` capture makes the closure move-only.

### `Fn`, `FnMut`, `FnOnce`

| Trait | A call takes | A closure has it when its body |
| --- | --- | --- |
| `Fn` | `self : &Self` | only reads its captures |
| `FnMut` | `self : &mut Self` | writes a `&mut` capture or its own by-value state |
| `FnOnce` | `self` | moves a capture out |

- `Fn` implies `FnMut`, which implies `FnOnce`.
- An `FnMut` closure is called through a `mut` binding or an
  `f : &mut Impl(FnMut(…))` parameter. Its by-value captures are state kept
  across calls:

```yo
{ assert } :: import("std/assert");

main :: (fn() -> unit)({
  (mut(tick) : Impl(FnMut() -> i32)) = ({ n : i32(0) }() => {
    n = (n + i32(1)); // the closure's own state, kept across calls
    n
  });
  a := tick();
  b := tick();
  assert((a == i32(1)) && (b == i32(2)), "the state persists");
});
export(main);
```

- An `FnOnce` call consumes the closure, so a second call is E0901. Its body
  owns its capture list's by-value entries and may move one out; moving a
  capture out of an `Fn` or `FnMut` closure is E0913. One that owns its captures
  is not called where another value holds it (`(w.f)()`, a list's element) or
  through a borrow, E0901: take the holder apart (`{ f } := w`), or keep an
  `Option` and call what `take()` gives.

```yo
{ assert } :: import("std/assert");

Token :: struct(id : i32);
redeem :: (fn(t : Token) -> i32)(t.id);
run_once :: (fn(f : Impl(FnOnce() -> i32)) -> i32)(f());

main :: (fn() -> unit)({
  t := Token(id : i32(4));
  (once : Impl(FnOnce() -> i32)) = ({ t }() => redeem(t)); // moves the capture out
  n := run_once(once); // once is moved into run_once
  assert(n == i32(4), "called once");
});
export(main);
```

- std's non-escaping callbacks accept closures that hold references. The
  `Option` and `Result` combinators take `Impl(FnOnce(…))` by value, and the
  `Iterator` consumers (`for_each`, `fold`, `any`, …) an `FnMut` closure by
  value; `retain`, `RefCell.with` and `Mutex.with_lock` take
  `&mut Impl(FnMut(…))`. APIs a
  closure escapes into (`Thread.spawn`, the `io.async` body) take an `FnOnce`
  by value; a closure that holds a reference fills a by-value
  `Impl(FnOnce(...))`, `Impl(Fn(...))` or generic `F` slot, and the call holds
  the loan (the slot rejects it only with `Escapable` or `Send`).

## Returning and storing references: origins

An **origin** is the set of places a reference may point into. Every
reference type carries one: `&(T, p)` and `&mut(T, p)` spell it, and most
signatures leave it out (elide it) and let the compiler fill it in. Origins
are what let a reference leave the expression that made it: be returned,
stored in a struct, kept in a tuple or an `Option`, and still be checked.

### A function that returns a reference

A function may return a reference rooted at one of its own reference
parameters. The caller's argument stays frozen until the result's last use.

```yo
{ assert } :: import("std/assert");

Grid :: struct(a : i32, b : i32);

first :: (fn(g : &Grid) -> &i32)(&g.a);
first_mut :: (fn(g : &mut Grid) -> &mut i32)(&mut g.a);

main :: (fn() -> unit)({
  mut(g) := Grid(a : i32(1), b : i32(2));
  r := first_mut(&mut g); // g is frozen while r lives
  r.* = i32(10); // writes g.a
  v := first(&g).*;
  assert(v == i32(10), "written through the projection");
});
export(main);
```

When the result's origin is elided, it is every reference parameter, so the
caller freezes all of them. A signature names a narrower origin by writing a
parameter's name: `-> &(i32, s)` borrows from `s` only, and the call leaves the
other arguments free.

```yo
{ assert } :: import("std/assert");

Pair :: struct(a : i32, b : i32);

// The result borrows from `s` only.
pick :: (fn(s : &Pair, t : &Pair) -> &(i32, s))(cond((t.a > i32(0)) => &s.a, true => &s.b));

main :: (fn() -> unit)({
  p := Pair(a : i32(1), b : i32(2));
  mut(q) := Pair(a : i32(3), b : i32(4));
  r := pick(&p, &q);
  q.a = i32(0); // accepted: the result's origin is p, not q
  assert(r.* == i32(1), "r points at p.a");
});
export(main);
```

- The body is checked against the declared origin: yielding `&t.a` from
  `pick` is E0923.
- A call is checked from the signature alone, never from the callee's body.
- With the elided origin (`-> &i32`) the same `q.a = i32(0)` is E0911, because
  the result might point into `q`.
- A function value may name a narrower result origin than the function type it
  stands for, never a wider one (E0923). The arms of a `cond` or a `match` and the
  elements of an array literal take the type of the first one: to join functions
  that borrow from different parameters, write a type that covers both.
- A function that takes and returns references of unrelated parameters
  declares an origin parameter, `generic(p : Origin)`, and uses it in both
  positions: `fn(generic(p : Origin), a : &(T, p), b : &T) -> &(T, p)`.

In a tuple, array or record literal, the literal's declared type says whether
such a call is the reference or a copy. The same holds for an argument whose
by-value parameter is a type parameter, `v : T`: a type argument, an earlier
argument or the expected type says it. Where nothing does, a bare call is E0926,
and the program writes which one it means:

```yo
{ assert } :: import("std/assert");

at :: (fn(a : &i32) -> &i32)(a);

main :: (fn() -> unit)({
  mut(n) := i32(5);
  copied := (at(&n).*, i32(1)); // Tuple(i32, i32): borrows nothing
  n = i32(6);
  (held : Tuple(&i32, i32)) = (at(&n), i32(1)); // n is frozen while held lives
  r := at(&n);
  also_held := (r, i32(1));
  boxed := Box.new(at(&n).*); // Box(i32); Box.new(r) is Box(&i32)
  assert((copied.0 == i32(5)) && (held.0.* == also_held.0.*), "the copy kept its value");
  assert(boxed.* == i32(6), "a copy of n");
});
export(main);
```

For a referent that is not `Copy`, the copy is `f(&s).clone()`.

Indexing is the same mechanism: `xs(i)` calls `Index.index(self : &Self, i)
-> &Output` for a read and `IndexMut.index_mut` for a write
([TRAITS.md](./TRAITS.md#projections)). `r := xs.index(i)` binds the
element reference; `xs` is frozen until `r`'s last use.

### Types that hold references

A struct or enum that holds a reference declares an origin parameter and
names it in the field's type. A value of it borrows that origin until the
value's last use.

```yo
{ assert } :: import("std/assert");
{ ArrayList } :: import("std/collections/array-list");

// A window into a list: the type carries the origin of the list it borrows.
View :: (fn(comptime(p) : Origin) -> comptime(Type))(
  struct(xs : &(ArrayList(i32), p), lo : usize, hi : usize)
);

total :: (fn(generic(p : Origin), v : View(p)) -> i32)({
  (mut(sum) : i32) = i32(0);
  (mut(i) : usize) = v.lo;
  while(i < v.hi, {
    sum = (sum + v.xs(i));
    i = (i + usize(1));
  });
  sum
});

main :: (fn() -> unit)({
  mut(xs) := ArrayList(i32).new();
  xs.push(i32(1));
  xs.push(i32(2));
  xs.push(i32(3));
  v := View(xs)(xs : &xs, lo : usize(1), hi : usize(3)); // lends xs until v's last use
  assert(total(v) == i32(5), "the window sums 2 + 3");
  xs.push(i32(4)); // v is dead: xs is free again
});
export(main);
```

- `View(xs)` fills the origin parameter with the place `xs`.
- A `xs.push(...)` while `v` is still used later is E0911.
- A value holding a `&mut` component is move-only.
- Tuples and `Option` hold references without a declaration:
  `t := (&x, &y)` and `Option(&i32).Some(&x)` borrow `x` (and `y`) for as long
  as they live.
- A reference field is read through `.*`: `h.r.*` reads the referent, and
  `h.r.* = v` writes it through a `&mut` field. `h.r = &y` re-points the
  field, checked as a write of the whole holder (`y` must outlive `h`).
  `&h.r` and `&mut h.r` lend the field itself, a `&&T` and a `&mut &T`;
  `&h.r.*` lends the referent. `h.r = v` with a value `v` is E0926.
- A type may never name its own fields as an origin (E0924): a value cannot
  contain a reference into itself, so moving a value never leaves a reference
  dangling and no pinning is needed. Store an index or an offset instead.

### Where a reference may not go

Some positions accept no reference, and a value that holds one there is
rejected:

- an element of a collection other than `ArrayList`, or the payload of a
  counted handle: `HashMap(K, &T)`, `Deque(&T)` and an `Rc`/`Arc` payload are
  E0909;
- the payload of a `Dyn(Trait)`, which is `Dyn(Trait, ∅)`: `dyn(Box.new(v))`
  with `v` holding a reference is E0909. Take a `&Impl(Trait)` parameter and
  pass `&v`, or a `&Dyn(Trait)` one and pass `dyn(&v)`
  ([TRAIT_OBJECTS.md](./TRAIT_OBJECTS.md#ownership));
- a module-level binding, and a type that holds a reference in an `extern`
  signature (E0909);
- a value moved to another thread: a reference is never `Send`, so a
  `Thread.spawn` closure that captures one is E0909.

An `ArrayList(T)` carries its element's origins, as a struct field would:
`ArrayList(&str)` holds the places its elements point into, so
`s.split(",").collect(ArrayList(&str))` is a list of views that borrows `s` —
a write to `s` while the list is used later is E0911, and returning it over a
local `s` is E0912. It is indexed, walked (`for(&parts, p => …)`, each `p` a
`&&str`) and lent (`parts : &ArrayList(&str)`) like any list. The other
collections are E0909.

The unique `Box(T)` is not a cell here: it carries exactly `T`'s origins, as
a struct field would. `Box.new(&x)` is a `Box(&i32)` that holds `x` as `&x`
does (a write to `x` while the box is used later is E0911, returning it over
a local is E0912), and `b.*` is a field step, so `&mut Box(&(T, o))` fixes `o`
as `&mut &(T, o)` does (E0923). A box over a generator that borrows is how a
recursive generator walks its recursion ([GENERATORS.md](./GENERATORS.md)).

A reference in a `Cell`, a `RefCell` or a lock is accepted, with a stricter rule
([References in cells](#references-in-cells)).

A raw pointer (`*T`, `?*T`) is not a reference: it carries no origin and borrows
nothing, so a struct that holds one may live in an `Rc`. What it points at is the
business of the code that writes `unsafe(...)`
([MEMORY_SAFETY.md](./MEMORY_SAFETY.md#unsafe-what-goes-inside)).

## Async and threads

### Futures

- A future is move-only. `io.await(f)` and `io.spawn(f)` consume it;
  a future cannot be awaited twice.
- The `io.async` body is a by-value `FnOnce`: it owns its captures.
- A future may borrow. A function whose future captures its `&`/`&mut`
  parameters returns a borrowing future; binding it freezes the lent places
  until the future's last use, as a local reference does:

```yo
{ assert } :: import("std/assert");

Counter :: struct(n : i32);
bump :: (fn(c : &mut Counter, io : Io) -> Impl(Future(unit)))(
  io.async({ c : &mut c.* }(io : Io) => {
    c.n = (c.n + i32(1));
  })
);

main :: (fn(io : Io) -> unit)({
  mut(c) := Counter(n : i32(0));
  f := bump(&mut c, io); // f borrows c until its last use
  io.await(f); // a write of c before this line is E0911
  assert(c.n == i32(1), "the future wrote c");
});
export(main);
```

A borrowing future cannot be stored, nor spawned with `io.spawn` (E0909);
`io.spawn_scoped` takes one. The full rules are in
[ASYNC_AWAIT.md](./ASYNC_AWAIT.md).

### Threads: `Send` and `Sync`

- **`Send`: the value may be moved to another thread.** A value is `Send`
  when it reaches no `Rc`, no raw pointer and no type marked `!(Send())`.
- **`Sync`: the value may be read from several threads at once.** `Arc(T)`
  requires `T <: (Send, Sync)`; `Mutex(T)` requires `T <: Send` and is itself
  `Sync`.
- A reference to a place some frame owns, and any value holding one, is never
  `Send`.
- `Thread.spawn` takes an `FnOnce` by value, so a spawned closure moves its
  captures in.

See [THREAD_SAFETY.md](./THREAD_SAFETY.md) and
[PARALLELISM.md](./PARALLELISM.md).

## The finer rules

Most code never meets these. Come here when a diagnostic sends you, or when you
write a data structure or a library.

### Temporaries

A temporary is a value that no binding holds: what a call returns in the middle
of an expression, or a value a statement makes and discards. **A temporary lives
to the end of its statement, or as long as something borrows from it.**

```yo
refresh :: (fn(m : &Lock) -> unit)({
  lock_it(m); // the guard is a temporary: the lock is released here
  update(); // no longer under the lock
});
refresh_locked :: (fn(m : &Lock) -> unit)({
  _guard := lock_it(m); // a binding holds the guard to the end of the block
  update();
});
```

- Several temporaries of one statement are dropped in the reverse order of their
  creation.
- What a `match` or a `for` borrows from its subject keeps the subject's
  temporaries to the end of the `match` or the `for`. A subject that is only
  copied from, and an `if`, `while` or `cond` condition, are dropped once they
  have been read, a `while` condition's on each iteration.
- A block's last expression is its last statement: its temporaries are dropped
  once the block's value has been computed, before the block's locals, so a
  temporary that borrows a local still sees it when it is dropped.
- No borrow of a temporary outlives its statement (E0911): bind the temporary to
  a local first.

### Moving and reborrowing a `&mut`

A `&mut T` binding moves wherever a value moves, and a later use of it is E0901:

- into another name, `a := m`, and into a reference that is re-pointed, `a = m`;
- into a tuple element, and into a generic by-value parameter `v : T`;
- out of a function, a block, or an arm of a `cond` or a `match`, whether the
  result is bound or discarded (`{ m };`). A bare `m;` statement moves nothing.

A reference in a field belongs to its holder:

- `a := s.r` copies a `&T` field.
- The same over a `&mut T` field is E0901. Reborrow it, `a := &mut s.r.*`, which
  freezes `s.r` and what it refers to while `a` lives.

A reborrow lives no longer than what it goes through:

- Through a reference to a `&mut`, it is for the outer borrow. With
  `x : &mut(&mut(T, q))`, `&mut x.*.*` and `&x.*.*` borrow from `x`, not from `q`;
  so do `&mut self.m.*` and `&mut self.m.f` with `self : &mut Self` and a field
  `m : &mut(T, q)`. A result `-> &mut(T, q)` built from one is E0923: write
  `-> &mut(T, x)`.
- A shared inner reference is copied out instead: with `x : &mut(&(T, q))`, both
  `x.*` and `&x.*.*` keep `q`.

A reborrow stored in a parameter's storage outlives the call. In
`a.* = .Some(&mut b.*)`, with `a : &mut(Option(&mut(T, p)), q)` and
`b : &mut(T, p)`, `b` is borrowed for `p`, so the rest of the body does not use `b`
(E0911). After a stored `&` reborrow, `.Some(&b.*)`, `b` is frozen: it is read, and
not written, moved or lent `&mut`. A store into a field (`a.r = …`) and one through a
cell (`a.next.set(.Some(&mut b.*))`) follow the same rule.

### References to references

With `r : &T`, `&r` lends the reference itself: its type is a reference to a
reference, written `&(&T)` in a program and `&&T` in this page and in the
diagnostics. Nothing converts it back to a `&T`. The same holds
for every place whose type is a reference: with `h.r : &T`, `&h.r` is a
`&&T`, and so is `&p.*` when `p` points at a `&T`. That is why a generic
`get` returning `Option(&T)` gives an `Option(&&str)` at `T := &str`. The
referent is lent with `&h.r.*`, or passed bare as `h.r` where a `&T` is
expected.
A binding declared `&&T` is no `&T` either: passed to a `&T` parameter it is
E0601, and `b.*` is what to pass. The same holds for `&mut`: with
`mm : &mut(&mut T)`, lend `&mut mm.*.*`.

A `&&T` borrows the place that holds the reference, and also what that
reference borrows. So with `r : &Foo`, a holder of `&r` freezes `r`: re-pointing
or moving `r` while the holder lives is E0911, and so is keeping the holder
past `r`'s scope. Returning it from `r`'s function is E0912, a parameter
`r : &(Foo, p)` included, because the parameter's own slot ends with the call.
Reading through, `x.*` with `x : &&Foo`, gives the inner reference back, which
borrows only what it did before.

`r.clone()` on an `r : &T` is `T`'s `clone` and returns a `T`: the reference is
the method's `&Self` argument. It is `r.*.clone()` written short. A reference
itself is copied by naming it, `q := r`; when `T` is not `Clone`, `r.clone()`
is E0610.

In a generic body, a receiver whose type is a type parameter `T` calls `T`'s
own method, at `T = &Foo` too: with `v : T` and `T <: Show`, `v.show()` runs
`impl(&Foo, Show(...))`, never `Foo`'s. The receiver is lent the same way for
every `T`: a binding, a field `x.v`, a tuple element `t.0` and an element
`xs(i)` lend their own storage, and a call result lends a temporary that lives
until the end of the statement.

### Re-pointing: the cursor walk

A local reference can be pointed at another place, without `mut`, with `cur = &place` or
`cur = &mut place`, so code can walk a linked structure without copying a
node. The left side decides what `=` stores: `cur = e` stores a reference
into `cur`, and `cur.* = v` stores a value into what `cur` refers to. So
`cur = &mut n.next` re-points `cur`, while `cur.* = v` writes through it.

The right side of a re-point is any reference expression: a lend
(`cur = &place`), a reference binding (`cur = other`), a call that returns a
reference (`cur = pick(&a, &b)`), a `cond`, `match` or block whose every
result is one of those (`cur = cond(c => &a, true => &b)`), and any other
expression of reference type: a local that holds a reference
(`t := ident(&a); cur = t`), a generic call's result (`cur = ident(&a)`) or a
reference field (`cur = h.r`). A value on the right is E0926: `r.* = v` is
the write through. A re-point checks as binding
the right side to a fresh local and re-pointing to that local:
`r = pick(&a, &b)` is accepted or rejected exactly as
`s := pick(&a, &b); r = s;` is.

```yo
{ assert } :: import("std/assert");

Node :: struct(value : i32, next : Option(Box(Self)));
List :: struct(head : Option(Box(Node)));

append :: (fn(list : &mut List, v : i32) -> unit)({
  cur := &mut list.head;
  while(cur.is_some(), {
    match(
      cur,
      .Some(n) => {
        cur = &mut n.*.*.next; // re-point to the next slot
      },
      .None => ()
    );
  });
  cur.* = .Some(Box.new(Node(value : v, next : .None))); // writes the tail slot
});

sum :: (fn(list : &List) -> i32)({
  (mut(total) : i32) = i32(0);
  cur := &list.head;
  while(cur.is_some(), {
    match(
      cur,
      .Some(n) => {
        total = (total + n.*.*.value);
        cur = &n.*.*.next;
      },
      .None => ()
    );
  });
  total
});

main :: (fn() -> unit)({
  mut(list) := List(head : .None);
  append(&mut list, i32(1));
  append(&mut list, i32(2));
  append(&mut list, i32(3));
  assert(sum(&list) == i32(6), "three nodes");
});
export(main);
```

- `match(cur, …)` matches through the reference: `n` is a reference into
  `cur`'s referent. While a binding of a `&mut` match is live, the matched
  reference is reached only through that binding; `cur = &mut n.next` is the
  one statement that may name `cur`, because it re-points the binding and
  does not touch what it points at. A write, read or call through `cur` (or
  a write to the place it borrows, `list.head`) while `n` is still used
  later is E0911.
- After the re-point, `cur` holds a place inside `n`, so a use of `n` is
  E0911 while `cur` is still used later.
- The declared place stays frozen for the whole walk: `list.head = .None`
  mid-walk is E0911.
- A re-point to an unrelated place (`cur = &mut other.head`) is a new loan,
  checked as a declaration is: `other` needs `mut` for `&mut`, and `cur` may
  not be used after `other`'s scope ends.
- What `cur` borrowed before stays borrowed until `cur`'s last use. So a `&mut`
  cursor does not step through a call that takes it, `cur = step(cur)` (E0911):
  walk with `match`, as above. A `&` cursor does.
- An `Rc` payload is read-only, so a `&mut` walk needs `Box` cells; a `&`
  walk works over `Option(Rc(Node))` as well.

### Module-level places

A module-level binding has no owner frame, and any function can name it.
A module-level binding declared without `mut` is immutable, so it may be lent
to any call. A `mut(G)` binding is reachable by every function a callee
calls, so lending it, or a place under it, to a call is E0916; copy it into a
local, lend the local and write it back.

A local reference to a module-level place, `mut` or not, may not be live across a
call or an `await` (E0911): copy or clone the value. One to a `mut` place may not be
handed to a call or an `await` either: as an argument or a receiver, in a struct or an
`Option`, or in what a closure, a generator or a task captured.

To share a module-level value, keep it in an `Rc` or an `Arc` and clone the handle into
a local. A reference through that handle freezes it, so it may be live across a call,
and not across an `await`.

A `::` constant or a `comptime` parameter that is lent as an argument, `f(&C)`, or
in a payload or a field, `.Some(&C)`, is an object that lives for the whole program,
so the reference can be returned or stored anywhere. `r := &C` and a function whose
result is `&C` are errors, and `f(&mut C)` is E0917.

### What an impl may lend

A trait's associated types and type arguments belong to the impl, not to one
call of a member. A reference written there names an origin of the impl's
header: an origin parameter, an origin inside a type parameter, or `static`.

```yo
{ assert } :: import("std/assert");

// Yields what it borrows: the item names `p`, never the iterator itself.
Slots :: (fn(comptime(p) : Origin) -> comptime(Type))(struct(first : &(i32, p), done : bool));
impl(
  generic(p : Origin),
  Slots(p),
  Iterator(
    Item : &(i32, p),
    next : (fn(self : &mut Self) -> Option(&(i32, p)))(
      cond(
        self.done => .None,
        true => {
          self.done = true;
          .Some(self.first)
        }
      )
    )
  )
);

main :: (fn() -> unit)({
  x := i32(5);
  mut(it) := Slots(x)(first : &x, done : false);
  r := it.next().unwrap_or(&x);
  assert(it.next().is_none(), "one item");
  assert(r.* == i32(5), "r borrows x, not it");
});
export(main);
```

- A member's result may hold only the origins the trait's member names once the
  impl's associated types and trait arguments are read into it. With
  `Item : &(i32, static)` above, or a `next` that returns a borrow of a field
  of `self`, the member is E0923. The order of the entries does not matter.
- An elided reference in an associated type (`Item : &i32`) stands for the
  origins `Self` and the trait arguments carry, and for `static` when they
  carry none. An elided reference in a trait argument (`Tr(&i32)`) is an origin
  of its own, which no result of the member can borrow from.
- A bound on an associated type holds over its origins too, both where a trait
  writes it (`where(Self.Items <: Iterator(Item :: Self.Item))`, checked at each
  impl) and where a call's `where` does: `where(C <: Iterator(Item :: &(i32,
  static)))` refuses a `C` whose items borrow a local (E0923). An item that
  lives longer than the bound asks for is accepted when the bound's trait only
  hands it out, as `Iterator` does; when a member takes it in, the origins are
  the same.
- A member that lends its receiver's own storage needs a trait whose member
  writes the reference itself, as `Index.index(self : &Self, i) -> &Output`
  does. Otherwise return a value.
- A member that returns `Self` needs every origin of `Self` named in the header.
  For `H :: struct(r : &i32)`, `impl(H, Dup(dup : (fn(self : &Self) -> Self)(…)))`
  is E0923: a caller through the trait reads the result as one that borrows
  nothing of the call. Declare the origin, `H(p)`, and write
  `impl(generic(p : Origin), H(p), Dup(…))`. A `derive`, an inherent member, and
  a member with nothing to lend (`fn(self : Self) -> Self`) are accepted.

### References in cells

A `Cell`, a `RefCell`, a lock or a type of your own over an `UnsafeCell` may hold a
reference. Its origin is **invariant**: it is exactly the one that the type spells,
not one that lives longer, as it is for a reference behind a `&mut`. A `&` lend of the cell fixes the origin its type spells, so a
store from outside it is E0923; an elided origin (`Cell(Option(&i32))`) makes
the cell's owner hold every place a store joins, so a use after one of them
died is E0911; a returned cell must spell the origin it holds (E0923). A
`&mut` in a cell's payload is a borrow like any other: a reborrow stored there
keeps its source borrowed, as any stored reborrow does:

```yo ignore
{ Cell } :: import("std/sync/cell");
_put :: (fn(generic(r : Origin), c : &Cell(Option(&(i32, r))), v : &(i32, r)) -> unit)(c.set(.Some(v)));
main :: (fn() -> unit)({
  x := Box.new(i32(1));
  c := Cell(Option(&(i32, x))).new(.Some(&x.*));
  {
    y := Box.new(i32(2));
    _put(&c, &y.*); // E0923: `r` is fixed to `x` by `&c`, and `&y.*` is outside it
  };
  _ := c.get();
});
```

## Known limits

The checker refuses some programs that are right. Each of these has a way around it:

- **An assignment does not end a borrow.** After `r = &b` the old place of `r` stays
  frozen until `r`'s last use, and `cur = step(cur)` over a `&mut` is E0911. Use a
  new name (`s := &b`), or a block that ends the old one.
- **A borrow below a `Box`, an `Rc` or an `Arc` holds everything below that
  handle.** With `n : &mut Box(Node)`, `cur = &mut n.*.*.next` freezes
  `n.*.*.value` too while `cur` is live. Use the value before the re-point.
- **A local reference through an `Rc` or an `Arc`** (`r := &h.*.x`) **is not live across
  an `await`**, and one to a module-level place not across a call or an `await`. Copy
  the value out, or make the borrow again afterwards. To lend `&h.*.x` to the awaited
  call itself is accepted.
- **A reference that a local `Option` gives back counts as a part of that local.**
  After `o := xs.get(i)`, the result `match(o, .Some(s) => s, .None => d)` is E0912.
  Write `match(xs.get(i), …)`.
- **What a closure returns counts as a part of the closure.** `once({ r : &s }() => &r.*)`
  is E0912 in a `once` that returns the closure's reference. Pass the value as an
  argument.
- **A value with a `Drop` that one branch moves counts as alive after the `if`.** After
  `if(c, { e.finish(); })`, what `e` borrows stays frozen (E0911). Move `e` in both
  branches, or end its block first.
- **Two temporaries of one generic type count as one place** when a call lends one of
  them with `&mut`: `f(&ArrayList(i32).new(), &mut ArrayList(bool).new())` is E0910.
  Give one of them a name.
- **A `for` over a borrowed list whose elements hold a `static` reference is E0923**,
  `for(&l, s => …)` with `l : ArrayList(&(str, static))`. Walk the indices,
  `for(l.indices(), i => …)`.
- **`dyn(&v)` is E0912 for some values that hold a borrow of a local**, such as one that
  holds it in a cell ([TRAIT_OBJECTS.md](./TRAIT_OBJECTS.md#ownership)). A `&Impl(Trait)`
  parameter takes `&v`.
- **A constant is lent only as an argument, a payload or a field.** `r := &C` is an
  error.

A function with a `generic(...)` parameter is checked by the borrow rules at
each call, with the types the call gives it: in one that nothing calls, a borrow
error is not reported. One with an `Impl(...)` parameter is checked where it is
defined, and again at each call.

The checker is not proved correct. A program without `unsafe(...)` that it accepts
and that misuses memory is a bug of the compiler, of the highest severity
([MEMORY_SAFETY.md](./MEMORY_SAFETY.md#what-this-doesnt-guarantee)): please report
it. `yo test` runs the tests under AddressSanitizer where the platform has it.

## Diagnostics

| Code | Meaning |
| --- | --- |
| E0901 | use of a moved value, or a copy of a move-only value |
| E0907 | a value moved on some ways out of a loop and not on others |
| E0908 | a write through a `&` reference |
| E0909 | a value holding a reference reaches a position that accepts no origin, or outlives what it borrows |
| E0910 | an access conflicts with a borrow a closure or future holds, or with a place an earlier argument of the same call lends; overlapping `&mut` arguments |
| E0911 | an access conflicts with a live reference |
| E0912 | a reference into a local of the function crosses the function boundary |
| E0913 | a closure's call trait is weaker than its slot's: it moves a capture out under `Fn`/`FnMut`, or writes its state under `Fn` |
| E0914 | a call-site marker does not match the parameter's mode |
| E0915 | an explicit destructor call (`x.drop()`); write `drop(x)` |
| E0916 | a `mut(G)` module-level binding, or a place under it, lent to a call |
| E0917 | a write to a binding declared without `mut` |
| E0918 | a run-time write to a `::` constant |
| E0919 | a write through an `Rc` or `Arc` handle |
| E0623 | a member of the payload read from the handle: `h.n` for `h.*.n` |
| E0923 | a reference outside its declared origin |
| E0924 | a type or binding that names itself as an origin |
| E0926 | a reference read or written as a whole value without `.*`, or a call that returns one written bare in a literal with no declared type or for a type parameter nothing has fixed |
| E0927 | a local borrow of something that is not a place, such as `&xs(i)` |
| E0950 | a `where(T <: TrivialDrop)` bound met a type that owns something ([arenas](./EXPLICIT_ALLOCATORS.md#trivialdrop-what-a-reset-may-forget)) |
| E0951 | a projection's result borrows no argument: a `&mut(T, p)` result naming a `&` parameter with no `UnsafeCell`, or a call whose result has no place to bind |
| E0958 | a type holds itself over other origins than its own: `recur(q, p)` in the body of `Node(p, q)` |

## Coming from Rust

| Concept | Yo | Rust |
| --- | --- | --- |
| default parameter | by value: copy if `Copy`, else move | by value (move) |
| read-only borrow | `x : &T`, call `f(&x)` | `x: &T`, `f(&x)` |
| exclusive borrow | `x : &mut T`, call `f(&mut x)` | `x: &mut T`, `f(&mut x)` |
| dereference | `r.*`, the only dereference; `.` reads through `&`/`&mut` only (`h.*.x` on a handle) | `*r`; auto-deref on `.` |
| lifetimes | origins: `&(T, p)`, `generic(p : Origin)`, `-> &(T, xs)`; elided by default | `&'a T`, `<'a>` |
| a struct holding a reference | `View :: (fn(comptime(p) : Origin) -> comptime(Type))(struct(xs : &(T, p)))` | `struct View<'a> { xs: &'a T }` |
| implicit copy | `derive(T, Copy, Clone)` | `#[derive(Copy, Clone)]` |
| deep copy | `x.clone()` | `x.clone()` |
| move | implicit at the last use; E0901 after | implicit; error after |
| mutable binding | `mut(x) := v` | `let mut x = v` |
| shared ownership | `Rc(T)`, `Arc(T)`; `Rc.clone(&r)` | `Rc<T>`, `Arc<T>`; `Rc::clone(&r)` |
| dynamic borrow check | `RefCell(T)` with `with` / `with_mut` | `RefCell<T>` with `borrow` / `borrow_mut` |
| match on an owned value | consumes; `match(&x, …)` borrows | default binding modes |
| closure capture | capture list `{ x, &y, &mut z }` | `move` or inferred |
| trait object | `Box(Dyn(Trait))`, `Rc(Dyn(Trait))`, `&Dyn(Trait)` | `Box<dyn T>`, `Rc<dyn T>`, `&dyn T` |
| pinning | none needed: a value never holds a reference into itself, and a started future is not a value (`io.await` and `io.spawn` consume it into a place that never moves) | `Pin` |
| erased future | `BoxFuture(T)`; `BoxFuture.new(f)` | `Pin<Box<dyn Future<Output = T>>>` |

## Further reading

- [MEMORY_SAFETY.md](./MEMORY_SAFETY.md): the safe-by-default contract, the
  unsafe opt-in and the audit tools.
- [THREAD_SAFETY.md](./THREAD_SAFETY.md): `Send`, `Sync` and the `std/sync`
  types.
- [ASYNC_AWAIT.md](./ASYNC_AWAIT.md): futures, borrowing futures and tasks.
- [TRAITS.md](./TRAITS.md#index-trait): projections and `xs(i)`.
- [SHARED_OWNERSHIP.md](./SHARED_OWNERSHIP.md), [ARC.md](./ARC.md), [WEAK.md](./WEAK.md): sharing.
- [EXPLICIT_ALLOCATORS.md](./EXPLICIT_ALLOCATORS.md): where a value's bytes live, and arenas.
- [ERROR_DIAGNOSTICS.md](./ERROR_DIAGNOSTICS.md): every diagnostic code.
