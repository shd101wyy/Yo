# Type Reflection

`Type.get_info(T)` describes the type `T` to code that runs at compile time: a struct's fields, an enum's variants, a function's parameters. Use it to compute a value or a type from a type's shape. To write one body of a trait for every struct or enum, use the [shape forms](#shape-forms) at the end of this page.

## Basic Usage

```yo
info :: Type.get_info(i32);
comptime_assert(info.is_primitive(), "i32 is primitive");
comptime_assert(info.is_integer(), "i32 is an integer");

Point :: struct(x : i32, y : i32);
info2 :: Type.get_info(Point);
comptime_assert(info2.is_struct(), "Point is a struct");
```

`Type.get_info(T)` returns a `comptime(TypeInfo)` value. All operations are compile-time only — there is no runtime cost.

## TypeInfo Enum

`TypeInfo` is a compile-time enum with both fieldless and compound variants:

```yo
TypeInfo :: enum(
  // === Primitives (fieldless) ===
  Unit,
  Bool,
  Usize,
  Isize,
  U8,
  I8,
  U16,
  I16,
  U32,
  I32,
  U64,
  I64,
  F32,
  F64,
  // === C-compatible primitives (fieldless) ===
  Char,
  Short,
  UShort,
  Int,
  UInt,
  Long,
  ULong,
  LongLong,
  ULongLong,
  LongDouble,
  Void,
  Str,
  // === Compound types (with metadata) ===
  Array(element : Type, length : comptime_int),
  Tuple(fields : ComptimeList(TypeFieldInfo)),
  Struct(fields : ComptimeList(TypeFieldInfo), kind : StructKind),
  Enum(variants : ComptimeList(VariantInfo)),
  Union(fields : ComptimeList(TypeFieldInfo)),
  Function(info : FunctionInfo),
  Ptr(pointee : Type),
  Dyn(required_traits : ComptimeList(TraitInfo), negative_traits : ComptimeList(TraitInfo)),
  // === Meta types ===
  Trait(fields : ComptimeList(TraitFieldInfo), kind : TraitKind),
  Type(level : comptime_int),
  Some(
    name : comptime_str,
    required_traits : ComptimeList(TraitInfo),
    negative_traits : ComptimeList(TraitInfo),
    resolved_type : Type
  ),
  // === Comptime only ===
  ComptimeInt,
  ComptimeFloat,
  ComptimeStr,
  ComptimeList(element : Type),
  // === Type application (fieldless) ===
  TypeApplication,
  // === References ===
  // `&T` (`mutable = false`) or `&mut T`, with its origin (a value of the
  // `Origin` kind): the info of a reference type such as a struct field's
  // `&i32`. A function parameter's `ParamInfo.param_type` reports the pointee.
  // `origin` carries the origin value as a `Type`.
  Reference(pointee : Type, mutable : bool, origin : Type),
  // The `Origin` kind: the type of an origin value.
  Origin
);
```

## Guard Methods

`TypeInfo` provides guard methods for type classification:

```yo ignore
info :: Type.get_info(i32);

// Structural guards
info.is_struct()     // matches .Struct(_, _)
info.is_enum()       // matches .Enum(_)
info.is_union()      // matches .Union(_)
info.is_tuple()      // matches .Tuple(_)
info.is_array()      // matches .Array(_, _)
info.is_str()        // matches .Str
info.is_function()   // matches .Function(_)
info.is_pointer()    // matches .Ptr(_)
info.is_trait()      // matches .Trait(_, _)
info.is_void()       // matches .Void

// Numeric guards
info.is_primitive()  // Bool, the integers and floats, the C types, Str (not Unit, not Void)
info.is_integer()    // Usize, Isize, U8..I64, Char, Short..ULongLong
info.is_float()      // F32, F64, LongDouble
info.is_numeric()    // the integers and floats, ComptimeInt and ComptimeFloat
info.is_comptime()   // ComptimeInt, ComptimeFloat, ComptimeStr, ComptimeList
```

## Extracting Compound Data

Use `match` to extract metadata from compound variants:

### Array

```yo
Arr3 :: [i32 ; 3];
info :: Type.get_info(Arr3);

elem :: match(info, .Array(e, _) => e, _ => unit);
comptime_assert(Type.eq(elem, i32), "element is i32");

len :: match(info, .Array(_, l) => l, _ => 0);
comptime_assert(len == 3, "length is 3");
```

### Struct

```yo
Point :: struct(x : i32, y : i32);
info :: Type.get_info(Point);

field_count :: match(info, .Struct(f, _) => f.len(), _ => usize(0));
comptime_assert(field_count == usize(2), "Point has 2 fields");

is_struct_kind :: match(
  info,
  .Struct(_, k) => match(k, .Struct => true, _ => false),
  _ => false
);
comptime_assert(is_struct_kind, "Point is a regular struct");
```

### Enum

```yo
Color :: enum(Red, Green, Blue);
info :: Type.get_info(Color);

variant_count :: match(info, .Enum(v) => v.len(), _ => usize(0));
comptime_assert(variant_count == usize(3), "Color has 3 variants");
```

### Function

```yo
FnType :: (fn(x : i32, y : i32) -> bool);
info :: Type.get_info(FnType);

param_count :: match(info, .Function(fi) => fi.params.len(), _ => usize(0));
comptime_assert(param_count == usize(2), "2 parameters");

ret_is_bool :: match(
  info,
  .Function(fi) => Type.eq(fi.return_type, bool),
  _ => false
);
comptime_assert(ret_is_bool, "returns bool");
```

### Pointer

```yo
PtrI32 :: *i32;
info :: Type.get_info(PtrI32);

pointee :: match(info, .Ptr(p) => p, _ => unit);
comptime_assert(Type.eq(pointee, i32), "pointee is i32");
```

## Metadata Structs

### TypeFieldInfo

A field of a struct, a union, a tuple or an enum variant:

```yo
TypeFieldInfo :: struct(
  name : comptime_str,
  field_type : Type
);
```

### VariantInfo

Represents an enum variant:

```yo
VariantInfo :: struct(
  name : comptime_str,
  fields : ComptimeList(TypeFieldInfo),
  _enum_type : Type, // internal
  _variant_index : usize // internal
);
```

The `fields` list contains `TypeFieldInfo` entries for each variant field. Use `v.fields.len()` to get the field count.

### StructKind

Discriminates struct flavors:

```yo
StructKind :: enum(Struct, Object, AtomicObject, NewType);
```

- `Struct` — regular value-type struct
- `Object` — a non-atomically counted cell (the cell behind `Rc`)
- `AtomicObject` — an atomically counted cell (the cell behind `Arc`)
- `NewType` — single-field wrapper type (`newtype(...)`)

`Rc(T)` and `Arc(T)` reflect as their declared shape: a `NewType` with one field, an implementation field that holds the counted cell. The cell's own `Type.get_info` is an `Object` (for `Rc`) or an `AtomicObject` (for `Arc`) whose one field has the payload type `T`. Match on the kinds, not on the implementation field's name, which is private to the prelude and may change.

### FunctionInfo

Rich function type metadata:

```yo
FunctionInfo :: struct(
  params : ComptimeList(ParamInfo),
  return_type : Type,
  forall_params : ComptimeList(ForallParamInfo),
  implicit_params : ComptimeList(ImplicitParamInfo),
  is_closure : bool
);
```

### ParamInfo

Function parameter metadata:

```yo
ParamInfo :: struct(
  name : comptime_str,
  param_type : Type,
  is_comptime : bool,
  is_variadic : bool
);
```

### ForallParamInfo

Forall type parameter:

```yo
ForallParamInfo :: struct(
  name : comptime_str,
  param_type : Type
);
```

### ImplicitParamInfo

An implicit parameter. A function whose parameters are all written in its signature has none:

```yo
ImplicitParamInfo :: struct(
  name : comptime_str,
  param_type : Type
);
```

### TraitInfo

Lightweight trait reference:

```yo
TraitInfo :: struct(
  trait_type : Type
);
```

### TraitFieldInfo

Trait field metadata:

```yo
TraitFieldInfo :: struct(
  name : comptime_str,
  field_type : Type,
  is_associated_type : bool
);
```

### TraitKind

Discriminates trait flavors:

```yo
TraitKind :: enum(
  Future(child : Type),
  Fn(call : FunctionInfo),
  Normal
);
```

## Match Dispatch

Use `match` on `TypeInfo` for compile-time type dispatch:

```yo
describe :: (fn(comptime(T) : Type) -> comptime(comptime_str))(
  match(
    Type.get_info(T),
    .I32 => "32-bit signed integer",
    .Struct(..) => "struct type",
    .Enum(_) => "enum type",
    .Array(..) => "array type",
    .Function(_) => "function type",
    _ => "other type"
  )
);

comptime_assert(describe(i32) == "32-bit signed integer", "i32 description");
comptime_assert(describe(Point) == "struct type", "Point description");
```

## Type Methods

The `Type` type provides static methods for compile-time type analysis:

| Method                            | Description                                              |
| --------------------------------- | -------------------------------------------------------- |
| `Type.get_info(T)`                | Returns `TypeInfo` enum for type `T`                     |
| `Type.get_struct_fields(T)`       | Returns `ComptimeList(TypeFieldInfo)` for struct `T`; any other type is a compile error |
| `Type.get_enum_variants(T)`       | Returns `ComptimeList(VariantInfo)` for enum `T`; any other type is a compile error |
| `Type.to_comptime_string(T)`      | Returns the type's name as a `comptime_str`, for a message |
| `Type.eq(A, B)`                   | Exact type equality (nominal — same definition required) |
| `Type.neq(A, B)`                  | Type inequality (negation of `Type.eq`)                  |
| `Type.is_compatible_with(A, B)`   | Loose type compatibility (allows coercion)               |
| `Type.impls(T, Tr)`               | Checks if type `T` implements trait `Tr` (any trait, applied ones such as `Eq(i32)` too) |
| `Type.contains_rc_type(T)`        | Checks if type contains reference-counted fields         |

### Walking the Fields

A `ComptimeList` has `len()`, and `list(i)` is its element `i`. A compile-time loop walks it:

```yo
// How many fields of the struct `T` have the type `F`
count_of :: (fn(comptime(T) : Type, comptime(F) : Type) -> comptime(usize))({
  fields :: Type.get_struct_fields(T);
  mut(n) :: usize(0);
  mut(i) :: usize(0);
  while(comptime(i < fields.len()), i = (i + usize(1)), {
    if(Type.eq(fields(i).field_type, F), {
      n = (n + usize(1));
    });
  });
  n
});

Pixel :: struct(r : u8, g : u8, b : u8, depth : f32);
comptime_assert(count_of(Pixel, u8) == usize(3), "r, g and b");
comptime_assert(Type.get_struct_fields(Pixel)(usize(3)).name == "depth", "the last field");
```

### Type Equality vs Compatibility

```yo
// Type.eq — exact match, nominal typing
comptime_assert(Type.eq(i32, i32), "same type");

A :: struct(x : i32);
B :: struct(x : i32);
comptime_assert(Type.neq(A, B), "different definitions, not equal");

// Type.is_compatible_with — allows coercion
// comptime_int is compatible with i32, but they are not equal
```

`Type.eq` uses exact match with no coercion. `Type.is_compatible_with` allows implicit coercion like `comptime_int` → `i32`.

What counts as the same type:

- A named `struct`, `enum`, `union` or `newtype` is equal only to itself. Two declarations with the same fields are two types, and so are two modules' types that share a name.
- An anonymous record (`struct(x : i32)`) is equal to another anonymous record with the same kind, field labels and field types. It is never equal to a named struct. It is still *compatible* with a named struct that has the same fields, so `(a : A) = .{ x : i32(1) }` works.
- A tuple is equal to a tuple with the same labels and field types. A tuple literal is compatible with a labelled tuple of the same arity.
- `Dyn(A, B)` is equal to `Dyn(B, A)` and not to `Dyn(A)`.

The answers do not depend on which questions were asked earlier in the program.

```yo
comptime_assert(Type.eq(struct(x : i32), struct(x : i32)), "two anonymous records with the same fields");
comptime_assert(Type.neq(struct(x : i32), A), "an anonymous record is not A");
comptime_assert(Type.is_compatible_with(struct(x : i32), A), "but it flows into A");
```

## Shape Forms

Seven builtin forms walk the fields and variants of a value whose type is known where the form is written. They give a trait you write one body for every type: the type's `impl` names a helper function, and the form calls it once per field.

| Form | Value |
| --- | --- |
| `Type.fold_fields(x, init, helper)` | `helper(helper(init, "a", &x.a), "b", &x.b)` over the fields of a struct, in declaration order; for an enum, over the fields of the active variant |
| `Type.variant_index(x)` | the active variant's position in the enum's declaration, a `usize` from 0 |
| `Type.variant_name(x)` | the active variant's name, a `&(str, static)` |
| `Type.fold_fields2(a, b, init, helper, mismatch)` | `helper(helper(init, "a", &a.a, &b.a), "b", &a.b, &b.b)` over two values of one type; for an enum, over the payloads when both are the same variant, and `mismatch` when they are not |
| `Type.map_fields(x, ctx, helper)` | a value of `x`'s type, the same variant for an enum, whose field `a` is `helper(ctx, "a", &x.a)` |
| `Type.build(T, ctx, helper)` | the struct `T` whose field `a` is `helper(ctx, "a")`, the helper's `F` the field's type |
| `Type.try_build(T, ctx, helper)` | `.Ok` of the struct `T` built from the helper's `.Ok` values, or the first `.Err` a helper call returns |

```yo
{ assert } :: import("std/assert");

Total :: trait(total : (fn(self : &Self) -> i32));
impl(i32, Total(total : (fn(self : &Self) -> i32)(self.*)));

// The helper: checked once, at its definition, under its bound.
total_field :: (fn(generic(F : Type), acc : i32, name : &str, f : &F, where(F <: Total)) -> i32)(acc + f.total());

Line :: struct(a : i32, b : i32);
impl(Line, Total(total : (fn(self : &Self) -> i32)(Type.fold_fields(self, i32(0), total_field))));

Shape :: enum(Dot, Seg(a : i32, b : i32));
impl(Shape, Total(total : (fn(self : &Self) -> i32)(Type.fold_fields(self, i32(0), total_field))));

main :: (fn() -> unit)({
  assert(Line(a : i32(1), b : i32(2)).total() == i32(3), "1 + 2");
  s := Shape.Seg(a : i32(4), b : i32(5));
  assert(s.total() == i32(9), "the active variant's fields");
  assert((Type.variant_index(&s) == usize(1)) && (Type.variant_name(&s) == "Seg"), "Seg");
});
export(main);
```

`Line`'s `total` is the code `total_field(total_field(i32(0), "a", &self.a), "b", &self.b)`, and `Shape`'s is a `match` with one arm per variant, where `.Dot` gives `i32(0)`. A field added to either type is folded as well, so the `impl` never falls out of step with the type.

- `x` is lent: `&value`, a field path `&value.part`, or a reference such as `self`. The form only reads it.
- `helper` is a named function of the shape `(fn(generic(F : Type), acc : A, name : &str, field : &F, where(F <: Tr)) -> A)`, where `name` is the field's name. Each call the form writes is an ordinary call, checked where the form is written: a field whose type does not implement the bound is E0602, reported at the form and naming the field, with a note at the helper's bound.
- The type of `x` is a struct or an enum whose fields are known at the form: a concrete type, or a generic type inside its own `impl`, where a field of type `T` is passed under the `impl`'s `where`:

  ```yo ignore
  Wrapper :: (fn(comptime(T) : Type) -> comptime(Type))(struct(value : T));
  impl(generic(T : Type), where(T <: Total), Wrapper(T), Total(total : (fn(self : &Self) -> i32)(Type.fold_fields(self, i32(0), total_field))));
  ```

- On a bare type variable `T` the form is E0634: no bound provides a type's fields. A binder named in `duck(T)` is folded at each instantiation instead.
- A struct with a `_`-private field is folded only in the module that declares it and its same-directory siblings (E0405). A malformed form (an operand that is not lent, a helper that is not a named function, a struct given to `Type.variant_index`) is E0636.

### Pairs, copies and builds

The other four forms are the shapes of `Eq` and `Ord` (two values read together), `Clone` (a value made from a value) and `Default` (a value made from nothing but its type):

```yo
{ assert } :: import("std/assert");
{ String } :: import("std/string");

// `same_field` compares two values of a type parameter through its `Eq`.
same_field :: (fn(generic(F : Type), acc : bool, name : &str, x : &F, y : &F, where(F <: Eq(F))) -> bool)(acc && (x.* == y.*));
clone_field :: (fn(generic(F : Type), ctx : unit, name : &str, field : &F, where(F <: Clone)) -> F)(field.clone());
default_field :: (fn(generic(F : Type), ctx : unit, name : &str, where(F <: Default)) -> F)(F.default());

Point :: struct(x : i32, label : String);
impl(Point, Eq(Point)((==) : (fn(lhs : &Self, rhs : &Self) -> bool)(Type.fold_fields2(lhs, rhs, true, same_field, false))));
impl(Point, Clone(clone : (fn(self : &Self) -> Self)(Type.map_fields(self, (), clone_field))));
impl(Point, Default(default : (fn() -> Self)(Type.build(Self, (), default_field))));

Shape :: enum(Dot, Seg(a : i32, b : i32));
impl(Shape, Eq(Shape)((==) : (fn(lhs : &Self, rhs : &Self) -> bool)(Type.fold_fields2(lhs, rhs, true, same_field, false))));

/// A source a fallible build reads each field from, in order.
Cursor :: struct(items : Array(i32, 2), at : usize);
take_field :: (fn(generic(F : Type), ctx : &mut Cursor, name : &str, where(F <: From(i32))) -> Result(F, String))(
  cond(
    (ctx.at < usize(2)) => {
      v := ctx.items(ctx.at);
      ctx.at = (ctx.at + usize(1));
      .Ok((F <: From(i32)).from(v))
    },
    true => .Err(String.from(name))
  )
);
Pair :: struct(a : i64, b : i64);

main :: (fn() -> unit)({
  p := Point(x : i32(1), label : String.from("p"));
  assert(p.clone() == p, "a clone is equal");
  d := Point.default();
  assert((d.x == i32(0)) && (d.label == ``), "each field's own default");
  assert(Shape.Seg(a : i32(1), b : i32(2)) == Shape.Seg(a : i32(1), b : i32(2)), "one variant: the payloads");
  assert(!(Shape.Dot == Shape.Seg(a : i32(1), b : i32(2))), "two variants: the mismatch value");
  mut(c) := Cursor(items : Array(i32, 2)(7, 8), at : usize(0));
  r := Type.try_build(Pair, &mut c, take_field);
  assert(match(r, .Ok(v) => ((v.a == i64(7)) && (v.b == i64(8))), .Err(_) => false), "both fields read");
  r2 := Type.try_build(Pair, &mut c, take_field);
  assert(match(r2, .Ok(_) => false, .Err(e) => (e == `a`)), "the first failure");
});
export(main);
```

- `Type.fold_fields2` reads two lent values of one type (two types are E0636) and calls its helper with the field's name and the two fields. Its fifth operand, `mismatch`, is the fold's value when the two values are different variants of an enum, and it is evaluated only then: exactly one of `init` and `mismatch` is evaluated. A struct has no variants to differ: its `mismatch` is still checked to be a value of the fold's type, as the branch the fold does not take (it may name a value `init` moves), and no code is emitted for it, so a value it would move stays the caller's. Over an enum, `Ord`'s `cmp` writes it as `cond((Type.variant_index(lhs) < Type.variant_index(rhs)) => Ordering.Less, true => Ordering.Greater)`. Over a struct it passes `Ordering.Equal`: `Type.variant_index` on a struct is E0636.
- `Type.map_fields`, `Type.build` and `Type.try_build` pass `ctx` to every helper call. It is evaluated once, before the first call (also for a type without fields), and it is `unit`, a `Copy` value or a reference, `&c` or `&mut c`: any other value is E0636. A `&mut` reference that a binding or a field holds (a `c : &mut C` parameter) is reborrowed, as passing it to a `&mut` parameter does, so the binding is usable after the form. A `Clone` or `Default` impl passes `()`.
- The helper of `Type.map_fields` is `(fn(generic(F : Type), ctx : C, name : &str, field : &F, where(F <: Tr)) -> F)`. The result has `x`'s type, and for an enum the variant of `x`.
- The helper of `Type.build` is `(fn(generic(F : Type), ctx : C, name : &str, where(F <: Tr)) -> F)`, and each call's `F` is the type of the field it fills. `T` is a struct: an enum is E0636, since it has no one variant to build.
- The helper of `Type.build` and of `Type.try_build` has `F` as its FIRST type binder. `F` appears only in the helper's result, so nothing infers it: the form passes it by position, `helper(generic(<the field's type>), ctx, "a")`. A further binder (the context's type) follows `F` and is inferred. The folds and `Type.map_fields` infer `F` from the field reference they pass, so their helper may order its binders freely (`Hash`'s fold helper is `generic(H : Type, F : Type)`).
- The helper of `Type.try_build` returns `Result(F, E)`, and the form's value is `Result(T, E)`. The fields are built in declaration order, and the first `.Err` is the value: no later helper is called. The form does not return from the enclosing function. Write `try(Type.try_build(...))` for that.
- A shape form has one number of operands for every type, evaluates to a value for every input, and never panics or returns on its own. Every operand is checked whether or not the shape uses it: a helper the shape never calls (a struct without fields) is still resolved, and one that is not a function with the form's number of parameters is E0636.
