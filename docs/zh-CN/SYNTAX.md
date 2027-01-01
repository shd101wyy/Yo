# 语法

Yo 的表层语法：程序入口、调用与运算符、绑定、字面量、控制流、命名与格式化。
数据类型见 [DATA_TYPES.md](./DATA_TYPES.md)，函数见
[FUNCTIONS.md](./FUNCTIONS.md)，形式语法见
[GRAMMAR.md](./GRAMMAR.md)。

## Hello World

```yo
{ println } :: import("std/fmt");

main :: (fn() -> unit)({
  println("Hello, world!");
});

export(main);
```

`println` 打印一个值并换行。这个值可以是上面那样的文本，也可以是任何有文本形式的值：字面量，或者用 `&` 借出的
变量，`println(&x)`。在反引号之间，`${…}` 把一个值放进文本：`` println(`x is ${x}`) ``（[模板字符串](./STRINGS.md#模板字符串)）。

`main` 必须返回 `unit`，编译器会拒绝其他返回类型。进程的退出状态用 `std/process` 的
`exit(code)` 设置：

```yo
{ exit } :: import("std/process");

ok :: (fn() -> bool)(true);

main :: (fn() -> unit)({
  if(!ok(), {
    exit(usize(1));
  });
});
export(main);
```

`main` 可以带一个 `io : Io` 参数（`main :: (fn(io : Io) -> unit)`）；返回类型必须是 `unit`，而 `Io` 是运行时唯一能提供的参数。其他能力（分配器、处理器值）请在 `main` 内部构造并传下去（[CAPABILITIES.md](./CAPABILITIES.md)）。

## 调用、运算符与块

```yo
// 注释使用 `//` 或 `/* */`
/*
  Nested comments are supported
  /*
    Like this
  */
*/
// Yo 的语法受到 Lisp 的启发：程序只由原子和函数调用组成，
// `if(...)`、`match(...)` 和 `return(...)` 也写作调用。
// 绑定不能使用按名字调用的内建（`if`、`match`、`struct` 等）、
// 内建类型（`i32`、`bool` 等）的名字、`mut`，或以 `__yo_` 开头的名字
// （E0407，见 GRAMMAR.md 的“保留名”）
x; // 一个原子（标识符）
func(x, y); // 带两个参数 x 和 y 的函数调用。
// 注意函数名和括号之间没有空格
// 不带括号的调用（如 func x, y）是非法的。
// 调用必须使用紧贴的括号。以下写法是非法的：
// func x, y
// func (x, y)
// Yo 区分大小写，所以 `X` 和 `x` 是不同的标识符
// 在 Yo 中，一切都是函数：`x := true;` 与 `y :: 14;` 是保留运算符
// `:=` / `::` 作用于两个参数，也可以写成前缀调用形式
// （这里绑定新名字——不允许遮蔽已有名字）：
(:=)(x2, true);
(::)(y2, 14);
// 虽然通常我们不会这么写 ^
// "." 不是运算符，它比所有运算符结合得更紧：
// a.b + c.d 就是 (a.b) + (c.d)
//
// Yo 没有运算符优先级。相同运算符的链是左结合的，因此不需要括号：
3 + 4 + 5; // 解析为 (3 + 4) + 5
// 但相邻的不同运算符存在歧义，必须用显式括号消除歧义：
//
//   3 + 4 - 5; // 错误："+" 和 "-" 是不同的运算符
//
// 必须写成
3 + (4 - 5);
// 或者
(3 + 4) - 5;
// `:=`、`=`、`::` 和 `=>` 也是运算符，所以它们右侧的中缀表达式要加括号：
//   sum := 3 + 4; // error[E0003]
sum := (3 + 4);

// Yo 的运算符集合是封闭的。
// 一串运算符字符会按下面几张固定的表贪心切分；
// 不在表中的写法是词法错误，不是用户自定义的运算符。
//   三字符：==>（只用于契约子句）
//   双字符：!= && -> :: := <: << <= == => >= >> ?= ||
//   单字符：! % & * + - / : < = > ? ^ | ~
//   点系列：. .. ..= ...
// 中缀运算符就是一次方法调用：
a + b; // 等同于
a.(+)(b);

{
  // 使用分隔符 `;` 的 {...} 内容是一个 begin 块
  // 用于将多个表达式组合在一起
  (); // () 是 unit 值
  12
};
// 等同于
begin(
  (),
  12
);
```

## 变量声明

Yo 中的变量使用 `:=`（运行时）或 `::`（编译期）声明。

```yo
// "comptime" 在这里表示编译期已知
a := 5; // a : i32，运行时变量
b :: 5; // b : comptime_int，编译期常量
comptime(c) := 5; // 等同于 `c :: 5`
// 写出类型时，运算符是 `=`
(d : i32) = 5; // d : i32，运行时变量
(comptime(e) : comptime_int) = 5; // e : comptime_int，编译期常量
// 没有值的声明要在第一次读取之前赋值
f : i32;
f = 14;
// 这些运算符也是函数：`:` 给出类型，`=` 初始化或写入
(=)((:)(g, i32), 16); // 等同于 `(g : i32) = 16`
```

`:=` 和 `::` 的类型来自值，所以 `(x : T) := v` 与 `(x : T) :: v` 是错误 E0647。

### 绑定默认不可变，除非声明为 `mut(name)`

绑定在定义之后不能被写入，除非它的名字被包在 `mut(...)` 中，相当于 Rust 的
`let mut`。该标记在每个绑定位置都包住名字：

```yo
x := 0; // 不可变
mut(n) := 0; // 可变
n = (n + 1); // OK
(mut(t) : i32) = 0;
mut(c) :: 12; // 编译期可变
comptime(mut(d)) := 12; // 可变的编译期变量
r := match(
  opt,
  .Some(mut(v)) => {
    v = (v + 1);
    v
  },
  .None => 0
);
{ a, mut(b) } := pair; // 解构中按名字标记
```

`mut` 管控对绑定及其下每个位置的四种写入：

- 重新赋值（`x = v`）；
- 写入字段或元素（`p.x = v`、`a(i) = v`），`ArrayList` 以及任何实现了 `IndexMut` 的类型的元素与 `Array` 的元素一样；
- 以 `&mut` 借出（`f(&mut x)`、`y := &mut x.f`、`match(&mut x, …)`、`&mut x` 捕获）；
- 调用 `&mut self` 方法（在 `String` 上调用 `s.push_str("!")`）。

对没有该标记的绑定做其中任何一种写入都是错误 E0917。共享句柄背后的内容经由它自己的方法写入：
`RefCell.with_mut` 接收 `&self` 并写入载荷，因此 `RefCell` 绑定改变它所持有的内容不需要标记；
重新赋值该绑定仍然需要。借用（`x : &mut T`、`y := &mut place`）
写入的是它指向的位置，而不是绑定本身。没有初值声明的绑定（`(x : T);`）的第一次赋值是它的初始化。

参数不接受 `mut`：参数保持不可变。
函数体要修改按值传入的实参时，重新绑定它：`mut(y) := x;`，对拥有资源的值来说这是一次移动；
要修改调用方的值，则用 `x : &mut T`。模块级绑定遵循同一规则：未标记的相当于 Rust 的
`static`，`mut(G) := v` 相当于 `static mut`（且永远不能借给调用，E0916）。在编译期被重新赋值的
编译期绑定声明为 `mut(x) :: v`（或 `comptime(mut(x)) := v`），在块中和模块级都一样。`for` 的元素
绑定和闭包捕获列表中的条目同样不接受 `mut`；要修改它们时，在函数体中重新绑定。

`yo fix <path>` 会插入写入所需的标记，每轮处理一处写入。

> `mut` 是保留字：它包住绑定的名字（`mut(x) := v`），或出现在 `&` 之后（槽位中的 `&mut T`，调用处的 `&mut x`）；名为 `mut` 的绑定或参数是错误。

### 禁止变量遮蔽

Yo 不允许变量遮蔽，以避免混淆

```yo
x := 1;
x := 2; // 错误：x 已经被声明过
```

```yo
x := 1;
{
  x := 2; // 错误：x 已经被声明过
};
```

互不包含的块可以使用相同的变量名：

```yo
{
  x := 1;
};
{
  x := 2; // 允许：不同的作用域
};
```

### 丢弃调用结果

当调用函数只是为了副作用、不需要返回值时，请直接写成裸表达式语句，不要绑定到一个用来丢弃的名字：

```yo
// 推荐：
unsafe(unistd.close(fd));

// 也能编译，但绑定本身是多余的：
_ := unsafe(unistd.close(fd));
```

`_ := expr` 会声明一个在作用域结束时丢弃的一次性绑定（`_` 可以在同一作用域内重复；`___` 不行）。只有在绑定本身有意义的少数情况下才使用它，例如测试事后要用 `Rc.strong_count(&h)` 读取句柄数，或者某个编译错误用例依赖“对值求值”的那条路径。

`Result` 和 future 不能作为语句丢弃（E0617），否则失败不会被看到。请处理它；确实要忽略时写 `_ := f();`。

## 类型推断

```yo
// String 是值类型，独占堆上的字节
(my_string : String) = String.from("Hello, world"); // 字节在堆上分配
my_string_2 := my_string.clone(); // 独立的副本；`my_string_2 := my_string` 则会移动它
// 原始类型是复制的
my_int := 1; // 栈分配
my_int_2 := my_int; // my_int_2 是一个副本
// 固定大小数组是值类型
(my_int_array : Array(i32, 3)) = [1, 2, 3]; // 栈分配
inferred_array := [i32(1), i32(2), i32(3)]; // Array(i32, 3)，由元素推断
// ArrayList 也是值类型：独占自己的堆缓冲区
(my_array_list : ArrayList(i32)) = ArrayList(i32).new(); // 缓冲区在堆上分配，只有一个所有者
Person :: struct(name : String, age : i32); // 值类型（其 String 字段也是值）
p := Person(name : String.from("Alice"), age : 30);
_(name, age) := p; // name : String, age : i32
```

### 未初始化变量

```yo
x : i32; // x : i32，未初始化
// 编译器会阻止使用未初始化的变量。
println(&x); // 编译错误：x 未初始化。
x = 1; // x : i32，已初始化
```

### 其他字面量

`true` 和 `false` 是 `bool` 的两个值。整数可以写成十六进制（`0xFF`）、二进制（`0b1010`）或八进制（`0o17`），
十进制数字之间可以用 `_` 分隔（`1_000_000`）。带小数部分或指数的数是浮点数：`1.5`、`1e5`。

字符字面量是无类型的整数，值是引号中那一个字符的码点：`'a'` 是 97，`'\n'` 是 10。它适合任何放得下该值的整数槽位，
所以字节可以写成 `b == 'a'` 来比较。有自己类型的字符是 `rune`（`std/string`）。

`"…"` 字面量是 `&(str, static)`，模板 `` `…${x}…` `` 是 `String`；两者见 [STRINGS.md](./STRINGS.md)。

### 整数字面量与编译期整数

整数字面量、`::` 常量和折叠后的常量表达式的类型是 `comptime_int`，它没有位宽上限。只有进入某个定宽类型的“槽位”——
带类型的绑定、赋值、实参、结构体或枚举字段、返回值、`cond`/`match` 汇合后的分支，或 `T(x)` 转换——时，它才取得该类型，
并且其值必须放得下：

```yo
(a : u8) = 255; // 正确
(b : u8) = 300; // error[E1102]: the literal 300 does not fit in u8 (0..=255)
(c : i8) = -128; // 正确
(d : u8) = (200 + 100); // error[E1102]: the compile-time value 300 does not fit in u8
k :: 3;
(e : u8) = k; // 正确：comptime_int 常量取得槽位的类型
f := u8(300); // error[E1102]
g := u8(i32(300)); // 正确：两个带类型整数之间的转换按定义截断（g == 44）
```

数组常量以同样的方式取得槽位的类型，并且每个元素都必须放得下元素类型：

```yo
sizes :: [200, 300];
(h : Array(u16, 2)) = sizes; // 正确
(i : Array(u8, 2)) = sizes; // error[E1102]: the compile-time value 300 does not fit in u8
```

没有槽位时，元素仍是 `comptime_int`，这样的数组没有运行时形式：`i := [1, 2, 3]` 是错误。
请给其中一个元素写上类型，`[i32(1), 2, 3]`，或者写出数组的类型。

编译期的 `f32` 就是同一表达式在运行时得到的 `f32`：整数或浮点字面量直接从它的数字一次舍入到 `f32`，
每个运算的结果也是如此（`f32(16777217) == f32(16777216.0)`）。`comptime_float` 常量以 `f64` 保存，
所以进入 `f32` 槽位时舍入的是那个 `f64`。一个运算符的两个无类型常量必须是同一种：`7.0 / 2` 是 E0601，
`7.0 / 2.0` 是 3.5；而与 `f64` 的值相除时，`x / 2` 和 `x / 2.0` 都可以。

没有槽位时，`comptime_int` 在成为运行时值时默认取 `i32`（`comptime_float` 取 `f64`），并且和写出的类型一样必须放得下：
`x := 5000000000` 是 `error[E1102]`，应写成 `(x : i64) = 5000000000`。在 `cond` 或 `match` 中，
编译期分支取具体类型的那个兄弟分支的类型，与先后顺序无关：`cond(c => 1, true => i64(2))` 的类型是 `i64`。

`comptime_int` 无论多大都保存带符号的真值，每一次折叠都是精确的：编译器用 std 的大自然数（`std/big-nat`）计算。
一个值只在放得下的地方取得定宽类型，所以宽于 64 位的值放不进任何整数类型，超过浮点类型最大有限值的值也放不进该浮点类型
（整数没有无穷大；超出范围的浮点字面量仍然是 `inf`）：

```yo
big :: 1234567890123456789012345; // 25 位的 comptime_int
(q : u64) = (big / 100000000); // 正确：12345678901234567
(r : u64) = big; // error[E1102]：放不进 u64
(s : f64) = 18446744073709551617; // 正确：最接近的 f64，即 18446744073709551616.0
```

编译器限制单个值的大小，正如它限制编译期循环的迭代次数：绝对值达到 `2^65536` 或更大（超过 65536 位，约 19,729 位十进制数）
是 `error[E0952]`。

无类型常量上的移位和按位运算同样是精确的。它们把 `comptime_int` 看作没有宽度的二进制补码数：`<<` 不丢弃任何位，
`>>` 向负无穷取整，`-1` 的每一位都是 1，`~x` 等于 `-x - 1`。结果只在进入槽位时才遇到类型，所以对非负的无类型常量取反得到负数，
放不进任何无符号类型；应当对带类型的值取反：

```yo
(bit : u64) = (1 << 40); // 正确：1099511627776
(top : i32) = (1 << 31); // error[E1102]：2147483648 放不进 i32
wrapped := (i32(1) << 31); // 正确：i32 的移位，-2147483648
(all : u8) = ~0; // error[E1102]：-1 放不进 u8
ones := ~u8(0); // 正确：255
```

想知道数值是否放得下时，用 `try_into(T)`（或 `TryFrom`），它返回 `Result(T, TryFromIntError)`：`i32(300).try_into(u8)` 是 `Err(TryFromIntError.OutOfRange)`，`i32(200).try_into(u8)` 是 `Ok(u8(200))`，`i64(-1).try_into(usize)` 同样是 `Err`。十种整数类型的每一个有序类型对都可以转换。`u8.try_from(n)` 是从目标类型一侧写出的同一种转换，`(u8 <: TryFrom(i32)).try_from(n)` 则在泛型代码中指明 trait。

## 算术与失败语义

`unsafe(...)` 之外的代码在设计上从不执行未定义行为（[不包括的情况](./MEMORY_SAFETY.md#这个模型不保证什么)）。运行时操作的每一种失败方式都属于以下三个层级之一：

| 层级 | 机制 | 示例 |
| --- | --- | --- |
| 契约 | 在运行时断言的契约 | 被调用方入口处的 `requires(i < self.len())` |
| 类型 | 失败体现在返回类型中，调用方必须处理 | `list.get(i) -> Option(&T)`、`checked_add`、`Result` |
| 陷阱 | 带 `file:line:col` 的确定性中止 | 下表各行 |

| 操作 | 行为 |
| --- | --- |
| `+`、`-`、`*` 溢出；`-MIN` | 中止：`integer addition overflow (at …)`，其余三种是 `subtraction`、`multiplication` 和 `negation`。适用于所有整数宽度，有符号与无符号皆然 |
| `/` 或 `%` 除以零；`MIN / -1` | 中止：`integer division or remainder by zero (at …)` |
| 移位位数 ≥ 位宽 | 中止：`shift count out of range: 64 not in [0, 64) (at …)` |
| 下标越界：`Array(T, N)` 上的 `a(i)` | 中止：`index out of bounds: 5 not in [0, 3) (at …)` |
| 下标越界：`ArrayList`、`[T]` 或其他带有 `Index` 实现的类型上的 `xs(i)` | 中止：其 `index` 的 `requires` 为假，`requires failed: … (at …)` |
| 浮点 → 整数转换 | 饱和到目标类型的 MIN/MAX；`NaN` 变为 `0` |
| 整数 → 更窄整数转换 | 截断 |
| 浮点 `+`、`-`、`*`、`/` 与 `%` | IEEE 结果（`inf`、`nan`），在每个目标平台上每次运算只舍入一次：`(a * b) + c` 从不融合为一次舍入，只舍入一次的形式是 `a.mul_add(b, c)`（`std/math`）。从不中止 |

该行为在所有 `--optimize` 级别下完全一致。它也与编译期保持一致：同样的表达式用在常量上就是编译错误；编译期函数执行到 panic 也是编译错误，并带有它的消息。按设计需要回绕的算术请调用 `wrapping_add`、`wrapping_sub` 或 `wrapping_mul`。完整规则（包括 `unwrap` 的前置条件）见 [MEMORY_SAFETY.md](MEMORY_SAFETY.md)。

C 互操作类型（`char`、`short`、`int`、`long`、`uint` 等）在上表中同样算作整数，宽度与符号性以目标平台的 C 编译器为准：它们的 `+`、`-`、`*`、`/`、`%` 和取负按上述规则中止，浮点数转换到这些类型时饱和，超出范围的编译期数值是编译错误（E1102）。它们没有回绕方法：需要回绕时先转换为同宽度的定宽类型（`u32(a).wrapping_add(u32(b))`）。

`<<` 与 `>>` 的移位位数可以是左操作数自身的类型，也可以是 `u32`（与 Rust 相同）：`i8(1) << i8(3)` 与 `i8(1) << u32(3)` 都得到 `8`。`where(T <: Integer)` 的函数体用 `u32` 作位数，这是所有整数类型都接受的位数类型。

## 控制流

### cond

```yo
use_cond :: (fn(x : i32) -> unit)(
  cond(
    (x == 1) => println("x is 1"),
    (x == 2) => println("x is 2"),
    true => println("x is not 1 or 2")
  )
);
```

最后一个条件必须是编译期已知的 `true`，它是默认分支。没有它的 `cond` 是错误，即使各分支的类型是 `unit`。

### if/else

`if(condition, then)` 或 `if(condition, then, else)`

`if(c, a, b)` 是 `cond(c => a, true => b)` 的简写，`if(c, a)` 是
`cond(c => a, true => ())`，所以没有 `else` 的 `if` 的类型是 `unit`。`if` 是表达式：
`x := if(c, i32(1), i32(2))`。

用法：

```yo
{ println } :: import("std/fmt");

main :: (fn() -> unit)({
  number := 3;

  if(
    number < 5,
    then : {
      println("condition was true");
    },
    else : {
      println("condition was false");
    }
  );

  if(number < 5, println("condition was true"), println("condition was false"));
});
```

### while

`while(condition, body)` 或
`while(condition, step, body)`

```yo
factorial :: (fn(n : i32) -> i32)({
  mut(result) := 1;
  mut(i) := 1;
  while(i <= n, {
    result = (result * i);
    i = (i + 1);
  });
  result
});

factorial2 :: (fn(n : i32) -> i32)({
  mut(result) := 1;
  mut(i) := 1;
  while(i <= n, i = (i + 1), {
    result = (result * i);
  });
  result
});
```

循环体中的 `continue` 接着执行步进，然后是条件；`break` 离开循环。写在条件或步进里的
`break`、`continue` 属于外层循环；没有外层循环时是错误。`break`、`continue` 和 `return(...)`
写在所在块的最后：同一个块里它们之后还有语句是错误。

循环的证明子句是循环头部的参数，写在步进之后、循环体之前：
`while(condition, [step,] [invariant(p),]... [decreases(m),] body)`；`for` 循环写作
`for(source, [invariant(p),]... x => body)`。子句按这个顺序书写：每个条件一个 `invariant`，
`decreases` 至多写一次
（[形式化验证](./FORMAL_VERIFICATION.md#循环不变式)）。

### 迭代器与 for 循环

`Iterator` trait 定义了一个值序列。它有一个关联类型 `Item` 和一个 `next` 方法，返回 `Option(Self.Item)`：

```yo
Iterator :: trait(
  Item : Type,
  next : (fn(self : &mut Self) -> Option(Self.Item))
);
```

要为一个类型实现 `Iterator`，需要提供 `Item` 类型和一个 `next` 函数：

```yo
Counter :: struct(_current : i32, _max : i32);

impl(
  Counter,
  Iterator(
    Item : i32,
    next : (
      self -> cond(
        (self._current >= self._max) => .None,
        true => {
          val := self._current;
          self._current = (self._current + i32(1));
          .Some(val)
        }
      )
    )
  )
);
```

`IntoIterator` trait 将集合转换为迭代器。它有一个 `where` 子句，要求关联类型 `IntoIter` 实现 `Iterator`，且 `Item` 类型一致：

```yo
IntoIterator :: trait(
  Item : Type,
  IntoIter : Type,
  into_iter : (fn(self : Self) -> Self.IntoIter),
  where(Self.IntoIter <: Iterator(Item :: Self.Item))
);
```

`for(source, x => body)` 是内置形式：它反复调用迭代器的 `next()`，把每个元素交给循环体，直到得到 `.None`。
逗号之前写的是什么，决定了元素以什么方式持有：

| 循环 | `x` 是 | 集合 |
| --- | --- | --- |
| `for(xs, x => …)` | 元素本身 | 被消耗：之后再使用 `xs` 是 E0901 |
| `for(&xs, x => …)` | `&T`，用 `x.*` 读取 | 保留；循环体可以读取它，但不能写入（E0911） |
| `for(&mut xs, x => …)` | `&mut T`，`x.* = …` 写入元素 | 保留；循环体只能通过 `x` 触及它（E0911） |
| `for(iterator, x => …)` | 迭代器的元素 | 由迭代器决定如何持有 |

- **按值。** `for(xs, …)` 遍历 `xs.into_iter()`。要保留集合，就用 `&xs` 遍历，或遍历一份副本
  `for(xs.clone(), …)`。元素的绑定不可变；要修改它的循环体先写 `mut(y) := x;`。
- **映射** 给出键和值：`for(&m, (k, v) => …)` 与 `for(&mut m, (k, v) => …)`，其中键是只读的。
  按值遍历映射得到 `Tuple(K, V)`。
- **哪些集合可以遍历。** 每个 std 集合和每个 `Array(T, N)` 都有按值遍历和只读遍历。`HashSet`、`BTreeSet` 与
  `PriorityQueue` 没有 `&mut` 遍历，因为写入会破坏它们的次序。`String` 和 `str` 自身不能遍历，要写明遍历什么：
  `s.chars()`、`s.char_indices()`（每个 rune 及其字节偏移）、`s.bytes()` 或 `s.lines()`。
- **区间** 就是迭代器：`for(i32(0) .. i32(3), i => …)` 给出 0、1、2。
- **要在遍历列表时读取或扩充它**，请遍历它的位置：`for(xs.indices(), i => …)` 配合 `xs(i)`。
- **在 `Rc` 之后** 的来源是其载荷：`for(&xs.*, …)`。
- **引用按原样遍历。** 参数为 `xs : &ArrayList(T)` 时，`for(xs, x => …)` 是只读遍历；为 `xs : &mut ArrayList(T)` 时是 `&mut` 遍历。

每种遍历借出什么、冻结什么，见
[OWNERSHIP_AND_BORROWING.md](./OWNERSHIP_AND_BORROWING.md#迭代)。

```yo
// 值形式：每个 `x` 按值产出。
mut(list) := ArrayList(i32).new();
list.push(i32(10));
list.push(i32(20));
for(list, value => {
  println(&value);
});

// 借用式 `for` 以 `&mut` 借出每个元素：写入直接落在集合里。
Counter :: struct(n : i32);
mut(counters) := ArrayList(Counter).new();
counters.push(Counter(n : i32(1)));
for(&mut counters, c => {
  c.n = (c.n + i32(1));
});

// 结构体/标量元素：按下标写入会原地修改。
mut(arr) := Array(i32, 3)(1, 2, 3);
mut(i) := usize(0);
while(i < usize(3), {
  arr(i) = (arr(i) * i32(10));
  i = (i + usize(1));
});
// arr 现在是 [10, 20, 30]。
```

#### 集合的迭代器与组合子

`xs.iter()` 是迭代器形式的只读遍历，每个元素是 `&T`（映射上是 `Tuple(&K, &V)`，`keys()` 与 `values()` 只给出其中一半），
`iter_mut()`（映射上是 `values_mut()`）是写遍历。迭代器存活期间集合被冻结。`xs.into_iter()`，以及映射上的
`into_keys()` 与 `into_values()`，会消耗集合。`iter().cloned()` 与 `iter().copied()` 把引用变成值。`iter_raw()`
给出指向存储的裸指针，读取它们要写在 `unsafe(...)` 里。

```yo
xs := ArrayList(i32).from([3, 1, 2]);
doubled := xs.iter().map(x => (x.* * i32(2))).collect(ArrayList(i32)); // [6, 2, 4]
total := xs.iter().copied().fold(i32(0), (acc, x) => (acc + x)); // 6
large := xs.iter().filter(x => (x.*.* > i32(1))).count(); // 2
```

组合子以与 Rust 相同的方式向闭包传递参数：

| 闭包接收 | 组合子 |
| --- | --- |
| 元素本身 | `map`、`fold((acc, x) => …)`、`for_each`、`any`、`all`、`position`、`filter_map`、`find_map`、`flat_map`、`reduce` |
| 元素的 `&` | `filter`、`min_by_key`、`max_by_key`、`partition`；`min_by((a, b) => …)` 与 `max_by` 借出两个元素，返回 `Ordering` |
| `Option` 或 `Result` 的载荷 | `map`、`map_err`、`is_some_and`、`is_none_or`、`is_ok_and`、`is_err_and` |

- 元素相等时，`min_by` 与 `min_by_key` 保留第一个，`max_by` 与 `max_by_key` 保留最后一个。
- `zip` 与 `enumerate` 给出 `Tuple`（`p.0`、`p.1`），`unzip(ArrayList(A), ArrayList(B))` 把成对元素拆成两个集合。
- `collect` 接收集合的类型，如上例。映射键的快照是 `m.keys().cloned().collect(ArrayList(K))`。
- `step_by`、`flatten`（元素是集合时）、`sum`、`product`、`skip`、`take`、`chain` 与 `rev` 与 Rust 相同。
- `Option` 与 `Result` 的组合子消耗其接收者。`opt.as_ref().map(v => …)` 借用它，`opt.as_ref().cloned()`
  （`Copy` 载荷用 `copied()`）把 `Option(&T)` 变回 `Option(T)`。
- 每个带 `Ord` 的类型都有 `a.max(b)`、`a.min(b)` 和 `a.cmp(&b)`。`cmp` 返回的 `Ordering` 有 `is_lt`、`is_le`、`is_gt`、
  `is_ge`、`is_eq`、`is_ne`、`reverse`、`then` 与 `then_with`，并可用 `==` 比较。

## 命名规范

使用 2 个空格进行缩进。

- `snake_case`
  - `函数`
  - `变量`
  - 持有整个模块的绑定（`array_list :: import("std/collections/array-list");`）
- `PascalCase`
  - `trait`
  - `类型`及其变体
- `UPPER_SNAKE_CASE`
  - `常量`
- `kebab-case`：所有只作为字符串、从不作为标识符的名字
  - `包名`（`yo.toml` 的 `[package] name` 与依赖键，例如 `markdown-yo`）
  - `.yo` 文件名（`array-list.yo`、`hash-map.test.yo`）
  - `目录名`
  - `[modules]` 键

模块路径只是 `import(...)` 的字符串：没有任何东西从它推导出标识符，因此整条路径使用同一种分隔符（`import("markdown-yo/block-parser")`）。`-` 与 `_` 是不同的名字，不会互相转换；名字可以包含 `[A-Za-z0-9_-]`，且不能以 `-` 开头或结尾（`yo check -foo.yo` 会被读成选项）。`check` 与 `compile` 会对名字含 `_` 或大写字母的项目本地模块文件或目录给出警告，`yo fix <path> --module-names` 会重命名它们，并改写指向它们的每个 import、`[modules]` 条目与 `build.yo` 的 root（[ERROR_DIAGNOSTICS.md](./ERROR_DIAGNOSTICS.md#修复与-yo-fix)）。

## 用 `yo fmt` 格式化

`yo fmt` 有意不提供配置，遵循类似 `go fmt` 的理念：所有 Yo 项目共享一种紧凑、一致的风格，固定使用 2 空格缩进。

当 `yo fmt` 将要改写某个文件时，会先解析原文：解析失败会像词法错误一样报告（直接输出诊断信息并以退出码 1 结束），文件保持原样，因此一次格式化永远不会改写——或掩盖——解析器拒绝的代码。格式已规范的文件不会被解析；解析是否通过仍由 `yo check` 把关。

如果重新解析的结果与原文不同，那是格式化器的 bug。此时 `yo fmt` 会保留受影响的顶层定义里的括号，文件其余部分照常格式化，并输出 `warning: <file>:<line>: yo fmt kept parentheses it would elide, ...`。退出码不变：保留下来的括号正是 `yo fmt` 写出的内容，所以运行过 `yo fmt` 之后，`yo fmt --check` 仍然通过。

`yo fmt` 会省略可被证明冗余的括号（省略后必须重新解析出相同的语法树，分组不可能改变才会去掉），并保留所有起作用的括号。这包括同一运算符链上冗余的左侧括号——无论操作数个数——`(((20 - 5) - 4) - 3)` 会被格式化为 `20 - 5 - 4 - 3`；而显式加括号的右操作数永远保留：`20 - (5 - 4) - 3` 原样不动。

同一条规则还会去掉另外两类括号：包住整个调用参数的括号（`f((a + b))` 变为 `f(a + b)`，因为调用自身的括号已经完成了分组），以及包住单个前缀运算符操作数的括号（`-(x)` 变为 `-x`，`!(done)` 变为 `!done`）。以下括号会保留：加括号的右操作数（`a + (b + c)`）、前缀运算符的复合操作数（`-(x + x)`、`!(a > b)`）、分隔两个不同运算符的括号（`(a * b) + c`），以及 `:=` 或 `=` 右侧二元表达式外的括号——E0003 要求必须有它。`yo fmt` 从不添加括号，所以 E0003 需要的括号要自己写。格式化前后对比：

```yo ignore
// 格式化前
s1 := (((a - b) - c) - x);
s2 := (a + (b + c));
s3 := f((a + b));
s4 := -(x);
s5 := -(x + x);
s6 := ((a * b) + c);
ok := !(done);

// `yo fmt` 之后
s1 := (a - b - c - x);
s2 := (a + (b + c));
s3 := f(a + b);
s4 := -x;
s5 := -(x + x);
s6 := ((a * b) + c);
ok := !done;
```
