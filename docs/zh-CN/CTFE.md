# 编译期函数求值（CTFE）

本页介绍编译器在编译程序时所执行的内容：常量、带 `comptime(...)` 参数的函数、断言，以及读入程序的文件。
类型也是编译期值；读取类型的字段和变体见 [TYPE_REFLECTION.md](./TYPE_REFLECTION.md)。

## 概述

参数和结果都是 `comptime(...)` 的函数由编译器执行，它的结果是程序中的一个常量：

```yo
// comptime 参数 + comptime 返回值：在编译期求值
factorial :: (fn(comptime(n) : i32) -> comptime(i32))({
  mut(result) :: i32(1);
  mut(i) :: i32(1);
  while(comptime(i <= n), {
    result = (result * i);
    i = (i + i32(1));
  });
  return(result);
});

// 编译器在编译期求值 factorial(10)
// 生成的代码中直接包含常量 3628800
value :: factorial(10);
comptime_assert(value == i32(3628800), "10! is 3628800");
main :: (fn() -> unit)({});
export(main);
```

由签名决定。`comptime(...)` 参数只接受编译期已知的值，传入运行时实参是 E1101，因此一次调用是否在编译期间运行，从来不需要猜测。函数体使用的运算符、循环和 `match` 与其他函数相同。

参数为普通参数的函数在程序运行时运行。`comptime_fn(f)` 是供编译器执行的同一个函数：

```yo
// 普通函数：可以在运行时调用，也可以经由 `comptime_fn` 由编译器调用
triangle :: (fn(n : i32) -> i32)(
  cond((n <= i32(0)) => i32(0), true => (n + recur(n - i32(1))))
);

TEN :: comptime_fn(triangle)(i32(10));
comptime_assert(TEN == i32(55), "1 + 2 + ... + 10");
```

它能求值由 `cond`、`match`、调用、递归和 `while(comptime(...))` 循环组成的函数体。含有普通 `while`，或在作为语句的分支中 `return` 的函数体会被拒绝：请改为给这样的函数写 `comptime(...)` 参数。

## 编译期值

### 定义

用 `::` 定义的名字是编译期常量：

```yo
// 编译时整数
x :: 42; // comptime_int
y :: (x + 10); // comptime_int = 52
// 编译时类型
MyInt :: i32; // comptime(Type)
value := MyInt(100); // 运行时 i32
// 编译时计算
factorial :: (fn(comptime(n) : comptime_int) -> comptime(comptime_int))(
  cond(
    (n <= 1) => 1,
    true => (n * recur(n - 1))
  )
);
result :: factorial(5); // 编译时计算：120
```

### 算术

数字和 `bool` 的运算符都可以在编译期使用：

```yo
// 整数运算
a :: 100;
b :: 25;
sum :: (a + b); // 125
diff :: (a - b); // 75
prod :: (a * b); // 2500
quot :: (a / b); // 4
rem :: (a % b); // 0
// 比较运算
eq :: (a == b); // false
lt :: (b < a); // true
gte :: (a >= b); // true
// 浮点运算
pi :: f32(3.14159);
radius :: f32(5.0);
area :: (pi * (radius * radius)); // ~78.54
// 布尔运算
flag1 :: true;
flag2 :: false;
and_result :: (flag1 && flag2); // false
or_result :: (flag1 || flag2); // true
not_result :: not(flag1); // false
```

带类型的整数保持它的取值范围：放不下的结果是 E1102，除以零是 E1103。

### 数组

数组字面量会推断长度，长度是类型的一部分：

```yo
// 推断长度
arr :: [1, 2, 3, 4, 5]; // Array(i32, 5)
len := arr.len(); // 5（运行时读取；长度也在类型里）
// Array.fill 借用它的值，返回运行时数组
zeros := Array(i32, 10).fill(0); // [0,0,0,0,0,0,0,0,0,0]
// 泛型数组函数
create_array :: (fn(comptime(T) : Type, comptime(n) : usize, value : T) -> [T ; n])(
  Array(T, n).fill(&value)
);

int_array := create_array(i32, 5, 42); // [42,42,42,42,42]
```

### 编译期与运行时对照

