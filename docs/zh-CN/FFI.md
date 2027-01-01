# FFI：`c_include` 与 `extern`

Yo 通过两种声明形式访问 C。任何文件都可以书写它们，而每一次对 `extern "c"` 或
`c_include` 函数的调用都要在调用处包上 `unsafe(...)`（见 [MEMORY_SAFETY.md](MEMORY_SAFETY.md)），把这样的函数当作值
使用时也一样（见下文）。

- `c_include("<header.h>", name : Type, ...)` 声明某个 C 头文件提供的符号。代码生成会在用到
  它们的地方 `#include` 该头文件。
- `extern("c", name : Type, ...)` 声明没有头文件的 C 符号（由你自行链接）。
  `extern("Yo", ...)` 声明 Yo 自身 C 运行时的符号。

## 两种形式都求值为模块值

`c_include(...)` 或 `extern(...)` 调用是一个表达式，其值是一个**模块**——与
`import("...")` 产生的值同类。它的成员不会自动进入作用域；你要像对待 import 一样，
绑定这个模块，或者解构它：

```yo
// 绑定模块，逐个限定访问。
c :: c_include(
  "<stdio.h>",
  FILE : Type,
  stdout : *FILE,
  fputs : (fn(s : *char, stream : *FILE) -> int)
);
unsafe(c.fputs((*char)("hello\n"), c.stdout));

// 只挑选需要的成员——并可以重命名。
{ strlen : c_strlen } :: c_include("<string.h>", strlen : (fn(s : *char) -> usize));
n := unsafe(c_strlen((*char)("hello")));

// 全部按原名引入（glob）。
{ ... } :: c_include("<stdlib.h>", abs : (fn(x : int) -> int));
```

重命名就是普通的解构重命名 `{ c_name : yo_name }`。它对函数、全局量（`{ M_PI : pi }`）
和不透明类型（`{ FILE : CFile }`）都有效：生成的 C 始终使用 C 符号名。

字段的类型可以引用同一声明中更早的字段（`FILE : Type, stdout : *FILE`）。

## 裸语句即 glob

当 `c_include(...)` 或 `extern(...)` 作为语句出现——在文件顶层，或作为块中的一行——它是其
glob 解构的语法糖：

```yo
c_include("<stdlib.h>", abs : (fn(x : int) -> int));
// 完全等价于
{ ... } :: c_include("<stdlib.h>", abs : (fn(x : int) -> int));
```

所以熟悉的写法仍然把列出的每个名字声明进当前作用域，而函数体内的声明只在该函数体内可见。

## 禁止遮蔽

因为这些名字是通过绑定进入作用域的，禁止遮蔽规则对它们同样适用：声明的名字如果在作用域中
已经可见，就是错误，无论谁先谁后。

```yo
abs :: (fn(x : i32) -> i32)(x);
c_include("<stdlib.h>", abs : (fn(x : int) -> int));
// error: Variable "abs" is already defined here (variable shadowing is not allowed)
```

解决办法是限定访问（`libc :: c_include(...)`，然后 `libc.abs`）或重命名
（`{ abs : c_abs } :: c_include(...)`）。

## 把 C 函数当作值

通过函数值（参数、字段、元素、变量）进行的调用不需要 `unsafe(...)`，无论该值持有哪个
函数。因此，用 C 函数制造这个值才是原始操作，写在 `unsafe(...)` 之外是错误 E1001：

```yo
C :: c_include("<ctype.h>", toupper : (fn(c : i32) -> i32));
apply :: (fn(f : (fn(c : i32) -> i32), n : i32) -> i32)(f(n));

// SAFETY: toupper 对 EOF 和 0..=255 有定义，97 在其中。
upper := apply(unsafe(C.toupper), i32(97));
```

写下 `unsafe(C.toupper)` 的代码要为此后调用该函数的每个实参负责。做不到时，请传入一个先检查
参数再进行调用的 Yo 函数。签名接收原始指针的函数值，在调用处同样需要 `unsafe(...)`，与任何
接收原始指针的函数一样。

`upper :: C.toupper` 不产生值：它是该 C 函数的另一个名字，因此 `upper(c)` 是一次 C 调用；
`type_of(C.toupper)` 只读取类型。

## 定义顺序

