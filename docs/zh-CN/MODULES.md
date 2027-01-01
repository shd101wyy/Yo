# 模块

一个 `.yo` 文件就是一个模块。本页介绍 `import` 与 `export`、写在文件内部的模块、模块级变量，以及模块中的定义
按什么顺序求值。包与 `yo.toml` 依赖见 [BUILD_SYSTEM.md](./BUILD_SYSTEM.md)；模块文件的命名见
[SYNTAX.md](./SYNTAX.md#命名规范)。

## 模块的导入和导出

```yo
// module1.yo
{ println } :: import("std/fmt");

demo :: (fn() -> unit)({
  println("Hello, world!");
});
export(demo);

// module2.yo
// 导出类型
Maybe :: (fn(comptime(T) : Type) -> comptime(Type))(
  enum(
    Some(value : T),
    None
  )
);
export(Maybe);
```

```yo
{ demo } :: import("./module1.yo"); // 函数 demo
{ demo : demo2 } :: import("./module1.yo"); // 同一个函数，名字改为 demo2
module1 :: import("./module1.yo"); // 模块作为一个值：module1.demo()
{ ... } :: import("./module1.yo"); // module1.yo 导出的所有内容
import("./module1.yo"); // 不引入名字，只引入它的 impl
```

`import(...)` 中的文本指的是：

| 路径 | 模块 |
| --- | --- |
| `"./x"`、`"../x"` | 相对于本文件的目录中的 `x.yo`，或 `x/index.yo`。`.yo` 可以写出 |
| `"std/fmt"` | 标准库的一个模块（`yo context --list`） |
| `"name"`、`"name/sub"` | `yo.toml` 声明的包，或本包自己（[BUILD_SYSTEM.md](./BUILD_SYSTEM.md#导入依赖)） |

只有写在 `export(...)` 中的名字才能被导入。名字可以换名导出，导入的模块的名字也可以继续向外导出：

```yo
_fmt :: import("std/fmt");
_twice :: (fn(n : i32) -> i32)(n * i32(2));
export(
  twice : _twice, // 导入方写 `twice`
  ...(_fmt) // std/fmt 导出的所有内容
);
```

### 同一个名字导入两次

每个导入的名字都是一个绑定，所以“禁止变量遮蔽”的规则同样适用于导入：同一个名字绑定两次是错误（`Failed to define variable "ArrayList"` … `variable shadowing is not allowed`），无论是两行都写了这个名字，还是 `{ ... }` 通配导入已经引入了它。同一路径写多行导入没有问题，只要每行绑定的名字不同；同一个名字也可以换个新名字再导入一次：

```yo
{ ArrayList } :: import("std/collections/array-list");
{ ArrayListIntoIter } :: import("std/collections/array-list"); // 可以：名字不同
{ ArrayList : List } :: import("std/collections/array-list"); // 可以：绑定为新名字
xs := List(i32).new();
```

### trait impl 通过你的导入可见

方法调用只在两处查找：prelude，以及你的文件通过导入（包括间接导入）能**到达**的模块中的 `impl(...)` 块。
如果一个 impl 所在的模块没有被你的导入路径上的任何模块导入，它就不是候选，即使同一次 `yo check`
或同一个程序里的其他文件碰巧加载了它。例如整数与 `str` 的 `to_string` 来自 `std/fmt` 的 `Display`
impl，所以调用它们的模块要导入 `std/fmt`；写 `import("std/fmt");` 就够了。
这保证了一个文件单独检查和与其他文件一起检查时得到相同的结论。

### 互相导入的两个模块

两个模块可以互相导入。先被加载的那个模块会一直求值到它对另一个模块的 `import`，而另一个模块只能看到写在
这一行之上的导出；其他名字是 E0403（`No member "..." in the module`）。所以，若 `size.yo` 导入 `Tree`，
`tree.yo` 要把 `export(Tree);` 写在对 `size.yo` 的导入之上。

这只对一种加载顺序成立：先加载 `size.yo` 的程序或 `yo check` 会在 `tree.yo` 的那个导入处失败。
可能的话，把两个模块都需要的内容移到第三个模块中。

### 匿名模块

带代码块的 `impl({ ... })` 是写在文件内部的模块。块中导出的内容通过它所绑定的名字访问，即
`my_module.my_function()`：

```yo
{ println } :: import("std/fmt");

my_module :: impl({
  my_function :: (fn() -> unit)({
    println("Hello from my_module!");
  });
  export(my_function);
});
```

### 模块级可变变量

在文件顶层用 `:=` 或 `=` 建立的绑定是程序的变量：一个静态变量，只属于它的模块，在 `main` 运行之前初始化。
加上 `mut` 后可以对它赋值。

```yo
// := 初始化
mut(counter) := i32(0);

// 绑定模式初始化
(mut(flag) : bool) = false;
```

同一模块中的函数可以读写这些变量：

```yo
inc :: (fn() -> unit)({
  counter = (counter + i32(1));
});
```

- 变量不能导出，只有编译期的值才能导出。请导出一个读取或写入它的函数。
- `mut` 变量不能借给一次调用（E0916）。请先把它复制到局部变量：`v := counter; println(&v);`。
- 没有值的声明 `a : i32;` 得到的变量无法读取（E0404）。
- 所有线程共享同一个变量，因此在另一个线程上运行的代码不能触及 `mut` 变量（E0602）。
  `thread_local(mut(x)) := e` 让每个线程各有一个（[THREAD_SAFETY.md](./THREAD_SAFETY.md#模块级绑定)）。

### 顶层的语句

模块没有会运行的主体。它的语句在编译期求值（`::` 定义、`impl`、`derive`、`import`、`export`、`test`、
`comptime_assert`），而在运行时只按顺序初始化它的绑定，且在 `main` 之前：`x := e`、`(x : T) = e`，以及对其中某个绑定
`x` 的 `x = e`。其他任何需要程序运行的语句都是错误 E0410：调用，`if`、`while` 或代码块，对字段或元素的赋值，对运行时值的解构。
请把它写在 `main` 中，或写在 `main` 调用的函数中。

```yo
{ println } :: import("std/fmt");
_first :: (fn() -> i32)(i32(1));
total := _first(); // 在 `main` 之前初始化
// println(&total);       // ❌ E0410：没有任何东西会运行它
main :: (fn() -> unit)({
  println(&total);
});
export(main);
```

## 定义顺序

在同一个模块内，**`name :: <定义>` 绑定、`impl(...)` 注册与 `derive(T, ...)` 语句都与源码顺序无关**。一个定义
可以引用同一模块中的任何其他定义，不论它出现在文件的哪个位置——调用方写在被调用方
之前、函数写在它返回的类型之前、自由函数之间的相互递归、自由函数调用一个
`impl` 位于文件末尾的方法或 trait 默认实现。

```yo
{ String } :: import("std/string");

// 调用方在被调用方之前
call_later :: (fn(n : i32) -> i32)(later_helper(n) * i32(2));
later_helper :: (fn(n : i32) -> i32)(n + i32(1));

// 通过函数自己的名字自递归（`recur` 也可以）
fact :: (fn(n : i32) -> i32)(
  cond((n <= i32(1)) => i32(1), true => (n * fact(n - i32(1))))
);

// 自由函数之间的相互递归
is_even :: (fn(n : i32) -> bool)(cond((n == i32(0)) => true, true => is_odd(n - i32(1))));
is_odd :: (fn(n : i32) -> bool)(cond((n == i32(0)) => false, true => is_even(n - i32(1))));

// 在定义之前使用类型与常量
make_point :: (fn(x : i32) -> Point)(Point(x : x, y : (x * SCALE)));
Point :: struct(x : i32, y : i32);
SCALE :: i32(7);

// impl 位于使用它的自由函数之后——包括 trait 默认方法
say_hi :: (fn(d : &Dog) -> String)(d.greet());
Dog :: struct(n : String);
Greeter :: trait(
  name : (fn(self : &Self) -> String),
  (greet : (fn(self : &Self) -> String)) ?= (self -> (`hi ` + self.name()))
);
impl(Dog, Greeter(name : (fn(self : &Self) -> String)(self.n.clone())));

// derive 位于调用其派生方法的函数之后
copy_bag :: (fn(b : &Bag) -> Bag)(b.clone());
Bag :: struct(n : i32);
derive(Bag, Clone);

// `export` 可以列出在它之后出现的定义
export(exported_later);
exported_later :: (fn() -> i32)(i32(99));
```

### 哪些语句仍然有序

有些语句的**副作用**就是模块可观察的求值过程。它们不是定义，严格按源码顺序执行：

| 语句 | 为什么有序 |
| --- | --- |
| `{ a, b } :: import("...")`、`x :: import("...")`、`{ ... } :: import("...")` | 加载模块会注册其 impl，并把名字引入作用域 |
| `pragma(...)` | 作用于其后的代码 |
| 模块级运行时全局变量——`x := v`、`(g : T) = v` | 运行时值按顺序初始化 |
| `comptime(x) : T;` … `x = v;`（先声明、后赋值） | 声明是一条语句；赋值填充它 |
| `(comptime(x) : T) = v` | 是赋值，不是 `::` 定义 |
| `comptime_assert(...)`、有编译期值的表达式语句 | 在书写处求值 |
| `impl({ ... })` 块及其内部的绑定 | 这是一个模块*值*；其字段是块作用域的、有序的 |
| 函数体内的 `::` 定义 | 块中的语句按顺序执行：局部定义从它所在的那一行起才可见（相互调用的局部函数先声明、后赋值） |

被提前强制求值的定义只能看到**触发它的那个引用**之前的语句。若 `helper`（第 60 行）
用到了第 50 行 import 引入的名字，而第 30 行的 `caller` 强制求值了 `helper`，
那么此时该 import 尚未发生，检查会失败。像标准库的每个模块那样，把 import
放在文件顶部。

使用由后面的有序语句绑定的名字是错误：E0906（`forward reference to "counter" (bound at line 3)`）或
E0401（`Variable "counter" not found`）。请把那条语句移到使用处之前。

### 定义如何求值

语句从上到下求值。还没轮到就被用到的定义会在那一刻求值，轮到它时则跳过。

- **函数。** `f :: (fn(...) -> R)(body)` 的签名在函数体求值之前就已绑定，所以函数可以调用自己，也可以互相调用。
  匿名的 `->` 或 `=>` 字面量没有可以先绑定的签名：递归函数请用 `fn` 书写。
- **循环。** 值依赖于自身的常量或类型是错误，并会打印整条链：
  `cyclic definition: A (line 2) → B (line 3) → A`。
- **错误。** 失败的定义在它自己的位置报告它自己的错误。如果它是被提前求值的，会有一条说明：
  ``note: `second` (line 4) was evaluated here because it is referenced before its definition in the source``。

### `impl` 块内部

同一个 `impl(...)` 块内的兄弟方法可以通过 `self.method(...)` 或 `Self.method(...)`
以任意顺序互相调用：

```yo
N :: struct(value : i32);
impl(
  N,
  is_even : (fn(n : i32) -> bool)(cond((n == i32(0)) => true, true => Self.is_odd(n - i32(1)))),
  is_odd : (fn(n : i32) -> bool)(cond((n == i32(0)) => false, true => Self.is_even(n - i32(1))))
);
```

在 impl 块内部，以裸名称引用兄弟方法（写 `callee()` 而不是 `self.callee()`）**不会**
提前绑定：把兄弟方法绑定为局部名字会遮蔽其他方法体内的同名局部变量。模块级裸名称
属于另一个作用域，它们*是*与顺序无关的。

自由函数、泛型函数体或*另一个*类型的方法可以使用某类型任何后续 `impl` 块或 `derive` 中的方法。在 `T` 的
`impl` 块**内部**，后续 `impl(T, ...)` 块或 `derive(T, ...)` 的方法可以按名字找到；只有后续 `impl` 才满足的
trait 约束则不行。
