# 内存安全

如果一个程序从不读取、写入或释放不该它碰的内存，它就是内存安全的。在 Yo 中，这是对 `unsafe(...)` 之外所有代码的
规则。本页说明编译器会拒绝哪些错误、哪些错误会让运行中的程序停下来、C 库或分配器所需的不安全代码怎样写，以及哪些事情
没有保证。

如果你不写 `unsafe(...)`，只需要读[第一节](#unsafe-之外保证什么)、[引用环会泄漏](#引用环会泄漏)和
[这个模型不保证什么](#这个模型不保证什么)。

## `unsafe(...)` 之外保证什么

下面每一种错误在 C 中都是未定义行为。在 Yo 中，它要么是编译错误，要么让程序停下来，并给出指明行号的消息：

| 错误 | 在 Yo 中会怎样 |
| --- | --- |
| 引用比它指向的值活得更久 | 编译错误：E0911、E0912、E0923 |
| 值被移动之后再使用，或释放两次 | 编译错误：E0901。一个值只有一个所有者，只被丢弃一次 |
| 列表的元素正被借用时让列表增长 | 编译错误：E0911 |
| 空指针 | 引用永远不为空；可能没有的值是 `Option` |
| 变量还没有值就读取它 | 编译错误：E0404 |
| 下标越界 | 程序停止；`xs.get(i)` 则返回 `Option` |
| 整数溢出、除以零、移位位数过大 | 程序停止（[见下文](#会让程序停止的检查)） |
| 对共享的值进行两个冲突的访问 | 经由 `Rc` 或 `Arc` 是编译错误（E0919）；在 `RefCell` 中是 panic；在 `Mutex` 中是等待 |
| 线程之间的数据竞争 | 编译错误：E0602，由 `Send` 和 `Sync` 判断（[THREAD_SAFETY.md](./THREAD_SAFETY.md)） |
| 通过裸指针读写、调用 C | 在 `unsafe(...)` 之外是编译错误：E1001 |

所有者与引用的规则见 [OWNERSHIP_AND_BORROWING.md](./OWNERSHIP_AND_BORROWING.md)。std 的集合内部使用裸指针，每一处
都写在它自己的 `unsafe(...)` 里；没有哪个方法会交出裸指针而不在类型中写明。

这是设计，编译器的测试保证它得到遵守。它不是一条被证明的定理：如果一段安全代码破坏了内存，那是编译器的 bug，
值得报告。

## 会让程序停止的检查

运行时检查失败会结束进程，并给出消息和源码中的位置。在任何优化级别都是如此，其他代码也无法捕获它。

**算术。** 整数的 `+`、`-`、`*` 和取负在溢出时停止，除法和取余在除以零和 `MIN / -1` 时停止，移位在位数达到类型宽度时
停止：

```yo
x := i32.MAX;
y := (x + i32(1)); // 停止："integer addition overflow (at file:line:col)"
```

如果溢出不是错误，就写明你想要什么：

| 你想要 | 写法 |
| --- | --- |
| 回绕（哈希、计数器） | `a.wrapping_add(b)`、`wrapping_sub`、`wrapping_mul` |
| 得到 `Option`，溢出时为 `.None` | `a.checked_add(b)` |
| 该类型中最接近的值 | `a.saturating_add(b)` |

从浮点数到整数的转换不会让程序停止：超出范围的值变成该类型的最小值或最大值，`NaN` 变成 `0`。（超出范围的常量是
编译错误。）

**`unwrap` 与 `expect`。** 对 `.None` 或 `.Err` 调用它们会让程序停在调用方那一行，`expect` 还会附上你写的文字：
`requires failed: self.is_some(): no scores (at app.yo:7:22)`。类型已经说明值可能不存在，所以在无法说明它一定存在的
地方，请处理这种情况：

```yo
best := scores.max().unwrap(); // `scores` 为空时停止

(safe : i32) = match(scores.max(), .Some(s) => s, .None => i32(0));
or_zero := scores.max().unwrap_or(i32(0));
or_call := scores.max().unwrap_or_else(() => recompute());
```

怎样把失败传给调用方，见 [ERROR_HANDLING.md](./ERROR_HANDLING.md)。

## 引用环会泄漏

`Rc` 或 `Arc` 的单元随最后一个句柄释放。在环中，每个单元都让下一个单元保持存活，所以谁也不会被释放，它们的 `Drop`
也永远不会运行。Yo 没有环回收器。泄漏并非不安全：没有任何东西指向已释放的内存。

```yo
{ RefCell } :: import("std/sync/refcell");

Node :: struct(value : i32, next : Option(Rc(RefCell(Self))));

main :: (fn() -> unit)({
  a := Rc.new(RefCell(Node).new(Node(value : i32(1), next : .None)));
  b := Rc.new(RefCell(Node).new(Node(value : i32(2), next : .Some(Rc.clone(&a)))));
  a.*.with_mut(n => {
    n.next = .Some(Rc.clone(&b)); // a -> b -> a：两个计数都到不了零
  });
});
export(main);
```

让回边使用不拥有值的句柄，即 `Weak` 或 `ArcWeak`（[WEAK.md](./WEAK.md)）。有三种办法帮你发现无意中构成的环：

- `yo test` 会让泄漏的测试失败（[见下文](#yo-test---allocator-debug运行时的泄漏与堆误用)）。
- 如果程序的根模块声明了带 `report_at_exit : true` 的 `Tlsf` 或 `Debug` 堆
  （[EXPLICIT_ALLOCATORS.md](./EXPLICIT_ALLOCATORS.md#进程堆global_allocator)），它会打印还剩下什么。对上面的程序：

  ```text
  heap: peak 96.0 B of 1024.0 KiB, 2 allocations, live at exit: 2 blocks / 96 bytes
  ```

- 约束 `where(T <: Acyclic)` 只接受无法构成这种环的类型（[WEAK.md](./WEAK.md#acyclic-标记)）。

## 原始操作

裸指针（`*T`）是普通的值。任何代码都可以写出这个类型、持有指针、存储它、返回它、比较它，以及把它转换成另一种指针类型。
编译器无法检查的是**透过指针去访问**，这需要 `unsafe(...)`。

### `unsafe(...)`：哪些操作写在里面

下面每一项写在 `unsafe(...)` 之外都是 E1001：

| 操作 | 示例 | 在安全代码中使用 |
| --- | --- | --- |
| 通过指针读写 | `unsafe(p.*)`、`unsafe(p.* = v)`、`unsafe(consume(p.* = v))`（[新的内存](./FFI.md#写入新的内存consume)） | 下标、`for(&xs, x => …)`、`&mut T` 参数 |
| 由指针得到引用 | `r := unsafe(&p.*)` | `&x`、`&mut x` |
| 取地址 | `unsafe(addr_of(x))` | `&x`、`&mut x` |
| 指针算术 | `unsafe(p.add(n))`、`unsafe(p.sub(n))`、`unsafe(p.offset_from(q))` | 下标、区间 |
| 调用签名中含有裸指针的函数 | `unsafe(read_at(p, n))`、`unsafe(drop_in_place(p))` | 基于集合和引用的 API |
| 调用 C 函数 | `unsafe(abs(int(-2)))` | std 的包装（`std/fs`、`std/net`、`std/sys`） |
| 把 C 函数当作值 | `f := unsafe(C.toupper)` | 由 Yo 函数来调用它 |
| 内联汇编 | `unsafe(asm("nop"))` | 无 |
| 读取联合体的成员 | `unsafe(u.x)` | `enum` 与 `match` |
| 手动声明 `Send` 或 `Sync` | `unsafe(impl(T, Send()))` | 让编译器推导 |
| 实现 `CloneInto`：它得到未初始化的内存，而 `Box.clone` 随后把它当作值使用 | `unsafe(impl(T, CloneInto(...)))` | 实现 `Clone`，它会带来 `CloneInto` |

`unsafe(...)` 在运行时没有开销。它标记这一行，让审阅者找得到每一个可能出错的地方。

**它覆盖的是括号之间写出的内容**，不包括在那里被调用的函数的函数体。所以函数内部的原始操作在那个函数里标记；接受裸指针
的函数因为签名如此，每次调用也要标记：

```yo
{ memcpy } :: import("std/libc/string");

copy_bytes :: (fn(dst : *u8, src : *u8, n : usize) -> unit)({
  // SAFETY: 调用方传入两个互不重叠、各有 `n` 字节的有效块。
  unsafe(memcpy((*void)(dst), (*void)(src), n));
});
// 调用方写：unsafe(copy_bytes(d, s, n))
```

给原始操作一个安全的签名（引用、集合、指针字段私有的结构体），它的调用方就不用写 `unsafe`。

三条规则让这些标记保持可信：

- 包着非原始操作的 `unsafe(...)` 是错误（E1002）。泛型函数体中的不作判断，因为一个实例可能需要它，另一个不需要。
- 为暴露裸指针的类型写的 trait `impl` 不能含有 `unsafe(...)`（E1003）。泛型调用方通过 trait 到达这个方法，那里没有
  任何东西能提醒它。请把指针字段设为私有，或写成固有方法。
- 这些规则在依赖中同样成立。含有未标记原始操作的包会在你的构建中报 E1001，消息会指出是哪个包。请换用修好的版本，或
  使用本地副本（`yo.toml` 中的 `{ path = "..." }`）。

`yo fix <path> --unsafe-wraps` 会补上缺少的标记，并去掉空的标记。它只看得到一个目标平台的代码；对其他平台请加上
`--target <triple>`。

### 哪些签名会暴露指针

如果调用方能从一个类型中取得裸指针，这个类型就暴露了裸指针：`*T` 本身；载荷中含有它的 `Option`、元组、数组或枚举；
以及含有这样的字段、且字段名不以 `_` 开头的结构体。指针字段全部私有的结构体不暴露任何东西，因为只有它自己的模块能把
指针放进去。`ArrayList(T)` 和 `Allocator` 正因如此可以出现在任何签名中。类型为类型参数 `T` 的参数不暴露任何东西，
不论 `T` 变成什么。

### 原地销毁一个值：`drop_in_place`

`drop_in_place(p)` 丢弃 `p` 处的值，而不移出它：它的 `Drop` 会运行，它拥有的一切都被释放。之后这个槽位里是无效的
字节。请在那里写入新值，或释放这个槽位；不要读取它，也不要再次丢弃：

```yo
{ free } :: import("std/libc/stdlib");

destroy_one :: (fn(slot : *String) -> unit)({
  // SAFETY: `slot` 处是本函数拥有的一个有效 String。
  unsafe(drop_in_place(slot));
  unsafe(free(.Some((*void)(slot))));
});
```

### 通过共享借用写入：`UnsafeCell`

`&` 所到之处只能读取，编译器也依赖这一点。唯一的例外是 `UnsafeCell(T)` 的内部，它在 prelude 中。凡是用
`self : &Self` 的方法改变自身的类型都含有一个：`Cell`、`RefCell`、`Mutex`、`RwLock`、`OnceLock`。

`c.get()` 是指向载荷的 `*T`，供不安全代码使用。`c.get_mut()` 和 `c.into_inner()` 独占这个单元，所以不需要 `unsafe`。

```yo
{ assert } :: import("std/assert");

Counter :: struct(_n : UnsafeCell(i32));
impl(
  Counter,
  bump : (fn(self : &Self) -> unit)({
    p := self._n.get();
    // SAFETY: `Counter` 不是 `Sync`（它的 `UnsafeCell` 不是），
    // 而且没有把指向计数的引用交出去。
    unsafe(p.* = (p.* + i32(1)));
  }),
  count : (fn(self : &Self) -> i32)(unsafe(self._n.get().*))
);

main :: (fn() -> unit)({
  c := Counter(_n : UnsafeCell.new(i32(0)));
  c.bump();
  c.bump();
  assert(c.count() == i32(2), "both writes reached `c`");
});
export(main);
```

`UnsafeCell` 不是 `Sync`。含有它并自己加锁的类型用 `unsafe(impl(T, Sync()))` 声明，并为此负责。

## 不安全代码必须遵守什么

在 `unsafe(...)` 里，编译器相信你。下面是它所依赖的承诺。违反其中一条，程序里别处的安全代码就可能读到已释放的内存、得到
错误的值或崩溃：

- **你透过的指针指向一个有效的、已初始化的、类型相符的值**，地址满足该类型的对齐，而且那里的值合法：`bool` 是 0 或 1，
  枚举是它的某个变体，引用不为空。
- **你的模块中没有任何安全函数能被用来破坏这一点。** 不写 `unsafe` 的调用，无论怎样组合，都不得通过目标已经不在的指针读、写
  或释放。公开的指针字段，或谁都能写的全局值，都是不写 `unsafe` 的代码也能改变的状态。
- **`&T` 还在使用时，没有人写入它所指的位置**，`UnsafeCell` 的内部除外。`&mut T` 还在使用时，它是到达那个位置的唯一
  途径。
- **每个值只被丢弃一次。** 通过指针按位复制会产生第二个所有者，除非遗忘第一个。
- **你告诉 C 函数的都是真的**：参数类型、长度、由谁释放什么，以及 C 不会留着指向某个值的指针，而这个值之后又被 Yo 移动或
  丢弃（[FFI.md](./FFI.md)）。

编译器会用到第三条承诺。它把较小的 `&T` 作为值的副本传递，所以下面的结果取决于 `P` 的大小。这是程序的 bug，
`yo check --report` 标为 `proved` 的契约在这个程序中也可能不成立：

```yo
P :: struct(a : usize);
read_after :: (fn(r : &P, p : *P) -> usize)({
  unsafe((p.*).a = usize(9)); // 错误：`r` 指向同一个位置
  r.a
});
main :: (fn() -> unit)({
  mut(x) := P(a : usize(5));
  p := unsafe(addr_of(x));
  _out := unsafe(read_after(&x, p)); // 5 或 9
});
export(main);
```

### 借用检查器不跟踪指针

`unsafe(...)` 不会关闭借用检查器：在它里面，对具名位置的每个 `&` 仍照常检查。但裸指针不带来源。由指针得到的引用
（`x := unsafe(&mut p.*)`）不与任何所有者相连，由同一个指针得到的两个 `&mut` 绑定都会被接受。同一时间只使用其中一个，是你的
承诺。

你自己的类型也是如此。带有私有裸指针而没有来源的类型在借用检查之外，没有任何东西提醒它的使用者。要处于检查之内，类型就
要有来源参数，并持有指向所有者的引用：

```yo
Num :: struct(_v : Box(i32));

// 在检查之外。把 `View` 存储或返回到比它的 `Num` 更久的地方，
// 能通过编译，并会读取已释放的内存。
View :: struct(_p : *i32);
impl(View, get : (fn(self : &Self) -> i32)(unsafe(self._p.*)));

// 在检查之内。`p` 是它所读取的 `Num` 的来源，所以把 `NumRef` 存到比
// `Num` 更久的地方是 E0911 或 E0923，返回它是 E0912。
NumRef :: (fn(comptime(p) : Origin) -> comptime(Type))(struct(_num : &(Num, p)));
impl(generic(p : Origin), NumRef(p), get : (fn(self : &Self) -> i32)(self._num._v.*));

impl(
  Num,
  view : (fn(self : &Self) -> View)(unsafe(View(_p : addr_of(self._v.*)))),
  lend : (fn(self : &Self) -> NumRef(self))(NumRef(self)(_num : self))
);
```

如果类型必须持有指向别人存储的指针，又说不出所有者是谁，还有两种办法：每次使用时检查代数编号；或者只能由接受裸指针的
函数构造，由调用方的 `unsafe(...)` 作出承诺。

### 显式分配器

完整指南是 [EXPLICIT_ALLOCATORS.md](./EXPLICIT_ALLOCATORS.md)。写出分配器、把它传下去都是安全的。有两件事由你保证：

- **分配器比它的内存块和由它得到的每个 `Allocator` 值活得更久**，而且在使用期间它的状态不移动。`Allocator.from(&STATE)`
  只接受模块级的状态，所以不会出错。对 `unsafe(Allocator.from_raw(p))` 则没有任何检查。std 自己那些基于缓冲区的分配器，如果在
  还有存活的块时被丢弃，会 panic。
- **`Allocator.alloc` 得到的块是裸指针。** `Allocator.free(ptr, size, align)` 需要分配时所用的大小和对齐。

`Io.from_raw(ctx, vtable)` 是建立在你自己的执行器之上的 `Io`，它对 `ctx` 有同样的要求。

### `// SAFETY:` 注释

在每个 `unsafe(...)` 上方写明承诺为什么成立。以 `SAFETY:` 开头、位于该处上方八行之内的注释会由 `yo unsafe-report` 打印
出来：

```yo
match(
  self._ptr,
  // SAFETY: 子句 `requires(self.has_index(&idx))` 即 idx < self._length；
  // _ptr 指向 self 拥有的缓冲区，self 存活期间它有效。
  .Some(_ptr) => unsafe(_ptr.add(idx)),
  .None => panic("ArrayList: index on empty list")
)
```

## 审计工具

### `yo unsafe-report [path]`

列出某个路径下的每个不安全构造，以及每个**不安全函数**，即函数体中含有 `unsafe(...)` 的函数。对只有下面这个模块的包：

```yo
// src/ascii.yo
{ toupper } :: c_include("<ctype.h>", toupper : (fn(c : i32) -> i32));

upper :: (fn(b : u8) -> u8)(
  // SAFETY: toupper is defined for 0..=255, every value of a u8.
  u8(unsafe(toupper(i32(b))))
);
export(upper);
```

```text
$ yo unsafe-report ./src
Unsafe surface report
=====================

Scanned 1 .yo file(s).
  unsafe(...) sites: 1
    extern-call: 1
    deref:       0
    arith:       0
    addr-of:     0
    other:       0
  asm(...) sites:    0
  extern(...) sites: 0
  unsafe functions:  1 in 1 module(s)

Top extern callees (by unsafe-wrapped call-site count):
     1  toupper

Findings (file:line:col):
  src/ascii.yo:6:6: unsafe(extern-call:toupper) — u8(unsafe(toupper(i32(b))))
    SAFETY: toupper is defined for 0..=255, every value of a u8.

Unsafe functions (file:line:col):
  src/ascii.yo:4:1: upper — 1 unsafe(...) site(s)

Unsafe functions per module:
  1  src/ascii.yo
```

`--json` 输出同样的内容，供程序读取。

### `unsafe-baseline.tsv`：没有写出来的模块就是安全的

`yo build` 按 `yo.toml` 旁边的 `unsafe-baseline.tsv` 检查你的包中的每个模块。文件的一行是模块、一个制表符和它可以拥有的
不安全函数的数目。没有写进文件的模块一个也不能有；没有这个文件时，所有模块都是如此。所以模块中的第一个 `unsafe(...)` 会让构建失败，直到有人
加上一行，审阅者也会在 diff 中看到这一行：

```text
error: the unsafe functions of 1 module(s) rose above the unsafe baseline:
  src/main.yo: 2 unsafe function(s), /home/me/app/unsafe-baseline.tsv allows 0
```

`yo unsafe-report . --write-baseline` 写出这个文件。依赖的模块由那个包自己的构建来检查。

### `yo public-safe-report [path]`

列出签名中暴露裸指针的公开函数。库用它来保持安全接口的整洁。

### `yo test --allocator debug`：运行时的泄漏与堆误用

在有 AddressSanitizer 的平台上，`yo test` 在它之下运行每个测试，并让泄漏的测试失败。`yo test --allocator debug` 在所有平台上
都可用。它让每个测试程序运行在一个会跟踪自己堆的分配器上，并能发现：

- **重复释放，或释放不是它分配的指针。** 程序中止，消息是
  `debug allocator: double free: free of block #N (S bytes), already freed`，或给出这个指针。
- **通过悬垂指针写入。** 已释放的块会填上固定的字节，并保留一段时间（最多 64 MiB）。其中的改变在块被放行时或退出时报告：
  `block #N (S bytes) was written after it was freed (first changed byte at offset K)`。
- **读取没有写过的内存。** 新的块填满 `0xAA`，所以这种值很容易认出来。
- **泄漏。** 测试体返回时如果还有存活的块，测试以 `Memory leak detected` 失败，并列出最多 32 个泄漏的块。模块级的值仍能到达
  的块另外计数，不算泄漏。

块以它的分配序号命名。设置 `YO_DEBUG_ALLOC_TRAP=<n>`，程序就会在第 `n` 次分配时中止，调试器便能显示它来自哪里。

有两种情况只列出而不作判断：程序调用了 `exit()`，这时不会运行任何 drop；或者 `main` 返回一秒后仍有线程在运行。
`YO_TEST_LEAK_VERDICT=0` 为 `yo test` 关闭这项判断，你自己启动的测试程序则用 `YO_DEBUG_ALLOC_VERDICT=0`。这个分配器不检查
释放时给出的大小。

程序可以把 `Debug` 声明为全局分配器来检查自己的堆
（[EXPLICIT_ALLOCATORS.md](./EXPLICIT_ALLOCATORS.md#进程堆global_allocator)）。那是一个更轻的分配器，没有表，也不保留已释放的块。
它凭每个块旁边的校验字发现大多数重复释放和外来指针，退出时的报告从不改变退出状态。

## 这个模型不保证什么

- **程序是正确的。** 安全代码仍可能有逻辑错误、panic、死循环或耗尽内存。对付第一种的工具是契约
  （[FORMAL_VERIFICATION.md](./FORMAL_VERIFICATION.md)）。
- **什么都不泄漏。** 引用环会泄漏（[见上文](#引用环会泄漏)）。
- **栈用尽时有序结束。** 递归过深时，操作系统会结束进程，此后程序中的任何代码都不再运行。调用能有多深，见
  [FUNCTIONS.md](./FUNCTIONS.md#调用能有多深)。
- **关于不安全代码和 C 的任何事。** 一处错误的 `unsafe(...)`，或一个错误的 C 声明，都可能破坏离它很远的安全代码。std 和依赖
  中的这类代码也包括在内。
- **两件不要求写 `unsafe(...)`、却同样要小心的事。**
  - 信号处理器，即 `std/signal` 的 `on_signal`。它会在任意位置打断程序，可能正好在分配内存或写入变量的中途，而它做了什么
    没有人检查。它只可以设置一个由程序读取的原子标志，不可以做别的：创建 `String` 或写入模块级 `String` 的处理器，
    可能使同一块内存被释放两次。
  - `AllocOps` 或 `GlobalAlloc` 的 `impl`，也就是你自己的内存分配器。程序相信它返回的地址。请写成
    `unsafe(impl(T, AllocOps(...)))`，让读者看得到它。
- **检查本身没有 bug。** 借用检查器经过测试，但没有被证明。依赖它的程序最好用 `yo test` 测试：它的 AddressSanitizer 运行能看到
  编译器 bug 放过的释放后使用。

## 延伸阅读

- [OWNERSHIP_AND_BORROWING.md](./OWNERSHIP_AND_BORROWING.md)：所有者、移动、引用与来源。
- [THREAD_SAFETY.md](./THREAD_SAFETY.md)：什么可以交给另一个线程。
- [FFI.md](./FFI.md)：裸指针与调用 C。
- [EXPLICIT_ALLOCATORS.md](./EXPLICIT_ALLOCATORS.md)：内存从哪里来。
