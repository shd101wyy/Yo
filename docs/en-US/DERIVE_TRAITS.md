# Derive Traits

`derive` is a compile-time builtin that automatically generates trait implementations for struct and enum types. It works similarly to Rust's `#[derive(...)]` attribute but uses function call syntax.

`derive` generates the impls of seven traits itself: `Copy`, `Clone`, `Eq`, `Hash`, `Ord`, `Default` (in the prelude) and `Debug` (`std/fmt`). The list is closed: for any other trait, write the `impl` ([below](#traits-you-write-the-impl-for)), including `Error` (`std/error`) and `ToJson` / `FromJson` (`std/encoding/json`).

`derive` identifies the trait by what its argument names, not by how it is spelled: `MyClone :: Clone; derive(P, MyClone);` derives `Clone`, and a trait of your own that happens to be named `Debug` is not std's `Debug` (`derive` rejects it and says to write the `impl`).

## Basic Usage

```yo
{ assert } :: import("std/assert");
{ Debug } :: import("std/fmt"); // `Debug` is std/fmt's trait
Point :: struct(x : i32, y : i32);
derive(Point, Eq(Point), Hash, Clone, Ord(Point), Debug, Default);

main :: (fn() -> unit)({
  p1 := Point(i32(1), i32(2));
  p2 := Point(i32(1), i32(2));
  assert(p1 == p2, "points should be equal");
});
export(main);
```

`derive` accepts a type as the first argument followed by one or more trait expressions. Parameterized traits like `Eq` and `Ord` require explicit type arguments (e.g., `Eq(Point)`). Parameterless traits like `Hash`, `Clone`, and `Debug` can be passed as bare names. The traits are derived from left to right, so a trait that requires another comes after it: `Eq` before `Ord`.

## Standard Derivable Traits

### Copy

Makes a value copied where it would otherwise be moved: a binding, an argument or a return leaves the source usable. The copy is the value's bytes, so every field must be `Copy`, and a type that implements `Drop` cannot be. `Copy` requires `Clone`: derive both.

```yo
Id :: struct(value : u32);
derive(Id, Copy, Clone);

a := Id(value : u32(7));
b := a; // a copy: `a` stays usable
assert(a.value == b.value, "two values");
```

### Eq

Generates structural equality comparison. Two values are equal if all their fields are equal. Requires explicit type argument: `Eq(Type)`.

```yo
Color :: struct(r : u8, g : u8, b : u8);
derive(Color, Eq(Color));

// Now you can use == and !=
assert(Color(u8(255), u8(0), u8(0)) == Color(u8(255), u8(0), u8(0)), "same color");
```

For enums, equality checks the variant tag first, then compares fields if the variants match:

```yo
Shape :: enum(Circle(radius : i32), Rect(w : i32, h : i32));
derive(Shape, Eq(Shape));

assert(Shape.Circle(i32(5)) == .Circle(i32(5)), "same circle");
```

### Hash

Generates `hash(self, &mut hasher)` — the Rust-style `Hash` method that feeds a value's identity into any `Hasher`. A struct feeds every field in declaration order; an enum feeds its variant index (as `u64`) and then that variant's fields. The algorithm is the hasher's business: `HashMap`/`HashSet` drive SipHash-1-3 (`std/hash`'s `DefaultHasher`), and `hash_one(&value)` hashes a single value with it.

```yo
{ hash_one, DefaultHasher } :: import("std/hash");
derive(Point, Hash);
// Point now implements the Hash trait
h := hash_one(Point(i32(1), i32(2))); // one value → u64
mut(hasher) := DefaultHasher.new(); // or stream several values into one hasher
Point(i32(1), i32(2)).hash(&mut hasher);
Point(i32(3), i32(4)).hash(&mut hasher);
combined := hasher.finish();
```

Equal values (by the derived `Eq`) feed identical bytes, so they hash alike under every hasher. Field types must implement `Hash`; floats deliberately do not. A field without `Hash` is reported where the value is first hashed, not at the `derive` line. A `Box(T)`, `Rc(T)` or `Arc(T)` field counts as its payload: each handle implements `Eq`, `Ord` and `Hash` when `T` does, and `Debug` renders it by what it holds ([TRAITS.md](./TRAITS.md#dereference)).

### Clone

Generates a clone method that creates a deep copy by cloning each field.

```yo
derive(Point, Clone);

p := Point(i32(1), i32(2));
p2 := p.clone();
```

### Ord

Generates lexicographic ordering by comparing fields left-to-right. Requires explicit type argument: `Ord(Type)`. For enums, variants are ordered by their discriminant, then by field values. `Ord` requires `Eq`.

```yo
derive(Point, Eq(Point), Ord(Point));

p1 := Point(i32(1), i32(2));
p2 := Point(i32(1), i32(3));
assert(p1 < p2, "p1 < p2");
```

### Default

Generates a value with every field set to its own type's default. **Structs only** — an enum has no canonical default variant, so write that impl by hand.

```yo
Config :: struct(retries : i32, verbose : bool, name : String);
derive(Config, Default);

d := (Config <: Default).default();
// Config(retries : 0, verbose : false, name : "")
```

Each field type must implement `Default`. Field types that are generic instantiations work too — `ArrayList(i32)`, `Option(T)` and so on — because the derivation reaches each field's type through the struct's own field list rather than by naming it, so nothing needs to be in scope at the impl site.

Pairs with `Option.unwrap_or_default` and `Result.unwrap_or_default`.

### Debug

Generates a structural render: `TypeName(field1, field2, …)` for structs, `TypeName.Variant` or `TypeName.Variant(field1, …)` for enums. The derived `debug_fmt` writes each part into the `Formatter`, each field through its own `Debug`; `debug_string()` returns the text. The type name has no argument list ([below](#generic-types)). A type can have this *developer* render and a *user-facing* `Display` at the same time.

```yo
derive(Point, Debug);

p := Point(i32(1), i32(2));
// p.debug_string() returns "Point(1, 2)"
```

There is no derive for `Display`: a structural render is **not** a user-facing message, so an error type would print `JsonError.UnexpectedEnd` where it wants `unexpected end of input`. Reach for `Debug` when you want the structure, and for a written `Display` ([below](#error)) when you want prose.

## Multiple Traits

One call takes any number of traits:

```yo
derive(Point, Eq(Point), Hash, Clone, Ord(Point), Debug);
```

This is equivalent to calling `derive` separately for each trait, in that order.

## Generic Types

A generic type's `derive` starts with its binders, `generic(...)`, and the bounds each instance has to meet, `where(...)`. The type and the traits follow. An instance has the derived impls when it meets the bounds:

```yo
{ println, Debug } :: import("std/fmt");
Tagged :: (fn(comptime(T) : Type) -> comptime(Type))(struct(value : T, tag : i32));
derive(generic(T : Type), where(T <: (Clone, Eq(T), Debug)), Tagged(T), Clone, Eq(Tagged(T)), Debug);

main :: (fn() -> unit)({
  a := Tagged(i32)(value : i32(6), tag : i32(2));
  println(&(a == a.clone())); // true
  println(&a.debug_string()); // Tagged(6, 2)
});
export(main);
```

## Enum Support

All standard derives work with enums, including enums with fields:

```yo
// Fieldless enum
Direction :: enum(North, South, East, West);
derive(Direction, Eq(Direction), Hash, Clone, Ord(Direction), Debug);

// Enum with fields
Shape :: enum(Circle(radius : i32), Rect(w : i32, h : i32));
derive(Shape, Eq(Shape), Clone, Debug);
```

Equality and ordering look at the variant first and then at the fields.

## Requirements

Each field type in the struct or enum must already implement the trait being derived. For example, to `derive(Point, Eq(Point))`, the types `i32` (used for `x` and `y`) must implement `Eq`. The integers and `bool` implement all seven derivable traits, `f32` and `f64` all but `Hash`, and `String` all but `Copy`.

The std types that can sit in a field implement these of the five derivable traits that need a field type (`Eq`, `Ord`, `Hash`, `Default`, `Debug`), each when its element, key and value types do:

| Field type | `Eq` | `Ord` | `Hash` | `Default` | `Debug` |
| --- | --- | --- | --- | --- | --- |
| `bool` | yes | yes | yes | yes | yes |
| a tuple of 2, 3 or 4 elements | yes | yes | yes | yes | yes |
| `Option(T)`, `Array(T, N)`, `ArrayList(T)`, `BTreeMap(K, V)` | yes | yes | yes | yes | yes |
| `Result(T, E)` | yes | yes | yes | no | yes |
| `&[T]` | yes | no | yes | no | yes |
| `HashMap(K, V)`, `HashSet(T)`, `BTreeSet(T)`, `Deque(T)`, `OrderedMap(K, V)` | yes | no | no | yes | yes |
| `PriorityQueue(T)` | no | no | no | yes | yes |
| `Range(T)`, `RangeInclusive(T)` | yes | no | yes | no | yes |

A tuple is ordered lexicographically, an `ArrayList` and a `BTreeMap` element by element and then by length. Two `HashMap`s, `HashSet`s or `OrderedMap`s are equal when they hold the same entries, whatever order they were filled in. A tuple of five or more elements has `Clone` and `Copy` only: a field of that type blocks `Eq`, `Ord`, `Hash`, `Default` and `Debug`; a struct or a nested tuple takes its place.

The `Debug` text of these types is Rust's: `Some(1)`, `None`, `Ok(1)`, `[1, 2, 3]` for a list, array or slice, `(1, 2)` for a tuple, `{a: 1, b: 2}` for a map, `{a, b}` for a set and `1..3` for a range. A `PriorityQueue` prints its elements in heap order, which is not sorted.

## Where a derive stands

A `derive` stands in the module that declares the type. In any other module it is E0643, the rule for every impl ([TRAITS.md](./TRAITS.md#coherence-one-impl-per-type-and-trait)). When the type has a `_`-private field and the `derive` stands in another directory, the error is E0405 and names the field, because a derived impl reads every field.

```yo ignore
// lib/counter.yo declares `Counter :: struct(name : i32, _count : i32);`
{ Counter } :: import("./lib/counter.yo");
derive(Counter, Clone); // error[E0405]: derive: field "_count" of Counter is private to its declaring module, ...
```

Write the `derive` beside the type instead.

## Recursive types

A type can derive through a field that names the type itself, such as `ArrayList(Self)` or `Rc(Self)`. The derived method reaches the inner values through the container's own impl: `Node`'s derived `==` below compares `children` with `ArrayList(Node)`'s `==`, which calls `Node`'s `==` again.

```yo
{ ArrayList } :: import("std/collections/array-list");
{ println } :: import("std/fmt");

Node :: enum(Leaf, Branch(children : ArrayList(Self)));
derive(Node, Eq(Node));

main :: (fn() -> unit)({
  mut(xs) := ArrayList(Node).new();
  xs.push(Node.Leaf);
  mut(ys) := ArrayList(Node).new();
  ys.push(Node.Leaf);
  a := Node.Branch(xs);
  println(a == Node.Branch(ys)); // true
  println(a == Node.Branch(ArrayList(Node).new())); // false
});
export(main);
```

The requirement above applies to the container as well: `ArrayList` implements `Eq`, `Ord`, `Hash`, `Clone`, `Display` and `Debug`, so each of them derives for `Node`. A container that lacks a trait blocks it for the types that hold one: `HashSet` has no `Ord`, so a type with a `HashSet` field cannot derive `Ord`.

`Clone` can be derived on this shape too: `derive(Node, Clone)` gives the clone its own `children` list. Without it a `Node` can only be moved.

## Traits you write the `impl` for

`derive` with any trait outside the seven is error E0635, which says to write the `impl`. The `impl` goes beside the type, and its body is the code that runs.

When the body is the same step for every field, such as summing or visiting each one, write it once as a bounded generic helper and give each type a one-line `impl` whose body is `Type.fold_fields(self, init, helper)`: the form calls the helper once per field, so the `impl` follows the type as fields are added. Two values read together (the shape of `Eq` and `Ord`) are `Type.fold_fields2(lhs, rhs, init, helper, mismatch)`, a value made field by field from a value (`Clone`) is `Type.map_fields(self, ctx, helper)`, and one made from its type (`Default`) is `Type.build(Self, ctx, helper)`, or `Type.try_build` when a field can fail. See [Shape Forms](./TYPE_REFLECTION.md#shape-forms).

### Error

An error enum writes its `Display` impl, one message per variant, and `Error()` (`Error` requires `Self <: Display`).

```yo
{ String } :: import("std/string");
{ Display } :: import("std/fmt");
{ Error } :: import("std/error");

JsonError :: enum(UnexpectedChar(pos : usize), UnexpectedEnd, Other(msg : String));
impl(
  JsonError,
  Display(
    fmt : (
      (self, f) -> f.write(
        &match(
          self,
          .UnexpectedChar(pos) => `unexpected character at position ${pos}`,
          .UnexpectedEnd => `unexpected end of input`,
          .Other(msg) => `JSON error: ${msg}`
        )
      )
    )
  ),
  Error()
);
```

Each arm binds its variant's payload positionally, so `${pos}` is the variant's own field. The `match` keeps the messages in step with the enum: a new variant is a non-exhaustive match (E0607), and a new payload field makes the arm's pattern the wrong shape (E0626).

### ToJson / FromJson

`std/encoding/json` defines both traits: `to_json` builds a `JsonValue`, `from_json` decodes one into `Result(Self, JsonError)`. A struct writes them field by field, through each field type's own impl:

```yo
{ String } :: import("std/string");
{ println } :: import("std/fmt");
{ ToJson, FromJson, JsonValue, JsonError, encode, decode } :: import("std/encoding/json");

User :: struct(name : String, age : i32);
impl(
  User,
  ToJson(
    to_json : (
      self -> {
        mut(obj) := JsonValue.object();
        obj.insert(String.from("name"), self.name.to_json());
        obj.insert(String.from("age"), self.age.to_json());
        obj
      }
    )
  ),
  FromJson(
    from_json : (
      v -> {
        name := match(v.get("name"), .Some(j) => try(String.from_json(&j)), .None => return(.Err(.Other(`missing field name`))));
        age := match(v.get("age"), .Some(j) => try(i32.from_json(&j)), .None => return(.Err(.Other(`missing field age`))));
        .Ok(User(name : name, age : age))
      }
    )
  )
);

main :: (fn() -> unit)({
  s := encode(&User(name : String.from("Ada"), age : i32(36)));
  println(&s); // {"name":"Ada","age":36}
  match(decode(User, &s.as_str()), .Ok(u) => println(&u.name), .Err(e) => println(&e));
});
export(main);
```

`encode` and `decode` go through these impls, and so does a container of the type (`ArrayList(User)`, `Option(User)`).

## Type Reflection

A comptime function can read a type's fields and variants with `Type.get_info(T)` to compute a value or a type from its shape: a field count, a layout check, a type constructor. See [TYPE_REFLECTION.md](./TYPE_REFLECTION.md).
