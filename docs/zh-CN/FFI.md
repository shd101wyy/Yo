# FFI：调用 C

FFI 是外部函数接口：Yo 程序通过它使用 C 写的库。你从 C 头文件中写出需要的名字，在 `unsafe(...)` 里调用它们，再用安全的
函数把它们包起来，供程序的其余部分使用。本页从声明讲到链接，说明编译器检查什么、相信什么，最后讲裸指针。

C 标准库和操作系统很少需要你这样做。`std/fs`、`std/net`、`std/process` 等模块就是安全的函数，`std/libc/*` 则声明了常用的
头文件，每个头文件一个模块：

```yo
{ strlen, memcpy } :: import("std/libc/string");
fcntl :: import("std/libc/fcntl"); // fcntl.open、fcntl.O_RDONLY
```

## 第一个绑定

一个小的 C 库，`vec.h` 和 `vec.c`：

```c
/* vec.h */
typedef struct vec2 { double x; double y; } vec2;
#define VEC_DIM 2
double vec2_dot(vec2 a, vec2 b);
void vec2_scale(vec2 *v, double k);
```

旁边的 Yo 程序：

```yo
{ println } :: import("std/fmt");

vec2 :: struct(x : f64, y : f64);
c_include(
  "\"vec.h\"",
  vec2 : Type, // 上面的 Yo 结构体就是 C 的 vec2
  VEC_DIM : i32,
  vec2_dot : (fn(a : vec2, b : vec2) -> f64),
  vec2_scale : (fn(v : *vec2, k : f64) -> unit)
);

dot :: (fn(a : vec2, b : vec2) -> f64)(
  // SAFETY: vec2_dot 只读取它的两个参数。
  unsafe(vec2_dot(a, b))
);
scale :: (fn(v : &mut vec2, k : f64) -> unit)(
  // SAFETY: 这是调用方的 vec2 的地址，C 不会留下它的副本。
  unsafe(vec2_scale(addr_of(v.*), k))
);

main :: (fn() -> unit)({
  mut(a) := vec2(x : 1.0, y : 2.0);
  scale(&mut a, 10.0);
  println(`${dot(a, vec2(x : 3.0, y : 4.0))} in ${VEC_DIM} dimensions`);
});
export(main);
```

```bash
$ yo compile main.yo --cflags vec.c -o app && ./app
110 in 2 dimensions
```

任何文件都可以写声明。对 C 函数的每次**调用**都要写在 `unsafe(...)` 里，因为编译器看不到 C 做了什么
（[MEMORY_SAFETY.md](./MEMORY_SAFETY.md)）。`dot` 和 `scale` 的签名是安全的，所以它们的调用方不用写 `unsafe`。

## 编译与链接

Yo 在它生成的 C 中 `#include` 这个头文件。头文件和库在哪里，要像写 C 程序那样告诉它：

