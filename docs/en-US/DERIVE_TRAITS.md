# Derive Traits

`derive` is a compile-time builtin that automatically generates trait implementations for struct and enum types. It works similarly to Rust's `#[derive(...)]` attribute but uses function call syntax.

`derive` generates the impls of seven traits itself: `Copy`, `Clone`, `Eq`, `Hash`, `Ord`, `Default` (`std/prelude`) and `Debug` (`std/fmt`). The list is closed; for any other trait, write the `impl`. `Error` (`std/error`) and `ToJson` / `FromJson` (`std/encoding/json`) are still derived by rules that `std` registers with `derive_rule` (below); they become written impls in a later release.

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

`derive` accepts a type as the first argument followed by one or more trait expressions. Parameterized traits like `Eq` and `Ord` require explicit type arguments (e.g., `Eq(Point)`). Parameterless traits like `Hash`, `Clone`, and `Debug` can be passed as bare names.

## Standard Derivable Traits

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

assert(.Circle(i32(5)) == .Circle(i32(5)), "same circle");
```

### Hash

Generates `hash(self, hasher)` — the Rust-style `Hash` method that feeds a value's identity into any `Hasher`. A struct feeds every field in declaration order; an enum feeds its variant index (as `u64`) and then that variant's fields. The algorithm is the hasher's business: `HashMap`/`HashSet` drive SipHash-1-3 (`std/hash`'s `DefaultHasher`), and `hash_one(value)` hashes a single value with it.

```yo
{ hash_one, DefaultHasher } :: import("std/hash");
derive(Point, Hash);
// Point now implements the Hash trait
h := hash_one(Point(i32(1), i32(2))); // one value → u64
hasher := DefaultHasher.new(); // or stream several values into one hasher
Point(i32(1), i32(2)).hash(hasher);
Point(i32(3), i32(4)).hash(hasher);
combined := hasher.finish();
```

Equal values (by the derived `Eq`) feed identical bytes, so they hash alike under every hasher. Field types must implement `Hash`; floats deliberately do not. A `Box(T)`, `Rc(T)` or `Arc(T)` field counts as its payload: each handle implements `Eq`, `Ord` and `Hash` when `T` does, and `Debug` renders it by what it holds ([TRAITS.md](./TRAITS.md#dereference)).

### Clone

Generates a clone method that creates a deep copy by cloning each field.

```yo
derive(Point, Clone);

p := Point(i32(1), i32(2));
p2 := p.clone();
```

### Ord

Generates lexicographic ordering by comparing fields left-to-right. Requires explicit type argument: `Ord(Type)`. For enums, variants are ordered by their discriminant, then by field values.

```yo
derive(Point, Ord(Point));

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

Generates a structural render: `TypeName(field1, field2, …)` for structs, `TypeName.Variant` or `TypeName.Variant(field1, …)` for enums. The derived `debug_fmt` writes each part into the `Formatter`, each field through its own `Debug`; `debug_string()` returns the text. A type can have this *developer* render and a *user-facing* `Display` at the same time.

```yo
derive(Point, Debug);

p := Point(i32(1), i32(2));
// p.debug_string() returns "Point(1, 2)"
```

There is no derive for `Display`: a structural render is **not** a user-facing message, so an error type would print `JsonError.UnexpectedEnd` where it wants `unexpected end of input`. Reach for `Debug` when you want the structure, and for `Error` (below) or a hand-written `Display` when you want prose.

### Error

Generates `Display` **and** `Error` from one message per variant — `thiserror`'s `#[error("…")]`, in the syntax Yo already has. **Enums only**: a struct error has exactly one message, so write that `Display` impl by hand.

```yo
JsonError :: enum(
  UnexpectedChar(ch : u8, pos : usize),
  UnexpectedEnd,
  Other(msg : String)
);
derive(
  JsonError,
  Error(
    .UnexpectedChar => `unexpected character at position ${pos}`,
    .UnexpectedEnd => `unexpected end of input`,
    .Other => `JSON error: ${msg}`
  )
);
```

The message is **ordinary Yo**, spliced into the match arm that binds the payload, so `${pos}` is the variant's own field rather than a positional `{0}`. A typo in a field name is an ordinary unresolved-name error.

Two things to know:

- **Messages go in declaration order**, and each is checked against the variant it lands on — so adding, removing, renaming or reordering a variant is a compile error, not a silently swapped message.
- It emits both traits because `Error` requires `Self <: Display`. So one `derive` stands in for a `Display` impl plus a separate `impl(T, Error());` line.

### ToJson / FromJson

Registered by `std/encoding/json`. `derive(T, ToJson)` generates a `JsonValue` encoder from the type's fields; `derive(T, FromJson)` generates the decoder. See `docs/en-US/JSON.md` for the field-name and `Option` conventions.

## Multiple Traits

You can derive multiple traits in a single call using variadic comptime parameters:

```yo
derive(Point, Eq(Point), Hash, Clone, Ord(Point), Debug);
```

This is equivalent to calling `derive` separately for each trait.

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

For fieldless enums, equality and ordering are based on the variant discriminant. For enums with fields, the variant is checked first, then fields are compared.

## Requirements

Each field type in the struct or enum must already implement the trait being derived. For example, to `derive(Point, Eq(Point))`, the types `i32` (used for `x` and `y`) must implement `Eq`. Built-in types (`i32`, `u8`, `bool`, `str`, `String`, etc.) implement all standard traits.

## Private fields

