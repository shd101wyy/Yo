# Data Types

The types a Yo program builds its data from: primitives, structs, tuples,
arrays and ranges, enums and ADTs, unions, newtypes, member visibility and the
standard collections. Bindings and literals are in [SYNTAX.md](./SYNTAX.md);
ownership of these values is in
[OWNERSHIP_AND_BORROWING.md](./OWNERSHIP_AND_BORROWING.md).

## Types

Every type is a value of the type `Type`, known at compile time.

#### Primitive types

| Type | What it holds |
| --- | --- |
| `unit` | one value, `()` |
| `bool` | `true` or `false` |
| `i8`, `i16`, `i32`, `i64` | a signed integer of 8, 16, 32 or 64 bits |
| `u8`, `u16`, `u32`, `u64` | an unsigned integer of 8, 16, 32 or 64 bits |
| `isize`, `usize` | a signed and an unsigned integer as wide as a pointer: 64 bits on a 64-bit target, 32 bits on wasm32 |
| `f32`, `f64` | a floating-point number of 32 or 64 bits |
| `never` | no value: the type of a call that does not return ([FUNCTIONS.md](./FUNCTIONS.md#the-never-type)) |

#### Composite types

| Type | What it is |
| --- | --- |
| `struct(...)`, `newtype(...)` | named fields; exactly one field |
| `enum(...)` | one of several variants |
| `union(...)` | fields that share their storage, as in C |
| `Tuple(T1, T2)` or `(T1; T2)` | fields by position |
| `Array(T, N)` or `[T; N]` | `N` elements, the number known at compile time |
| `String`, `str` | text: `String` owns its bytes, `str` is the unsized run of bytes behind a `&str`. A string literal is a `&(str, static)` ([STRINGS.md](./STRINGS.md)) |
| `Box(T)` | one value on the heap with one owner |
| `Rc(T)`, `Arc(T)` | one value on the heap that several handles share; the count of `Arc` is atomic |
| `&T`, `&mut T` | a reference ([OWNERSHIP_AND_BORROWING.md](./OWNERSHIP_AND_BORROWING.md)) |
| `*T` | a raw pointer, for unsafe code ([FFI.md](./FFI.md)) |
| `Impl(Trait)`, `Dyn(Trait)` | a type known by its trait, chosen at compile time or at run time ([TRAITS.md](./TRAITS.md#impl-types), [TRAIT_OBJECTS.md](./TRAIT_OBJECTS.md)) |

#### Compile-time types

A `comptime_int`, a `comptime_float`, a `comptime_str` and a `ComptimeList` exist only while the program is
compiled. Untyped literals have the first two; see
[SYNTAX.md](./SYNTAX.md#integer-literals-and-compile-time-integers).

#### C types

`char`, `short`, `int`, `long` and `longlong`, and the unsigned `ushort`, `uint`, `ulong` and `ulonglong`, are the
C types, as wide as the target's C compiler makes them. `longdouble` is C's `long double`: 64 bits of precision on
x86-64 Linux and macOS, 113 on arm64 Linux and wasm32, and 53, a `double`, on arm64 macOS and with Microsoft's C
compiler. `void` stands behind a pointer, `*void`.

#### Unsized types

A type with no size of its own lives only behind a pointer: `&T`, `&mut T`, `*T`, or an owning handle such as `Box(T)`. There are four:

- `[T]` (`Slice(T)`), a run of `T`s whose length is carried by the pointer. `unsize(&a)` turns a `&Array(T, N)` into a `&[T]` (`&mut a` and `*Array(T, N)` likewise), and `&xs(a..b)` is a view of part of a container whose `Index(Range(usize))` impl has `Output : [T]`, with no copy. `size_of_val(s)` and `align_of_val(s)` measure through the pointer.
- `str`, a run of UTF-8 bytes ([STRINGS.md](./STRINGS.md#str-and-str)).
- `Dyn(Trait, ...)`, a trait object, whose pointer carries the vtable ([TRAIT_OBJECTS.md](./TRAIT_OBJECTS.md)).
- A struct whose last field is unsized.

A pointer to an unsized type is two words, the address and the length or vtable. Using an unsized type by value (a local, a by-value parameter or result, a field other than a struct's last, an element, `size_of(T)`) is E0619, and so is assigning to an unsized place. `unsize` and `dyn` change a pointer's type, never a value's, so `unsize(a)` of a value is E0620. A `generic(T : Type)` binder carries the implicit bound `where(T <: Sized)`; a generic whose body uses `T` only behind a pointer declares `generic(T : ?Sized)` and accepts unsized types too, and its body is checked where it is defined:

```yo
Show :: trait(show : (fn(self : &Self) -> i32));
show :: (fn(generic(T : ?Sized), x : &T, where(T <: Show)) -> i32)(x.show());
```

A trait's associated type takes the same kind: with `Target : ?Sized` an impl may bind it to `[T]` or `str` as well as to a sized type, and the trait uses `Self.Target` only behind a pointer (a by-value `Self.Target` is E0619 at the trait). With `Target : Type` it is sized, and a value `str` written for it means `&(str, static)`.

```yo
Peek :: trait(Target : ?Sized, peek : (fn(self : &Self) -> &Self.Target));
Row :: struct(a : Array(i32, 3));
impl(Row, Peek(Target : [i32], peek : (fn(self : &Self) -> &Self.Target)(&self.a.*)));
```

On `[T]` the standard library provides `len`, `is_empty`, `contains`, `split_at`, `split_at_mut`, `chunks`, `windows`, `to_owned`, element subscripts, range views, `==` and hashing. `s(i)` reads element `i` and, through a `&mut [T]`, `s(i) = v` writes it; both require `i < len()`. A RANGE of a slice is a place too: `&s(a .. b)` and `&s(a ..= b)` are `&[T]` views over those elements, borrowed with `s`'s origin, an end past `len()` clamped to it and a start past the end empty — `str`'s range policy. `s.split_at(mid)` returns the first `mid` elements and the rest as two `&[T]`, and `s.split_at_mut(mid)` as two `&mut [T]` that are live together, so a function can write one half while it reads or writes the other. Both halves borrow `s`'s owner for as long as either lives (a `push` on the list meanwhile is E0911, because it needs `&mut`), and `mid > s.len()` panics:

```yo
{ assert } :: import("std/assert");
{ ArrayList } :: import("std/collections/array-list");

main :: (fn() -> unit)({
  mut(v) := ArrayList(i32).new();
  v.push(i32(1));
  v.push(i32(2));
  v.push(i32(3));
  (lo, hi) := v.*.split_at_mut(usize(1));
  assert((lo.len() == usize(1)) && (hi.len() == usize(2)), "one element, then two");
});
export(main);
```

`s.chunks(n)` walks non-overlapping chunks of at most `n` elements (the last one short) and `s.windows(n)`
overlapping windows of exactly `n`, each starting one element after the last — Rust's `<[T]>::chunks` and
`<[T]>::windows`. Both BORROW the slice: each piece is a `&[T]` view of the same bytes (`Chunks(T, p)` /
`Windows(T, p)` hold the `&([T], p)` lend), nothing is copied, and binding the iterator freezes the owner (a
write through it while the iterator lives is E0911). `size == 0` panics, as Rust's do. `for(s.chunks(2), c => …)`
walks the chunks:

```yo
{ ArrayList } :: import("std/collections/array-list");

chunk_lens :: (fn(s : &[i32]) -> ArrayList(usize))({
  mut(out) := ArrayList(usize).new();
  for(s.chunks(2), c => {
    out.push(c.len());
  });
  out
});
```

#### Value Types and Shared Cells

**Value Types** (stack-allocated; assignment copies a `Copy` type and moves any other):

- Primitive types: `i32`, `bool`, `f32`, etc.
- Structs defined with `struct(...)`
- Enums/ADTs defined with `enum(...)`
- Unions defined with `union(...)`
- Fixed-size arrays: `Array(T, N)` or `[T; N]`
- Tuples: `Tuple(T1, T2, ...)` or `(T1; T2; ...)`

**Shared cells** (heap-allocated, reference-counted):

- `Rc(T)` and `Arc(T)`: a handle is a new owner, spelled `Rc.clone(&h)`; the payload is read-only through the handle
- Freed at the last handle; a reference cycle leaks unless a `Weak` breaks it
- `Rc` stays on the thread that created it; `Arc` is the atomic form that threads share

```yo
// Value type - stack-allocated; `Copy`, so `q := p` copies
Point :: struct(x : i32, y : i32);
derive(Point, Copy, Clone);
p := Point(x : 3, y : 4);
q := p;
// Shared cell - heap-allocated, reference-counted
s1 := Rc.new(String.from("Hello"));
s2 := Rc.clone(&s1); // s2 and s1 point to the same cell (reference counted)
```

## Struct

```yo
Point :: struct(x : i32, y : i32);

my_point := Point(
  x : i32(10),
  y : i32(20)
);
same := Point(i32(10), i32(20)); // the labels may be left out, in the order of the fields
{ x, y : height } := my_point; // takes the fields by name: x = 10, height = 20
_(a, b) := same; // takes them by position
```

Methods are given in an `impl` ([FUNCTIONS.md](./FUNCTIONS.md#type-methods)). A struct is copied on assignment when
it has `derive(T, Copy, Clone)`, and moved otherwise.

Laid out as this C

```c
struct Point {
  int x;
  int y;
};
```

### Constants of a struct

A field `name :: value` is a constant of the type. A value does not hold it, a constructor call does not give it, and a pattern does not name it. It is read as `S.name`. When its type is written it is `(comptime(name) : T) = value`.

```yo
{ assert } :: import("std/assert");

Ring :: struct(
  capacity :: usize(8),
  (align : usize) ?= usize(4),
  (comptime(tag) : i64) = 7,
  head : usize
);

main :: (fn() -> unit)({
  r := Ring(head : usize(2));
  assert(r.head < Ring.capacity, "read from the type, or from a value: `r.capacity`");
  assert(size_of(Ring) == (size_of(usize) * usize(2)), "`align` and `head`");
});
export(main);
```

A module is such a type: `import(...)` gives a value whose definitions are its constants. A constant can also be given in an `impl`, `impl(S, NAME : value)`, which is read the same way. The compiler has to know the value: a constant of a C header, a module variable or a call that runs in the program is error E1111 there. `name := value` in a struct is error E0647.

A field without a value is no member of the type, so an `impl` may give a method or a constant its name: `c.count` is then the field, and `c.count()` and `Counter.count(&c)` are the method.

### Changing some fields

To change some fields of a struct value, move the value into a `mut` binding and assign the fields that change. The move takes the whole value, so `base` is gone afterwards (start from `base.clone()` to keep it), and each overwritten field's old value is dropped at its assignment. A field with a default, `(port : i32) ?= i32(8080)`, may be left out of a constructor call.

In a field's default, `Self` is the finished struct, so the default may use its size, its associated functions and its constants. A default that names `Self` is evaluated where a struct is built without the field, and every other name in it is read where the struct is declared. It needs a compile-time value, like any default. A default whose value needs the same default again is E1110.

```yo
{ assert } :: import("std/assert");

Header :: struct(
  kind : u32,
  (size : usize) ?= size_of(Self)
);

main :: (fn() -> unit)({
  h := Header(kind : u32(1));
  assert(h.size == size_of(Header));
});
export(main);
```

```yo
{ println } :: import("std/fmt");

Config :: struct(
  (port : i32) ?= i32(8080),
  workers : i32
);

main :: (fn() -> unit)({
  base := Config(workers : i32(4));
  mut(c) := base;
  c.port = i32(9090);
  println(&c.port);
});
export(main);
```

Where an expression is expected, write the same steps as a block: `{ mut(c) := base; c.port = i32(9090); c }`. Yo has no record spread: a `...` in a record value or a constructor call is E0012.

## Tuple

A tuple is defined as a sequence of elements of different types, separated by commas and enclosed in parentheses.

```yo
my_unit := (); // my_unit: unit.
my_i32 := 12; // my_i32: i32
// Needs extra comma to make it a tuple
my_i32_tuple := (12,); // my_i32_tuple: (i32;)
// NOTE the separator: tuple VALUES use commas, tuple TYPES use SEMICOLONS.
(
  i32_tuple : (
    i32;
    i32;
    i32
  )
) = (1, 2, 3);

mixed_tuple := (1, true, "Hello"); // mixed_tuple: (i32; bool; &(str, static))
(a, b, c) := mixed_tuple; // a: i32, b: bool, c: &(str, static)
first := mixed_tuple.0; // i32
second := mixed_tuple.1; // bool

// NOTE: a 1-element tuple TYPE still needs the separator: `(i32)` is just `i32`.
MyTuple :: (
  i32;
);
```

A tuple of 2, 3 or 4 elements implements `Eq`, `Ord` (lexicographic), `Hash`, `Default` and `Debug` whenever every element does, so `(a, b) == (c, d)` and `a < b` compile, and a pair is a `HashMap` key or a `HashSet` element. A tuple of up to 12 elements has `Clone` (and `Copy` when its elements are). A tuple of 5 or more elements has no other trait: use a struct.

## Array & Ranges

```yo
i32_array := [i32 ; _](1, 2, 3); // i32_array: [i32; 3]
// In C: int i32_array[3] = {1, 2, 3};
i32_array.len(); // 3, compile-time known
(i32_array2 : [i32 ; 3]) = [1, 2, 3]; // i32_array2: [i32; 3]
```

A slice never owns its elements. A `&[T]` borrows them from an array or a list,
and the collection that owns elements on the heap is `ArrayList(T)`. So a view
cannot outlive what it looks at:

- **A range is a borrowed window.** On an `Array(T, N)`, an `ArrayList(T)`
  or a `[T]`, `&xs(a..b)` and `&xs(a..=b)` are a `&[T]` over the same
  elements, borrowed from `xs`: while it is live, `xs` cannot grow, move or be
  written. An end past the length clamps to it, and a start past the end
  gives an empty slice. `xs(a..b).to_owned()` clones the elements into an
  independent `ArrayList(T)`.
- **A `&str` is a borrow, checked as one.** `&s(a..b)` on a `str` is a
  `&str` over the same bytes with the origin of `s`, so it cannot outlive
  what `s` borrows; a range of a string literal is `&(str, static)`. A
  `String`'s range, `s.as_str()` and `&s.*` are `&str`s that borrow the
  string.
- **Element access lends, never hands out raw pointers** —
  `xs.get(i)` returns `Option(&T)`, a reference that freezes the list while it
  is live (`xs.get(i).copied()` copies a `Copy` element out, `xs.get(i).cloned()`
  clones any other, an `Rc` element as a second handle that survives container
  growth; a write is `xs(i) = v`). See [OWNERSHIP_AND_BORROWING.md](./OWNERSHIP_AND_BORROWING.md#element-access-and-iteration).

### Range with `..`

```yo
mut(list) := ArrayList(i32).new();
list.push(i32(1));
list.push(i32(2));
list.push(i32(3));
list.push(i32(4));

// Elements 1..3 (end-exclusive): a &[i32] over the list's own storage
view := &list(usize(1) .. usize(3)); // [2, 3]
assert(view(usize(0)) == i32(2));
// End-inclusive variant
view2 := &list(usize(1) ..= usize(3)); // [2, 3, 4]
assert(view2.len() == usize(3));

// An independent ArrayList(i32)
mut(part) := list(usize(1) .. usize(3)).to_owned();
part(usize(0)) = i32(99);
assert(list(usize(1)) == i32(2));
```

A view borrows the list, so a `push` while it is live is E0911. An `Array` takes the same ranges.

### Array Methods

Arrays in Yo come with useful methods:

#### Array.fill

Create an array filled with a value. `fill` borrows the value, so a variable is
lent (`&n`) and a literal is written bare. The result is a run-time value; the
compile-time form is `comptime_fill`:

```yo
zeros := Array(i32, 10).fill(0); // [0,0,0,0,0,0,0,0,0,0]
n := i32(7);
sevens := Array(i32, 5).fill(&n); // [7,7,7,7,7]
ones :: Array(i32, 5).comptime_fill(1); // a compile-time array
```

#### Array.len

Get the length of an array:

```yo
arr :: [1, 2, 3, 4, 5];
len := arr.len(); // 5
// Works with generic arrays
generic_len :: (fn(comptime(T) : Type, comptime(n) : usize, arr : [T ; n]) -> usize)(arr.len()); // Returns n
```

The length in the type is known at compile time: a literal, a `::` constant, a compile-time parameter or a
call of a compile-time function. A length that only a run knows is E1101; use an `ArrayList(T)` for it.

### Array Length Inference

Yo can infer array lengths using `_`:

```yo
// Infer length from initializer
arr1 :: Array(i32, _)(1, 2, 3); // Array(i32, 3)
arr2 :: [i32 ; _](10, 20, 30, 40); // Array(i32, 4)
// Literal syntax with inferred length
arr3 :: [i32(1), 2, 3]; // Array(i32, 3)
// Empty array
empty :: Array(i32, _)(); // Array(i32, 0)
// Nested arrays with inference
nested :: Array(Array(i32, _), _)(
  Array(i32, _)(1, 2, 3),
  Array(i32, _)(4, 5, 6)
); // Array(Array(i32, 3), 2)
```

The elements of an untyped literal `[1, 2, 3]` are `comptime_int` until a slot gives them a type
([SYNTAX.md](./SYNTAX.md#integer-literals-and-compile-time-integers)).

**Restriction**: Cannot use `_` in variable bindings without initialization:

```yo
// Error: Cannot infer length
arr : Array(i32, _); // Not allowed!
arr = [1, 2, 3];

// Correct: Use concrete length or initialize immediately
arr := Array(i32, _)(1, 2, 3); // OK
```

### Array Assignment and Copying

An array is a value. An array of `Copy` elements is copied on assignment; an
array of any other elements is moved, and `.clone()` copies it:

```yo
// Create arrays
arr1 := [i32(1), i32(2), i32(3)];
mut(arr2) := arr1; // arr2 is a copy of arr1
// Modify arr2
arr2(usize(0)) = i32(10);

assert(arr1(usize(0)) == i32(1), "arr1 unchanged");
assert(arr2(usize(0)) == i32(10), "arr2 modified");
```

For more array examples, see `tests/array.test.yo`.

## Algebraic Data Types (ADT)

An enum is a type with several variants, each with fields of its own. A value holds one of them, and a hidden
`tag` says which.

Which variant a value holds is known only when the program runs, so a payload is reached by [`match`](./PATTERN_MATCHING.md), whose other arms say what happens when the value holds something else. `e.field` on an enum with more than one variant is error E0411, and the error's help writes the `match`. The declared type decides, not what is known of the value: `e := E.V(...)` followed by `e.field` is this error too.

```yo
{ assert } :: import("std/assert");
Shape :: enum(Circle(radius : i32), Rect(w : i32, h : i32));
radius_or_zero :: (fn(s : &Shape) -> i32)(
  match(s, .Circle({ radius }) => radius.*, .Rect(..) => i32(0)) // s.radius is E0411
);
grow :: (fn(s : &mut Shape) -> unit)(
  match(
    s,
    .Circle({ radius }) => {
      radius.* = (radius.* + i32(1));
    },
    .Rect(..) => ()
  )
);
// One variant: nothing else to hold, so the payload is read and written as a
// struct's fields are.
Point :: enum(At(x : i32, y : i32));

main :: (fn() -> unit)({
  mut(s) := Shape.Circle(radius : i32(2));
  grow(&mut s);
  assert(radius_or_zero(&s) == i32(3), "the payload was written in place");
  mut(p) := Point.At(x : i32(1), y : i32(2));
  p.x = i32(5);
  assert((p.x + p.y) == i32(7), "one variant");
});
export(main);
```

In memory an enum is a tag and the payload of the variant it holds, in the size of the largest one. An enum
with one variant has the tag too, so a type around one value is a `newtype`, which costs nothing. An `Option` of a
pointer or of a handle (`Rc`, `Arc`, `Box`) has no tag: `.None` is the null pointer
([FFI.md](./FFI.md#pointers-that-may-be-null)).

```yo
Option :: (fn(comptime(T) : Type) -> comptime(Type))(
  enum(
    Some(value : T),
    None
  )
);

(none : Option(i32)) = .None;
(some : Option(i32)) = .Some(i32(42));

IpAddr :: enum(
  V4(a : u8, b : u8, c : u8, d : u8),
  V6(v : String)
);

home := IpAddr.V4(u8(127), u8(0), u8(0), u8(1));
loopback := IpAddr.V6(String.from("::1"));

// Use record as variant
Message :: enum(
  Quit,
  Move(x : i32, y : i32),
  Write(v : String),
  ChangeColor(r : i32, g : i32, b : i32)
);

mut(m) := Message.Write(String.from("hello"));
m = Message.Move(i32(3), i32(4));
m = Message.ChangeColor(i32(1), i32(2), i32(3));
```

## Enums without fields

It's the same as the ADT, but all variants have no fields.

```yo
State :: enum(
  Working,
  Failed
);
Week :: enum(
  Monday,
  // 0
  Tuesday,
  // 1
  Wednesday // 2
);

day := Week.Wednesday;
println(`${i32(day)}`); // 2
```

A variant can state its number, its discriminant: in `enum(Low = 1, Mid, High = 10)` `Mid` is 2, one more than the variant before it. Two variants with the same number are an error.

## Union

```yo
MyNumber :: union(
  i : i32,
  j : f32
);
(mut(my_number) : MyNumber) = MyNumber(i : 10);
my_number.j = 1.2;
j := unsafe(my_number.j);
```

Laid out as this C

```c
union MyNumber {
  int i;
  float j;
};
```

## Newtype

`newtype(field : T)` is a struct with exactly one field that costs nothing: at run time it is the value it wraps,
and at compile time it is a type of its own. It is Haskell's `newtype`. A `T` is not accepted where the newtype is
expected, nor the reverse: wrap with `UserId(value : 3)` and read `id.value`. Methods, constants and trait impls
are written in an `impl`, as for a struct, and a newtype is `Copy` when it is derived.

**Example:** (see `std/string/rune.yo`):

```yo
rune :: newtype(
  char : u32
);
impl(
  rune,
  // Constructor with validation
  from_u32 : (fn(value : u32) -> Option(Self))(
    cond(
      ((value <= u32(0x10FFFF)) && ((value < 0xD800) || (value > 0xDFFF))) => .Some(Self(char : value)),
      true => .None
    )
  ),
  to_u32 : (fn(self : Self) -> u32)(self.char),
  is_ascii : (fn(self : Self) -> bool)(self.char <= u32(0x7F)),
  // Constants
  NUL : Self(char : 0x00),
  TAB : Self(char : 0x09),
  NEWLINE : Self(char : 0x0A),
  SPACE : Self(char : 0x20)
);
```

**Use cases:**

- Type-safe IDs (UserId, OrderId, etc.)
- Unicode characters (rune wrapping u32)
- Units of measurement (Meters, Seconds, Dollars)
- Validated types (Email, PhoneNumber, PositiveInt)
- Semantic distinction (Username vs Password)

**Memory layout:**

```yo
UserId :: newtype(value : i32);
// size_of(UserId) == size_of(i32)
// In C: just an i32, no struct wrapper at runtime
```

## Private members

A struct field or impl method whose name starts with `_` is **private**, and the compiler enforces it. Such a member can be read, written, called, constructed or destructured only from the module that declares the type (or the impl) and from that module's **same-directory siblings**. Everything else is public. There is no keyword: the underscore convention *is* the visibility rule.

```yo
// counter.yo
{ String } :: import("std/string");

Counter :: struct(_count : i32, label : String);
impl(
  Counter,
  new : (fn(label : String) -> Counter)(Counter(_count : i32(0), label : label)),
  _bump : (fn(self : Self, by : i32) -> Counter)(
    Counter(_count : (self._count + by), label : self.label.clone())
  ),
  add : (fn(self : Self, by : i32) -> Counter)(self._bump(by)),
  count : (fn(self : Self) -> i32)(self._count)
);
export(Counter);
```

A module in a different directory imports it:

```yo
// app/main.yo
{ Counter } :: import("../counter.yo");
c := Counter.new(String.from("clicks")).add(i32(2));
c.count(); // OK — public method
c.label; // OK — public field
c._count; // error[E0405]: Field "_count" of Counter is private to its declaring module
c._bump(i32(1)); // error[E0405]: Method "_bump" of Counter is private to its declaring module
Counter(_count : i32(9), label : c.label); // error[E0405]: Cannot construct Counter outside its declaring module: field "_count" is private
{ _count } := c; // error[E0405]: Cannot destructure field "_count" of Counter outside its declaring module: it is private
{ label } := c; // OK — naming only public fields
```

The rules that follow from this:

- A type with any private field needs a constructor function (`Counter.new`) for outside callers, and outside code reads such a type only through its methods. `{ ... } := c`, which takes every field, is rejected too, and so is a `match` pattern that names a private field, so one never leaks through either.
- To test private members, put the test file **next to the module** (`counter.test.yo` beside `counter.yo`): a sibling may reach them, exactly like Rust's in-file `#[cfg(test)] mod tests`, while tests in another directory exercise the public surface. `yo test <dir>` runs sibling tests; a normal build treats `test(...)` as a no-op.
- The sibling rule makes a directory a unit: `std/sync/condvar.yo` may call the `_raw_handle_ptr` method that `std/sync/mutex.yo` declares, while `std/thread.yo` may not.
- The static form `Counter._bump(c, i32(1))` is checked exactly like the instance call, and methods provided by a generic `impl(generic(T), ...)` count as declared where that impl is written.
- Names starting with `___` are reserved for compiler-synthesized members and are never private, and positional labels `_0`, `_1`, … (tuple-shaped structs) are not private either.
- Module-level bindings are unaffected: `export(...)` remains the only control over what a module publishes, whatever the binding is called. Trait *signatures* are not members of a type and are not checked either.
- An enum has no private part. A variant or a payload label named `_x` is E0409; to hide an enum's cases, export a `newtype` over it:

```yo
// level.yo
Repr :: enum(Low, High);
Level :: newtype(_v : Repr);
impl(
  Level,
  low : (fn() -> Self)(Self(_v : Repr.Low)),
  is_low : (fn(self : &Self) -> bool)(match(&self._v, .Low => true, .High => false))
);
export(Level);
```

Other modules build a `Level` with `Level.low()` and ask `l.is_low()`; `l._v` outside the directory is E0405, and `Repr` is not exported.

Run `yo explain E0405` and `yo explain E0409` for the diagnostics.

## Collections

Each collection is a module of `std/collections`, a value with one owner:

| Type | Module | What it is |
| --- | --- | --- |
| `ArrayList(T)` | `array-list` | a list that grows at its end |
| `Deque(T)` | `deque` | a ring buffer, O(1) at both ends |
| `HashMap(K, V)` | `hash-map` | a hash map, in no order |
| `OrderedMap(K, V)` | `ordered-map` | a hash map that keeps the order in which the keys were inserted |
| `BTreeMap(K, V)` | `btree-map` | a map sorted by key, with ranges |
| `HashSet(T)` | `hash-set` | a hash set |
| `BTreeSet(T)` | `btree-set` | a sorted set |
| `PriorityQueue(T)` | `priority-queue` | a binary heap: `pop` gives the largest element |

`yo context std/collections/hash-map` prints what such a module offers.

### Mutating a collection: mutators take `&mut self`

Every method that changes a collection takes `self : &mut Self`: the
mutators of `ArrayList`, `HashMap`, `HashSet`, `Deque`, `BTreeMap`,
`BTreeSet`, `PriorityQueue`, `OrderedMap`, `HeaderMap` and `StringBuilder`
(`push`, `pop`, `insert`, `remove`, `clear`, `sort`, `retain`, `write_str`, …,
including `StringBuilder.to_string`, which detaches the buffer). Read-only
methods (`len`, `get`, `contains`, `iter`, …) take `self : &Self`.

The collections are values: a copy is an explicit `.clone()`, and a write through a clone lands in the clone alone. The rules that follow:

- **A helper that fills a list takes it `&mut`:** `fill :: (fn(out :
  &mut ArrayList(i32)) -> unit)(...)`. A plain `out : ArrayList(i32)` parameter
  takes the list away from the caller.
- **An element of a collection is written through its place:**
  `rows(i).push(x)`, `m(k).push(x)`, `for(&mut xs, x => x.push(...))`, or
  `match(rows.get_mut(i), .Some(l) => l.push(x), .None => ())`. A value `for`
  consumes the collection and hands each element out.
- **A list stored in a map or an `Option` field is taken out, changed and stored
  back:** `l := match(m.remove(k), .Some(v) => v, .None => ArrayList(T).new());
  l.push(x); m.insert(k, l);`, or `self.f.take()` followed by
  `self.f = .Some(l)`.
- **A list two owners write is an `Rc(RefCell(ArrayList(T)))`**, written through
  `b.*.with_mut(l => l.push(x))`: an `Rc`'s payload alone is read-only (E0919).
  A closure that records into a list its caller keeps borrows it with a
  `{ &mut list }` capture.

### ArrayList

Dynamic array with automatic resizing.

```yo
{ ArrayList } :: import("std/collections/array-list");
{ println } :: import("std/fmt");

main :: (fn() -> unit)({
  mut(list) := ArrayList(i32).new(); // An empty list

  // Append
  list.push(i32(42));
  list.push(i32(100));
  println(`${list.len()} of ${list.capacity()}`);

  // Read an element: `get` lends it, `copied()` takes a copy
  match(
    list.get(usize(0)).copied(),
    .Some(value) => println(`first: ${value}`),
    .None => println("the list is empty")
  );

  list(usize(1)) = i32(150); // Write an element

  // Remove the last element
  match(
    list.pop(),
    .Some(value) => println(`popped: ${value}`),
    .None => println("the list is empty")
  );

  mut(sized) := ArrayList(i32).with_capacity(usize(10)); // With an initial capacity
  sized.push(i32(1));

  // Clear and shrink
  list.clear();
  list.shrink_to_fit();
});
export(main);
```

### HashMap

Hash map with key-value pairs.

```yo
{ HashMap } :: import("std/collections/hash-map");
{ println } :: import("std/fmt");

main :: (fn() -> unit)({
  mut(map) := HashMap(i32, i32).new();

  // Insert: the answer is the old value, if the key was there
  match(
    map.insert(i32(1), i32(100)),
    .None => println("a new key"),
    .Some(prev) => println(`replaced ${prev}`)
  );

  // Read a value
  match(
    map.get(&i32(1)).copied(),
    .Some(v) => println(`value: ${v}`),
    .None => println("no such key")
  );

  // Is the key there?
  println(`${map.contains_key(&i32(1))}`);

  // Remove a key
  match(
    map.remove(&i32(1)),
    .Some(v) => println(`removed ${v}`),
    .None => println("no such key")
  );

  println(`${map.len()} entries, empty: ${map.is_empty()}`);
  map.clear(); // Clear the map
});
export(main);
```

`entry(key)` returns an entry that holds the map's `&mut` loan, as Rust's `entry` does; its consuming method finds the key's slot in one probe. `or_insert`, `or_insert_with` and `or_default` consume the entry and return a `&mut V` into the map, which may outlive the entry; `and_modify` runs a closure on a present value and returns the entry; `key()` lends the key. While an entry or its result is in use, nothing else may use the map.

```yo
{ HashMap } :: import("std/collections/hash-map");
{ String } :: import("std/string");

mut(counts) := HashMap(String, i32).new();
// Count words: insert 0 on the first sighting, then add 1
n := counts.entry(`apple`).or_insert(i32(0));
n.* = (n.* + i32(1));

// Run a closure on a present value; insert when absent
counts.entry(`apple`).and_modify(v => {
  v.* = (v.* + i32(1));
}).or_insert(i32(1));

// Build the value only when the key is absent
_ := counts.entry(`pear`).or_insert_with(() => i32(10));
```

### HashSet

Hash set for unique values.

```yo
{ HashSet } :: import("std/collections/hash-set");
{ println } :: import("std/fmt");

main :: (fn() -> unit)({
  mut(set) := HashSet(i32).new();

  // Insert: the answer says whether the element is new
  println(`${set.insert(i32(42))}`);
  println(`${set.contains(&i32(42))}`); // Is the element there?
  println(`${set.remove(&i32(42))}`); // Remove an element

  // Set operations
  mut(a) := HashSet(i32).new();
  a.insert(i32(1));
  a.insert(i32(2));
  mut(b) := HashSet(i32).new();
  b.insert(i32(2));
  b.insert(i32(3));
  println(`${a.union(&b).len()}`); // Union: 3
  println(`${a.intersection(&b).len()}`); // Intersection: 1
  println(`${a.is_subset(&b)}`); // Subset test: false
});
export(main);
```

### BTreeSet

Ordered set for unique values: iteration, `first`/`last` and `range` follow the elements' `Ord` order, so the output is the same on every run whatever the insertion order. It has `HashSet`'s methods. `contains` is O(log n); `insert` and `remove` are O(n) (the backing array shifts) except at the high end, so a set built from ascending input costs O(log n) per element.

```yo
{ println } :: import("std/fmt");
{ BTreeSet } :: import("std/collections/btree-set");

mut(set) := BTreeSet(i32).new();
set.insert(i32(30));
set.insert(i32(10));
set.insert(i32(20));
set.insert(i32(10)); // false: already present

// Iteration is in ascending order: 10, 20, 30
for(&set, x => println(`${x.*}`));

// The ends of the order
match(set.first(), .Some(x) => println(`first: ${x.*}`), .None => ());
match(set.pop_last(), .Some(x) => println(`popped: ${x}`), .None => ());

// The elements in a half-open window: 10, 20
for(set.range(i32(5) .. i32(25)), x => println(`in range: ${x.*}`));

// Set operations return sorted sets
other := BTreeSet(i32).from([i32(20), i32(40)]);
println(`union: ${set.union(&other).debug_string()}`); // {10, 20, 40}
println(`intersection: ${set.intersection(&other).debug_string()}`); // {20}
```

### Names that differ from Rust

The standard library keeps Rust's method names (`push`, `pop`, `len`, `insert`, `contains_key`, `checked_add`, `Rc`, `Arc`, `Duration`). These types and spellings differ on purpose:

| Rust | Yo | Why |
| --- | --- | --- |
| `Vec<T>`, `vec![..]` | `ArrayList(T)`, `ArrayList(T).from([..])` | In mathematics a vector has a fixed size; this type grows. No std name says `Vec`. |
| `VecDeque`, `BinaryHeap` | `Deque`, `PriorityQueue` | The name of the abstract type, not of one implementation. |
| `char` | `rune` | `char` is C's 8-bit type, which FFI needs. |
| `Path`, `PathBuf`, `AsRef<Path>` | one owned `Path`; a path parameter is `&P` with `P <: ToPath` (`std/path`), so `fs.read_to_string("a.toml", io)`, `(&name, io)` and `(&path, io)` all work | There is no unsized path view, so the conversion builds a `Path` (`to_path()`). |
| `PartialEq`/`Eq`, `PartialOrd`/`Ord` | `Eq(T)`, `Ord(T)` | Floats carry a total `cmp`, so there is no split. Code that needs a total order calls `cmp`; the operators are the type's own and are partial on floats. |
| `Not` | `LogicalNot` / `BitNot` | Two operators where Rust has one: `!` is `LogicalNot`, on `bool` only (test a number with `x == 0`); `~` is `BitNot`. |
| `collect::<Vec<_>>()`, `parse::<i32>()`, `into()` | `it.collect(ArrayList(i32))`, `s.parse(i32)`, `x.into(i64)` | The type is an argument: Yo does not infer from the result type. |
| `u8::try_from(n)`, `n.try_into()` | `n.try_into(u8)`, `u8.try_from(n)` | Returns `Result(u8, TryFromIntError)`; `u8(n)` truncates instead. |
| `lock()`, `borrow()` / `borrow_mut()`, `Cell` | `m.with_lock(v => ..)`, `c.with(v => ..)` / `c.with_mut(v => ..)` on `RefCell` | Access is scoped to a closure; there are no guards and no lock poisoning. |
| `io::Result<T>`, `thread::spawn`, `JoinHandle<T>` | `Result(T, IoError)` and `io : Io`, `Thread(T).spawn((io : Io) => ..)`, `t.join()` | I/O and threads are capabilities passed as parameters. |
| `sync::Weak`, `atomic::Ordering` | `ArcWeak`, `MemoryOrder` | One flat prelude namespace: `Weak` and `Ordering` are taken. |
| `Duration` over `u64` / `u128` | `Duration` over `i64`, `as_millis() -> i64` | There are no 128-bit integers, and a negative span is representable. `sleep`, `timeout` and `wait_timeout_with` wait no time for one. |
| `serde_json::from_str`, `to_string` | `parse`, `stringify` (`json`, `toml`) | One verb pair for every text format. |
| `num_bigint::BigUint` (a crate) | `BigNat` (`std/big-nat`) | The name of the domain, a natural number with no sign and no width; `BigInt` is left for a signed type. |
| `x.sqrt()`, `f64::consts::PI`, `f64::MAX` | `import("std/math");`, then `x.sqrt()`, `f64.PI`, `f64.MAX` | The import registers the float methods and constants; the module exports no names. |

A Rust name that does not resolve (E0401) prints the Yo spelling and its import as help.

## Big naturals

`BigNat` (`std/big-nat`) is an unsigned integer with no width: zero, one, `2^65536`. It has the integers'
operators and the integers' failure rules, and nothing overflows.

```yo
{ BigNat } :: import("std/big-nat");
{ println } :: import("std/fmt");

main :: (fn() -> unit)({
  match(
    "123456789012345678901234567890".parse(BigNat),
    .Ok(n) => println(`divided by 7: ${(n / BigNat.from(u64(7)))}`),
    .Err(e) => println(`not a number: ${e}`)
  );
});
export(main);
```

There is no big integer literal. A value comes from an integer, `BigNat.from(v)` for the five unsigned
types and `BigNat.try_from(v)` or `v.try_into(BigNat)` for all ten (a negative value is
`.Err(TryFromIntError.OutOfRange)`). It can also come from text, `s.parse(BigNat)` or
`BigNat.from_str_radix(s, radix)`. `BigNat.zero()`, `BigNat.one()` and `BigNat.default()` are the
constants.

| Operation | Spelling | When it cannot answer |
| --- | --- | --- |
| arithmetic | `a + b`, `a - b`, `a * b`, `a / b`, `a % b`; `a.add(&b)`, `a.sub(&b)`, `a.mul(&b)`, `a.div(&b)`, `a.rem(&b)`, `a.div_rem(&b)` | `-` below zero and `/`, `%` by zero trap, as for `u64` |
| checked and saturating forms | `a.checked_sub(&b)`, `a.saturating_sub(&b)`, `a.checked_div(&b)`, `a.checked_rem(&b)` | `.None`, or zero for `saturating_sub` |
| bits | `a & b`, `a \| b`, `a ^ b`, `a << n`, `a >> n` (`n : u32`); `a.and(&b)`, `a.or(&b)`, `a.xor(&b)`, `a.shl(n)`, `a.shr(n)`, `a.bits()` | no count is too large; there is no `~` |
| power and gcd | `a.pow(exp)` (`exp : u32`, `pow(0, 0)` is 1), `a.gcd(&b)` (`gcd(0, 0)` is 0) | |
| order | `==`, `!=`, `<`, `<=`, `>`, `>=`, `a.cmp(&b)`, `a.is_zero()` | |
| text out | `${a}`, `a.to_string()`, `a.to_str_radix(radix)` (2..=36, lower-case); `${a:x}`, `${a:#X}`, `${a:b}`, `${a:o}`, `${a:+}`, `${a:>40}`, `${a:020}` as for the integers | a radix outside 2..=36 traps |
| text in | `s.parse(BigNat)`, `BigNat.from_str_radix(s, radix)`: an optional `+`, then digits below the radix | `ParseIntError`: `Empty`, `InvalidDigit`, `InvalidRadix` |
| integers out | `a.try_into(u8)`, `u8.try_from(a)`, for the ten integer types | `.Err(TryFromIntError.OutOfRange)` |

A `BigNat` owns its digits. `b := a` moves it, and `a.clone()` copies it: it is not `Copy`. It is `Eq`, `Ord`,
`Hash` (a `HashMap` key), `Display`, `Debug` (the decimal digits), `Default`, `One`, `Send` and `Sync`. The
operators take their operands by value, as every operator trait does, so `(a + b) == c` uses up `a` and `b`.
To keep the operands, call the named methods, which borrow (`a.add(&b)`), or clone (`a.clone() + b.clone()`).

The algorithms are schoolbook: multiplication and Knuth's division are O(n·m) in the number of 32-bit
limbs, and conversion to and from text is quadratic in the number of digits. `scripts/big-nat-oracle.py`
checks the arithmetic against CPython's `int` on every CI run. It is not proved.