| 你有 | `yo compile` | `build.yo` |
| --- | --- | --- |
| `c/` 中的头文件 | `-I c` | `exe.add_c_flags("-Ic")` |
| 一个 C 源文件 | `--cflags c/vec.c` | `build.c_library` 和 `exe.link`（[BUILD_SYSTEM.md](./BUILD_SYSTEM.md#c-与-objective-c-源文件)） |
| `lib/` 中的库 `libvec.a` 或 `.so` | `-L lib -l vec` | `exe.add_c_flags("-Llib -lvec")` |
| `pkg-config` 认识的库 | `--cflags "$(pkg-config --cflags --libs openssl)"` | `build.system_library` 与 `exe.link`（[BUILD_SYSTEM.md](./BUILD_SYSTEM.md#系统库pkg-config)） |

`yo build` 还会统计含有 `unsafe(...)` 的函数，在你用 `yo unsafe-report . --write-baseline` 接受它们之前会停下来
（[MEMORY_SAFETY.md](./MEMORY_SAFETY.md#unsafe-baselinetsv没有写出来的模块就是安全的)）。

## 声明 C 的名字

有两种形式：

- **`c_include("<header.h>", name : Type, …)`** 声明头文件提供的名字。系统的头文件写作 `"<header.h>"`，你自己的写作
  `"\"header.h\""`。C 编译器会用头文件检查每个声明（[见下文](#头文件检查声明)）。
- **`extern("c", name : Type, …)`** 声明没有头文件的函数。没有任何东西检查它：类型是否正确由你负责；程序没有链接到的名字是
  链接器的错误。

只要有头文件，就用 `c_include`。同一个函数如果既写在 `extern` 里，又出现在被包含的头文件里，C 就会看到两个原型；两者不一致时
它会拒绝。（`extern("Yo", …)` 指 Yo 自己运行时中的函数，供 std 使用。）

两种形式都是表达式，值是一个模块，与 `import("…")` 相同。可以绑定它、从中挑选名字，或全部取出：

```yo
// 绑定模块，每次使用时写出它的名字。
c :: c_include(
  "<stdio.h>",
  FILE : Type,
  stdout : *FILE,
  fputs : (fn(s : *char, stream : *FILE) -> int)
);
unsafe(c.fputs("hello\n", c.stdout));

// 挑选名字，也可以改名。
{ strlen : c_strlen } :: c_include("<string.h>", strlen : (fn(s : *char) -> usize));
n := unsafe(c_strlen("hello"));

// 取出全部名字。
{ ... } :: c_include("<stdlib.h>", abs : (fn(x : int) -> int));
```

- 写成语句的声明 `c_include("<stdlib.h>", abs : …);` 也会取出全部名字。
- 改了名的成员在编译出的程序中仍使用 C 的名字。
- 类型可以使用同一个调用中在它之前声明的成员，例如 `*FILE`。
- 声明的名字如果已经可见，就是错误，与其他遮蔽一样。请绑定模块，或给成员改名。写在函数里的声明只在该函数中可见。
- 顶层声明可以写在使用它的函数下面（[MODULES.md](./MODULES.md#定义顺序)）。例外是需要知道大小的结构体
  （[见下文](#用-yo-结构体表示-c-结构体)）。

## 类型怎么写

| C | Yo |
| --- | --- |
| `int`、`unsigned`、`long`、`long long`、`char` | `int`、`uint`、`long`、`longlong`、`char` |
| `int32_t`、`uint8_t`、`double`、`float` | `i32`、`u8`、`f64`、`f32` |
| `size_t`、`ssize_t` | `usize`、`isize` |
| `bool`，以及用作标志的 `int` | `bool` |
| `T *`、`const T *` | `*T` |
| `void *` | `*void` |
| `const char *` | `*char` |
| 可能为 `NULL` 的指针 | `Option(*T)`，简写为 `?*T` |
| `int (*)(int)` | `(fn(x : int) -> int)` |
| 没有返回值的函数 | `-> unit` |
| 固定参数之后的 `...` | `...` |
| `FILE`，只通过指针使用的类型 | `FILE : Type` |
| `struct stat` | `stat_buf : c_type("struct stat")` |
| `#define LIMIT 64`、枚举常量、全局变量 | `LIMIT : i32` |

`int` 和 `i32` 在 Yo 中是两个类型，用 `i32(n)` 和 `int(n)` 互相转换。在声明里可以把 C 的 `int` 写成 `i32`，省去转换。

**C 的指针要写 `*T`，不要写 `&T`。** 在 C 的签名中，`&T` 参数传递的是值的副本。接受指针的函数用 `addr_of(x)` 来调用：

```yo
{ frexp } :: c_include("<math.h>", frexp : (fn(x : f64, exponent : *i32) -> f64));

mut(e) := i32(0);
// SAFETY: frexp 在这个地址写入一个 int，而 `e` 正是一个。
m := unsafe(frexp(f64(8.0), addr_of(e))); // m == 0.5，e == 4
```

**头文件中的常量是运行时的值。** 它可以用在表达式里，也可以作为 `match` 的模式，但不能作为数组类型的长度或其他编译期的值。
宏就是一个值，不论它的文本里有什么运算符：对 `#define TOTAL 200 - 1`，`TOTAL % i32(10)` 是 9。通过绑定的模块使用时，借出或
打印之前先给它一个名字（`n := C.LIMIT;`），因为 `&C.LIMIT` 和 `${C.LIMIT}` 不能编译。

**头文件中的全局变量可以读取，但不能赋值（E0917），也没有 `addr_of`。** 需要这两者时，请加一个设置它或返回它地址的 C 函数。

### 字符串

字符串字面量是静态的，以 NUL 字节结尾，所以 C 需要 `*char` 或 `*u8` 时直接传它即可。`&str` 或 `String` 是指针加长度，
没有 NUL，在那里会被拒绝。请用 `String` 的 `to_cstr` 得到 C 字符串（对 `&str` 用 `s.to_owned().to_cstr()`），并保留到 C
用完为止：

```yo
{ printf } :: import("std/libc/stdio");
{ String } :: import("std/string");

greet :: (fn(name : &String) -> unit)({
  c := name.to_cstr(); // 以 NUL 字节结尾的副本
  // SAFETY: `c` 一直存活到调用返回。
  _n := unsafe(printf("hello %s, %zu bytes\n", c.ptr().unwrap(), name.len()));
});
```

`printf` 固定参数之后的整数按其 Yo 类型对应的 C 类型传递：`i32` 或 `int` 用 `%d`，`usize` 用 `%zu`，`isize` 用 `%zd`，
`longlong` 用 `%lld`。

### 不透明类型

如果 Yo 中没有 `Name`，`Name : Type` 就是一个 Yo 只知道名字的类型。你可以持有 `*Name`，也可以把一个 C 函数给出的 `Name`
传给另一个。它没有字段，也没有运算符。C 的名字不是合法的 Yo 名字时，用 `c_type` 写出来：

```yo
{ stat_buf, stat } :: c_include(
  "<sys/stat.h>",
  stat_buf : c_type("struct stat"),
  stat : (fn(pathname : *char, statbuf : *stat_buf) -> int)
);
```

对 `off_t` 这样的 C 整数类型，请直接写 Yo 的整数类型（`i64`），这样才能用它计算。

要把自己的缓冲区交给 C，就把参数声明为 `*void`，传入 `(*void)(ptr)`。指向的类型与头文件不同的指针会被拒绝。

### 用 Yo 结构体表示 C 结构体

如果 `Name` 是 Yo 结构体，就像上面的 `vec2`，`Name : Type` 表示它就是 C 中同名的结构体。C 没有 `typedef` 时用
`Point : c_type("struct point")`。布局以 C 为准：

- 列出你需要的字段，使用 C 的名字。在 Yo 构造的值中，没有列出的字段为零。
- `size_of(Point)` 和 `align_of(Point)` 是 C 的数值，只有 C 编译器知道，所以不能用它们作为数组长度。
- `c_include` 可以写在结构体、它的派生和它的使用之前或之后。请写在定义该结构体的模块里：如果另一个模块在该大小已被使用之后才采用
  这个类型，那次采用就是 E0638。
- 派生的 `Clone` 复制 C 的整个值，包括你没有列出的字段。`Eq`、`Ord`、`Hash` 和 `Debug` 只读取列出的字段，`Default` 把其余字段设为零。

有些字段要留意：

- **位域**按名字读写：`f.high` 和 `f.high = v`。它没有地址，所以 `&mut f.high` 是 E0968：请修改你自己的变量，再写回去。
- **数组字段**（C 中的 `T a[N]`）是 `Array(T, N)`。元素类型和大小都必须与 C 一致。
- **对应 C 的 `int` 的 `bool` 字段**读到的是该整数的真假。它没有作为 `bool` 的地址。
- **对应 C 的 `_Bool` 的整数字段**不会被检查发现，0 和 1 以外的数会在传递中改变。请声明为 `bool`。

枚举用法相同：`Heat :: enum(Cold = 1, Warm = 7)`。请给每个变体写上头文件中对应常量的数值，因为没有任何检查会比较它们。

**联合体**不能采用 C 的名字。请让它保持不透明，在 C 中读取，或通过一个指针读取，它指向成员相同的 Yo 联合体：

```yo
Num :: union(i : i32, f : f32);
{ CNum, num_make } :: c_include("\"num.h\"", CNum : c_type("union num"), num_make : (fn() -> CNum));

u := unsafe(num_make());
// SAFETY: `Num` 的成员与 `union num` 相同，而且 num_make 写入的是 `i`。
n := unsafe((*Num)(addr_of(u)).*.i);
```

### 必须是常量的参数

头文件中有些函数需要常量，例如 x86 intrinsic 的重排掩码。写作 `comptime(name) : T`，并传入字面量或 `::` 常量：

```yo
{ _mm_shuffle_epi32 } :: c_include(
  "<emmintrin.h>",
  __m128i : Type,
  _mm_shuffle_epi32 : (fn(a : __m128i, comptime(imm) : i32) -> __m128i)
);
```

## 头文件检查声明

C 编译器会把程序用到的每个 `c_include` 成员与头文件比较。不一致的是 E0638，位置就在声明那一行：

```yo ignore
{ abs : c_abs } :: c_include("<stdlib.h>", abs : (fn(x : f64) -> f64));
//                                         ^^^ error[E0638]: the function `abs` is not declared as <stdlib.h> declares it
//                                             note: the C compiler says: implicit conversion turns floating-point number into integer: 'double' to 'int'
```

规则是**值在 Yo 与 C 之间传递时必须保持不变**，类型不必相同：

- 对函数，检查参数的个数、每个传入的参数和传出的结果。对全局变量或常量，检查传出的值。对结构体，双向检查每个列出的字段。
- 结果的类型可以更宽：`int` 可以写成 `i64` 或 `f64`。任何结果都可以写成 `-> unit`。
- 更窄的结果（`size_t` 写成 `i32`）、改变的符号（`ssize_t` 写成 `usize`）以及用浮点数代替整数都会被拒绝。
- 指针必须指向相同的类型。`const` 等限定符不计在内，回调的类型除外（[见下文](#回调以及把-c-函数当作值)）。
- 值具有你声明的类型。`flags : u64` 对应 `unsigned` 时，`flags << u64(32)` 按 64 位移位。

检查在编译 C 时进行：`yo compile`、`yo build` 和 `yo test` 会检查，`yo check` 不会。从未使用的成员不检查。

## 回调，以及把 C 函数当作值

C 需要函数指针的地方可以传 Yo 函数。它不能是带捕获的闭包，类型也必须与 C 的完全一致，包括 `const`。用 `c_type` 给 `const`
类型命名：

```yo
{ const_void, qsort } :: c_include(
  "<stdlib.h>",
  const_void : c_type("const void"),
  qsort : (fn(base : *void, n : usize, size : usize, compare : (fn(a : *const_void, b : *const_void) -> i32)) -> unit)
);

ascending :: (fn(a : *const_void, b : *const_void) -> i32)({
  // SAFETY: `qsort` 传入的是 `i32` 数组中两个元素的地址。
  x := unsafe((*i32)(a).*);
  y := unsafe((*i32)(b).*);
  cond((x < y) => i32(-1), (x > y) => i32(1), true => i32(0))
});

main :: (fn() -> unit)({
  mut(xs) := [i32(3), i32(1), i32(2)];
  // SAFETY: 地址、个数和元素大小描述的正是 `xs`。
  unsafe(qsort((*void)(addr_of(xs(usize(0)))), usize(3), size_of(i32), ascending));
});
export(main);
```

反过来，把 C 函数用作 Yo 的函数值是原始操作（在 `unsafe(...)` 之外是 E1001）。通过函数值进行的调用不需要 `unsafe`，所以产生
这个值的代码要为之后的每次调用负责：

```yo
C :: c_include("<ctype.h>", toupper : (fn(c : i32) -> i32));
apply :: (fn(f : (fn(c : i32) -> i32), n : i32) -> i32)(f(n));

// SAFETY: toupper 对 EOF 和 0..=255 有定义，97 在其中。
upper := apply(unsafe(C.toupper), i32(97));
```

如果无法负责，就传一个先检查参数再调用它的 Yo 函数。`upper :: C.toupper` 不产生值。它是这个 C 函数的第二个名字，对它的调用
就是 C 调用。

## 两种后端的差别

Yo 经由 LLVM IR 或经由 C 编译（[INSTALL.md](./INSTALL.md#c-还是-llvm-ir--backend)），一个绑定可能在其中一种可用，在另一种不可用。
LLVM 后端不能编译某样东西时，构建以 E1510 停止并指出它，这时用 `--backend c`（`build.yo` 中是 `backend : .C`）可以构建这个程序：

| 你的绑定中有 | LLVM 后端 | C 后端 |
| --- | --- | --- |
| 含位域的结构体，按值使用 | E1510 | clang 可用；gcc 可能拒绝（E0638） |
| packed 结构体，按值使用 | E1510 | 可用 |
| `__m128i` 这样的向量类型，按值使用 | E1510 | 可用 |
| 写入对应 C 的 `int` 的 `bool` 字段 | E1510；请改为构造新的结构体值 | 可用 |

## 裸指针

`*T` 是裸指针。持有、存储、比较和转换它都是安全的；透过它访问则不是。哪些操作需要 `unsafe(...)`，完整列表见
[MEMORY_SAFETY.md](./MEMORY_SAFETY.md#unsafe哪些操作写在里面)。在 Yo 代码中请优先使用 `&T`、`&mut T` 和集合；裸指针用于 C，
以及数据结构的内部。

```yo
mut(x) := i32(42);
p := unsafe(addr_of(x)); // p : *i32
v := unsafe(p.*); // 读取：42
unsafe(p.* = i32(100)); // 写入：x 是 100

arr := [i32(1), i32(2), i32(3)];
first := unsafe(addr_of(arr(usize(0))));
third := unsafe(first.add(usize(2))); // 向后两个元素
three := unsafe(third.*); // 3

bytes := (*u8)(first); // 转换只改变类型
```

### 取地址

`addr_of(x)` 是绑定、字段或元素的地址。只要那个位置还存在、没有被移动，它就有效。

**对 `&T` 参数取 `addr_of` 是 E0921**，对它的字段或对它的捕获取地址也一样。较小的 `&T` 以副本传递，取到的会是副本的地址。需要
调用方的地址时，请接受 `x : *T` 或 `x : &mut T`。有两种 `&T` 参数总是按地址传递，可以使用 `addr_of`：结果可能持有这个引用的函数
的参数，以及类型中含有 `UnsafeCell` 的参数。

### 算术与比较

| 调用 | 结果 |
| --- | --- |
| `p.add(n)`、`p.sub(n)` | 向后或向前 `n` 个元素的指针；`n : usize` |
| `p.offset_from(q)` | 以元素计的距离，类型是 `isize`；两者必须指向同一块分配 |
| `p == q`、`p < q`…… | 比较地址；是安全的 |
| `p.clone()` | 同一个指针，不是它指向的值。所指值的成员写作 `p.*.name` |

一个元素是 `size_of(T)` 个字节。`*void`、指向不透明类型的指针和 `*[T]` 没有元素大小，对它们做算术是 E0639：请先转换成 `*u8`，按
字节计数。对大小为 0 的类型，`add` 和 `sub` 返回同一个指针，`offset_from` 会 panic。

### 写入新的内存：`consume`

`p.* = v` 先丢弃 `p` 处的旧值，再写入新值。新的内存里没有旧值，所以那里要写 `consume(p.* = v)`，它不丢弃任何东西：

```yo
{ malloc, free } :: import("std/libc/stdlib");

match(
  unsafe(malloc(size_of(String))), // Option(*void)：malloc 可能失败
  .Some(raw) => {
    p := (*String)(raw);
    // SAFETY: 这个块是新的，大小正好是一个 String。
    unsafe(consume(p.* = String.from("made by hand")));
    unsafe(drop_in_place(p)); // 释放 String 拥有的东西
    unsafe(free(.Some(raw))); // 然后释放这个块
  },
  .None => ()
);
```

对其他任何参数，`consume(x)` 都会移动 `x` 并丢弃它，与 `drop(x)` 相同。

### 可能为空的指针

`*T` 不为空。C 的指针可能为空时，写 `Option(*T)` 或 `?*T`，并对它做 `match`。它占一个机器字，以 `NULL` 表示 `.None`，所以在参数、
结果和字段中都与 C 的布局相同。`Rc`、`Arc` 或 `Box` 的 `Option` 同样占一个字；只有一个这样的载荷、另一个变体没有载荷的枚举也是如此：

```yo
sz_opt :: size_of(Option(*i32)); // == size_of(*i32)
Tree :: enum(Empty, Node(child : Rc(Self)));
sz_tree :: size_of(Tree); // == size_of(*u8)：NULL 就是 Empty
```