```yo
// 编译时：使用 :: 或 comptime(...) 声明
COMPT_VALUE :: 42; // 编译时计算
ComptimeType :: i32; // 编译时选择类型
// 运行时：使用 := 声明
runtime_value := 42; // 运行时计算
runtime_type := i32(100); // 运行时创建值
// 混合：编译时类型，运行时值
(x : i32) = 42; // 类型在编译时已知
// 值在运行时计算
// 编译时函数参数
array_fn :: (fn(comptime(n) : usize) -> Array(i32, n))(
  Array(i32, n).fill(0)
); // n 必须在编译时已知
// 运行时函数参数
increment :: (fn(x : i32) -> i32)(
  x + 1
); // x 是运行时值
```

## 在编译期运行的函数

### 循环

条件依赖编译期值的循环，写明之后就在编译期运行：`while(comptime(cond), body)`。

```yo
// comptime(n) + comptime 返回值：在编译过程中运行
sum_squares :: (fn(comptime(n) : i32) -> comptime(i32))({
  mut(result) :: i32(0);
  mut(i) :: i32(1);
  while(comptime(i <= n), {
    result = (result + (i * i));
    i = (i + i32(1));
  });
  return(result);
});

// 编译期求值: 1 + 4 + 9 + 16 + 25 = 55
total :: sum_squares(5);
comptime_assert(total == i32(55), "1 + 4 + 9 + 16 + 25");
main :: (fn() -> unit)({});
export(main);
```

在运行时函数中，这样的循环会被逐次写出：每次迭代的循环体和步进依次执行，使用该次迭代的常量，
运行时没有循环。`break` 跳过剩下的迭代，`continue` 接着执行本次迭代的步进。每次迭代的条件都必须
在编译期已知；读取运行时变量的条件不会被展开，这个循环像普通的 `while` 一样运行。

### 控制流

`while`、`break`、`continue`、`return`、`cond`、`if` 和 `match` 都可以使用：

```yo
// 示例: 使用 continue 只对奇数求和
sum_odd :: (fn(comptime(max) : i32) -> comptime(i32))({
  mut(result) :: i32(0);
  mut(i) :: i32(0);
  while(comptime(i < max), {
    i = (i + i32(1));
    cond(
      ((i % 2) == 0) => continue,
      // 跳过偶数
      true => {
        result = (result + i);
      }
    );
  });
  return(result);
});

// 编译期求值: 1 + 3 + 5 + 7 + 9 = 25
odd_sum :: sum_odd(10);
comptime_assert(odd_sum == i32(25), "1 + 3 + 5 + 7 + 9");
main :: (fn() -> unit)({});
export(main);
```

```yo
// `break` 在找到第一个因数时结束循环
is_prime :: (fn(comptime(n) : i32) -> comptime(bool))(
  cond(
    (n < 2) => false,
    true => {
      mut(i) :: i32(2);
      mut(result) :: true;
      while(comptime((i * i) <= n), {
        cond(
          ((n % i) == 0) => {
            result = false;
            break;
          },
          true => ()
        );
        i = (i + i32(1));
      });
      result
    }
  )
);

// 全部在编译期求值
comptime_assert(is_prime(2) == true, "2 is prime");
comptime_assert(is_prime(17) == true, "17 is prime");
comptime_assert(is_prime(18) == false, "18 is not prime");
main :: (fn() -> unit)({});
export(main);
```

### 局部绑定

在编译期求值的绑定写作 `x :: v`、`(comptime(x) : T) = v`、`comptime(x) := v` 或 `comptime(x) : T`。
需要再次赋值的绑定要写 `mut`：`mut(a) :: v` 或 `comptime(mut(a)) := v`（没有写是 E0917）。

- **在返回 `comptime(...)` 值的函数中**，运行时绑定（`x := v`、`(x : T) = v`、`x : T`、`y := &mut x`）是
  E1104。`yo fix` 会把 `:=` 改写为 `::`，把 `x` 改写为 `comptime(x)`。这种函数体内的运行时函数字面量可以保留
  运行时局部变量，经由 `comptime_fn` 调用的函数也一样。
- **程序运行时执行的代码不能给编译期绑定赋值**（E0918），因为对该绑定的每次使用都已被替换为它的值。写入模块级
  `::` 或外层函数的 `::`，以及把运行时值写入函数体自己的 `::`，都属于这种情况。这样的变量请用 `:=` 声明
  （模块级写作 `mut(G) := v`）。
- **运行时函数体可以把编译期值赋给自己的 `mut(a) ::`**，前提是编译器知道写入一定发生。在由运行中的程序决定的
  分支或循环中（以参数为条件的 `if`、没有 `comptime` 的 `while`），写入在它之前声明的绑定是 E0918。在其中声明的
  绑定可以在其中写入；以编译期值为条件的分支可以写入任何绑定。
