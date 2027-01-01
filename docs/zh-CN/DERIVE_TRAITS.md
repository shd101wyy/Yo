# 派生 trait（Derive Traits）

`derive` 是一个编译期内置函数，可以自动为结构体和枚举类型生成 trait 实现。它的功能类似于 Rust 的 `#[derive(...)]` 属性，但使用函数调用语法。

`derive` 自己生成七个 trait 的实现：`Copy`、`Clone`、`Eq`、`Hash`、`Ord`、`Default`（在 prelude 中）以及 `Debug`（`std/fmt`）。这个列表是封闭的：其他任何 trait 都请手写 `impl`（[见下文](#需要手写-impl-的-trait)），`Error`（`std/error`）和 `ToJson` / `FromJson`（`std/encoding/json`）也不例外。

`derive` 按参数所指的是哪个 trait 来识别它，而不是按拼写：`MyClone :: Clone; derive(P, MyClone);` 派生的就是 `Clone`；而你自己的、恰好也叫 `Debug` 的 trait 不是 std 的 `Debug`（`derive` 会拒绝它，并提示手写 `impl`）。

## 基本用法

```yo
{ assert } :: import("std/assert");
{ Debug } :: import("std/fmt"); // `Debug` 是 std/fmt 的 trait
Point :: struct(x : i32, y : i32);
derive(Point, Eq(Point), Hash, Clone, Ord(Point), Debug, Default);

main :: (fn() -> unit)({
  p1 := Point(i32(1), i32(2));
  p2 := Point(i32(1), i32(2));
  assert(p1 == p2, "points should be equal");
});
export(main);
```

`derive` 接受一个类型作为第一个参数，后面跟一个或多个 trait 表达式。参数化 trait 如 `Eq` 和 `Ord` 需要显式类型参数（例如 `Eq(Point)`）。无参数 trait 如 `Hash`、`Clone` 和 `Debug` 可以直接使用名称。trait 按从左到右的顺序派生，因此依赖其他 trait 的 trait 要写在后面：先 `Eq`，再 `Ord`。

## 标准可派生 trait

### Copy

让值在本应移动的地方被复制：绑定、实参或返回之后，源值仍可使用。复制的是值的字节，因此每个字段都必须是 `Copy`，实现了 `Drop` 的类型不能是 `Copy`。`Copy` 要求 `Clone`：两者一起派生。

```yo
Id :: struct(value : u32);
derive(Id, Copy, Clone);

a := Id(value : u32(7));
b := a; // 一份副本：`a` 仍可使用
assert(a.value == b.value, "two values");
```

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

assert(Shape.Circle(i32(5)) == .Circle(i32(5)), "same circle");
```

### Hash

生成 `hash(self, &mut hasher)` —— Rust 风格的 `Hash` 方法，把值的“身份”字节喂给任意 `Hasher`。结构体按声明顺序喂入每个字段；枚举先喂入变体序号（`u64`），再喂入该变体的字段。具体算法由 hasher 决定：`HashMap`/`HashSet` 使用 SipHash-1-3（`std/hash` 的 `DefaultHasher`），`hash_one(&value)` 用它对单个值求哈希。

```yo
{ hash_one, DefaultHasher } :: import("std/hash");
derive(Point, Hash);
// Point 现在实现了 Hash trait
h := hash_one(Point(i32(1), i32(2))); // 单个值 → u64
mut(hasher) := DefaultHasher.new(); // 或把多个值流式喂进同一个 hasher
Point(i32(1), i32(2)).hash(&mut hasher);
Point(i32(3), i32(4)).hash(&mut hasher);
combined := hasher.finish();
```

（按派生的 `Eq`）相等的值喂入完全相同的字节，因此在任何 hasher 下哈希都相同。字段类型必须实现 `Hash`；浮点数刻意不实现。没有 `Hash` 的字段在该值第一次被哈希的地方报错，而不是在 `derive` 那一行。`Box(T)`、`Rc(T)` 或 `Arc(T)` 字段按它的载荷计算：`T` 实现了 `Eq`、`Ord` 和 `Hash` 时句柄也随之实现，`Debug` 打印句柄所持有的值（[TRAITS.md](./TRAITS.md#解引用)）。

### Clone

生成克隆方法，通过克隆每个字段来创建深拷贝。

```yo
derive(Point, Clone);

p := Point(i32(1), i32(2));
p2 := p.clone();
```

### Ord

生成字典序排序，从左到右比较字段。需要显式类型参数：`Ord(Type)`。对于枚举类型，先按判别值排序，再按字段值排序。`Ord` 要求 `Eq`。

```yo
derive(Point, Eq(Point), Ord(Point));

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

每个字段类型都必须实现 `Default`。字段类型为泛型实例化（如 `ArrayList(i32)`、`Option(T)`）同样可用：派生通过结构体自身的字段列表取得字段类型，而不是按名字引用它，因此不必把它引入 impl 所在的作用域。

与 `Option.unwrap_or_default`、`Result.unwrap_or_default` 配合使用。

### Debug

生成结构化的文本表示：结构体为 `TypeName(field1, field2, …)`，枚举为 `TypeName.Variant` 或 `TypeName.Variant(field1, …)`。派生出的 `debug_fmt` 把每一部分写入 `Formatter`，每个字段通过它自己的 `Debug` 写入；`debug_string()` 返回文本。类型名不带参数列表（[见下文](#泛型类型)）。于是一个类型可以同时拥有面向**开发者**的表示和面向**用户**的 `Display`。

```yo
derive(Point, Debug);

p := Point(i32(1), i32(2));
// p.debug_string() 返回 "Point(1, 2)"
```

`Display` 不能派生：结构化表示**不是**面向用户的消息，否则错误类型会打印出 `JsonError.UnexpectedEnd`，而它想要的是 `unexpected end of input`。需要结构时用 `Debug`，需要文字消息时手写 `Display`（[见下文](#error)）。

## 多个 trait

一次调用可以接收任意多个 trait：

```yo
derive(Point, Eq(Point), Hash, Clone, Ord(Point), Debug);
```

这等同于按同样的顺序为每个 trait 分别调用 `derive`。

## 泛型类型

泛型类型的 `derive` 先写类型参数 `generic(...)`，再写每个实例要满足的约束 `where(...)`，然后是类型和 trait。满足约束的实例就拥有派生的实现：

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

相等性和排序都先看变体，再看字段。

## 要求

结构体或枚举中的每个字段类型必须已经实现了要派生的 trait。例如，要 `derive(Point, Eq(Point))`，类型 `i32`（用于 `x` 和 `y`）必须实现 `Eq`。整数类型和 `bool` 实现了全部七个可派生的 trait，`f32` 与 `f64` 实现除 `Hash` 之外的，`String` 实现除 `Copy` 之外的。

可以出现在字段中的 std 类型实现了五个需要字段类型的可派生 trait（`Eq`、`Ord`、`Hash`、`Default`、`Debug`）中的下列几个，并且都要求其元素、键和值类型也实现该 trait：

| 字段类型 | `Eq` | `Ord` | `Hash` | `Default` | `Debug` |
| --- | --- | --- | --- | --- | --- |
| `bool` | 是 | 是 | 是 | 是 | 是 |
| 含 2、3 或 4 个元素的元组 | 是 | 是 | 是 | 是 | 是 |
| `Option(T)`、`Array(T, N)`、`ArrayList(T)`、`BTreeMap(K, V)` | 是 | 是 | 是 | 是 | 是 |
| `Result(T, E)` | 是 | 是 | 是 | 否 | 是 |
| `&[T]` | 是 | 否 | 是 | 否 | 是 |
| `HashMap(K, V)`、`HashSet(T)`、`BTreeSet(T)`、`Deque(T)`、`OrderedMap(K, V)` | 是 | 否 | 否 | 是 | 是 |
| `PriorityQueue(T)` | 否 | 否 | 否 | 是 | 是 |
| `Range(T)`、`RangeInclusive(T)` | 是 | 否 | 是 | 否 | 是 |

元组按字典序比较，`ArrayList` 和 `BTreeMap` 先逐个元素比较，再比较长度。两个 `HashMap`、`HashSet` 或 `OrderedMap` 只要包含相同的条目就相等，与填入的顺序无关。含五个或更多元素的元组只有 `Clone` 和 `Copy`：这样的字段会阻止 `Eq`、`Ord`、`Hash`、`Default` 和 `Debug`，可以改用结构体或嵌套元组。

这些类型的 `Debug` 文本与 Rust 一致：`Some(1)`、`None`、`Ok(1)`；列表、数组和切片是 `[1, 2, 3]`，元组是 `(1, 2)`，映射是 `{a: 1, b: 2}`，集合是 `{a, b}`，区间是 `1..3`。`PriorityQueue` 按堆内部顺序输出元素，并不是排好序的。

## 派生写在哪里

`derive` 写在声明该类型的模块里。写在其他模块里是 E0643，这是所有 impl 共同的规则（[TRAITS.md](./TRAITS.md#一致性每个类型对每个-trait-只有一个-impl)）。如果类型带有 `_` 私有字段，而 `derive` 写在另一个目录里，则报 E0405 并指出该字段，因为派生的实现会读取每一个字段。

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

上面的要求对容器同样适用：`ArrayList` 实现了 `Eq`、`Ord`、`Hash`、`Clone`、`Display` 和 `Debug`，所以这些 trait 都可以为 `Node` 派生。缺少某个 trait 的容器会阻止持有它的类型派生该 trait：`HashSet` 没有 `Ord`，所以带有 `HashSet` 字段的类型不能派生 `Ord`。

在这种形态上同样可以派生 `Clone`：`derive(Node, Clone)` 让克隆得到自己的 `children` 列表。没有它，`Node` 只能被移动。

## 需要手写 `impl` 的 trait

对七个之外的任何 trait 使用 `derive` 都是错误 E0635，错误信息会提示手写 `impl`。`impl` 写在类型旁边，它的函数体就是运行的代码。

当函数体对每个字段都是同一个步骤（例如逐个求和或访问）时，把这一步写成一个带约束的泛型辅助函数，再给每个类型写一行 `impl`，其函数体为 `Type.fold_fields(self, init, helper)`：该形式对每个字段调用一次辅助函数，因此新增字段时 `impl` 也随之跟上。同时读取两个值（`Eq` 与 `Ord` 的形状）写作 `Type.fold_fields2(lhs, rhs, init, helper, mismatch)`，由一个值逐字段得到新值（`Clone`）写作 `Type.map_fields(self, ctx, helper)`，只凭类型构造值（`Default`）写作 `Type.build(Self, ctx, helper)`，字段可能失败时写作 `Type.try_build`。见 [形状形式](./TYPE_REFLECTION.md#形状形式shape-forms)。

### Error

错误枚举手写它的 `Display` impl（每个变体一条消息）以及 `Error()`（`Error` 要求 `Self <: Display`）。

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

每个分支按位置绑定它的变体的载荷，因此 `${pos}` 就是该变体自己的字段。`match` 让消息与枚举保持同步：新增一个变体会让 match 不再穷尽（E0607），给变体新增一个载荷字段会让分支的模式形状不符（E0626）。

### ToJson / FromJson

`std/encoding/json` 定义了这两个 trait：`to_json` 构造一个 `JsonValue`，`from_json` 把它解码为 `Result(Self, JsonError)`。结构体逐个字段地手写它们，每个字段通过其类型自己的实现编码和解码：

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

`encode` 和 `decode` 都经过这些实现，该类型的容器（`ArrayList(User)`、`Option(User)`）也一样。

## 类型反射

编译期函数可以用 `Type.get_info(T)` 读取类型的字段和变体，根据类型的结构计算出一个值或一个类型：字段个数、布局检查、类型构造器。见 [TYPE_REFLECTION.md](./TYPE_REFLECTION.md)。
