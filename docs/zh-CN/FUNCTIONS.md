# 函数

函数的声明与调用：参数模式与引用、命名参数与默认参数、`never`、泛型与约束、偏应用、
类型方法以及 `recur`。闭包见 [CLOSURES.md](./CLOSURES.md)，trait 见
[TRAITS.md](./TRAITS.md#定义与实现-trait)；调用对所有权的影响见
[OWNERSHIP_AND_BORROWING.md](./OWNERSHIP_AND_BORROWING.md)。

## 函数声明

函数用 `::` 运算符声明为编译期定义，或用 `:=` 声明为运行时值。

模块级的 `::` 定义、`impl(...)` 注册与 `derive(T, ...)` 语句的先后顺序无关紧要：函数可以调用文件中稍后定义的函数、以自己的名字递归、或使用 `impl` 或 `derive` 位于其下方的方法。import、pragma 与运行时全局变量仍保持源码顺序。参见[定义顺序](./MODULES.md#定义顺序)。

```yo
// 带显式类型的函数声明
// 函数类型写作 fn(args...) -> return_type
add :: (fn(x : i32, y : i32) -> i32)(
  x + y // 函数体
);
// 一个定义就是把函数类型应用到函数体上
// 也可以先写类型，再写函数体
comptime(add2) : (fn(x : i32, y : i32) -> i32);
add2 = _(x + y); // 这里的 `_` 从 `add2` 推断函数类型
// 或者用匿名函数定义函数体
comptime(add3) : (fn(x : i32, y : i32) -> i32);
add3 = ((a, b) -> (a + b)); // 类型从用法推断。可以使用不同的参数名
// 带显式返回类型
multiply :: (fn(x : i32, y : i32) -> i32)({
  return(x * y); // 显式返回
});

// 最后一个表达式即为返回值
divide :: (fn(x : i32, y : i32) -> i32)(x / y);

// 函数可以接受 `comptime` 参数并返回 `comptime` 值，如 Type：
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

## 参数模式

| 参数 | 函数得到 | 调用 |
| --- | --- | --- |
| `x : T` | 自己的值：`T` 是 `Copy` 时是副本，否则是调用方移过来的值 | `f(x)` |
| `x : &T` | 可以读取的引用 | `f(&x)` |
| `x : &mut T` | 可以读写的引用，期间没有别人使用这个位置 | `f(&mut x)` |

通过引用读写值要写 `.*`；字段、方法和元素则不需要：

```yo
Counter :: struct(n : i32);
bump :: (fn(x : &mut i32) -> unit)({
  x.* = (x.* + i32(1)); // 不带 `.*` 的 `x = …` 是错误 E0926
});
total :: (fn(c : &Counter, more : &i32) -> i32)(c.n + more.*);
```

引用、引用会冻结什么以及存活多久，见
[OWNERSHIP_AND_BORROWING.md](./OWNERSHIP_AND_BORROWING.md#函数与参数)。

**模式是函数类型的一部分。** `fn(x : &mut i32) -> unit`、`fn(x : &i32) -> unit` 和 `fn(x : i32) -> unit` 是三种类型，
函数值只能放进模式相同的槽位：带类型的名字、实参、字段、结果或 `dyn(...)`。闭包字面量采用它所在槽位的模式。
函数类型中的每个参数都有标签：写 `Fn(v : &T) -> R`，不写 `Fn(&T)`。

```yo
bump :: (fn(x : &mut i32) -> unit)({
  x.* = (x.* + i32(1));
});
(f : (fn(x : &mut i32) -> unit)) = bump; // OK
(g : (fn(x : i32) -> unit)) = bump; // error[E0601]: Incompatible types
```

有一种成员可以与它的 trait 不同：声明为 `self : &mut Self` 的方法，在类型是 `Copy` 时可以用 `self : Self` 实现。
对其他类型这是错误 E0602，因为经由 trait 的调用传入的是借用，成员无法把值从中取出。

参数名不能被赋值，也不能以 `&mut` 借出：先绑定它，`mut(y) := x;`。

### 签名中的来源

返回引用的函数，或返回值中含有引用的函数，用**来源**（origin）说明结果借自哪里：`&(T, p)` 是指向 `p` 的 `&T`。

- **参数的名字** 就是一个来源：`-> &(i32, s)` 借自 `s`，结果存活期间调用方仍可写入其他实参。不写来源的 `-> &i32`
  可能借自每一个引用参数。
- **来源参数** 用种类 `Origin` 声明：`generic(p : Origin)`。只对来源泛型的函数只编译一次。
- **并集** 写成元组：`&(T, (p, q))`。
- **`static`** 是在整个程序期间都存在之物的来源：字面量、`::` 常量、不可变的模块级绑定。`-> &(str, static)` 不借用任何东西。
- 函数体按它声明的结果检查：指向另一个参数的引用是 E0923，指向局部变量或按值参数的引用是 E0912。
- 除 `static` 外，来源不会让类型变得不同：`fn(v : &(i32, p)) -> i32` 就是类型 `fn(v : &i32) -> i32`。
- 闭包类型的结果 `Fn(s : &T) -> &U` 借自这次调用的实参。在那里交回自己所捕获位置的闭包是 E0923。

```yo
first :: (fn(generic(p : Origin), v : &(i32, p)) -> i32)(v.*);
sum :: (fn(generic(p : Origin, q : Origin), a : &(i32, (p, q)), b : &(i32, q)) -> i32)(a.* + b.*);
Pair :: struct(a : i32, b : i32);
first_of :: (fn(generic(p : Origin), s : &(Pair, p)) -> &(i32, p))(&s.a);
second_of :: (fn(s : &mut Pair) -> &mut(i32, s))(&mut s.b);
```

持有引用的类型，以及被返回或存储的借用的规则，见
[OWNERSHIP_AND_BORROWING.md](./OWNERSHIP_AND_BORROWING.md#返回与存储引用来源)。

### 运算符的操作数

运算符是方法，由它的 trait 说明如何接收操作数。`==`、`<` 等比较（`Eq`、`Ord`）借用两个操作数，所以 `a == b` 之后它们仍可使用。
算术、位运算和一元运算符（`Add` 到 `Shr`、`Neg`、`LogicalNot`、`BitNot`）与 Rust 一样按值接收：`Copy` 操作数被复制，
其他操作数被移动，所以 `s + t` 会用掉两个字符串，而模板 `${s}${t}` 只读取它们。impl 照写其 trait 的模式：

```yo
Money :: struct(cents : i64);
derive(Money, Copy, Clone);
impl(Money, Add(Money)(Output : Money, (+) : (fn(lhs : Self, rhs : Self) -> Self.Output)(Money(cents : (lhs.cents + rhs.cents)))));
impl(Money, Eq(Money)((==) : (fn(lhs : &Self, rhs : &Self) -> bool)(lhs.cents == rhs.cents)));
```

方法按值接收 `self` 的 trait（`Add`、`Neg` 等）没有 `Dyn` 形式（E0614）。

## 调用处的借用标记

被借出的实参在调用处也要标记，这样 `show(&s)`（借用）与 `take(s)`（移动）读起来就不一样：`&x` 把 `x` 借给 `&T` 参数，`&mut x` 把位置 `x` 借给 `&mut T` 参数。方法接收者直接书写（`s.len()`），继续传递的借用参数或局部借用也直接书写（它本身已持有借用）。

```yo
swap(&mut x, &mut y);
show(&s); // s 仍可使用
take(s); // 被移动
```

- 裸的位置传给 `&T` 或 `&mut T` 参数是 E0914，其帮助信息给出 `&x` 或 `&mut x`；在按值参数处写标记同样是 E0914。
- 临时值、字面量、闭包和运算符的操作数不写标记。
- 类型是类型参数的按值参数也接受 `&x`，此时类型参数就是引用：对于
  `id :: (fn(generic(T : Type), v : T) -> T)(v)`，`id(&x)` 借出 `x` 并返回指向它的引用。
- `&x` 得到引用，从不得到裸指针。不安全代码所需的地址是 `addr_of(x)`。

## 命名参数

Yo 中的命名参数必须按照函数签名中定义的顺序提供：

```yo
add :: (fn(x : i32, y : i32) -> i32)(x + y);

add(3, 4); // OK：位置参数
add(x : 3, y : 4); // OK：正确顺序的命名参数
add(3, y : 4); // OK：混合使用（先位置后命名）
add(y : 4, x : 3); // error[E0615]：标签的顺序与参数不同
```

## `never` 类型

`never` 是不会正常结束的表达式的类型：调用一个声明为 `-> never` 的函数。它可以流入任何类型，因此一个发散的分支适配其他分支产生的任何类型；除 `never` 本身外，没有类型能流入 `never`：

```yo
{ panic } :: import("std/assert");

die :: (fn(msg : &str) -> never)(panic(`fatal: ${msg}`.as_str()));

pick :: (fn(flag : bool) -> i64)({
  x := cond(flag => i32(3), true => die("unreachable")); // x : i32
  i64(x)
});
```

函数体可能正常结束的 `-> never` 函数会被拒绝（E0604）。

标准库的终止函数都是 `-> never`：`std/assert` 的 `panic`、`std/process` 的 `exit`，以及 libc 的 `exit`、`_Exit`、`quick_exit` 和 `abort`。因此 `.None => panic("no value")` 可以放在必须产生值的分支里。

## 默认参数值

默认参数值可以使用 `?=` 语法定义：

```yo
create_user :: (fn(name : String, (age : i32) ?= i32(18)) -> User)(
  User(name : name, age : age)
);

create_user(name : `Alice`); // 使用默认值：age=18
create_user(name : `Bob`, age : i32(30)); // 显式指定 age
```

默认值必须是**编译期已知的值**：编译器在函数定义处记录一次，每当调用省略该参数时就传入这个值。判断标准是整个值是否已知，而不是参数的类型是什么：

```yo ignore
(n : i32) ?= i32(18)                    // ✅ 字面量
(alloc : Option(Allocator)) ?= .None    // ✅ 无载荷的变体：只有标签，是常量
(alloc : Allocator) ?= Allocator.global() // ❌ 含有全局变量的地址，链接时才确定
(x : i32) ?= seven()                    // ❌ 需要一次调用：在定义处报错 E1105
```

默认值中的名字在函数定义处解析，而不是在调用处：即使调用方有自己的 `K`，默认值 `K` 读到的也是定义模块的 `K`。

如果自然的默认值需要运行时计算，就把默认值设为 `.None`，在函数体里再决定。这样省略的参数读作“未提供”，而不是某个哨兵值：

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

调用方要显式写 `.Some(...)`：`T` 不会被自动包装成 `Option(T)`。

默认值属于一个声明的名字：函数定义，或 `extern` 声明（`"C"` 与 `"Yo"` 都一样）。调用这个名字时可以省略该参数，编译器把默认值作为普通参数传入，所以 C 函数像接收其他参数一样接收它：

```yo ignore
extern("C", open_file : (fn(path : *u8, (flags : i32) ?= i32(0)) -> i32));

a := unsafe(open_file(p));                 // C: open_file(p, 0)
b := unsafe(open_file(p, flags : i32(2))); // C: open_file(p, 2)
```

通过函数值、字段或函数类型参数的调用要传入每一个参数。写在没有调用能使用的位置的默认值是错误 E1107：参数或字段的 `fn` 类型中、trait 方法要求的参数上，以及可变参数签名中（可变参数调用无法区分省略的参数和可变参数）。对契约而言，省略的参数同样是默认值：被调用方的 `requires` 与 `ensures` 看到的就是它的值。

### 调用方的位置

`source_location()` 是它被书写的位置，类型为 `SourceLocation`：一个预导入（prelude）结构体，字段为 `file : &(str, static)`、`line : u32` 和 `column : u32`（均从 1 开始）。它是 `Copy` 的，打印为 `file:line:column`。`file` 是相对于该文件所在包根目录的路径（标准库为 `std/...`）；以相对路径指定的入口文件则保持输入时的写法。

`caller_location()` 是一次调用的位置。它只能作为运行时 `SourceLocation` 参数的完整默认值书写，每个省略该参数的直接调用都会传入自己的文件、行和列：

```yo
{ println } :: import("std/fmt");

check :: (fn(ok : bool, (loc : SourceLocation) ?= caller_location()) -> unit)(
  cond(ok => (), true => println(`check failed at ${loc}`))
);

main :: (fn() -> unit)({
  check(false); // 打印这次调用的文件、行和列
});
export(main);
```

包装函数把自己的 `loc` 传下去，即可报告它自己的调用方：

```yo ignore
check_positive :: (fn(n : i32, (loc : SourceLocation) ?= caller_location()) -> unit)(
  check(n > i32(0), loc)
);
```

位置是普通的运行时参数，因此泛型辅助函数不会按调用处特化。通过函数值、`Fn` 参数或 `Dyn` 的调用要显式传入该参数，因为函数类型不携带默认值。在其他任何位置（函数体、常量、`comptime` 参数的默认值、包裹它的默认值）使用 `caller_location()` 都是错误 E1108。

标准库的 `panic`、`assert` 系列以及 `Option`/`Result` 的 `unwrap`/`expect` 接受的正是这个参数，因此它们的失败指向你的调用处；你自己的辅助函数把自己的 `loc` 传下去，即可同样报告它的调用方。

## 泛型函数

你可以使用 `generic` 来定义泛型函数：

```yo
identity :: (fn(generic(T : Type), arg : T) -> T)(arg);

x := identity(12); // 类型推断：x: i32
y := identity(true); // 类型推断：y: bool
```

类型是普通的编译期实参。`comptime` 与 `generic` 的区别在于由谁提供它：

| 签名中的写法         | 由谁提供 `T`                         | 调用示例       | Lean 4 中的写法 |
| -------------------- | ------------------------------------ | -------------- | --------------- |
| `comptime(T) : Type` | 调用方写出                           | `none_of(i32)` | `(α : Type)`    |
| `generic(T : Type)`  | 编译器根据其他实参或期望类型推断得出 | `identity(12)` | `{α : Type}`    |

```yo
none_of :: (fn(comptime(T) : Type) -> Option(T))(.None);

n := none_of(i32); // T = i32，由调用方写出
```

调用方仍然可以显式写出 `generic` 实参，如下文的 `mk(generic(bool))`。

泛型函数体在特化时做类型检查：每个实例化处，函数体的结果都必须与声明的返回类型一致
（`(fn(generic(T : Type), x : T) -> i32)(true)` 在第一次调用处报 E0604）。

泛型函数体还会在定义处依照其签名检查一次：类型变量只提供其 `where(...)` 约束（及这些约束的父 trait）
所声明的东西。运算符（`x + y` 需要 `Add(T)(Output :: T)`，`x == y` 需要 `Eq(T)`，`x < y` 需要
`Ord(T)`）、方法（`x.clone()` 需要 `Clone`）、`T.member`（`T.default()` 需要 `Default`）以及调用
`where` 要求 `T` 满足某约束的函数，都需要相应的约束。没有任何 trait 提供 `T` 的字段、`T` 值的数值转换
或 `T(...)`；类型为 `T` 的整数字面量写作 `T.from_int_literal(0)`，并要求 `T <: FromIntLiteral`。没有
约束提供的用法是错误 E0634，无论该函数是否被调用；函数体中每一处这样的用法都会报告。
`yo fix <path> --generic-bounds` 会写出它能确定的约束。

```yo
add :: (fn(generic(T : Type), x : T, y : T, where(T <: Add(T)(Output :: T))) -> T)(x + y);
```

`duck(T)` 子句与 `where(...)` 写在一起，每个类型参数写一个：函数体对它所指参数的使用改为在每次实例化时
检查；该参数的 `where` 约束仍然适用。函数签名、类型构造器签名和 `impl`
头部都接受它（`impl(generic(T : Type), duck(T), Soa(T), ...)`）。它所指的必须是该签名声明的类型参数：
`generic(...)` 中的类型参数或 `comptime(T) : Type` 参数。值参数、值或来源参数、未声明的名字、空的
`duck()` 以及 trait 成员的 `Self` 都报 E0629。`duck` 具有传染性：在定义处检查的函数体不能把自己的类型
变量传给被调用方的 `duck` 参数（E0634）；调用方要为该变量写上自己的 `duck(...)`。针对 `duck` 参数的
blanket impl（`impl(generic(U : Type), duck(U), U, ...)`）不向在定义处检查的函数体提供任何东西：这样的函数体要把
该 impl 的 trait 声明为约束（`where(T <: Tr)`），若是固有成员，则为它的类型变量写上自己的 `duck(...)`。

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

在一次调用中，一个类型参数只代表**一个**类型，由调用的实参共同决定，与实参顺序无关：

```yo
pair_same :: (fn(generic(A : Type), x : A, y : A) -> A)(x);
pair_same(i32(3), i32(4)); // A = i32
pair_same(String.from("a"), i32(2)); // E0601：A 由实参 1 得到 String，由实参 2 得到 i32

apply :: (fn(generic(T : Type), f : Impl(Fn(x : T) -> T), v : T) -> T)(f(v));
apply(x => (x + i32(1)), i32(3)); // 4 —— 闭包在 `v` 确定 T = i32 之后才检查
apply(x => true, i32(3)); // E0604：闭包体是 bool，而 T 是 i32
```

随后，每个实参都按类型参数代入之后的形参类型检查，与直接写出该类型时相同：

```yo
or_else :: (fn(generic(A : Type), x : Option(A), other : A) -> A)(match(x, .Some(v) => v, .None => other));
or_else(.Some(i32(1)), i32(2)); // 1
or_else(.Some("a"), i32(2)); // E0601：A 是 i32，所以 `x` 需要 Option(i32)
or_else(i32(1), i32(2)); // E0601：i32 不是 Option(i32)
```

闭包（`=>`）或函数字面量（`->`）实参最后检查，对照的是其他实参已经解出的参数类型。只出现在结果中的类型参数由期望类型确定；没有期望类型时报 E0613：

```yo
mk :: (fn(generic(T : Type)) -> Option(T))(.None);
(x : Option(i32)) = mk(); // 由类型标注得到 T = i32
y := mk(generic(bool)); // 显式给出 T = bool
z := mk(); // E0613：无法推断 T
```

trait 的实参不会确定类型参数：在 `hand :: (fn(generic(T : Type), s : &mut Impl(Sink(T))) -> Impl(FnMut(a : T) -> unit))`
中，没有哪个实参的类型里出现 `T`，所以 `hand(&mut k)` 也是 E0613。写出它，`hand(generic(i32), &mut k)`，或者再加一个类型为
`T` 的参数。

写出的类型实参按顺序对应各个类型参数，方法调用与函数调用相同；`_` 表示该参数仍由推断得出。写出的实参不会被丢弃：
与接收者或某个实参所确定的类型不一致时是 E0601，多于函数的类型参数个数时是 E0603：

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
  // s.sizes(generic(bool), true) 是 E0601：接收者确定 A 为 i64
});
export(main);
```

`generic(...)` 参数不能使用作用域内某个类型参数的名字（E0412）：包括成员所在 `impl` 的（上例中的 `T`）、所在 trait
或类型构造函数的，以及外层泛型函数的。模块级定义的类型或值不是类型参数，参数可以使用它们的名字。

`comptime(x) : T` 参数按其**值**特化，因此实参必须在编译期已知——字面量、`::` 常量或 comptime 函数的结果。
运行时值是错误：

```yo
scale :: (fn(comptime(factor) : i32, x : i32) -> i32)(factor * x);
scale(3, n); // 正确
scale(i32.default(), n); // error[E1101]: Parameter `factor` is `comptime` and requires a compile-time argument
```

泛型函数是编译期值：只有调用才会实例化它。把它的名字裸放在需要运行时值的位置（实参、`:=`、结构体字段、返回值、`dyn(...)`）时，它还没有确定的
`T`。若有期望的函数类型，这是 E0601，help 会写出调用它的闭包；若没有，则是 E0613。用 `::` 绑定可以让名字保持泛型：

```yo
_len :: (fn(generic(T : Type), xs : &T) -> usize)(usize(7));
apply :: (fn(x : &i32, body : Impl(Fn(v : &i32) -> usize)) -> usize)(body(x));
apply(&x, _len); // E0601, help: pass a closure that calls it: `v => _len(v)`
apply(&x, v => _len(v)); // OK：这次调用在 T = i32 上实例化 `_len`
h := _len; // E0613: cannot infer `T` of `_len`
g :: _len; // OK：`g` 就是这个泛型函数本身
```

带有 `Impl(...)` 参数的函数，如 `(fn(f : Impl(Fn(a : i32) -> i32)) -> i32)`，在该参数上是泛型的：每次调用都按实参的类型生成一个函数。上面的两个错误和
`::` 的用法对它同样适用。（`Impl(Future(...))` 参数在每次调用中都是同一种指针，不会使函数成为泛型函数。）

每个实例化只特化一次，在已处于进行中的实例化上的递归调用会复用它。在不断增长的实例化上递归的函数（在 `N` 上的 `up` 调用 `up(generic(N + 1), …)`，或在 `T` 上的 `grow` 调用
`grow(Option(T).Some(v))`）永远到不了进行中的实例化，因此同一函数嵌套特化 128 层后，这次调用就是 E1106，并指出第一个和当前的实例化。该计数按函数统计，包括相互递归，且没有选项可以调整。请在同一个 `T` 上递归，把增长的部分擦除到 `Box(Dyn(Tr))` 之后，或者把很深的计数改为运行时参数。

只涉及编译期值（`generic` 参数、`comptime` 参数、`::` 常量）的 `requires` 子句在编译调用时判定：结果为 `false` 时拒绝该调用（E1109），为 `true` 时实例中不留任何运行时检查。涉及运行时参数的子句在入口处检查。

```yo
second :: (fn(generic(N : usize), a : &Array(i32, N), requires(N > usize(1))) -> i32)(a(usize(1)));
a := [i32(7), i32(8)];
second(&a); // 正确：N = 2
b := [i32(7),];
second(&b); // error[E1109]: The `requires` clause `N > usize(1)` of `second` is false at this call with N = 1.
```

## 类型约束

你可以使用 `where` 子句在泛型参数上添加类型约束：

```yo
add :: (fn(generic(T : Type), x : T, y : T, where(T <: Add(T))) -> T)(x + y);
```

`where` 子句可以指定多个约束：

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

约束中的关联类型绑定会绑定泛型参数：下面的 `A` 由实参的 `Iterator` impl 确定，函数体可以使用它，
也可以在该参数上调用以 blanket impl 提供的组合子（`fold`、`map`、`collect` 等）。约束可以提到它所约束的参数本身
（`A <: Add(A)`），这个约束会在 `A` 绑定之后检查：

```yo
sum :: (fn(generic(I : Type, A : Type), it : I, zero : A, where(I <: Iterator(Item :: A)), where(A <: Add(A))) -> A)(
  it.fold(zero, (acc, x) => (acc + x))
);
total := sum(list.into_iter(), i32(0)); // A = i32
```

只由 `Fn` 约束的结果确定的参数（`where(F <: (Fn(item : A) -> J))` 中的 `J`）从闭包实参的函数体类型绑定。
关联类型不匹配时，错误会指出是哪一个：`Type ArrayListIntoIter(String) does not implement required trait
Iterator: its associated type Item is String, not i32.`

### 由类型结构回答的约束

有几个约束由编译器根据类型的结构回答，不需要 `impl`：

- `Send` 与 `Sync`：值可以移动到另一个线程，或与另一个线程共享（[PARALLELISM.md](./PARALLELISM.md)）。
  含有裸指针的类型两者都没有，除非作者用 `unsafe(impl(T, Send()))` 作出担保。
- `Escapable`：值不持有引用，所以可以比任何借用活得更久。引用、持有引用的类型、以 `&` 捕获的闭包和带借用的 future
  都不是 `Escapable`。`Rc.new` 与 `Arc.new` 要求它，不满足的调用是 E0909。
- `TrivialDrop`：值被丢弃时什么也不运行（[EXPLICIT_ALLOCATORS.md](./EXPLICIT_ALLOCATORS.md#trivialdropreset-可以遗忘的值)）。

## 使用 `_` 进行偏应用（Partial Application）

多参数类型构造器可以使用 `_` 作为占位符进行偏应用。这会创建一个参数更少的新类型构造器：

```yo
// Result 的 kind 是：(Type, Type) -> Type
// 偏应用固定一个参数：
IntResult :: Result(_, i32); // kind: Type -> Type
StrOkResult :: Result(&(str, static), _); // kind: Type -> Type
// 像任何类型构造器一样使用：
(r : IntResult(bool)) = .Ok(true); // = Result(bool, i32)
(r2 : StrOkResult(i32)) = .Err(i32(404)); // = Result(&(str, static), i32)
```

偏应用**仅**适用于编译期函数（返回类型为 `comptime` 的函数），不能用于运行时函数。

```yo
// 类型构造器（返回 comptime(Type)）：
IntResult :: Result(_, i32); // kind: Type -> Type
// 编译期值函数（返回 comptime(i32)、comptime(bool) 等）：
add :: (fn(comptime(x) : i32, comptime(y) : i32) -> comptime(i32))(x + y);
add1 :: add(i32(1), _); // fn(comptime(y) : i32) -> comptime(i32)
result :: add1(i32(2)); // 3
```

偏应用的类型构造器可以作为 HKT generic 参数使用：

```yo
IntResult :: Result(_, i32);
// IntResult 的 kind 是 Type -> Type，所以可以传给参数
// `F : (fn(comptime(T) : Type) -> comptime(Type))`（见 ADVANCED_TYPES.md）
```

## 类型方法

`impl(T, name : (fn(...) -> R)(body))` 为类型定义方法。第一个参数是 `self` 的方法在值上调用：`p.area()`；
没有 `self` 的方法在类型上调用：`Point.new(...)`。`Self` 就是该类型本身。

```yo
import("std/math"); // 为 f64 提供 `sqrt`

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
p.move_by(3, 4); // 接收者直接书写，按方法的要求借出
d := p.distance_from_origin(); // 5.0
```

类型实现某个 trait 之后，trait 的方法也这样调用（[TRAITS.md](./TRAITS.md)）。

### 调用会找到哪个方法

`x.m()` 查看名为 `m` 的方法，取接收者能由 `x` 填充的第一个，顺序是：`x` 本身（`self : Self`）、借出的 `x`
（`self : &Self`、`self : &mut Self`），以及 `x` 是引用时它所指的值。所以在拥有的列表上，`xs.into_iter()`
找到按值接收列表的方法并消耗它，而 `(&xs).into_iter()` 从引用开始，借出它。

- 同一步中，固有方法优先于 trait 的方法。同一步中有两个 trait 方法是 E0616：请写明 trait，`(C <: Tr).m(c)`。
- 在泛型函数体中，类型为 `T` 的值只有 `T` 的约束所提供的方法，不管调用时的类型还有什么。
- **impl 的类型可以是引用。** `impl(C, Tr(...))`、`impl(&C, Tr(...))` 与 `impl(&mut C, Tr(...))` 是三个 impl，
  第二个中的 `Self` 是 `&C`。`&C` 上的 impl 与覆盖它的 blanket impl 并存是 E0612。
- **两个引用按所指的值比较。** `T` 有 `Eq`、`Ord`、`Hash` 时，prelude 也把它们给 `&T`，`std/fmt` 对 `Display` 与 `Debug`
  同样处理。所以 `ra == rb` 与 `ra < rb` 可以用在两个引用上；引用与值不能直接比较（`ra == c` 是 E0926），应写作 `ra.* == c`。

### 通过类型调用方法

方法也可以在它的类型上调用，此时接收者作为第一个实参：`Point.distance_from_origin(&p)` 就是 `p.distance_from_origin()`。泛型类型也可以这样调用，既可以写出类型实参（`Rc(i32).clone(&b)`），也可以省略（`Rc.clone(&b)`）。省略时，类型实参从第一个实参推断，而它本身必须是该类型构造器的一个实例，就像 Rust 推断 `Rc::clone(&w)` 的 `T` 一样。这对任何泛型结构体或枚举都适用，不限于 prelude 的包装类型。

静态方法（第一个参数不是 `Self` 的方法）则从它的实参推断：凡是参数的声明类型提到了 impl 的类型参数的实参，都会绑定它们，所以 `Pair.make(i32(1), true)` 就是 `Pair(i32, bool).make(i32(1), true)`，`Rc.new(x)` 就是 `Rc(X).new(x)`。嵌套也可以（参数 `xs : ArrayList(T)` 收到 `ArrayList(String)` 时绑定 `T := String`），字面量绑定它的默认类型（`Rc.new(42)` 是 `Rc(i32)`）。闭包字面量、枚举简写 `.X`、`dyn(...)` 值和取默认值的实参不绑定任何东西，调用结果被期望的类型也从不提供它们：`Rc.new(.None)`、没有实参的调用（`ArrayList.new()`）以及没有实参提到的类型参数都会报 E0613，其帮助信息是写出类型实参（`Rc(Option(i32)).new(.None)`）。两个实参把同一个参数绑定到不同类型会报 E0601，实参同时适配两个 impl 会报有歧义的 E0613。对于第一个参数是 `Self` 的方法（`self : &Self`、`lhs : &Self`），第一个实参不是该构造器的实例会报 E0613，错误信息会给出该实参的类型。

接收者可以像其他实参一样带标签（`Pair.first(self : p)`），构造器也可以带模块限定（`m.Pair.first(p)`）。匹配依据的是构造器的身份，所以一个构造器即使在函数体中应用了另一个构造器，它自己仍是独立的构造器：对于别名 `IntPair :: (fn(comptime(B) : Type) -> comptime(Type))(Pair(i32, B))` 或偏应用 `Pair(i32, _)`，以 `IntPair(u8)` 构造的值是 `Pair(i32, u8)`，`Pair.first(q)` 和 `IntPair(u8).first(q)` 都接受它，而 `IntPair.first(q)` 会报 E0613。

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

p := Pair.make(i32(1), true); // 静态方法：从实参推断 A := i32、B := bool
a := Pair.first(p); // 从接收者 `p` 推断 A := i32、B := bool
w := Rc.new(i32(5));
c := Rc.clone(&w); // 即 Rc(i32).clone(&w)
```

### 关联常量

`impl` 里除了方法，还可以声明普通的值成员。它可以直接从类型上读取，泛型函数体也可以从类型参数上读取。trait 也可以声明这样的常量：整数类型的 `MIN`、`MAX` 和 `BITS` 由 `Integer` trait 提供（`u8.MAX`、`i16.MIN`、`u64.BITS`）。

声明为 **trait 成员**的常量还可以出现在签名的类型位置，例如作为 `Array` 的长度，无论是直接投影还是参与计算；这个投影会针对每次实例化分别求值。固有（inherent）常量不能用在这个位置，所以 prelude 把 `to_be_bytes` 所用的长度 `BYTES` 放在 `ByteWidth` trait 里声明。

```yo
{ println } :: import("std/fmt");

Grid :: struct(w : i32, h : i32);
impl(Grid, CELL_PX : i32(16)); // 与方法并列的值成员

// 泛型函数体从类型参数上读取常量。
bits_of :: (fn(generic(T : Type), x : T, where(T <: Integer)) -> u32)(T.BITS);

// 通过 trait 声明的常量还可以决定 `Array` 的长度。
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

## 局部定义

在另一个函数体内定义的函数 `name :: (fn(...) -> R)(body)` 是编译期条目：一个没有
环境的函数，无论用 `::` 还是 `:=` 绑定。它的函数体能看到模块级名字、外层作用域
的编译期名字（`comptime` 参数、`generic(...)` 参数、更早的局部 `::` 常量或类型）以及
它自己的参数。它不捕获外层函数的运行时参数和局部变量：读取或写入其中任何一个都是
E0408，即使存在同名的模块级绑定也是如此。请把值作为参数传入，或写一个按值捕获的
闭包：`f := Impl(Fn(...) -> R)(body)`。

```yo
scale_then_add :: (fn(comptime(n) : i32, k : i32) -> i32)({
  times_n :: (fn(x : i32) -> i32)(x * n); // `n` 是编译期名字：可见
  add_k := Impl(Fn(x : i32) -> i32)(x + k); // `k` 是运行时名字：由闭包捕获
  add_k(times_n(k))
});
```

```yo ignore
outer :: (fn(k : i32) -> i32)({
  bump :: (fn() -> i32)(k + i32(1)); // E0408：`k` 是 `outer` 的参数
  bump()
});
```

块中的语句是有序的，所以局部定义从它所在的那一行起才可见。它自己的函数体是例外：用 `::`
定义的函数按名字调用自身，与模块级函数一样；即使模块在更下方定义了同名函数，这个名字指的
也是局部函数。用 `:=` 绑定的名字在它自己的初始化表达式中不可见，这样的函数用 `recur`
（见下文）。相互调用的局部函数先声明、后赋值：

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

`::` 函数无论在模块级还是在块中都按名字调用自身，模块级函数还按名字调用同一模块的其他
函数，这就是普通递归，不需要特殊形式：

```yo
fact :: (fn(n : i32) -> i32)(
  cond(
    (n <= i32(1)) => i32(1),
    true => (n * fact(n - i32(1)))
  )
);
```

`recur` 指代外层的函数字面量本身，用于没有名字可调用的匿名函数。在 `io.async`
lambda 中，`recur` 指代该 lambda，而不是外层函数。`recur` 是一次普通调用：
Yo 不保证对 `recur` 或任何调用做尾调用消除，因此很深的递归可能耗尽栈，
必须在常数栈空间中运行的循环应写成 `while`。在闭包中，`recur` 以相同的捕获调用闭包自身，因此 `FnMut(...)`
闭包的状态由每一层共享。带捕获列表、类型为 `FnOnce(...)` 的闭包不能使用
`recur`（E0913）：它唯一的一次调用会消耗它，并取得其捕获的所有权。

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

### 调用能有多深

每个尚未返回的调用都在其线程的栈上占有一个栈帧，而栈不会超过自己的大小：

| 线程 | 栈 |
| --- | --- |
| 运行 `main` 的线程 | 系统给进程主线程的大小：在 Linux（`ulimit -s`）和 macOS 上通常是 8 MiB。在 Windows 上，`main` 运行在自己的 1 GiB 线程上 |
| 程序启动的线程：`Thread`、`ThreadPool` 的工作线程、`spawn_blocking` | 2 MiB；Windows 上是 1 MiB |
| WebAssembly | 1 MiB；`--cflags "-sSTACK_SIZE=<bytes>"` 可以改变它 |

在 x86_64 上，小函数在不优化时每次调用约占 100 字节，使用 `--optimize 2` 时占 16 到 50 字节。
不优化时，8 MiB 的栈大约可以嵌套 85,000 层，2 MiB 的栈大约 20,000 层。格式化文本或返回大值的
函数占几千字节。丢弃一个很长的 box 链表也是递归，每个节点一次调用；它的 `clone`、`==` 和
`Debug` 也一样。

栈用尽时程序结束。在 Linux 和 macOS 上，它会说明是哪一个栈：

```text
stack overflow in the main thread, whose stack has 8 MiB
help: a root module that declares `main_stack_size :: usize(...)` runs main on a stack of that many bytes
```

来自程序外部的文本不能决定 std 解析器的递归深度：数组与对象（或表）嵌套超过 128 层时
`json.parse` 和 `toml.parse` 拒绝它，分组嵌套超过 128 层时 `Regex.new` 拒绝它，错误都是
`NestedTooDeep(limit, pos)`。128 层在表中的每个栈上都放得下。

深度没有已知上限的递归，最好写成在 `ArrayList` 上的循环，它在堆上增长。如果递归是正确的写法，
只是需要更多空间，就由根模块（传给 `yo compile` 的文件，或 `build.yo` 中 `root` 指定的文件）
提出：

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

此时 `main` 运行在一个拥有该栈的线程上，因此**不在**进程的主线程上，而某些系统库要求主线程
（例如 macOS 上的窗口）。该大小是地址空间：只有调用加深时才会使用内存。环境变量
`YO_MAIN_STACK_MB` 以 MiB 为单位替换这个大小，并且只对这样的程序有效（在 Windows 上对所有程序有效）。该声明是根模块中一个大于
0 的 `usize`；在被导入的模块或库中是错误（E0969）。在测试文件中，它对该文件的测试有效。
WebAssembly 忽略它。
