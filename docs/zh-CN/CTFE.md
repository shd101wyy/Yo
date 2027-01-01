# 编译期函数求值（CTFE）

当函数的签名如此声明时，Yo 在编译期间运行它。本页介绍**编译期函数求值**（Compile-Time Function Evaluation，CTFE），以及它与 Rust 的对比。

## 概述

参数和结果都是 `comptime(...)` 的函数由编译器执行，其结果作为常量嵌入生成的代码。参数为普通参数的函数在程序运行时运行；`comptime_fn(f)` 在编译期对它求值。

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

## 主要特性

### 1. 通过 `comptime` 参数进行 CTFE

当一个函数的输入是 `comptime(...)` 参数、返回类型是 `comptime(...)`
时，它就在编译期求值。循环条件依赖 comptime 值时，必须用
`while(comptime(cond), body)` 显式选择编译期展开。

在运行时函数中，这样的循环会被逐次写出：每次迭代的循环体和步进依次执行，使用该次迭代的常量，
运行时没有循环。`break` 跳过剩下的迭代，`continue` 接着执行本次迭代的步进。每次迭代的条件都必须
在编译期已知。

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

### 2. 完整的控制流支持

Yo 的 CTFE 支持所有控制流结构：

- **`while` 循环**（支持可变循环变量）
- **`continue`**（跳过本次迭代）
- **`break`**（提前退出循环）
- **`return`**（提前返回函数）
- **`cond`**（条件表达式）
- **`match`**（模式匹配）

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

### 3. 一等类型

在 Yo 中类型就是值，这使得强大的编译期类型操作成为可能：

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

### 4. 编译期断言

使用 `comptime_assert` 在编译期验证条件：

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

只涉及编译期值的 `requires` 子句在每个调用处都是一个 `comptime_assert`：它在编译调用时判定，结果为 `false` 时拒绝该调用（E1109），并引用子句和取值。

```yo
pow2 :: (fn(comptime(n) : i32, requires((n >= i32(0)) && (n < i32(31)))) -> i32)(i32(1) << n);
main :: (fn() -> unit)({
  _eight := pow2(i32(3)); // 正确
  // pow2(i32(-1)) 是 error[E1109]: The `requires` clause `(n >= i32(0)) && (n < i32(31))` of `pow2` is false at this call with n = -1.
});
```

### 5. 编译期参数

使用 `comptime` 要求参数在编译期已知：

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

### 编译期读取文件：`comptime_read_file`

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

Yo 自己的数据则完全不需要解析器：`import("./data.yo")` 导入一个只含单个 `::`
绑定的文件，本身就在编译期得到该值。

## 与 Rust 的对比

| 特性                       | Yo                                             | Rust                                 |
| -------------------------- | ---------------------------------------------- | ------------------------------------ |
| 循环、`break`、可变局部变量 | 支持                                           | 支持                                 |
| 用什么标记编译期求值       | `comptime(...)` 参数与结果                     | `const fn`，在 `const` 上下文中调用  |
| 两个时期共用一个函数       | `comptime_fn(f)` 在编译期对运行时函数求值      | `const fn` 也可以在运行时运行        |
| 类型即值                   | 支持：类型可以是实参、结果、`match` 的被匹配值 | 不支持：使用泛型和宏                 |

### 核心优势

1. **同一种语言**：`comptime` 函数使用的运算符、循环和 `match` 与其他函数相同。

2. **由签名决定**：`comptime(...)` 参数只接受编译期已知的值，传入运行时实参是 E1101。
   一次调用是否在编译期间运行，从来不需要猜测。

3. **一等类型**：类型就是值，因此类型层面的计算就是函数求值，而不是类型系统的另一项特性。

## 工作原理

### CTFE 上下文

编译器在编译期对一次调用求值时，会：

