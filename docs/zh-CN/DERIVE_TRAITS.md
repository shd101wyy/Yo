# 派生特征（Derive Traits）

`derive` 是一个编译期内建函数，可以自动为结构体和枚举类型生成特征实现。它的功能类似于 Rust 的 `#[derive(...)]` 属性，但使用函数调用语法。

`derive` 自己生成七个特征的实现：`Copy`、`Clone`、`Eq`、`Hash`、`Ord`、`Default`（`std/prelude`）以及 `Debug`（`std/fmt`）。这个列表是封闭的；其他任何特征请手写 `impl`。`Error`（`std/error`）和 `ToJson` / `FromJson`（`std/encoding/json`）目前仍由 `std` 通过 `derive_rule` 注册的规则派生（见下文），在之后的版本中会改为手写的实现。

`derive` 按参数所指的是哪个特征来识别它，而不是按拼写：`MyClone :: Clone; derive(P, MyClone);` 派生的就是 `Clone`；而你自己的、恰好也叫 `Debug` 的特征不是 std 的 `Debug`（`derive` 会拒绝它，并提示手写 `impl`）。

## 基本用法

```yo
{ assert } :: import("std/assert");
{ Debug } :: import("std/fmt"); // `Debug` 是 std/fmt 的特征
Point :: struct(x : i32, y : i32);
derive(Point, Eq(Point), Hash, Clone, Ord(Point), Debug, Default);

main :: (fn() -> unit)({
  p1 := Point(i32(1), i32(2));
  p2 := Point(i32(1), i32(2));
  assert(p1 == p2, "points should be equal");
});
export(main);
```

`derive` 接受一个类型作为第一个参数，后面跟一个或多个特征表达式。参数化特征如 `Eq` 和 `Ord` 需要显式类型参数（例如 `Eq(Point)`）。无参数特征如 `Hash`、`Clone` 和 `Debug` 可以直接使用名称。

## 标准可派生特征

### Eq

生成结构化相等比较。当所有字段相等时，两个值相等。需要显式类型参数：`Eq(Type)`。

```yo
Color :: struct(r : u8, g : u8, b : u8);
derive(Color, Eq(Color));

// 现在可以使用 == 和 !=
assert(Color(u8(255), u8(0), u8(0)) == Color(u8(255), u8(0), u8(0)), "same color");
```

对于枚举类型，相等性先检查变体标签，然后在变体匹配时比较字段：

```yo
Shape :: enum(Circle(radius : i32), Rect(w : i32, h : i32));
derive(Shape, Eq(Shape));

assert(.Circle(i32(5)) == .Circle(i32(5)), "same circle");
```

### Hash

生成 `hash(self, hasher)` —— Rust 风格的 `Hash` 方法，把值的"身份"字节喂给任意 `Hasher`。结构体按声明顺序喂入每个字段；枚举先喂入变体序号（`u64`），再喂入该变体的字段。具体算法由 hasher 决定：`HashMap`/`HashSet` 使用 SipHash-1-3（`std/hash` 的 `DefaultHasher`），`hash_one(value)` 用它对单个值求哈希。

```yo
{ hash_one, DefaultHasher } :: import("std/hash");
derive(Point, Hash);
// Point 现在实现了 Hash 特征
h := hash_one(Point(i32(1), i32(2))); // 单个值 → u64
hasher := DefaultHasher.new(); // 或把多个值流式喂进同一个 hasher
Point(i32(1), i32(2)).hash(hasher);
Point(i32(3), i32(4)).hash(hasher);
combined := hasher.finish();
```