- **如果 `while(comptime(...))` 可以由运行时的 `break` 离开**，而某个绑定在各个出口的值不同，则在重新赋值之前不能
  读取它。
- **通过地址写入** `unsafe(addr_of(a).* = v)`，在运行时执行的代码中就是运行时写入：通过地址读取能看到它，常量的
  名字则不会。

### 类型是值

类型是值，因此函数可以接收和返回类型：

```yo
// 在编译期创建一个泛型容器类型
Container :: (fn(comptime(T) : Type) -> comptime(Type))(
  struct(
    value : T
  )
);

// 类型在编译期计算
IntContainer :: Container(i32);
StringContainer :: Container(String);
```

不是类型的参数也可以是 `comptime`，结果可以依赖它：

```yo
// T 必须在编译期已知，以便单态化
FixedArray :: (fn(comptime(T) : Type, comptime(N) : usize) -> comptime(Type))(
  struct(
    data : [T ; N]
  )
);

// 创建一个固定大小的数组类型
IntArray5 :: FixedArray(i32, 5);
```

## 编译期断言

`cond` 为 false 时，`comptime_assert(cond, message)` 以 `message` 停止编译；`message` 可以省略：

```yo
fib :: (fn(comptime(n) : i32) -> comptime(i32))(
  cond(
    (n <= i32(1)) => n,
    true => (recur(n - i32(1)) + recur(n - i32(2)))
  )
);

// 这些断言在编译期进行检查
fib0 :: fib(0);
fib10 :: fib(10);
comptime_assert(fib0 == 0, "fib(0) = 0");
comptime_assert(fib10 == 55, "fib(10) = 55");
```

```yo
test("Compile-time assertions", {
  // 这些在编译时检查
  comptime_assert((2 + 2) == 4);
  comptime_assert(f32(100.5) > f32(50.0));
  comptime_assert(size_of(Array(i32, 5)) == usize(20));

  // 编译时类型检查
  T :: i32;
  comptime_assert(Type.to_comptime_string(T) == "i32");
});
```

无法在编译期判定的条件是错误（E1101）：它什么也检查不了。这样的条件读取了运行时值（参数、局部变量、对运行时函数的调用，例如
`f()`、`x.m()` 或 `T.f()`，以及 `runtime(..)`）。这类条件请使用 `assert`。在泛型函数中，条件由每个实例判定。由类型决定的关于运行时值的信息在编译期就已知，因此
`comptime_assert(size_of(type_of(x)) == usize(4))` 会被检查。

只涉及编译期值的 `requires` 子句在每个调用处都是一个 `comptime_assert`：它在编译调用时判定，结果为 `false` 时拒绝该调用（E1109），并引用子句和取值。

```yo
pow2 :: (fn(comptime(n) : i32, requires((n >= i32(0)) && (n < i32(31)))) -> i32)(i32(1) << n);
main :: (fn() -> unit)({
  _eight := pow2(i32(3)); // 正确
  // pow2(i32(-1)) 是 error[E1109]: The `requires` clause `(n >= i32(0)) && (n < i32(31))` of `pow2` is false at this call with n = -1.
});
```

### 预期的错误

`comptime_expect_error(code, text)` 用于测试：当 `code` 无法编译、且错误中包含 `text` 时通过；`text` 可以省略。

```yo
test("Expected compile errors", {
  // 验证此代码会产生错误
  comptime_expect_error(
    x :: (1 / 0),
    // 除以零
    "Division by zero"
  );

  comptime_expect_error({
    arr : Array(i32, _); // 无法在绑定中推断长度
    arr = [1, 2, 3];
  });
});
```

## 文件与数据

### 读取文件：`comptime_read_file`

`comptime_read_file(path)` 在编译期读取文件，并把其字节作为 `comptime_str` 返回
——相当于 Zig 的 `@embedFile`：

```yo
VERSION :: comptime_read_file("./VERSION");
SHADER :: comptime_read_file("./shaders/blit.wgsl");

comptime_assert(VERSION == "0.4.1\n"); // 在编译期检查
```

两条规则保证它的行为可预测：

1. **路径相对于发起 import 的文件**，而不是进程的工作目录。无论从哪里执行
   `yo build`，同一个模块读到的字节都相同。
2. **必须落在该文件所属的包根目录内**——即其上方最近的 `yo.toml` 所在目录，
   否则是最近包含 `build.yo` 的目录，再否则是该文件自身所在目录。越界读取是编译
   错误；检查基于词法折叠后的路径，因此 `..` 无法先爬出去再绕回来。

