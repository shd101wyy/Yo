# 类型反射（Type Reflection）

`Type.get_info(T)` 向在编译期运行的代码描述类型 `T`：结构体的字段、枚举的变体、函数的参数。用它可以根据类型的结构计算出值或类型。如果想让一个 trait 对每个结构体或枚举都只用一个函数体，请使用本页末尾的[形状形式](#形状形式shape-forms)。

## 基本用法

```yo
info :: Type.get_info(i32);
comptime_assert(info.is_primitive(), "i32 is primitive");
comptime_assert(info.is_integer(), "i32 is an integer");

Point :: struct(x : i32, y : i32);
info2 :: Type.get_info(Point);
comptime_assert(info2.is_struct(), "Point is a struct");
```

`Type.get_info(T)` 返回 `comptime(TypeInfo)` 值。所有操作都是编译期的——没有运行时开销。

## TypeInfo 枚举

`TypeInfo` 是一个编译期枚举，包含无字段变体和复合变体：

```yo
TypeInfo :: enum(
  // === 原始类型（无字段）===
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
  // === C 兼容原始类型（无字段）===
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
  // === 复合类型（带元数据）===
  Array(element : Type, length : comptime_int),
  Tuple(fields : ComptimeList(TypeFieldInfo)),
  Struct(fields : ComptimeList(TypeFieldInfo), kind : StructKind),
  Enum(variants : ComptimeList(VariantInfo)),
  Union(fields : ComptimeList(TypeFieldInfo)),
  Function(info : FunctionInfo),
  Ptr(pointee : Type),
  Dyn(required_traits : ComptimeList(TraitInfo), negative_traits : ComptimeList(TraitInfo)),
  // === 元类型 ===
  Trait(fields : ComptimeList(TraitFieldInfo), kind : TraitKind),
  Type(level : comptime_int),
  Some(
    name : comptime_str,
    required_traits : ComptimeList(TraitInfo),
    negative_traits : ComptimeList(TraitInfo),
    resolved_type : Type
  ),
  // === 仅编译期 ===
  ComptimeInt,
  ComptimeFloat,
  ComptimeStr,
  ComptimeList(element : Type),
  // === 类型应用（无字段）===
  TypeApplication,
  // === 引用 ===
  // `&T`（`mutable = false`）或 `&mut T`，带其来源（`Origin` 类型的值）：
  // 引用类型（例如结构体字段的 `&i32`）的信息。函数参数的
  // `ParamInfo.param_type` 报告的是被指向的类型。
  // `origin` 以 `Type` 的形式携带来源值。
  Reference(pointee : Type, mutable : bool, origin : Type),
  // `Origin` 类型：来源值的类型。
  Origin
);
```

## 守卫方法

`TypeInfo` 提供类型分类的守卫方法：

```yo ignore
info :: Type.get_info(i32);

// 结构守卫
info.is_struct()     // 匹配 .Struct(_, _)
info.is_enum()       // 匹配 .Enum(_)
info.is_union()      // 匹配 .Union(_)
info.is_tuple()      // 匹配 .Tuple(_)
info.is_array()      // 匹配 .Array(_, _)
info.is_str()        // 匹配 .Str
info.is_function()   // 匹配 .Function(_)
info.is_pointer()    // 匹配 .Ptr(_)
info.is_trait()      // 匹配 .Trait(_, _)
info.is_void()       // 匹配 .Void

// 数值守卫
info.is_primitive()  // Bool、整数与浮点数、C 类型、Str（不含 Unit 和 Void）
info.is_integer()    // Usize, Isize, U8..I64, Char, Short..ULongLong
info.is_float()      // F32, F64, LongDouble
info.is_numeric()    // 整数与浮点数、ComptimeInt 和 ComptimeFloat
info.is_comptime()   // ComptimeInt, ComptimeFloat, ComptimeStr, ComptimeList
```

## 提取复合数据

使用 `match` 从复合变体中提取元数据：

### 数组

```yo
Arr3 :: [i32 ; 3];
info :: Type.get_info(Arr3);

elem :: match(info, .Array(e, _) => e, _ => unit);
comptime_assert(Type.eq(elem, i32), "element is i32");

len :: match(info, .Array(_, l) => l, _ => 0);
comptime_assert(len == 3, "length is 3");
```

### 结构体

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

### 枚举

```yo
Color :: enum(Red, Green, Blue);
info :: Type.get_info(Color);

variant_count :: match(info, .Enum(v) => v.len(), _ => usize(0));
comptime_assert(variant_count == usize(3), "Color has 3 variants");
```

### 函数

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

### 指针

```yo
PtrI32 :: *i32;
info :: Type.get_info(PtrI32);

pointee :: match(info, .Ptr(p) => p, _ => unit);
comptime_assert(Type.eq(pointee, i32), "pointee is i32");
```

## 元数据结构体

### TypeFieldInfo

结构体、联合体、元组或枚举变体中的字段：

```yo
TypeFieldInfo :: struct(
  name : comptime_str,
  field_type : Type
);
```

### VariantInfo

表示枚举变体：

```yo
VariantInfo :: struct(
  name : comptime_str,
  fields : ComptimeList(TypeFieldInfo),
  _enum_type : Type, // 内部
  _variant_index : usize // 内部
);
```

`fields` 列表包含每个变体字段的 `TypeFieldInfo` 条目。使用 `v.fields.len()` 获取字段数量。

### StructKind

区分结构体类型：

```yo
StructKind :: enum(Struct, Object, AtomicObject, NewType);
```

- `Struct` — 普通值类型结构体
- `Object` — 非原子计数的单元（`Rc` 背后的单元）
- `AtomicObject` — 原子计数的单元（`Arc` 背后的单元）
- `NewType` — 单字段包装类型（`newtype(...)`）

`Rc(T)` 与 `Arc(T)` 按其声明的形态反射：一个只有一个字段的 `NewType`，该字段是保存计数单元的实现字段。单元本身的 `Type.get_info` 是 `Object`（`Rc`）或 `AtomicObject`（`Arc`），其唯一字段的类型为载荷类型 `T`。请匹配种类，而不要依赖实现字段的名字：它是 prelude 私有的，可能改变。

### FunctionInfo

函数类型的完整元数据：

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

函数参数元数据：

```yo
ParamInfo :: struct(
  name : comptime_str,
  param_type : Type,
  is_comptime : bool,
  is_variadic : bool
);
```

### ForallParamInfo

Forall 类型参数：

```yo
ForallParamInfo :: struct(
  name : comptime_str,
  param_type : Type
);
```

### ImplicitParamInfo

隐式参数。参数全部写在签名里的函数没有隐式参数：

```yo
ImplicitParamInfo :: struct(
  name : comptime_str,
  param_type : Type
);
```

### TraitInfo

轻量级 trait 引用：

```yo
TraitInfo :: struct(
  trait_type : Type
);
```

### TraitFieldInfo

trait 字段元数据：

```yo
TraitFieldInfo :: struct(
  name : comptime_str,
  field_type : Type,
  is_associated_type : bool
);
```

### TraitKind

区分 trait 类型：

```yo
TraitKind :: enum(
  Future(child : Type),
  Fn(call : FunctionInfo),
  Normal
);
```

## 用 `match` 分派

使用 `match` 对 `TypeInfo` 进行编译期类型分派：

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

## Type 方法

`Type` 类型提供用于编译期类型分析的静态方法：

| 方法                              | 描述                                            |
| --------------------------------- | ----------------------------------------------- |
| `Type.get_info(T)`                | 返回类型 `T` 的 `TypeInfo` 枚举                 |
| `Type.get_struct_fields(T)`       | 返回结构体 `T` 的 `ComptimeList(TypeFieldInfo)`；其他类型是编译错误 |
| `Type.get_enum_variants(T)`       | 返回枚举 `T` 的 `ComptimeList(VariantInfo)`；其他类型是编译错误 |
| `Type.to_comptime_string(T)`      | 以 `comptime_str` 返回类型的名字，用于消息 |
| `Type.eq(A, B)`                   | 精确类型相等（名义类型——需要相同的定义）        |
| `Type.neq(A, B)`                  | 类型不等（`Type.eq` 的取反）                    |
| `Type.is_compatible_with(A, B)`   | 宽松类型兼容性（允许隐式转换）                  |
| `Type.impls(T, Tr)`               | 检查类型 `T` 是否实现了 trait `Tr`（任意 trait，`Eq(i32)` 等带参数的 trait 也可） |
| `Type.contains_rc_type(T)`        | 检查类型是否包含引用计数字段                    |

### 遍历字段

`ComptimeList` 有 `len()`，`list(i)` 是它的第 `i` 个元素。用编译期循环遍历它：

```yo
// 结构体 `T` 中有多少个字段的类型是 `F`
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

### 类型相等与类型兼容

```yo
// Type.eq — 精确匹配，名义类型
comptime_assert(Type.eq(i32, i32), "same type");

A :: struct(x : i32);
B :: struct(x : i32);
comptime_assert(Type.neq(A, B), "different definitions, not equal");

// Type.is_compatible_with — 允许隐式转换
// comptime_int 与 i32 兼容，但它们不相等
```

`Type.eq` 使用精确匹配，不允许隐式转换。`Type.is_compatible_with` 允许 `comptime_int` → `i32` 等隐式转换。

什么算同一个类型：

- 具名的 `struct`、`enum`、`union` 或 `newtype` 只与自身相等。字段相同的两个声明是两个类型，两个模块中同名的类型也是两个类型。
- 匿名记录（`struct(x : i32)`）与种类、字段标签和字段类型都相同的另一个匿名记录相等，但永远不等于具名结构体。它仍然与字段相同的具名结构体*兼容*，所以 `(a : A) = .{ x : i32(1) }` 可以通过。
- 元组与标签和字段类型都相同的元组相等。元组字面量与元数相同的带标签元组兼容。
- `Dyn(A, B)` 等于 `Dyn(B, A)`，不等于 `Dyn(A)`。

结果与程序中此前问过哪些问题无关。

```yo
comptime_assert(Type.eq(struct(x : i32), struct(x : i32)), "two anonymous records with the same fields");
comptime_assert(Type.neq(struct(x : i32), A), "an anonymous record is not A");
comptime_assert(Type.is_compatible_with(struct(x : i32), A), "but it flows into A");
```


## 形状形式（Shape Forms）

七个内置形式遍历一个值的字段和变体，前提是在写下形式的地方该值的类型已知。它们让你自己编写的 trait 对每个类型都只用一个函数体：类型的 `impl` 指定一个辅助函数，形式对每个字段调用它一次。

| 形式 | 值 |
| --- | --- |
| `Type.fold_fields(x, init, helper)` | 按声明顺序对结构体的字段计算 `helper(helper(init, "a", &x.a), "b", &x.b)`；对枚举则作用于当前变体的字段 |
| `Type.variant_index(x)` | 当前变体在枚举声明中的位置，从 0 开始的 `usize` |
| `Type.variant_name(x)` | 当前变体的名字，类型为 `&(str, static)` |
| `Type.fold_fields2(a, b, init, helper, mismatch)` | 对同一类型的两个值计算 `helper(helper(init, "a", &a.a, &b.a), "b", &a.b, &b.b)`；对枚举，两者是同一变体时作用于其载荷，不是时得到 `mismatch` |
| `Type.map_fields(x, ctx, helper)` | 一个与 `x` 同类型的值（对枚举是同一变体），其字段 `a` 为 `helper(ctx, "a", &x.a)` |
| `Type.build(T, ctx, helper)` | 结构体 `T`，其字段 `a` 为 `helper(ctx, "a")`，辅助函数的 `F` 即该字段的类型 |
| `Type.try_build(T, ctx, helper)` | 用辅助函数的 `.Ok` 值构造的结构体 `T` 的 `.Ok`，或某次辅助函数调用返回的第一个 `.Err` |

```yo
{ assert } :: import("std/assert");

Total :: trait(total : (fn(self : &Self) -> i32));
impl(i32, Total(total : (fn(self : &Self) -> i32)(self.*)));

// 辅助函数：在定义处依照其约束只检查一次。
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

`Line` 的 `total` 就是代码 `total_field(total_field(i32(0), "a", &self.a), "b", &self.b)`，而 `Shape` 的是一个每个变体一个分支的 `match`，其中 `.Dot` 得到 `i32(0)`。给任一类型新增的字段也会被折叠，因此这个 `impl` 永远不会与类型脱节。

- `x` 是借出的：`&value`、字段路径 `&value.part`，或 `self` 这样的引用。形式只读取它。
- `helper` 是一个具名函数，形如 `(fn(generic(F : Type), acc : A, name : &str, field : &F, where(F <: Tr)) -> A)`，其中 `name` 是字段名。形式写出的每个调用都是普通调用，在写下形式的地方检查：若某字段的类型未实现该约束，报 E0602，位置在形式处并指明该字段，另附一条指向辅助函数约束的说明。
- `x` 的类型是在形式处字段已知的结构体或枚举：具体类型，或在其自身 `impl` 中的泛型类型，此时类型为 `T` 的字段在该 `impl` 的 `where` 下传递：

  ```yo ignore
  Wrapper :: (fn(comptime(T) : Type) -> comptime(Type))(struct(value : T));
  impl(generic(T : Type), where(T <: Total), Wrapper(T), Total(total : (fn(self : &Self) -> i32)(Type.fold_fields(self, i32(0), total_field))));
  ```

- 对裸类型变量 `T` 使用形式报 E0634：没有任何约束提供类型的字段。由 `duck(T)` 指出的参数改为在每次实例化时折叠。
- 带有 `_` 私有字段的结构体只能在声明它的模块及同目录的兄弟模块中折叠（E0405）。形式写法不对（操作数没有借出、辅助函数不是具名函数、把结构体交给 `Type.variant_index`）报 E0636。

### 成对读取、复制与构造

另外四个形式分别是 `Eq` 与 `Ord`（同时读取两个值）、`Clone`（由一个值得到一个值）和 `Default`（只凭类型得到一个值）的形状：

```yo
{ assert } :: import("std/assert");
{ String } :: import("std/string");

// `same_field` 通过类型参数的 `Eq` 比较两个值。
same_field :: (fn(generic(F : Type), acc : bool, name : &str, x : &F, y : &F, where(F <: Eq(F))) -> bool)(acc && (x.* == y.*));
clone_field :: (fn(generic(F : Type), ctx : unit, name : &str, field : &F, where(F <: Clone)) -> F)(field.clone());
default_field :: (fn(generic(F : Type), ctx : unit, name : &str, where(F <: Default)) -> F)(F.default());

Point :: struct(x : i32, label : String);
impl(Point, Eq(Point)((==) : (fn(lhs : &Self, rhs : &Self) -> bool)(Type.fold_fields2(lhs, rhs, true, same_field, false))));
impl(Point, Clone(clone : (fn(self : &Self) -> Self)(Type.map_fields(self, (), clone_field))));
impl(Point, Default(default : (fn() -> Self)(Type.build(Self, (), default_field))));

Shape :: enum(Dot, Seg(a : i32, b : i32));
impl(Shape, Eq(Shape)((==) : (fn(lhs : &Self, rhs : &Self) -> bool)(Type.fold_fields2(lhs, rhs, true, same_field, false))));

/// 可失败构造按顺序从中读取每个字段的来源。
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

- `Type.fold_fields2` 读取同一类型的两个借出值（类型不同报 E0636），以字段名和两个字段调用辅助函数。第五个操作数 `mismatch` 是两个值为枚举的不同变体时折叠的值，并且只在那时求值：`init` 与 `mismatch` 恰好有一个被求值。结构体没有可以不同的变体：它的 `mismatch` 仍会作为折叠不走的那个分支被检查为折叠类型的值（它可以引用 `init` 移走的值），但不为它生成代码，因此它会移走的值仍归调用方所有。对枚举，`Ord` 的 `cmp` 把它写成 `cond((Type.variant_index(lhs) < Type.variant_index(rhs)) => Ordering.Less, true => Ordering.Greater)`。对结构体则传入 `Ordering.Equal`：在结构体上用 `Type.variant_index` 报 E0636。
- `Type.map_fields`、`Type.build` 和 `Type.try_build` 把 `ctx` 传给每次辅助函数调用。它在第一次调用之前求值一次（字段为空的类型也是如此），并且是 `unit`、`Copy` 值或引用（`&c` 或 `&mut c`）：其他值报 E0636。绑定或字段持有的 `&mut` 引用（例如参数 `c : &mut C`）会被重新借用，与把它传给 `&mut` 参数时一样，因此该绑定在形式之后仍可使用。`Clone` 或 `Default` 的 impl 传入 `()`。
- `Type.map_fields` 的辅助函数形如 `(fn(generic(F : Type), ctx : C, name : &str, field : &F, where(F <: Tr)) -> F)`。结果的类型与 `x` 相同，对枚举则是 `x` 的变体。
- `Type.build` 的辅助函数形如 `(fn(generic(F : Type), ctx : C, name : &str, where(F <: Tr)) -> F)`，每次调用的 `F` 就是它所填充字段的类型。`T` 是结构体：枚举报 E0636，因为它没有唯一可构造的变体。
- `Type.build` 与 `Type.try_build` 的辅助函数以 `F` 作为**第一个**类型参数。`F` 只出现在辅助函数的结果类型中，无从推断：形式按位置传入它，`helper(generic(<字段的类型>), ctx, "a")`。其余类型参数（上下文的类型）跟在 `F` 之后，由推断得出。折叠形式和 `Type.map_fields` 从它们传入的字段引用推断 `F`，因此其辅助函数的类型参数顺序不限（`Hash` 的折叠辅助函数是 `generic(H : Type, F : Type)`）。
- `Type.try_build` 的辅助函数返回 `Result(F, E)`，形式的值是 `Result(T, E)`。字段按声明顺序构造，第一个 `.Err` 就是结果：其后的辅助函数不再调用。形式不会从外层函数返回；需要返回时写 `try(Type.try_build(...))`。
- 形状形式对每种类型都只有一种操作数个数，对每个输入都求出一个值，自身从不 panic 也不返回。无论形状是否用到，每个操作数都会被检查：形状从不调用的辅助函数（例如字段为空的结构体）仍会被解析，若它不是具有该形式所需参数个数的函数，报 E0636。