（按派生的 `Eq`）相等的值喂入完全相同的字节，因此在任何 hasher 下哈希都相同。字段类型必须实现 `Hash`；浮点数刻意不实现。`Box(T)`、`Rc(T)` 或 `Arc(T)` 字段按它的载荷计算：`T` 实现了 `Eq`、`Ord` 和 `Hash` 时句柄也随之实现，`Debug` 按句柄持有的值渲染（[TRAITS.md](./TRAITS.md#解引用)）。

### Clone

生成克隆方法，通过克隆每个字段来创建深拷贝。

```yo
derive(Point, Clone);

p := Point(i32(1), i32(2));
p2 := p.clone();
```

### Ord

生成字典序排序，从左到右比较字段。需要显式类型参数：`Ord(Type)`。对于枚举类型，先按判别值排序，再按字段值排序。

```yo
derive(Point, Ord(Point));

p1 := Point(i32(1), i32(2));
p2 := Point(i32(1), i32(3));
assert(p1 < p2, "p1 < p2");
```

### Default

生成一个各字段均取其自身类型默认值的值。**仅支持结构体**——枚举没有公认的默认变体，这种实现需要手写。

```yo
Config :: struct(retries : i32, verbose : bool, name : String);
derive(Config, Default);

d := (Config <: Default).default();
// Config(retries : 0, verbose : false, name : "")
```

每个字段类型都必须实现 `Default`。字段类型为泛型实例化（如 `ArrayList(i32)`、`Option(T)`）同样可用：派生通过结构体自身的字段列表取得字段类型，而非按名称引用，因此实现处无需任何额外的作用域引入。

与 `Option.unwrap_or_default`、`Result.unwrap_or_default` 配合使用。

### Debug

生成结构化渲染：结构体为 `TypeName(field1, field2, …)`，枚举为 `TypeName.Variant` 或 `TypeName.Variant(field1, …)`。派生出的 `debug_fmt` 把每一部分写入 `Formatter`，每个字段通过它自己的 `Debug` 写入；`debug_string()` 返回文本。于是一个类型可以同时拥有面向**开发者**的渲染和面向**用户**的 `Display`。

```yo
derive(Point, Debug);

p := Point(i32(1), i32(2));
// p.debug_string() 返回 "Point(1, 2)"
```

`Display` 没有派生规则：结构化渲染**不是**面向用户的消息，错误类型会打印出 `JsonError.UnexpectedEnd`，而它想要的是 `unexpected end of input`。需要结构时用 `Debug`，需要文字消息时用下面的 `Error` 或手写 `Display`。

### Error

从每个变体一条消息，同时生成 `Display` **和** `Error`——相当于 `thiserror` 的 `#[error("…")]`，只是用 Yo 已有的语法写。**仅支持枚举**：结构体错误只有一条消息，直接手写那个 `Display` impl 即可。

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

消息就是**普通的 Yo 代码**，会被拼接进绑定负载的那条 match 分支，因此 `${pos}` 是该变体自己的字段，而不是位置参数 `{0}`。字段名写错就是一个普通的「变量未找到」错误。

两点需要知道：

- **消息必须按声明顺序排列**，并且每条都会与它落在的变体逐一核对——因此新增、删除、重命名或重排变体都是编译错误，不会静默地把消息串位。
- 它同时生成两个特征，是因为 `Error` 要求 `Self <: Display`。因此一次 `derive` 就相当于「一个 `Display` impl 加一行单独的 `impl(T, Error());`」。

### ToJson / FromJson

由 `std/encoding/json` 注册。`derive(T, ToJson)` 依据类型的字段生成 `JsonValue` 编码器，`derive(T, FromJson)` 生成解码器。字段名与 `Option` 的约定见 `docs/zh-CN/JSON.md`。

## 多个特征

可以在一次调用中使用可变编译期参数派生多个特征：

```yo
derive(Point, Eq(Point), Hash, Clone, Ord(Point), Debug);
```

这等同于为每个特征分别调用 `derive`。

## 枚举支持

所有标准派生都适用于枚举类型，包括带字段的枚举：

```yo
// 无字段枚举
Direction :: enum(North, South, East, West);
derive(Direction, Eq(Direction), Hash, Clone, Ord(Direction), Debug);

// 带字段枚举
Shape :: enum(Circle(radius : i32), Rect(w : i32, h : i32));
derive(Shape, Eq(Shape), Clone, Debug);
```

对于无字段枚举，相等性和排序基于变体判别值。对于带字段枚举，先检查变体，然后比较字段。

## 要求

结构体或枚举中的每个字段类型必须已经实现了要派生的特征。例如，要 `derive(Point, Eq(Point))`，类型 `i32`（用于 `x` 和 `y`）必须实现 `Eq`。内建类型（`i32`、`u8`、`bool`、`str`、`String` 等）实现了所有标准特征。

## 私有字段

派生的实现会读取每一个字段，派生的 `Clone` 还会用它们构造值。因此带有 `_` 私有字段的类型只能在声明它的模块、或同一目录下的兄弟模块中派生。在其他地方，`derive` 会在 `derive` 处报 `E0405`，并指出该字段：

```yo ignore
// lib/counter.yo 声明了 `Counter :: struct(name : i32, _count : i32);`
{ Counter } :: import("./lib/counter.yo");
derive(Counter, Clone); // error[E0405]: derive: field "_count" of Counter is private to its declaring module, ...
```

请把 `derive` 写在类型旁边。

## 递归类型

类型可以通过引用自身的字段进行派生，例如 `ArrayList(Self)` 或 `Rc(Self)`。派生出的方法借助容器自己的 impl 访问内部的值：下面 `Node` 派生的 `==` 用 `ArrayList(Node)` 的 `==` 比较 `children`，而后者又会调用 `Node` 的 `==`。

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

上面的要求对容器同样适用。`ArrayList` 实现了 `Eq`、`Clone` 和 `Display`，但没有实现 `Hash`、`Ord` 和 `Debug`，所以这三个特征无法为 `Node` 派生：`Ord` 和 `Debug` 在 `derive` 这一行就会报错，而 `Hash` 在这一行会被接受，直到第一次调用 `hash` 时才报错（`No method "hash" on ArrayList(Self)`）。

在这种形态上同样可以派生 `Clone`：`derive(Node, Clone)` 让克隆得到自己的 `children` 列表，而直接复制一个 `Node` 则通过句柄共享这个列表。

## `derive_rule` — 用户注册的派生规则

`derive_rule` 允许特征作者注册其特征的派生方式。注册后，`derive(Type, MyTrait(Type))` 就像标准特征一样工作。

### 定义派生规则

派生规则是一个编译期函数，签名为：

```yo
fn(comptime(T) : Type, comptime(ctx) : DeriveContext, comptime(trait_params) : ComptimeList(Expr)) -> comptime(Expr)
```

- `T` — 正在派生的目标类型
- `ctx` — `DeriveContext` 结构体，包含 `target`（Expr）、`forall_params`、`where_clause`
- `trait_params` — 特征构造函数参数的 Expr 列表

函数返回一个 `Expr`（通过 `quote` 或 `.to_expr()`），表示要生成的 `impl` 代码块。

### 示例：结构体相等性

```yo
// 定义自定义相等特征
MyEq :: (fn(comptime(Rhs) : Type) -> comptime(Trait))(
  trait(
    my_eq : (fn(self : Self, other : Rhs) -> bool)
  )
);

// 提供基础实现
impl(i32, MyEq(i32)(my_eq : ((self, other) -> (self == other))));
impl(bool, MyEq(bool)(my_eq : ((self, other) -> (self == other))));

// 注册 MyEq 的派生规则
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

// 现在 derive 可以用于任何结构体
Point :: struct(x : i32, y : i32);
derive(Point, MyEq(Point));
// p1.my_eq(p2) 可以使用！
```

### DeriveContext

`DeriveContext`（定义在 `std/prelude.yo` 中）提供：

- `target : Expr` — 用于拼接的原始目标类型表达式
- `forall_params : Option(Expr)` — 来自 derive 调用的可选 generic 子句
- `where_clause : Option(Expr)` — 可选 where 子句
- `make_impl(trait_body : Expr) -> Expr` — 构造完整的 `impl(...)` 表达式，自动包含 generic/where

### 枚举的派生规则

对于无字段枚举，使用 `Type.map_variants` 生成 match 分支：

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

### 泛型 derive 与 generic/where

派生规则支持使用 `generic` 和 `where` 的泛型类型：

```yo
Pair :: (fn(comptime(A) : Type, comptime(B) : Type) -> comptime(Type))(
  struct(first : A, second : B)
);

derive(generic(T1, T2), Pair(T1, T2), where(T1 <: MyEq(T1), T2 <: MyEq(T2)), MyEq(Pair(T1, T2)));
```

`DeriveContext.make_impl` 方法会自动在生成的 impl 中包含 generic/where 子句。

### 查找顺序

当调用 `derive(Type, Trait)` 时：

1. **七个内建特征之一**，按 `Trait` 所指的特征识别：由编译器生成实现
2. **已注册的派生规则**（通过 `derive_rule`），按特征的拼写名查找
3. **错误** — 如果以上都不匹配

### std 中的规则

`Error` 由 `std/error.yo` 的规则派生，它是唯一一个一次调用生成两个特征体的规则（`Error` 要求 `Self <: Display`，所以它自己构造 `impl(T, Display(…), Error())` 表达式，而不走 `DeriveContext.make_impl`）。`ToJson` 和 `FromJson` 由 `std/encoding/json.yo` 的规则派生。这些规则用 `comptime_str` 和 `.to_expr()` 以字符串构造实现。

`std` 仍然保留七个内建特征的规则（`std/prelude.yo`、`std/fmt/display.yo`），因为构建编译器所用的上一个版本要通过它们派生。除非设置 `YO_DERIVE_RULES=1`（用于对比两者），编译器会忽略它们。当下一个版本不再需要它们时，它们会被删除。

## 类型反射

派生规则可以使用 `Type.get_info(T)` 和 `__yo_type_*` 内建函数在编译期检查类型。完整文档请参阅 [TYPE_REFLECTION.md](./TYPE_REFLECTION.md)。