文件不存在同样是编译错误，并在调用处报告。

该文件是本次编译的**输入**：`yo compile --emit-deps` 会列出它，`yo build` 在它
变化时重新构建对应产物（参见构建系统文档的"增量构建"一节）。编辑被嵌入的数据文件
会让缓存失效，与编辑 `.yo` 源文件完全一致。

二进制内容也没有问题：该值是字节串，含引号、换行或非 UTF-8 字节的文件都会原样保留。

行尾也不例外，在所有操作系统上都是如此。文本文件中的行尾由检出时写出，而 Git 在
Windows 上可能写出 CR LF，因此嵌入文本的项目应在 `.gitattributes` 中固定行尾：

```text
* text=auto eol=lf
```

`.yo` 文件中的模板无需如此处理：源代码文本中的 CR LF 就是一个 LF。

### 编译期解析数据：`comptime_json_parse` / `comptime_toml_parse`

两者都接受一个编译期字符串，返回 `ComptimeValue`——一棵由编译期标量和
`ComptimeList` 构成的文档树，因为编译期不存在运行时容器。与
`comptime_read_file` 组合起来，配置文件就变成了常量：

```yo
CFG :: comptime_json_parse(comptime_read_file("./config.json"));

PORT :: CFG.get("port").as_int(8080);
NAME :: CFG.get("name").as_str("unnamed");

comptime_assert(PORT == 8080); // 解析错误会导致**编译失败**
```

`ComptimeValue` 是一个枚举——`Null`、`Bool`、`Int`、`Float`、`Str`、`List`、
`Table`——可以直接 match，也提供了常用读取的辅助方法：

| | |
| --- | --- |
| `get(key)` | 表中 `key` 对应的值；不存在或自身不是表时为 `.Null` |
| `at(i)` | 列表中下标 `i` 的元素；越界或自身不是列表时为 `.Null` |
| `len()` | 列表元素数或表的条目数；其他情况为 `0` |
| `as_str(fallback)` / `as_int(fallback)` / `as_bool(fallback)` | 对应标量，类型不符时返回 fallback |
| `is_null()` | 缺失的键与显式的 JSON `null` 都返回 true |

表以文档顺序保存并列的 `keys` 与 `values` 两个列表，与
`std/encoding/json` 的 `JsonValue.Object` 形状一致。

两个值得注意的细节：

- **JSON 只有一种数字类型。** 整值数字会变成 `Int`，因此 `{"port": 8080}`
  读回来是整数而不是 `8080.0`。判断依据是值本身，而非书写形式。
- **文档格式错误是编译错误**，在调用处报告并带上解析器自己的位置——而不是运行时失败。

这两个解析器就是 `std/encoding/json` 与 `std/encoding/toml`，在编译器自身的运行时
执行；不存在需要同步维护的第二份实现。

用 Yo 写的数据不需要解析器：模块导出的 `::` 定义在导入处就是编译期值。

## 限制

编译期求值没有运行时的值，没有 I/O，也没有 C 函数，并且不读取模块的 `mut` 变量。

编译期递归必须能结束。同一个函数的调用嵌套 1024 层，或在实参含类型时（`Nest` 内部的 `Nest(Option(T))`）嵌套 64 层，是错误 E1106，其附注给出第一次调用、当前调用以及两者之间经过的函数。没有提高上限的选项；更深的计数请写成编译期 `while` 循环，它没有上限。类型构造函数在自己的函数体中写出自己的实例（`List` 函数体中的 `List(T)`）不是递归：它就是正在构造的那个类型。

模块级的 `mut(x) ::` 绑定由语句按源码顺序读取和重新赋值。`::` 定义在首次使用处求值，因此它本身以及它调用的函数都不能读取这样的绑定
（E0906）：否则它的值将取决于该使用处的位置。

## 与 Rust 的对比

| 特性                       | Yo                                             | Rust                                 |
| -------------------------- | ---------------------------------------------- | ------------------------------------ |
| 循环、`break`、可变局部变量 | 支持                                           | 支持                                 |
| 用什么标记编译期求值       | `comptime(...)` 参数与结果                     | `const fn`，在 `const` 上下文中调用  |
| 两个时期共用一个函数       | `comptime_fn(f)` 在编译期对运行时函数求值      | `const fn` 也可以在运行时运行        |
| 类型即值                   | 支持：类型可以是实参、结果、`match` 的被匹配值 | 不支持：使用泛型和宏                 |
