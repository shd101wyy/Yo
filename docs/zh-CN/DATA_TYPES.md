# 数据类型

Yo 程序用来构造数据的类型：原始类型、结构体、元组、数组与区间、枚举与 ADT、
联合体、newtype、成员可见性以及标准集合。绑定与字面量见 [SYNTAX.md](./SYNTAX.md)；
这些值的所有权见 [OWNERSHIP_AND_BORROWING.md](./OWNERSHIP_AND_BORROWING.md)。

## 类型

每个类型都是 `Type` 类型的值，在编译期已知。

#### 原始类型

| 类型 | 持有什么 |
| --- | --- |
| `unit` | 唯一的值 `()` |
| `bool` | `true` 或 `false` |
| `i8`、`i16`、`i32`、`i64` | 8、16、32、64 位有符号整数 |
| `u8`、`u16`、`u32`、`u64` | 8、16、32、64 位无符号整数 |
| `isize`、`usize` | 与指针同宽的有符号、无符号整数：64 位目标上是 64 位，wasm32 上是 32 位 |
| `f32`、`f64` | 32、64 位浮点数 |
| `never` | 没有值：不返回的调用的类型（[FUNCTIONS.md](./FUNCTIONS.md#never-类型)） |

#### 复合类型

| 类型 | 是什么 |
| --- | --- |
| `struct(...)`、`newtype(...)` | 具名字段；恰好一个字段 |
| `enum(...)` | 若干变体之一 |
| `union(...)` | 共用存储的字段，与 C 相同 |
| `Tuple(T1, T2)` 或 `(T1; T2)` | 按位置排列的字段 |
| `Array(T, N)` 或 `[T; N]` | `N` 个元素，个数在编译期已知 |
| `String`、`str` | 文本：`String` 拥有自己的字节，`str` 是 `&str` 后面那段非定长的字节。字符串字面量是 `&(str, static)`（[STRINGS.md](./STRINGS.md)） |
| `Box(T)` | 堆上的一个值，只有一个所有者 |
| `Rc(T)`、`Arc(T)` | 堆上的一个值，由多个句柄共享；`Arc` 的计数是原子的 |
| `&T`、`&mut T` | 引用（[OWNERSHIP_AND_BORROWING.md](./OWNERSHIP_AND_BORROWING.md)） |
| `*T` | 裸指针，用于不安全代码（[FFI.md](./FFI.md)） |
| `Impl(Trait)`、`Dyn(Trait)` | 由 trait 说明的类型，分别在编译期和运行时确定（[TRAITS.md](./TRAITS.md#impl-类型)、[TRAIT_OBJECTS.md](./TRAIT_OBJECTS.md)） |

#### 编译期类型

`comptime_int`、`comptime_float`、`comptime_str` 和 `ComptimeList` 只在编译程序时存在。无类型字面量的类型是前两种，见
[SYNTAX.md](./SYNTAX.md#整数字面量与编译期整数)。

#### C 类型

`char`、`short`、`int`、`long`、`longlong`，以及无符号的 `ushort`、`uint`、`ulong`、`ulonglong`，就是 C 的类型，宽度由目标平台的
C 编译器决定。`longdouble` 是 C 的 `long double`：精度在 x86-64 Linux 与 macOS 上为 64 位，在 arm64 Linux 与 wasm32 上为
113 位，在 arm64 macOS 与微软的 C 编译器上为 53 位，即 `double`。`void` 只写在指针后面：`*void`。

#### 非定长类型

没有自身大小的类型只能放在指针后面：`&T`、`&mut T`、`*T`，或者 `Box(T)` 这样的拥有型句柄。共有四种：

- `[T]`（`Slice(T)`），一段 `T`，其长度由指针携带。`unsize(&a)` 把 `&Array(T, N)` 变成 `&[T]`（`&mut a` 和 `*Array(T, N)` 同理），而 `&xs(a..b)` 是对容器一部分的视图，不做复制，该容器的 `Index(Range(usize))` impl 的 `Output : [T]`。`size_of_val(s)` 和 `align_of_val(s)` 通过指针测量。
- `str`，一段 UTF-8 字节（[STRINGS.md](./STRINGS.md#str-与-str)）。
- `Dyn(Trait, ...)`，trait 对象，其指针携带虚表（[TRAIT_OBJECTS.md](./TRAIT_OBJECTS.md)）。
- 最后一个字段是非定长的结构体。

指向非定长类型的指针是两个字：地址，以及长度或虚表。按值使用非定长类型（局部变量、按值参数或结果、除结构体末尾字段以外的字段、元素、`size_of(T)`）是 E0619，对非定长位置赋值也是。`unsize` 和 `dyn` 改变的是指针的类型，从不是值的类型，所以对值写 `unsize(a)` 是 E0620。类型参数 `generic(T : Type)` 带有隐含约束 `where(T <: Sized)`；函数体只在指针后面使用 `T` 的泛型写作 `generic(T : ?Sized)`，同样接受非定长类型，其函数体在定义处检查：

```yo
Show :: trait(show : (fn(self : &Self) -> i32));
show :: (fn(generic(T : ?Sized), x : &T, where(T <: Show)) -> i32)(x.show());
```

trait 的关联类型也分这两种：写作 `Target : ?Sized` 时，impl 既可以把它绑定为 `[T]` 或 `str`，也可以绑定为定长类型；trait 只在指针后面使用 `Self.Target`（按值使用 `Self.Target` 在 trait 处就是 E0619）。写作 `Target : Type` 时它是定长的，为它写的值类型 `str` 表示 `&(str, static)`。

```yo
Peek :: trait(Target : ?Sized, peek : (fn(self : &Self) -> &Self.Target));
Row :: struct(a : Array(i32, 3));
impl(Row, Peek(Target : [i32], peek : (fn(self : &Self) -> &Self.Target)(&self.a.*)));
```

标准库为 `[T]` 提供 `len`、`is_empty`、`contains`、`split_at`、`split_at_mut`、`chunks`、`windows`、`to_owned`、元素下标、区间视图、`==` 与哈希。`s(i)` 读取第 `i` 个元素，通过 `&mut [T]` 时 `s(i) = v` 写入它；两者都要求 `i < len()`。切片的区间也是一个位置：`&s(a .. b)` 与 `&s(a ..= b)` 是这些元素上的 `&[T]` 视图，以 `s` 的来源借用，超出 `len()` 的终点截断到 `len()`，起点越过终点则为空，与 `str` 的区间规则一致。`s.split_at(mid)` 把前 `mid` 个元素与其余元素作为两个 `&[T]` 返回，`s.split_at_mut(mid)` 则作为两个同时存活的 `&mut [T]` 返回，因此函数可以写入其中一半，同时读取或写入另一半。只要任一半还存活，两半就都借用 `s` 的所有者（此时对列表 `push` 是 E0911，因为它需要 `&mut`）；`mid > s.len()` 会 panic：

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

`s.chunks(n)` 以不重叠、至多 `n` 个元素的块遍历（最后一块可能更短），`s.windows(n)` 以恰好 `n` 个元素的重叠窗口遍历，每次起点后移一个元素——即 Rust 的 `<[T]>::chunks` 与 `<[T]>::windows`。两者都借用切片：每一块都是同一批字节上的 `&[T]` 视图（`Chunks(T, p)` / `Windows(T, p)` 持有 `&([T], p)` 借用），不复制任何东西，绑定迭代器会冻结所有者（迭代器存活期间对其写入是 E0911）。`size == 0` 会 panic，与 Rust 一致。`for(s.chunks(2), c => …)` 遍历各块：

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

#### 值类型与共享单元

**值类型**（栈分配；赋值时 `Copy` 类型被复制，其他类型被移动）：

- 原始类型：`i32`、`bool`、`f32` 等
- 用 `struct(...)` 定义的结构体
- 用 `enum(...)` 定义的枚举 / ADT
- 用 `union(...)` 定义的联合体
- 固定大小数组：`Array(T, N)` 或 `[T; N]`
- 元组：`Tuple(T1, T2, ...)` 或 `(T1; T2; ...)`

**共享单元**（堆分配，引用计数）：

- `Rc(T)` 与 `Arc(T)`：每个句柄都是一个新的所有者，用 `Rc.clone(&h)` 得到；通过句柄只能读取载荷
- 最后一个句柄消失时释放；引用环会泄漏，除非用 `Weak` 打破
- `Rc` 留在创建它的线程上；`Arc` 是可供线程共享的原子形式

```yo
// 值类型 - 栈分配；是 `Copy`，所以 `q := p` 是复制
Point :: struct(x : i32, y : i32);
derive(Point, Copy, Clone);
p := Point(x : 3, y : 4);
q := p;
// 共享单元 - 堆分配，引用计数
s1 := Rc.new(String.from("Hello"));
s2 := Rc.clone(&s1); // s2 和 s1 指向同一个单元（引用计数）
```

## 结构体

```yo
Point :: struct(x : i32, y : i32);

my_point := Point(
  x : i32(10),
  y : i32(20)
);
same := Point(i32(10), i32(20)); // 按字段顺序给出时可以省略标签
{ x, y : height } := my_point; // 按名字取出字段：x = 10，height = 20
_(a, b) := same; // 按位置取出字段
```

方法写在 `impl` 中（[FUNCTIONS.md](./FUNCTIONS.md#类型方法)）。带有 `derive(T, Copy, Clone)` 的结构体在赋值时被复制，
否则被移动。

内存布局与下面的 C 代码相同

```c
struct Point {
  int x;
  int y;
};
```

### 结构体的常量

字段 `name :: value` 是类型的常量。值不持有它，构造调用不给出它，模式也不写它的名字。它以 `S.name` 读取。写出类型时，它是 `(comptime(name) : T) = value`。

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

模块就是这样的类型：`import(...)` 给出一个值，它的各个定义就是它的常量。常量也可以在 `impl` 中给出：`impl(S, NAME : value)`，读取方式相同。编译器必须知道这个值：在这里写 C 头文件中的常量、模块变量或在程序中运行的调用是错误 E1111。在结构体中写 `name := value` 是错误 E0647。

没有值的字段不是类型的成员，因此 `impl` 可以用它的名字命名一个方法或常量：`c.count` 是字段，而 `c.count()` 和 `Counter.count(&c)` 是方法。

### 修改部分字段

要修改结构体值的部分字段，把值移动到一个 `mut` 绑定中，再给要改的字段赋值。移动取走整个值，之后 `base` 不再可用（要保留原值，从 `base.clone()` 开始）；被覆盖字段的旧值在赋值处被丢弃。带默认值的字段 `(port : i32) ?= i32(8080)` 在构造调用中可以省略。

在字段的默认值中，`Self` 是已完成的结构体，因此默认值可以使用它的大小、关联函数和常量。涉及 `Self` 的默认值在构造结构体且省略该字段处求值，其中的其他名字按结构体声明处的含义读取。与任何默认值一样，它必须有编译期的值。如果默认值的求值又需要同一个默认值，则是 E1110。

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

在需要表达式的位置，把这些步骤写成一个块：`{ mut(c) := base; c.port = i32(9090); c }`。Yo 没有记录展开：记录值或构造调用中的 `...` 是 E0012。

## 元组

元组定义为不同类型元素的序列，用逗号分隔，括号包围。

```yo
my_unit := (); // my_unit: unit.
my_i32 := 12; // my_i32: i32
// 需要额外的逗号才能构成元组
my_i32_tuple := (12,); // my_i32_tuple: (i32;)
// 注意分隔符：元组的“值”用逗号，元组的“类型”用分号。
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

// 注意：只有 1 个元素的元组类型仍需要分隔符：`(i32)` 就是 `i32`。
MyTuple :: (
  i32;
);
```

含 2、3 或 4 个元素的元组，只要每个元素都实现了 `Eq`、`Ord`、`Hash`、`Default` 和 `Debug`，元组本身就实现它们（`Ord` 按字典序），所以 `(a, b) == (c, d)` 和 `a < b` 可以编译，二元组也可以作为 `HashMap` 的键或 `HashSet` 的元素。最多 12 个元素的元组有 `Clone`（元素都是 `Copy` 时也有 `Copy`）。含 5 个或更多元素的元组没有其他 trait：请改用结构体。

## 数组与区间

```yo
i32_array := [i32 ; _](1, 2, 3); // i32_array: [i32; 3]
// 对应 C 代码：int i32_array[3] = {1, 2, 3};
i32_array.len(); // 3，编译期已知
(i32_array2 : [i32 ; 3]) = [1, 2, 3]; // i32_array2: [i32; 3]
```

切片从不拥有自己的元素：`&[T]` 从数组或列表借用元素，而在堆上拥有元素的集合是 `ArrayList(T)`。因此视图不会比它所看的内容活得更久：

- **区间是借用的窗口。** 在 `Array(T, N)`、`ArrayList(T)` 或 `[T]` 上，
  `&xs(a..b)` 和 `&xs(a..=b)` 是指向同一批元素的 `&[T]`，借用自 `xs`：它存活期间
  `xs` 不能增长、移动或被写入。超出长度的终点会被截断到长度，起点超过终点则得到
  空切片。`xs(a..b).to_owned()` 把这些元素克隆到一个独立的 `ArrayList(T)` 中。
- **`&str` 是借用，并按借用检查。** `str` 上的 `&s(a..b)` 是指向同一段字节、
  带有 `s` 的来源（origin）的 `&str`，因此它不能比 `s` 所借用的东西活得更久；
  字符串字面量的区间是 `&(str, static)`。`String` 的区间、`s.as_str()` 与 `&s.*`
  都是借用该字符串的 `&str`。
- **元素访问借出引用，从不交出裸指针** —— `xs.get(i)` 返回 `Option(&T)`，
  引用存活期间列表被冻结（`xs.get(i).copied()` 复制出 `Copy` 元素，
  `xs.get(i).cloned()` 克隆其余元素，`Rc` 元素得到第二个句柄，容器增长后依然有效；
  写入用 `xs(i) = v`），见
  [OWNERSHIP_AND_BORROWING.md](./OWNERSHIP_AND_BORROWING.md#元素访问与迭代)。

### 使用 `..` 的区间

```yo
mut(list) := ArrayList(i32).new();
list.push(i32(1));
list.push(i32(2));
list.push(i32(3));
list.push(i32(4));

// 元素 1..3（不含端点）：列表自身存储上的 &[i32]
view := &list(usize(1) .. usize(3)); // [2, 3]
assert(view(usize(0)) == i32(2));
// 含端点变体
view2 := &list(usize(1) ..= usize(3)); // [2, 3, 4]
assert(view2.len() == usize(3));

// 一个独立的 ArrayList(i32)
mut(part) := list(usize(1) .. usize(3)).to_owned();
part(usize(0)) = i32(99);
assert(list(usize(1)) == i32(2));
```

视图借用列表，所以在它存活期间 `push` 是 E0911。`Array` 接受同样的区间。

### 数组方法

Yo 中的数组自带一些实用方法：

#### Array.fill

创建一个用指定值填充的数组。`fill` 借用这个值，所以变量要借出（`&n`），字面量直接写。
结果是运行时值；编译期的形式是 `comptime_fill`：

```yo
zeros := Array(i32, 10).fill(0); // [0,0,0,0,0,0,0,0,0,0]
n := i32(7);
sevens := Array(i32, 5).fill(&n); // [7,7,7,7,7]
ones :: Array(i32, 5).comptime_fill(1); // 编译期数组
```

#### Array.len

获取数组的长度：

```yo
arr :: [1, 2, 3, 4, 5];
len := arr.len(); // 5
// 适用于泛型数组
generic_len :: (fn(comptime(T) : Type, comptime(n) : usize, arr : [T ; n]) -> usize)(arr.len()); // 返回 n
```

类型中的长度在编译期已知：字面量、`::` 常量、编译期参数，或对编译期函数的调用。只有运行时才知道的长度是 E1101；这种情况请使用 `ArrayList(T)`。

### 数组长度推断

Yo 可以使用 `_` 来推断数组长度：

```yo
// 从初始化器推断长度
arr1 :: Array(i32, _)(1, 2, 3); // Array(i32, 3)
arr2 :: [i32 ; _](10, 20, 30, 40); // Array(i32, 4)
// 字面量语法推断长度
arr3 :: [i32(1), 2, 3]; // Array(i32, 3)
// 空数组
empty :: Array(i32, _)(); // Array(i32, 0)
// 嵌套数组推断
nested :: Array(Array(i32, _), _)(
  Array(i32, _)(1, 2, 3),
  Array(i32, _)(4, 5, 6)
); // Array(Array(i32, 3), 2)
```

无类型字面量 `[1, 2, 3]` 的元素是 `comptime_int`，直到某个槽位给出它们的类型
（[SYNTAX.md](./SYNTAX.md#整数字面量与编译期整数)）。

**限制**：不能在没有初始化的变量绑定中使用 `_`：

```yo
// 错误：无法推断长度
arr : Array(i32, _); // 不允许！
arr = [1, 2, 3];

// 正确：使用具体长度或立即初始化
arr := Array(i32, _)(1, 2, 3); // OK
```

### 数组赋值与复制

数组是值。元素为 `Copy` 的数组在赋值时被复制；其他元素的数组被移动，用 `.clone()` 复制它：

```yo
// 创建数组
arr1 := [i32(1), i32(2), i32(3)];
mut(arr2) := arr1; // arr2 是 arr1 的副本
// 修改 arr2
arr2(usize(0)) = i32(10);

assert(arr1(usize(0)) == i32(1), "arr1 unchanged");
assert(arr2(usize(0)) == i32(10), "arr2 modified");
```

更多数组示例请参阅 `tests/array.test.yo`。

## 代数数据类型 (ADT)

枚举是有若干变体的类型，每个变体有自己的字段。一个值持有其中一个变体，由隐藏的 `tag` 指明是哪一个。

一个值持有哪个变体，要到程序运行时才知道，所以载荷通过 [`match`](./PATTERN_MATCHING.md) 取得，它的其他分支说明值持有别的变体时怎么办。在有多个变体的枚举上写 `e.field` 是错误 E0411，错误的帮助信息会写出相应的 `match`。判断依据是声明的类型，而不是对该值已知的信息：`e := E.V(...)` 之后写 `e.field` 同样是此错误。

```yo
{ assert } :: import("std/assert");
Shape :: enum(Circle(radius : i32), Rect(w : i32, h : i32));
radius_or_zero :: (fn(s : &Shape) -> i32)(
  match(s, .Circle({ radius }) => radius.*, .Rect(..) => i32(0)) // s.radius 是 E0411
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
// 只有一个变体：不可能是别的变体，所以像结构体字段那样读写载荷。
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

在内存中，枚举是一个标签加上所持变体的载荷，大小按最大的载荷计算。只有一个变体的枚举也带标签，所以只包一个值的类型应写成
`newtype`，它没有开销。指针或句柄（`Rc`、`Arc`、`Box`）的 `Option` 没有标签：`.None` 就是空指针
（[FFI.md](./FFI.md#可能为空的指针)）。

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

// 使用记录作为变体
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

## 无字段的枚举

与 ADT 相同，但所有变体都没有字段。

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

变体可以写明自己的编号，即判别值（discriminant）：在 `enum(Low = 1, Mid, High = 10)` 中，`Mid` 是 2，比前一个变体大一。两个变体编号相同是错误。

## 联合体

```yo
MyNumber :: union(
  i : i32,
  j : f32
);
(mut(my_number) : MyNumber) = MyNumber(i : 10);
my_number.j = 1.2;
j := unsafe(my_number.j);
```

内存布局与下面的 C 代码相同

```c
union MyNumber {
  int i;
  float j;
};
```

## Newtype

`newtype(field : T)` 是恰好有一个字段、没有开销的结构体：运行时它就是被包装的值，编译期它是一个独立的类型，
相当于 Haskell 的 `newtype`。需要 newtype 的地方不接受 `T`，反之亦然：用 `UserId(value : 3)` 包装，用 `id.value` 读取。
方法、常量和 trait 实现与结构体一样写在 `impl` 中；派生了 `Copy` 的 newtype 才是 `Copy`。

**示例：**（见 `std/string/rune.yo`）：

```yo
rune :: newtype(
  char : u32
);
impl(
  rune,
  // 带验证的构造函数
  from_u32 : (fn(value : u32) -> Option(Self))(
    cond(
      ((value <= u32(0x10FFFF)) && ((value < 0xD800) || (value > 0xDFFF))) => .Some(Self(char : value)),
      true => .None
    )
  ),
  to_u32 : (fn(self : Self) -> u32)(self.char),
  is_ascii : (fn(self : Self) -> bool)(self.char <= u32(0x7F)),
  // 常量
  NUL : Self(char : 0x00),
  TAB : Self(char : 0x09),
  NEWLINE : Self(char : 0x0A),
  SPACE : Self(char : 0x20)
);
```

**使用场景：**

- 类型安全的 ID（UserId、OrderId 等）
- Unicode 字符（rune 包装 u32）
- 度量单位（Meters、Seconds、Dollars）
- 带验证的类型（Email、PhoneNumber、PositiveInt）
- 语义区分（Username vs Password）

**内存布局：**

```yo
UserId :: newtype(value : i32);
// size_of(UserId) == size_of(i32)
// 对应 C 代码：就是一个 i32，运行时没有结构体包装
```

## 私有成员

名称以 `_` 开头的结构体字段或 impl 方法是**私有的**，并由编译器强制执行。这样的成员只能在声明该类型（或该 impl）的模块以及该模块的**同目录兄弟模块**中读取、写入、调用、构造或解构。其余成员都是公开的。没有专门的关键字：下划线约定*就是*可见性规则。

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

另一个目录中的模块导入它：

```yo
// app/main.yo
{ Counter } :: import("../counter.yo");
c := Counter.new(String.from("clicks")).add(i32(2));
c.count(); // OK —— 公开方法
c.label; // OK —— 公开字段
c._count; // error[E0405]: Field "_count" of Counter is private to its declaring module
c._bump(i32(1)); // error[E0405]: Method "_bump" of Counter is private to its declaring module
Counter(_count : i32(9), label : c.label); // error[E0405]: Cannot construct Counter outside its declaring module: field "_count" is private
{ _count } := c; // error[E0405]: Cannot destructure field "_count" of Counter outside its declaring module: it is private
{ label } := c; // OK —— 只点名公开字段
```

由此推出的规则：

- 含有任何私有字段的类型需要为外部调用方提供构造函数（`Counter.new`），外部代码只能通过方法读取这种类型。取出所有字段的 `{ ... } := c` 同样会被拒绝，`match` 模式中写出私有字段也一样，所以私有字段不会从中泄漏。
- 要测试私有成员，把测试文件放在**模块旁边**（`counter.yo` 旁的 `counter.test.yo`）：兄弟模块可以访问它们，这正是 Rust 文件内 `#[cfg(test)] mod tests` 的对应形式；而放在其他目录的测试只能覆盖公开接口。`yo test <dir>` 会运行兄弟测试；普通构建把 `test(...)` 视为空操作。
- 兄弟模块规则让目录成为一个单元：`std/sync/condvar.yo` 可以调用 `std/sync/mutex.yo` 声明的 `_raw_handle_ptr` 方法，而 `std/thread.yo` 不行。
- 静态形式 `Counter._bump(c, i32(1))` 与实例调用受到完全相同的检查；泛型 `impl(generic(T), ...)` 提供的方法以该 impl 所在的模块为声明处。
- 以 `___` 开头的名称保留给编译器合成的成员，永远不算私有；位置标签 `_0`、`_1`……（元组形结构体）同样不算私有。
- 模块级绑定不受影响：无论绑定叫什么名字，`export(...)` 仍是模块对外发布内容的唯一控制。trait 的*签名*不是类型的成员，也不做检查。
- 枚举没有私有部分。名为 `_x` 的变体或载荷标签是 E0409；要隐藏枚举的各个情形，请导出一个包装它的 `newtype`：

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

其他模块用 `Level.low()` 构造 `Level`，用 `l.is_low()` 查询；在目录之外读取 `l._v` 是 E0405，而 `Repr` 没有导出。

运行 `yo explain E0405` 和 `yo explain E0409` 查看这些诊断。

## 集合

每种集合是 `std/collections` 的一个模块，是只有一个所有者的值：

| 类型 | 模块 | 是什么 |
| --- | --- | --- |
| `ArrayList(T)` | `array-list` | 在末尾增长的列表 |
| `Deque(T)` | `deque` | 环形缓冲区，两端操作都是 O(1) |
| `HashMap(K, V)` | `hash-map` | 哈希映射，没有顺序 |
| `OrderedMap(K, V)` | `ordered-map` | 保持键插入顺序的哈希映射 |
| `BTreeMap(K, V)` | `btree-map` | 按键排序的映射，支持区间 |
| `HashSet(T)` | `hash-set` | 哈希集合 |
| `BTreeSet(T)` | `btree-set` | 有序集合 |
| `PriorityQueue(T)` | `priority-queue` | 二叉堆：`pop` 给出最大的元素 |

`yo context std/collections/hash-map` 会列出这样一个模块提供的内容。

### 修改集合：修改方法接收 `&mut self`

所有会改变集合的方法都接收 `self : &mut Self`：`ArrayList`、`HashMap`、
`HashSet`、`Deque`、`BTreeMap`、`BTreeSet`、`PriorityQueue`、`OrderedMap`、
`HeaderMap` 和 `StringBuilder` 的修改方法（`push`、`pop`、`insert`、`remove`、
`clear`、`sort`、`retain`、`write_str` 等，也包括会取走缓冲区的
`StringBuilder.to_string`）。只读方法（`len`、`get`、`contains`、`iter` 等）
接收 `self : &Self`。

集合是值：复制要显式写 `.clone()`，写入克隆出的副本只会改变这个副本。由此得到以下规则：

- **填充列表的辅助函数用 `&mut` 接收它：** `fill :: (fn(out :
  &mut ArrayList(i32)) -> unit)(...)`。普通的 `out : ArrayList(i32)` 参数会把列表
  从调用方那里移走。
- **通过位置写集合的元素：** `rows(i).push(x)`、`m(k).push(x)`，
  `for(&mut xs, x => x.push(...))`，或
  `match(rows.get_mut(i), .Some(l) => l.push(x), .None => ())`。按值的 `for`
  会消耗集合，把每个元素交出去。
- **存放在映射或 `Option` 字段里的列表要先取出、修改、再存回：**
  `l := match(m.remove(k), .Some(v) => v, .None => ArrayList(T).new());
  l.push(x); m.insert(k, l);`，或者先 `self.f.take()`，再 `self.f = .Some(l)`。
- **两个持有者都要写入的列表是 `Rc(RefCell(ArrayList(T)))`**，通过
  `b.*.with_mut(l => l.push(x))` 写入：单独的 `Rc` 载荷是只读的（E0919）。往调用方
  保留的列表里记录内容的闭包，用 `{ &mut list }` 捕获来借用它。

### ArrayList

支持自动扩容的动态数组。

```yo
{ ArrayList } :: import("std/collections/array-list");
{ println } :: import("std/fmt");

main :: (fn() -> unit)({
  mut(list) := ArrayList(i32).new(); // 空列表

  // 追加元素
  list.push(i32(42));
  list.push(i32(100));
  println(`${list.len()} of ${list.capacity()}`);

  // 读取元素：`get` 借出它，`copied()` 取得副本
  match(
    list.get(usize(0)).copied(),
    .Some(value) => println(`first: ${value}`),
    .None => println("the list is empty")
  );

  list(usize(1)) = i32(150); // 写入元素

  // 移除最后一个元素
  match(
    list.pop(),
    .Some(value) => println(`popped: ${value}`),
    .None => println("the list is empty")
  );

  mut(sized) := ArrayList(i32).with_capacity(usize(10)); // 以初始容量创建
  sized.push(i32(1));

  // 清空并收缩
  list.clear();
  list.shrink_to_fit();
});
export(main);
```

### HashMap

键值对哈希映射。

```yo
{ HashMap } :: import("std/collections/hash-map");
{ println } :: import("std/fmt");

main :: (fn() -> unit)({
  mut(map) := HashMap(i32, i32).new();

  // 插入：键已存在时，返回旧值
  match(
    map.insert(i32(1), i32(100)),
    .None => println("a new key"),
    .Some(prev) => println(`replaced ${prev}`)
  );

  // 读取值
  match(
    map.get(&i32(1)).copied(),
    .Some(v) => println(`value: ${v}`),
    .None => println("no such key")
  );

  // 键是否存在？
  println(`${map.contains_key(&i32(1))}`);

  // 删除键
  match(
    map.remove(&i32(1)),
    .Some(v) => println(`removed ${v}`),
    .None => println("no such key")
  );

  println(`${map.len()} entries, empty: ${map.is_empty()}`);
  map.clear(); // 清空映射
});
export(main);
```

`entry(key)` 返回一个持有映射 `&mut` 借用的 entry，与 Rust 的 `entry` 相同；它的消耗方法只探查一次就找到键的槽位。`or_insert`、`or_insert_with` 与 `or_default` 消耗 entry，返回指向映射内部的 `&mut V`，它可以比 entry 活得更久；`and_modify` 对已存在的值运行闭包并返回 entry；`key()` 借出键。entry 或其结果在使用期间，映射不能经由其他途径使用。

```yo
{ HashMap } :: import("std/collections/hash-map");
{ String } :: import("std/string");

mut(counts) := HashMap(String, i32).new();
// 统计单词：第一次出现时插入 0，然后加 1
n := counts.entry(`apple`).or_insert(i32(0));
n.* = (n.* + i32(1));

// 对已存在的值运行闭包；不存在时插入
counts.entry(`apple`).and_modify(v => {
  v.* = (v.* + i32(1));
}).or_insert(i32(1));

// 只在键不存在时才构造值
_ := counts.entry(`pear`).or_insert_with(() => i32(10));
```

### HashSet

用于唯一值的哈希集合。

```yo
{ HashSet } :: import("std/collections/hash-set");
{ println } :: import("std/fmt");

main :: (fn() -> unit)({
  mut(set) := HashSet(i32).new();

  // 插入：返回元素是否为新元素
  println(`${set.insert(i32(42))}`);
  println(`${set.contains(&i32(42))}`); // 元素是否存在？
  println(`${set.remove(&i32(42))}`); // 删除元素

  // 集合运算
  mut(a) := HashSet(i32).new();
  a.insert(i32(1));
  a.insert(i32(2));
  mut(b) := HashSet(i32).new();
  b.insert(i32(2));
  b.insert(i32(3));
  println(`${a.union(&b).len()}`); // 并集: 3
  println(`${a.intersection(&b).len()}`); // 交集: 1
  println(`${a.is_subset(&b)}`); // 子集判断: false
});
export(main);
```

### BTreeSet

元素唯一的有序集合：遍历、`first`/`last` 与 `range` 都按元素的 `Ord` 顺序进行，所以无论插入顺序如何，每次运行的输出都相同。它具备 `HashSet` 的方法。`contains` 为 O(log n)；`insert` 与 `remove` 为 O(n)（底层数组需要移位），在最大端除外，所以由升序输入构建集合时每个元素的代价为 O(log n)。

```yo
{ println } :: import("std/fmt");
{ BTreeSet } :: import("std/collections/btree-set");

mut(set) := BTreeSet(i32).new();
set.insert(i32(30));
set.insert(i32(10));
set.insert(i32(20));
set.insert(i32(10)); // false：已经存在

// 按升序遍历：10、20、30
for(&set, x => println(`${x.*}`));

// 最小与最大的元素
match(set.first(), .Some(x) => println(`first: ${x.*}`), .None => ());
match(set.pop_last(), .Some(x) => println(`popped: ${x}`), .None => ());

// 半开区间内的元素：10、20
for(set.range(i32(5) .. i32(25)), x => println(`in range: ${x.*}`));

// 集合运算返回有序集合
other := BTreeSet(i32).from([i32(20), i32(40)]);
println(`union: ${set.union(&other).debug_string()}`); // {10, 20, 40}
println(`intersection: ${set.intersection(&other).debug_string()}`); // {20}
```

### 与 Rust 不同的名称

标准库沿用 Rust 的方法名（`push`、`pop`、`len`、`insert`、`contains_key`、`checked_add`、`Rc`、`Arc`、`Duration`）。下列类型和写法是有意与 Rust 不同的：

| Rust | Yo | 原因 |
| --- | --- | --- |
| `Vec<T>`、`vec![..]` | `ArrayList(T)`、`ArrayList(T).from([..])` | 数学中的向量大小固定，而这个类型会增长；std 中没有叫 `Vec` 的名字。 |
| `VecDeque`、`BinaryHeap` | `Deque`、`PriorityQueue` | 使用抽象类型的名字，而不是某一种实现的名字。 |
| `char` | `rune` | `char` 是 C 的 8 位类型，FFI 需要它。 |
| `Path`、`PathBuf`、`AsRef<Path>` | 一个拥有所有权的 `Path`；路径参数是 `&P`，`P <: ToPath`（`std/path`），所以 `fs.read_to_string("a.toml", io)`、`(&name, io)` 与 `(&path, io)` 都可以 | 没有非定长的路径视图，所以转换会构造一个 `Path`（`to_path()`）。 |
| `PartialEq`/`Eq`、`PartialOrd`/`Ord` | `Eq(T)`、`Ord(T)` | 浮点数带有全序的 `cmp`，因此不做拆分。需要全序的代码调用 `cmp`；比较运算符是类型自身的运算，在浮点数上是偏序。 |
| `Not` | `LogicalNot` / `BitNot` | Rust 的一个运算符在 Yo 中是两个：`!` 是 `LogicalNot`，只用于 `bool`（数值判零写 `x == 0`）；`~` 是 `BitNot`。 |
| `collect::<Vec<_>>()`、`parse::<i32>()`、`into()` | `it.collect(ArrayList(i32))`、`s.parse(i32)`、`x.into(i64)` | 类型是一个参数：Yo 不会根据结果类型推断。 |
| `u8::try_from(n)`、`n.try_into()` | `n.try_into(u8)`、`u8.try_from(n)` | 返回 `Result(u8, TryFromIntError)`；`u8(n)` 则是截断。 |
| `lock()`、`borrow()` / `borrow_mut()`、`Cell` | `m.with_lock(v => ..)`，`RefCell` 的 `c.with(v => ..)` / `c.with_mut(v => ..)` | 访问限定在闭包内；没有守卫，也没有锁中毒。 |
| `io::Result<T>`、`thread::spawn`、`JoinHandle<T>` | `Result(T, IoError)` 与 `io : Io`、`Thread(T).spawn((io : Io) => ..)`、`t.join()` | I/O 和线程是作为参数传入的能力。 |
| `sync::Weak`、`atomic::Ordering` | `ArcWeak`、`MemoryOrder` | prelude 是一个扁平的命名空间：`Weak` 和 `Ordering` 已被占用。 |
| 基于 `u64` / `u128` 的 `Duration` | 基于 `i64` 的 `Duration`，`as_millis() -> i64` | 没有 128 位整数，并且负的时间跨度可以表示。`sleep`、`timeout` 与 `wait_timeout_with` 对负的时间跨度不作等待。 |
| `serde_json::from_str`、`to_string` | `parse`、`stringify`（`json`、`toml`） | 所有文本格式使用同一对动词。 |
| `num_bigint::BigUint`（一个 crate） | `BigNat`（`std/big-nat`） | 用值域命名：没有符号、没有宽度的自然数；`BigInt` 留给有符号类型。 |
| `x.sqrt()`、`f64::consts::PI`、`f64::MAX` | `import("std/math");`，然后写 `x.sqrt()`、`f64.PI`、`f64.MAX` | 该导入会注册浮点方法和常量；此模块不导出任何名称。 |

无法解析的 Rust 名称（E0401）会在帮助信息中给出对应的 Yo 写法及其 import。

## 大自然数

`BigNat`（`std/big-nat`）是没有宽度的无符号整数：0、1、`2^65536` 都能表示。它的运算符和失败规则与整数相同，
而且不会溢出。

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

没有大整数字面量。值可以来自整数：五种无符号类型用 `BigNat.from(v)`，十种整数类型都可以用
`BigNat.try_from(v)` 或 `v.try_into(BigNat)`（负值得到 `.Err(TryFromIntError.OutOfRange)`）。也可以来自文本：
`s.parse(BigNat)` 或 `BigNat.from_str_radix(s, radix)`。常量是 `BigNat.zero()`、`BigNat.one()` 和
`BigNat.default()`。

| 运算 | 写法 | 无法给出结果时 |
| --- | --- | --- |
| 算术 | `a + b`、`a - b`、`a * b`、`a / b`、`a % b`；`a.add(&b)`、`a.sub(&b)`、`a.mul(&b)`、`a.div(&b)`、`a.rem(&b)`、`a.div_rem(&b)` | 减到零以下的 `-` 和除数为零的 `/`、`%` 会陷入（trap），与 `u64` 相同 |
| checked 与 saturating 形式 | `a.checked_sub(&b)`、`a.saturating_sub(&b)`、`a.checked_div(&b)`、`a.checked_rem(&b)` | 得到 `.None`；`saturating_sub` 得到零 |
| 位运算 | `a & b`、`a \| b`、`a ^ b`、`a << n`、`a >> n`（`n : u32`）；`a.and(&b)`、`a.or(&b)`、`a.xor(&b)`、`a.shl(n)`、`a.shr(n)`、`a.bits()` | 移位次数没有上限；没有 `~` |
| 幂与最大公约数 | `a.pow(exp)`（`exp : u32`，`pow(0, 0)` 为 1）、`a.gcd(&b)`（`gcd(0, 0)` 为 0） | |
| 比较 | `==`、`!=`、`<`、`<=`、`>`、`>=`、`a.cmp(&b)`、`a.is_zero()` | |
| 输出文本 | `${a}`、`a.to_string()`、`a.to_str_radix(radix)`（2..=36，小写）；`${a:x}`、`${a:#X}`、`${a:b}`、`${a:o}`、`${a:+}`、`${a:>40}`、`${a:020}` 与整数相同 | 基数不在 2..=36 内时陷入 |
| 读入文本 | `s.parse(BigNat)`、`BigNat.from_str_radix(s, radix)`：可选的 `+`，然后是小于基数的数字 | `ParseIntError`：`Empty`、`InvalidDigit`、`InvalidRadix` |
| 转为整数 | 十种整数类型都可以用 `a.try_into(u8)`、`u8.try_from(a)` | `.Err(TryFromIntError.OutOfRange)` |

`BigNat` 拥有它的数字。`b := a` 会移动它，`a.clone()` 会复制它：它不是 `Copy`。它实现了 `Eq`、`Ord`、
`Hash`（可作为 `HashMap` 的键）、`Display`、`Debug`（十进制数字）、`Default`、`One`、`Send` 和 `Sync`。
运算符按值接受操作数（所有运算符 trait 都是如此），所以 `(a + b) == c` 会用掉 `a` 和 `b`。要保留操作数，
可以调用借用参数的具名方法（`a.add(&b)`），或者先克隆（`a.clone() + b.clone()`）。

算法都是教科书算法：乘法和 Knuth 除法的代价是 32 位 limb 个数的 O(n·m)，与文本之间的转换是数字位数的平方级。
`scripts/big-nat-oracle.py` 在每次 CI 运行时用 CPython 的 `int` 检查这些运算。它没有经过证明。