声明语句和任何 `::` 绑定一样是惰性的顶层定义（见 [MODULES.md](./MODULES.md#定义顺序)）：
定义在它上方的函数可以调用它绑定的名字，包括重命名后的名字。

## `std/libc` 模块

`std/libc/*` 按头文件逐个包装了常用头文件，所以大多数程序不需要自己写 `c_include`：

```yo
{ strlen, memcpy } :: import("std/libc/string");
fcntl :: import("std/libc/fcntl"); // fcntl.open、fcntl.O_RDONLY
```

## 名字不是 Yo 标识符的 C 类型

不透明的 `Name : Type` 字段会降低为拼写为 `Name` 的 C 类型。当 C 拼写不是合法的 Yo 标识符
（`struct stat`、`struct timespec`）时，用 `c_type` 显式给出：

```yo
{ stat_buf, stat } :: c_include(
  "<sys/stat.h>",
  stat_buf : c_type("struct stat"),
  stat : (fn(pathname : *char, statbuf : *stat_buf) -> int)
);
```

`stat_buf` 在 Yo 里是不透明类型，在生成的 C 里是 `struct stat`，所以 `*stat_buf` 参数就是
`struct stat*`。

如果你只是要把自己分配的缓冲区（例如按结构体大小开的 `ArrayList(u64)`）交给 C 函数，把参数
拼写为 `*void`，并用 `(*void)(ptr)` 转换缓冲区指针：C 会把 `void *` 隐式转换为任意对象指针。
不要把它拼写成缓冲区元素类型的指针：指向的类型与头文件不同的指针会被拒绝（见下一节）。用 `c_type` 拼写采纳 Yo 结构体（`Point : c_type("struct point")`，其中
`Point` 是一个 Yo `struct`）会把该 Yo 类型降低为该拼写。

## 头文件检查声明

Yo 不会为 `c_include` 成员生成自己的原型：头文件里的原型是唯一的。C 编译器会用它检查程序
用到的每个声明，与头文件不一致的声明是错误 E0638，位置就在声明所在的行：

```yo ignore
{ abs : c_abs } :: c_include("<stdlib.h>", abs : (fn(x : f64) -> f64));
//                                         ^^^ error[E0638]: the function `abs` is not declared as <stdlib.h> declares it
//                                             note: the C compiler says: implicit conversion turns floating-point number into integer: 'double' to 'int'
```

规则是**值在传递时保持不变**，而不是类型完全相同：

| 声明的成员 | 检查什么 |
| --- | --- |
| 函数 | 参数个数（可变参数函数的固定参数）、每个传入 C 的参数、从 C 传出的结果 |
| 全局量或常量（`EOF : int`） | 从 C 传出的值 |
| 由 `Name : Type` 采纳的 Yo 结构体 | 每个字段，双向；数组字段（`T a[N]`，即 Yo 的 `Array(T, N)`）检查元素类型和大小 |

- 更宽的结果可以通过：C 的 `int` 声明为 `i64` 或 `f64`。`-> unit` 可以用于任何结果；`bool` 可以
  用于 `int`，读取的是 C 的真假值。
- 更窄的结果（`size_t` 声明为 `i32`）、改变的符号性（`ssize_t` 声明为 `usize`）以及给整数参数用
  浮点类型都会被拒绝。
- 指针必须指向兼容的类型；所指类型上的 `const` 等限定符被忽略，因此 `const char *` 声明为 `*char`
  可以通过。函数指针必须完全匹配：接受 `const` 指针的 C 回调
  要用写明 `const` 的 `c_type` 来声明（见[下文](#带-const-参数的回调)）。
- 被采纳结构体的位域可以读取（`f.high`）、写入（`f.high = v`），也可以用 `&f.high` 借给不保留引用的
  调用，该调用得到的是一份副本。位域没有地址，因此 `&mut f.high` 以及被保留的 `&f.high` 是错误
  E0968：请修改你自己的变量，再把它写回。位域比它的 Yo 类型窄时，gcc 会拒绝编译该结构体（E0638），
  clang 则接受。对应 `int` 的 `bool` 字段遵循同样的规则：读到的是该整数的真值，而它没有作为 `bool` 的地址。
- 值在任何位置都具有声明的类型。`flags : u64` 对应 C 的 `unsigned` 时，`flags << u64(32)` 按 64 位移位；
  `mode : bool` 对应值为 2 的 `int` 时，`mode == true` 成立。宏是一个值，无论其文本含有哪些运算符：
  对 `#define TOTAL 200 - 1`，`TOTAL % i32(10)` 是 9。
- 头文件要求为常量的参数（例如 intrinsic 的立即数操作数）写作 `comptime(name) : T`：

  ```yo
  { _mm_shuffle_epi32 } :: c_include(
    "<emmintrin.h>",
    __m128i : Type,
    _mm_shuffle_epi32 : (fn(a : __m128i, comptime(imm) : i32) -> __m128i)
  );
  ```

### 带 `const` 参数的回调

在 C 中，`int (*)(const void *, const void *)` 与 `int (*)(void *, void *)` 是两个不同的类型。用 `c_type` 为
`const` 类型命名，再指向它：

```yo
{ const_void, qsort } :: c_include(
  "<stdlib.h>",
  const_void : c_type("const void"),
  qsort : (fn(base : *void, n : usize, size : usize, compare : (fn(a : *const_void, b : *const_void) -> i32)) -> unit)
);

ascending :: (fn(a : *const_void, b : *const_void) -> i32)({
  // SAFETY: `qsort` passes the addresses of two elements of an array of `i32`.
  x := unsafe((*i32)(a).*);
  y := unsafe((*i32)(b).*);
  cond((x < y) => i32(-1), (x > y) => i32(1), true => i32(0))
});
```

同样，`c_type("const uint8_t")` 是 `const uint8_t *` 所指的类型。

检查在 C 编译器运行的地方进行，即 `yo compile`、`yo build` 和 `yo test`；`yo check` 从不打开头文件。
未使用的声明不受检查。不透明的 `Name : Type` 和 `c_type` 拼写没有值可检查。`extern("c", ...)`
没有头文件，因此没有任何东西检查它：它的类型由作者负责。

## 字符串字面量与 C 字符串

字符串字面量是静态的、以 NUL 结尾的数据，所以凡是期望 `*char` 或 `*u8` 的地方，它就是 C 字符串本身：外部函数的参数、
Yo 函数的参数（`f("abc")`，其中 `f :: (fn(s : *char) -> …)`），以及 C 可变参数位置（`printf("%s %zu\n", "abc", n)`）。
`&str` 值则不同：它是一个（指针，长度）对，字节不一定以 NUL 结尾；它不能传给 `*char` 参数，放在 C 可变参数位置是一个错误
（C 的 `...` 会把这个对读成两个参数）。请改传 C 字符串：对 `String` 或 `&str` 用 `s.to_cstr().ptr().unwrap()`，
或者为 `%.*s` 传长度和指针。

C 可变参数位置上的整数按其 Yo 类型对应的 C 类型传递：`usize` 是 `size_t`（`%zu`），`isize` 是 `intptr_t`（`%zd`），
`i64` 是 `int64_t`，在每个目标上都如此，包括 32 位目标。

## 限制

- 把 Yo 结构体采纳为 C 结构体（`Point : Type`，而 `Point` 已经是一个 Yo `struct`）会把该
  Yo 类型降低为 C 名字且不生成自己的定义；布局以头文件的定义为准。这样的字段就是已有的类型
  本身，所以 glob 会保留已有的 `Point` 绑定，而不是重新绑定它（那会被禁止遮蔽规则拒绝）。
- Yo 结构体可以只写出 C 的一部分字段；没有写出的字段在 Yo 构造的值中为零。`size_of(Point)` 与
  `align_of(Point)` 就是 C 自己的值，因此集合或 `Box` 会留出 C 所需的空间。与 `size_of(int)` 一样，只有
  C 编译器知道它们：不能用它们构成数组类型的长度或其他编译期值。
- `c_include` 可以写在该结构体、它的派生和它的使用之前或之后。请把它写在定义该结构体的模块里：如果该模块已经
  用过这个大小，而另一个模块再来采纳该类型，这次采纳就是错误 E0638。
- 派生的 `Clone` 复制 C 的整个值，包括 Yo 结构体没有写出的字段。`Eq`、`Ord`、`Hash` 与 `Debug` 只读取写出的
  字段，`Default` 则让其余字段为零。
- 枚举以同样的方式采纳：`Heat :: enum(Cold = 1, Warm = 7)`。变体的名字可以与 C 的常量不同，因此请给每个
  变体写出头文件中对应常量的数值：没有任何检查会比较它们。

## 指针

Yo 使用指针 (`*(T)`) 进行直接内存访问，类似 C。对原始指针的解引用、算术运算等危险操作需要显式 `unsafe(...)` 包装 — 详见下文 [内存安全](#内存安全)。

```yo
// 指针类型：*(T)
mut(x) := i32(1);
mut(y) := i32(2);

swap :: (fn(a : *i32, b : *i32) -> unit)(
  unsafe({
    tmp := a.*; // 解引用指针
    a.* = b.*;
    b.* = tmp;
  })
);

unsafe(swap(addr_of(x), addr_of(y))); // 传入 x 和 y 的指针
// 现在 x == 2, y == 1
```

日常的就地修改应优先使用 `name : &mut T` 参数形式（见[Type Methods](./FUNCTIONS.md#类型方法)）——它在 C 中降为相同的 `T*` ABI，但保持安全，调用方用 `&mut` 借出位置（`swap(&mut x, &mut y)`），而不是取裸地址。原始 `*(T)` 仅保留给 FFI 和本节涉及的底层场景。

当 `x` 是 `&T` 参数或其中的位置（`addr_of(x.field)`）时，`addr_of(x)` 是错误 E0921：`&T` 参数作为调用方值的副本传入，因此它的地址是被调用方的副本，调用返回后即悬空。需要调用方地址的代码应接受 `x : *T` 并由调用方传入 `addr_of(place)`，或接受按指针传递的 `x : &mut T`。对该参数的捕获指向同一个副本，因此在闭包、`io.async` 体或生成器中对捕获（`x`、`{ y : x }`、`{ y : &x.f }`）取 `addr_of` 同样是 E0921。结果可能持有该引用的函数（返回 `&T`、`&mut T`、`Option(&T)`，或 `Impl(...)`：闭包、future、迭代器）按指针接收 `&T` 参数，保留 `addr_of`，在它返回的体中也是如此；prelude 中 `Array` 的 `Index` 实现正是这样取得元素的。`T` 在自身存储中持有 `UnsafeCell` 的 `&T`（`Cell`、用户自定义的单元）同样如此：它的地址就是调用方的地址，`UnsafeCell.get` 与 `Cell.set` 正是这样到达调用方的单元的。

### 指针操作

```yo
// 使用 addr_of 创建指针
mut(x) := i32(42);
ptr := unsafe(addr_of(x)); // ptr: *(i32)
// 使用 .* 解引用（需要 unsafe — 可能读取无效内存）
value := unsafe(ptr.*); // value == 42
// 通过指针修改（需要 unsafe — 可能写入悬空指针）
unsafe(ptr.* = i32(100)); // x 现在是 100
// 指针算术（需要 unsafe — 可能产生越界地址）
arr := [i32(1), i32(2), i32(3), i32(4), i32(5)];
first := unsafe(addr_of(arr(usize(0)))); // 指向第一个元素的指针
third := unsafe(first.add(usize(2))); // 指向第三个元素
three := unsafe(third.*); // three == 3
// 指针类型转换（安全 — 只修改地址的类型标签）
float_ptr := (*f32)(first); // 将指针转换为 *(f32)
```

### 指针算术与比较

指针算术使用方法 — `p.add(n)`、`p.sub(n)`、`p.offset_from(q)` — 需要 `unsafe(...)` 包装；指针比较使用普通运算符（`==`、`!=`、`<`、`<=`、`>`、`>=`，经由 `*(T)` 上的 `Eq`/`Ord` impl）并保持安全 — 比较地址本身不会破坏内存安全。注意 `*(T) ==` 比较的是地址（同一性），而 `Rc(T)` 这样的句柄通过自己的 `Eq` impl 比较值。

```yo
{ assert } :: import("std/assert");

test("Pointer arithmetic", {
  x := 12;
  p := unsafe(addr_of(x));

  // 加法和减法（需要 unsafe — 可能产生越界地址）
  q := unsafe(p.add(2)); // 指针前进 2 个元素
  z := unsafe(q.sub(2)); // 指针后退 2 个元素
  // 比较运算符（安全 — 地址只是数据）
  assert(q > p); // q 在 p 之后
  assert(p < q); // p 在 q 之前
  assert(q >= p); // 大于等于
  assert(p <= q); // 小于等于
  assert(z == p); // 相等（相同地址）
  assert(p != q); // 不相等
  // 指针差值同样需要 unsafe（假定两指针指向同一对象）
  diff := unsafe(q.offset_from(p)); // 距离：2 个元素
  assert(diff == 2);
});
```

### 指针操作参考

算术（方法，需要 `unsafe(...)`）：

- `p.add(n)` ：前进 `n` 个元素
- `p.sub(n)` ：后退 `n` 个元素
- `p.offset_from(q)` ：带符号的元素距离（`isize`）

在每个目标平台上，一个元素都是 `size_of(T)` 个字节：

- 指向类型的大小为 0 时（例如 `*unit`），`add` 和 `sub` 返回原指针（计数仍会求值），`offset_from` 会 panic，因为没有任何元素个数能分隔两个地址。
- `*void`、指向不透明 extern 类型的指针（`c_include` 中的 `FILE : Type`）以及指向非定长类型的指针（`*[T]`、`*str`）没有可用来计数的大小：三个方法都是编译期错误（E0639）。先转换：`(*u8)(p).add(n)` 以字节计数。

比较（普通运算符，经由 `*(T)` 上的 `Eq`/`Ord` impl，安全）：

- `==` / `!=` ：地址相等 / 不等
- `<` / `<=` / `>` / `>=` ：地址排序

### consume 函数

`consume` 告诉编译器你正在初始化内存，而不是覆盖已有的值。这可以防止尝试 drop 未初始化的内存：

```yo
// 不使用 consume - 错误：尝试 drop 未初始化的值
ptr.* = some_value; // 危险！
// 使用 consume - OK：初始化，不 drop
consume(ptr.* = some_value);
```

对其他任何参数，`consume(x)` 会移动 `x`（之后再使用会报 "use of moved value"）；由于它返回 `unit`，它就是该值的最后一个所有者：被拥有的值在 consume 处释放，与 `drop(x)` 的释放完全相同。不拥有其值的绑定（`&T` 借用）只会被标记为已移动。

更多指针示例请参阅 `tests/ptr.test.yo`。

### 可空指针

Yo 使用 `Option(*(T))` 来表示可空指针：

```yo
// malloc 返回 Option(*(void))，它不是泛型函数，使用前先转换。
some_ptr := unsafe(malloc(size_of(i32)));
match(
  some_ptr,
  .Some(vp) => {
    ptr := (*i32)(vp);
    unsafe(consume(ptr.* = i32(42)));
    unsafe(printf("value: %d\n", ptr.*));
    unsafe(free(some_ptr));
  },
  .None => {
    unsafe(printf("Allocation failed\n"));
  }
);
```

**注意**：裸指针是不安全的。请尽可能使用 `Rc`、`Arc`、`Box` 和拥有所有权的集合来进行安全的内存管理。

### 句柄的 `Option` 就是一个指针

当 `T` 是裸指针**或**计数或装箱的句柄（`Rc`、`Arc`、`Box`）时，`Option(T)` 直接编译为裸指针，用 `NULL` 表示 `.None`。同样的 niche 优化也适用于「一个无字段变体 + 一个单字段句柄载荷」的二变体枚举。没有 tag 字、没有额外填充：`size_of` 就是指针本身的大小，对这类值的 `match` 编译为一次 NULL 判断。

```yo
sz_opt :: size_of(Option(*i32)); // == size_of(*i32) —— 就是指针本身
sz_box :: size_of(Box(i32)); // == size_of(*u8)   —— 就是句柄本身
Tree :: enum(Empty, Node(child : Rc(Self)));
sz_tree :: size_of(Tree); // == size_of(*u8)   —— NULL 即 Empty
```

### 内存安全

面向用户的指南见 [MEMORY_SAFETY.md](MEMORY_SAFETY.md) —— 覆盖默认安全的契约、`&mut T` 参数、包住每个原始操作的 `unsafe(...)`、`// SAFETY:` 注释约定、`yo unsafe-report`、`unwrap` 与 `expect` 的前置条件，以及整数算术规则（溢出、除以零和越界移位都会中止程序）。

所有权、移动与拷贝、`&T`/`&mut T` 引用及其来源，以及编译器检查的借用规则，见 [OWNERSHIP_AND_BORROWING.md](OWNERSHIP_AND_BORROWING.md)。

Yo 的安全模型是分层的（[MEMORY_SAFETY.md](./MEMORY_SAFETY.md)）：

- **`Rc(T)`** 是引用计数的单元，在最后一个句柄处自动释放（环会泄漏，除非用 `Weak` 打破），从构造上保证内存安全。
- **`Arc(T)`** 提供跨线程的原子 RC 共享所有权；`Send` 值通过移动转移到另一个线程。
- **`*(T)` 原始指针**可以在任何文件中书写和持有。每个作用于它的操作都要写在 `unsafe(...)` 里，写在外面就是 E1001。

`unsafe(...)` 是一个普通的内建函数调用，接受一个表达式作为参数。它纯粹是编译时标记 — 在代码生成阶段会被还原为其内部表达式，没有运行时开销。

```yo
// 指针解引用需要 unsafe：
read :: (fn(p : *i32) -> i32)(unsafe(p.*));

// 指针算术同样：
advance :: (fn(p : *i32, n : usize) -> *i32)(unsafe(p.add(n)));

// 使用块的多语句 unsafe：
write_and_read :: (fn(p : *i32, v : i32) -> i32)(
  unsafe({
    p.* = v;
    p.*
  })
);

// 指针比较（==、< 等）和 *(T) 类型转换（如 (*u8)(p)）
// 保持安全 — 它们不解引用，因此不被门控。
```

**需要 `unsafe(...)` 的操作**：指针解引用（`.*`）、`consume(p.* = v)`、指针算术（`.add(n)`、`.sub(n)`、`.offset_from(q)`）、`addr_of(x)`、C 调用、把 C 函数变成函数值、`asm(...)`、读取 union 成员，以及把原始指针传给签名接收它的函数。

**不需要包装的操作**：书写指针类型、存储和返回指针、指针比较（`<`、`==` 等）、指针类型转换（`(*u8)(p)`）。

不安全表面是可 grep 的：每个 `unsafe(` token 都标记了一处原始内存操作。没有包住任何原始操作的 `unsafe(...)` 是错误（E1002）。

如需一目了然地审计，运行 `yo unsafe-report`（或 `yo unsafe-report ./std` 仅扫描标准库）。它列出每一处 `unsafe(...)` 站点、`asm(...)` 块和 `extern(...)` 声明，带 `file:line:col` 跳转格式以方便编辑器查看。`--json` 标志输出机器可读格式，便于 CI 集成。路径下没有 `.yo` 文件是错误（退出码 1），而不是一份“0 处”的干净报告；`yo public-safe-report` 同样如此。

```yo ignore
main :: (fn() -> unit)({
  x := i32(42);
  p := addr_of(x); // error[E1001]：取地址是原始操作
  v := unsafe(x); // error[E1002]：这个 `unsafe(...)` 没有包住任何原始操作
});
```

```yo
main :: (fn() -> unit)({
  x := i32(42);
  p := unsafe(addr_of(x));
  v := unsafe(p.*); // OK
});
```

### `&mut` 参数

要在不使用原始指针的情况下实现原地修改，请使用 `name : &mut T` 参数。`&mut` 加在参数类型之前，参数行为类似于调用方变量的绑定 — 读取访问当前值，写入更新调用方的存储。在代码生成时 `name : &mut T` 在 C 中降低为 `T*`；调用方用 `&mut x` 借出该位置，编译器传递它的地址。

```yo
{ assert } :: import("std/assert");

swap :: (fn(a : &mut i32, b : &mut i32) -> unit)({
  tmp := a.*;
  a.* = b.*;
  b.* = tmp;
});

increment :: (fn(n : &mut i32) -> unit)({
  n.* = (n.* + i32(1));
});

main :: (fn() -> unit)({
  mut(x) := i32(1);
  mut(y) := i32(2);
  swap(&mut x, &mut y); // 调用点用 `&mut` 借出每个位置
  assert(x == i32(2), "swapped");
  assert(y == i32(1), "swapped");

  mut(counter) := i32(0);
  increment(&mut counter);
  increment(&mut counter);
  assert(counter == i32(2), "incremented");
});
```

编译期参数把模式写在类型上（`comptime(x) : &mut T`）。对于链式调用，将 `&mut T` 参数传递给另一个函数的 `&mut T` 参数按预期工作（该参数本身已持有借用，所以直接书写）：

```yo
double :: (fn(n : &mut i32) -> unit)({
  n.* = (n.* + n.*);
});

double_both :: (fn(x : &mut i32, y : &mut i32) -> unit)({
  double(x); // 将借用透传给 double 的 `&mut` 参数
  double(y);
});
```

### RAII（资源获取即初始化）

Yo 自动管理内存：拥有所有权的值在其所有者的作用域结束时被 drop，计数单元（`Rc`、`Arc`）在引用计数降为零时被释放。

```yo
demo :: (fn() -> unit)({
  x := String.from("World!"); // x 拥有缓冲区
  // ... 使用 x ...
  // 作用域结束时 x 被 drop，其缓冲区随之释放
});
```