1. 把函数体中的编译期局部变量作为编译期值求值。累加器声明为 `mut(result) :: v`，
   可以像其他绑定一样在循环中重新赋值（`result = (result * i)`）。
   编译期形式有 `x :: v`、`(comptime(x) : T) = v`、`comptime(x) := v` 与
   `comptime(x) : T`。运行时形式（`x := v`、`(x : T) = v`、`x : T`、
   `y := &mut x`）出现在声明为返回编译期值的函数体中时是错误 E1104；
   详见 `yo explain E1104`，`yo fix` 会把 `:=` 改写为 `::`、把 `x` 改写为
   `comptime(x)`。嵌套在这种函数体内的运行时函数字面量可以保留运行时局部变量，
   在编译期求值的运行时函数（`comptime_fn(f)`）也一样。
   反方向是错误 E0918：程序运行时执行的代码不能给编译期绑定赋值。运行时函数体
   写入模块级 `::`（或外层函数的 `::`），或把运行时值写入自己的 `::` 局部绑定，
   都会被拒绝，因为对该绑定的每次使用都已被折叠为它的值。这样的绑定请用 `:=`
   声明（模块级写作 `mut(G) := v`：被写入的全局变量需要 `mut`）；在编译器知道写入一定发生的地方，函数体自身以编译期值写的 `mut(a) :: 1; a = 2;` 可用（被写入的编译期绑定要声明为 `mut(a) ::` 或 `comptime(mut(a)) :=`，未标记的是 E0917）。
   在程序运行时才决定的分支或循环中（以参数为条件的 `if`，或没有 `comptime` 的
   `while`），写入在它之前声明的绑定同样是 E0918：其后的使用都被折叠为一个值。
   在其中声明的绑定可以在其中写入；以编译期值为条件的分支可以写入任何绑定。
   如果 `while(comptime(...))` 可以由运行时的 `break` 离开，而某个绑定在各个出口
   的值不同，则在重新赋值之前不能读取它。
   通过地址写入 `unsafe(addr_of(a).* = v)`，在运行时执行的代码中就是运行时写入，
   无论常量在哪里声明：通过地址读取能看到它，常量的名字则不会。要由编译器执行的写入
   应放在返回 `comptime(...)` 的函数中。
2. 保留函数参数值用于编译期求值
3. 将参数标记为仅编译期使用

### 环境传播

当对控制流（如 `cond` 或 `match`）进行求值且条件在编译期已知时，Yo 会：

1. 仅对实际会执行的分支进行求值
2. 从该分支传播环境（包括更新后的变量值）
3. 跳过在编译期已知不可达的分支

这使得可变变量能够在包含 `continue` 和其他控制流的循环中被正确追踪。

## 限制

以下情况无法使用 CTFE：

- 输入仅在运行时才能确定
- 函数执行了 I/O 操作
- 函数使用了 async/await
- 函数调用了外部 C 函数
- 函数访问了可变全局状态

编译期递归必须能结束。同一个函数的调用嵌套 1024 层，或在实参含类型时（`Nest` 内部的 `Nest(Option(T))`）嵌套 64 层，是错误 E1106，其附注给出第一次调用、当前调用以及两者之间经过的函数。没有提高上限的选项；更深的计数请写成编译期 `while` 循环，它没有上限。类型构造函数在自己的函数体中写出自己的实例（`List` 函数体中的 `List(T)`）不是递归：它就是正在构造的那个类型。

模块级的 `mut(x) ::` 绑定由语句按源码顺序读取和重新赋值。`::` 定义在首次使用处求值，因此它本身以及它调用的函数都不能读取这样的绑定
（E0906）：否则它的值将取决于该使用处的位置。

## 最佳实践

1. **纯函数**：编写纯函数（无副作用）以获得最佳 CTFE 效果。

2. **使用 `comptime_assert`**：通过 `comptime_assert` 验证编译期假设。

3. **善用类型参数**：为需要单态化的泛型函数使用 `comptime(T) : Type`。

4. **显式声明 comptime 意图**：需要编译期求值时把参数和返回值标记为
   `comptime`；运行期版本使用普通参数即可。

```yo
// 良好实践: 简洁清晰的代码，在编译期求值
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
comptime_assert(is_prime(2) == true, "2 是素数");
comptime_assert(is_prime(17) == true, "17 是素数");
comptime_assert(is_prime(18) == false, "18 不是素数");
main :: (fn() -> unit)({});
export(main);
```

## 编译时求值

Yo 拥有强大的编译时求值能力。你可以在编译时执行计算和类型操作。

### 编译时变量

使用 `::` 声明的变量是编译时常量：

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

### 编译时算术

所有基本运算都可以在编译时执行：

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

### 编译时数组

具有编译时已知长度的数组：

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

### 编译时断言

使用 `comptime_assert` 验证编译时条件：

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

无法在编译期判定的条件是错误：它什么也检查不了。这样的条件读取了运行时值（参数、局部变量、对运行时函数的调用，例如
`f()`、`x.m()` 或 `T.f()`，以及 `runtime(..)`）。这类条件请使用 `assert`。在泛型函数中，条件由每个实例判定。由类型决定的关于运行时值的信息在编译期就已知，因此
`comptime_assert(size_of(type_of(x)) == usize(4))` 会被检查。

### 编译时预期错误

测试代码是否会产生编译时错误：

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

### 编译时与运行时

理解事物何时发生：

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

### 编译时求值的优势

1. **零运行时开销**：计算在编译时一次性完成
2. **类型安全**：在执行前捕获错误
3. **泛型编程**：无运行时开销的类型级抽象
4. **由信息构造类型**：根据编译期的值构造类型（结构体、类型构造器的结果）

更多示例请参阅 `tests/comptime.test.yo`。