A derived impl reads every field, and a derived `Clone` builds the value from them. So a type with a `_`-private field can be derived only in the module that declares it, or in a sibling module in the same directory. Anywhere else, `derive` is `E0405` at the `derive`, naming the field:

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

The requirement above applies to the container as well. `ArrayList` implements `Eq`, `Clone` and `Display` but not `Hash`, `Ord` or `Debug`, so those three cannot be derived for `Node`: `Ord` and `Debug` fail at the `derive` line, while `Hash` is accepted there and fails at the first `hash` call (`No method "hash" on ArrayList(Self)`).

`Clone` can be derived on this shape too: `derive(Node, Clone)` gives the clone its own `children` list, while a plain copy of a `Node` shares the list by handle.

## `derive_rule` — User-Registrable Derive Rules

`derive_rule` lets trait authors register how their traits should be derived. Once registered, `derive(Type, MyTrait(Type))` works exactly like the standard traits.

### Defining a Derive Rule

A derive rule is a comptime function with signature:

```yo
fn(comptime(T) : Type, comptime(ctx) : DeriveContext, comptime(trait_params) : ComptimeList(Expr)) -> comptime(Expr)
```

- `T` — the target type being derived for
- `ctx` — a `DeriveContext` struct with `target` (Expr), `forall_params`, `where_clause`
- `trait_params` — trait constructor arguments as a list of Exprs

The function returns an `Expr` (via `quote` or `.to_expr()`) representing the `impl` block to generate.

### Example: Struct Equality

```yo
// Define a custom equality trait
MyEq :: (fn(comptime(Rhs) : Type) -> comptime(Trait))(
  trait(
    my_eq : (fn(self : Self, other : Rhs) -> bool)
  )
);

// Provide base impls
impl(i32, MyEq(i32)(my_eq : ((self, other) -> (self == other))));
impl(bool, MyEq(bool)(my_eq : ((self, other) -> (self == other))));

// Register derive rule for MyEq
my_derive_eq :: (fn(comptime(T) : Type, comptime(ctx) : DeriveContext, comptime(trait_params) : ComptimeList(Expr)) -> comptime(Expr))({
  info :: Type.get_info(T);
  eq_body :: cond(
    info.is_struct() => cond(
      (Type.get_struct_fields(T).len() == usize(0)) => quote(true),
      true => Type.join_fields(
        T,
        (fn(comptime(field) : FieldInfo) -> comptime(Expr))(
          quote(self.(unquote(field.name.to_expr())).my_eq(other.(unquote(field.name.to_expr()))))
        ),
        quote(&&)
      )
    ),
    true => quote(false)
  );
  ctx.make_impl(
    quote(
      MyEq(unquote_splicing(trait_params))(
        my_eq : ((self, other) -> unquote(eq_body))
      )
    )
  )
});

derive_rule(MyEq, my_derive_eq);

// Now derive works for any struct
Point :: struct(x : i32, y : i32);
derive(Point, MyEq(Point));
// p1.my_eq(p2) works!
```

### DeriveContext

`DeriveContext` (defined in `std/prelude.yo`) provides:

- `target : Expr` — the raw target type expression for splicing
- `forall_params : Option(Expr)` — optional generic clause from the derive call
- `where_clause : Option(Expr)` — optional where clause
- `make_impl(trait_body : Expr) -> Expr` — constructs the complete `impl(...)` expression with proper generic/where wrapping

### Enum Derive Rules

For fieldless enums, use `Type.map_variants` to generate match branches:

```yo
info.is_enum() => {
  match_branches :: Type.map_variants(
    T,
    (fn(comptime(variant) : VariantInfo) -> comptime(Expr))(
      quote(
        .(unquote(variant.name.to_expr())) => match(
          other,
          .(unquote(variant.name.to_expr())) => true,
          _ => false
        )
      )
    )
  );
  quote(match(self, unquote_splicing(match_branches)))
}
```

### Generic Derive with generic/where

Derive rules work with generic types using `generic` and `where`:

```yo
Pair :: (fn(comptime(A) : Type, comptime(B) : Type) -> comptime(Type))(
  struct(first : A, second : B)
);

derive(generic(T1, T2), Pair(T1, T2), where(T1 <: MyEq(T1), T2 <: MyEq(T2)), MyEq(Pair(T1, T2)));
```

The `DeriveContext.make_impl` method automatically includes the generic/where clauses in the generated impl.

### Lookup Order

When `derive(Type, Trait)` is called:

1. **One of the seven builtin traits**, identified by what `Trait` names: the compiler generates the impl
2. **A registered derive rule** (via `derive_rule`), by the trait's spelled name
3. **Error** — if neither matches

### Rules in std

`Error` is derived by `std/error.yo`'s rule, the only one that emits two trait bodies from one call (`Error` requires `Self <: Display`, so it builds the `impl(T, Display(…), Error())` expression itself rather than going through `DeriveContext.make_impl`). `ToJson` and `FromJson` are derived by `std/encoding/json.yo`'s rules. These rules build their impls as strings with `comptime_str` and `.to_expr()`.

`std` also still carries rules for the seven builtin traits (`std/prelude.yo`, `std/fmt/display.yo`), because the previous release, which builds the compiler, derives through them. The compiler ignores them unless `YO_DERIVE_RULES=1` is set, which compares the two. They are deleted when the next release no longer needs them.

## Type Reflection

Derive rules can inspect types at compile time using `Type.get_info(T)` and the `__yo_type_*` builtins. See [TYPE_REFLECTION.md](./TYPE_REFLECTION.md) for the full documentation.
