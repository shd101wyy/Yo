# 能力

能力是显式的：调用方的事件循环、全局分配器以外的分配器、程序自己定义的能力，不交给函数，函数就不能使用。
事件循环上的 I/O、在分配器中的放置，以及失败，都写在函数的签名里：

| 能力         | 函数如何得到它                     | 参数或结果示例              |
| ------------ | ---------------------------------- | --------------------------- |
| I/O、异步    | 一个 `Io` 参数                     | `io : Io`                   |
| 内存分配     | 一个 `Allocator` 实参              | `alloc : Allocator`         |
| 失败         | 一个 `Result` 结果                 | `-> Result(i32, ParseError)` |
| 其他能力     | 一个实现某 trait 的值，作为参数传入 | `out : &mut H`，`where(H <: Emit)` |

所以**签名就是能力清单**，下面列出的、每个函数都能执行的操作除外。类型
检查器保证两个方向都成立：函数体拿不到没有交给它的 `Io`，调用方也不能省略参数。
没有 `Io` 参数的函数不会在调用方的事件循环上发起任何操作，除非它读取了某个模块自己
的变量里存放的 `Io`（[见下文](#表之外)）；不返回 `Result` 的函数不会以一个调用方
必须处理的值失败。

## 每个函数都能做的事

下面这些操作不需要任何能力，任何函数都可以执行。每一项要么是对进程级状态的阻塞
调用（事件循环没有对应的操作），要么是读取关于进程的一个事实。std 的其他
操作都要接收一个 `Io`、一个 `Allocator`，或调用方交给它的值，例如一个已打开的 `File`。

| 操作 | std | 为什么不需要能力 |
| --- | --- | --- |
| 写标准输出和标准错误 | `println`、`print`、`eprintln`、`eprint`（`std/fmt`） | 对每个进程都有的描述符的一次阻塞写入。读标准输入需要 `io` |
| 读取和修改环境变量、命令行参数和标准目录 | `std/env`：`env.var`、`env.vars`、`env.set_var`、`env.remove_var`、`args`、`current_dir`、`set_current_dir`、`current_exe`、`home_dir`、`config_dir`、`cache_dir`、`temp_dir` | 进程级状态，用一次不等待设备的调用读取或设置 |
| 读时钟 | `Instant.now`、`SystemTime.now`、`DateTime.now_utc`（`std/time`） | 一次 `clock_gettime`。等待一段时间要经过 `io`：`sleep(d, io)` |
| 阻塞线程 | `sleep_blocking`（`std/time`） | 它让线程以及线程上的所有任务停下，用于不运行事件循环的线程 |
| 从线程的随机数生成器取随机数 | `rand_u32`、`rand_u64`、`rand_f64`、`rand_bool`、`rand_below`、`rand_range`、`rand_range_inclusive`（`std/rand`） | 由操作系统播种的线程局部状态。需要可复现的运行时，带种子的 `Rng` 是一个值，像其他值一样传递 |
| 从操作系统读取随机字节 | `random_bytes`、`random_u32`、`random_u64`、`random_f64`、`random_range`、`uuid_v4`（`std/crypto/random`） | 一次调用，操作系统总能提供这些字节。用于密钥和令牌 |
| 记录日志，设置日志的级别、输出和 sink | `std/log`：`trace` 到 `error` 及其 `_target`、`_lazy` 形式，`set_level`、`get_level`、`set_output`、`set_timestamps`、`set_sink`、`clear_sink`、`init_from_env` | 进程级的唯一日志器，由 `main` 配置一次 |
| 查询和设置终端 | `std/term`：`is_terminal`、`size`、`term_size`、`supports_color`、`enter_raw_mode`、`restore_mode` | 对标准描述符的一次控制调用 |
| 安装信号处理器 | `on_signal`、`off_signal`（`std/signal`） | 进程级的信号处置，由一次调用设置。处理器会在任意位置打断程序：它只可以设置一个由程序读取的原子标志，不可以分配内存、加锁或打印。编译器不检查这一点，做得更多的处理器可能破坏内存（[MEMORY_SAFETY.md](./MEMORY_SAFETY.md#这个模型不保证什么)） |
| 读取关于进程或机器的事实 | `id`、`platform`、`arch`（`std/process`）；`available_parallelism`、`thread_id`、`cpu_id`（`std/thread`） | 只读 |
| 结束进程 | `exit`（`std/process`）；`panic` 和失败的 `assert`（`std/assert`） | 这是结束，不是结果：之后的代码都不会运行 |
| 启动线程 | `Thread(T).spawn`、`ThreadPool.new`、`spawn`、`spawn_on`（`std/thread`） | 线程体会拿到新线程自己的事件循环的 `Io`，所以一个不持有 `Io` 的函数可以在另一个线程上做 I/O，但它永远碰不到调用方的事件循环。用线程做 CPU 计算的程序没有 `Io` 可以交给它们 |
| 在全局分配器上分配 | 每个不带 `alloc` 实参的创建（`Box.new(x)`、`ArrayList(T).new()`）；`Allocator.global()` | 默认的放置位置。放到别的分配器上需要那个分配器 |

### 表之外

- `unsafe` 代码可以直接调用 C（[FFI.md](./FFI.md)）。
- `std/sys` 是上述模块之下、贴近系统调用的一层。其中需要等待的操作接收 `Io`；直接调用（`umask`、`statfs`、
  `mkdtemp` 等）会阻塞，不接收 `Io`（[STD_SYS_MODULE.md](./STD_SYS_MODULE.md)）。
- 模块自己的变量是程序的状态：作用域内的任何函数都可以按名字读取它们。程序把 `Io` 或处理器存进这样的变量，
  它们就都能拿到它，这是程序自己的选择。

## 只有一种退出

函数只通过它自己的 `return` 离开，`try(...)` 也是一种 `return`。所以调用方收到
的总是该函数返回的值，函数的类型和它的 `ensures` 描述了每一个结果。因此失败是
一个值，即 `Result` 的 `Err`（[ERROR_HANDLING.md](./ERROR_HANDLING.md#只有一种退出)），
而作为参数传入的处理器不能结束调用它的函数。

## 报告能力：`yo effects`

`yo effects <file-or-dir>` 从每个导出的顶层 `fn`、导出类型的每个方法和导出 trait
的每个成员的函数类型中读出这份清单，不读函数体，因此智能体或沙箱可以问：“这段代码
会不会做 I/O、分配内存、运行我交给它的代码，或者失败？”对于一个含有 trait `Emit`、结构体
`Ctx :: struct(io : Io, sink : Box(Dyn(Emit)))` 和带方法 `ping` 的类型 `Conn` 的
模块：

```text
lib.yo
  Emit.emit: (none)
  Conn.ping: io : Io [io]; -> Result(i32, i32) [fallible]
  evens: out : &mut H [handler: Emit]
  each: f : Impl(FnMut(x : i32) -> unit) [handler: FnMut]
  with_ctx: c : &mut Ctx [io, handler: Emit]
  sort: xs : &mut ArrayList(T) [handler: Ord]
  add: (none)
  later: io : Io [io]; -> Impl(Future(Result(i32, String))) [suspends, fallible]
  numbers: -> Impl(Iterator(Item :: Result(i64, String))) [lazy, fallible]
```

参数类型会被完整遍历：结构体字段和枚举载荷、类型参数（`Box`、`Rc`、`Option`、
`ArrayList`）、引用和指针，以及数组、切片和元组的元素。遍历找到的东西决定参数的
种类：

- `io`：prelude 的 `Io`，或 `JoinHandle`/`ScopedJoinHandle`（在句柄上等待可能驱动其任务启动时所用的 `Io` 的循环）。
- `alloc`：prelude 的 `Allocator`。
- `handler`：由调用方提供代码的值，并列出其 trait。它是受声明了方法的 trait 约束
  的类型变量或 `Impl(...)`（静态分派），或者 `Dyn(...)`、函数值（动态分派）；
  `Fn`、`FnMut`、`FnOnce` 约束也算。标记约束（`Send`、`Copy`）或无约束的类型变量
  不算：函数体对这样的值只能移动或丢弃。
- `duck`：由 `duck(...)` 子句指出的类型变量。

参数按书写形式打印，包括引用（`c : &mut Ctx`）。结果有自己的种类：

- `suspends`：推进它需要 `Io`：`Impl(Future(T))`、`BoxFuture(T)`、
  `Impl(Stream(...))`。
- `lazy`：普通调用即可推进：`Impl(Iterator(...))`、`Impl(Coroutine(...))`、返回
  的 `Impl(Fn(...))`，以及它们的 `Box(Dyn(...))` 形式。
- `fallible`：它本身是 `Result`，或者 future 的输出、迭代器或 stream 的 `Item`、
  协程的 `Return` 是 `Result`。

因此 `(none)` 表示没有参数持有 `Io`、`Allocator` 或调用方提供的代码，且结果是一个
不是 `Result` 的即时值。泛型函数按书写形式只报告一次，其报告对每个实例化都成立。

`--json` 每个模块输出一个对象：
`{"file", "functions": [{"name", "owner", "generics", "effects"}]}`。`owner` 是方法
所属的类型或 trait（顶层 `fn` 为 `null`），`generics` 把每个类型变量列为
`{"name", "bounds", "duck"}`。每个效果有 `param`、`type`、`via`（`"param"`、
`"implicit"` 或 `"result"`）和 `kinds`：

- 参数的效果加上 `path`，即通向所找到的东西的字段路径（`"c.sink"`）；handler 再加上
  `traits` 和 `dispatch`（`"static"` 或 `"dyn"`）；
- 结果的效果（`"param": "result"`）加上 `protocol`（`"future"`、`"stream"`、
  `"iterator"`、`"coroutine"`、`"fn"` 或 `null`）、`erased`（装箱形式）和
  `fallible_in`（`"value"`、`"output"`、`"item"`、`"return"` 或 `null`）。

这份报告只读签名，所以[上表](#每个函数都能做的事)中的操作不会出现在其中：一个打印
输出或启动线程的函数报告为 `(none)`。

## 处理器

当函数需要一种 Yo 没有对应类型的能力（报告进度、收集输出、询问一个值）时，这种
能力是一个 trait，处理器是实现它的类型的值。函数像接收其他参数一样把处理器作为
参数接收：

```yo
{ println } :: import("std/fmt");

// 接口是一个 trait，操作是一个方法。
Emit :: trait(
  emit : (fn(self : &mut Self, v : i32) -> unit)
);

// 处理器是实现该接口的类型的值。
Sum :: struct(total : i64);
impl(
  Sum,
  Emit(
    emit : (fn(self : &mut Self, v : i32) -> unit)({
      self.total = (self.total + i64(v));
    })
  )
);

// 函数把处理器作为参数接收：静态分派。
evens :: (fn(generic(H : Type), n : i32, out : &mut H, where(H <: Emit)) -> unit)({
  mut(i) := i32(0);
  while(i < n, {
    out.emit(i);
    i = (i + i32(2));
  });
});

// 同样的函数，通过擦除类型的处理器。
evens_dyn :: (fn(n : i32, out : &mut Dyn(Emit)) -> unit)({
  mut(i) := i32(0);
  while(i < n, {
    out.emit(i);
    i = (i + i32(2));
  });
});

main :: (fn() -> unit)({
  mut(s) := Sum(total : i64(0));
  evens(i32(10), &mut s);
  println(`sum ${s.total}`);
  mut(t) := Sum(total : i64(0));
  evens_dyn(i32(10), dyn(&mut t));
  println(`sum ${t.total}`);
});
export(main);
```

- `evens` 能发出值，别的什么也做不了；它的签名就是这么写的。
- 接收处理器有三种方式：
  - `out : &mut H` 配 `where(H <: Emit)`：每种处理器类型一份函数副本，调用可内联。
  - `out : &mut Impl(Emit)`：同上，但不必命名 `H`。
  - `out : &mut Dyn(Emit)`：函数只有一份，每次操作一次间接调用。
- 接收者的种类是接口的一部分。`self : &mut Self` 是改变处理器状态的操作，调用
  期间处理器被独占借出；`self : &Self` 是多个持有者可以同时调用的操作。
- 操作通过返回来作答。无法作答的处理器让操作返回一个 `Result`，函数用 `try`
  把失败传下去：操作永远不会结束调用它的函数。

处理器不持有状态时，函数值的记录是更轻的写法：
`Callbacks :: struct(report : (fn(code : i32) -> unit))`，调用写作
`cb.report(i32(3))`。用 `->` 写的函数值不能捕获调用方的运行时局部变量（需要
捕获时用闭包 `=>` 和 `Impl(Fn(...))` 参数）。

## 会挂起的处理器

通过返回来作答的操作无法等待：函数没有办法停下来、稍后由别人让它继续。一个必须提出问题、再带着答案继续的
计算——也许要等持有者先做了别的事——写成**协程**
（[GENERATORS.md](./GENERATORS.md#协程每次恢复接收一个值)）。它的函数体 `yield` 出请求，并把答案作为该
`yield` 的值接收；持有协程的代码就是处理器，它通过调用 `resume` 作答。

```yo
{ assert } :: import("std/assert");
{ String } :: import("std/string");

// 驱动方作答所用的接口：一个普通的 trait。
Lookup :: trait(
  lookup : (fn(self : &mut Self, name : &String) -> i64)
);

Table :: struct(base : i64, asked : usize);
impl(
  Table,
  Lookup(
    lookup : (fn(self : &mut Self, name : &String) -> i64)({
      self.asked = (self.asked + usize(1));
      self.base + i64(name.len())
    })
  )
);

// 计算无法调用处理器：它挂起，并说出自己需要什么。
total :: (fn() -> Impl(Coroutine(i64)(Yield :: String, Return :: i64)))(
  coro((_first : i64) => {
    a := yield(String.from("alpha"));
    b := yield(String.from("be"));
    a + b
  })
);

// 驱动方持有协程和处理器，并带着每个答案恢复。
run :: (
  fn(generic(C : Type, H : Type), c : &mut C, env : &mut H, where(C <: Coroutine(i64)(Yield :: String, Return :: i64)), where(H <: Lookup)) -> i64
)({
  mut(answer) := i64(0);
  while(true, {
    match(
      c.resume(answer),
      .Yielded(name) => {
        answer = env.lookup(&name);
      },
      .Complete(r) => {
        return(r);
      }
    );
  });
  i64(0)
});

main :: (fn() -> unit)({
  mut(c) := total();
  mut(env) := Table(base : i64(100), asked : usize(0));
  r := run(&mut c, &mut env);
  assert(r == i64(207), "105 + 102");
  assert(env.asked == usize(2), "two requests");
});
export(main);
```

- 延续就是协程值。它只能移动，所以每个答案只恢复一次，也不能被复制；持有者可以在两次恢复之间移动它，
  也可以在任何时刻不再恢复：丢弃一个挂起的协程，会丢弃它在该状态下拥有的局部变量。
- 只有 `coro` 体会挂起。函数体调用的函数不能替它 `yield`（E0941）：辅助函数计算函数体要交出的内容，
  `yield(helper(...))`，每个 `yield` 都写在函数体自己的文本里。
- 第一次 `resume` 提供函数体的参数，所以在第一个 `yield` 之前什么也没有被询问。之后每个 `yield` 的值，
  就是对它交出的请求的答案。
- 函数体不做 `io.await`（E0945）。必须等待答案的驱动方，在两次恢复之间、在它自己的 `io.async` 体中 await，
  这个体可以跨 `await` 持有协程。稍后才恢复的驱动方把协程停放为 `Option(type_of(c))`，因为它的 `Impl` 类型没有名字。
- 协议可以在返回协程的函数上用 `accepts`、`yields` 和 `completes` 陈述；它们在每一步作为断言运行
  （[GENERATORS.md](./GENERATORS.md#逐步契约acceptsyieldscompletes)）。
- 协程不是被调用方能找到的处理器：一次恢复返回到调用之后的语句，一步的失败是协程的 `Return`，即一个
  `Result`，所以“只有一种退出”的规则在两侧都成立。

## 处理器的契约

通过处理器的调用是一次 trait 调用：调用方依赖 trait 声明的契约，而不是依赖某个实现。处理器的
trait 陈述一个操作需要什么（`requires`）和承诺什么（`ensures`）；以 `Impl(Tr)`、带约束的类型变量或
`&Dyn(Tr)` 接收处理器的函数，对所有处理器都依赖它。每个 `impl` 都为同一个契约负责，而不写
任何子句的 `impl` 成员会继承 trait 的子句，并在运行时断言它。契约要谈论 `self` 背后状态的 trait，通过观察者
指称该状态，即契约读取的 `self : &Self` 成员。规则与示例见
[FORMAL_VERIFICATION.md](./FORMAL_VERIFICATION.md#trait-契约型变--继承)、
[观察者](./FORMAL_VERIFICATION.md#观察者关于处理器状态的契约)
以及[泛型调用规则](./FORMAL_VERIFICATION.md#泛型函数)。

## 另见

- [ASYNC_AWAIT.md](./ASYNC_AWAIT.md)：`Io`、future 与任务。
- [EXPLICIT_ALLOCATORS.md](./EXPLICIT_ALLOCATORS.md)：分配器实参。
- [ERROR_HANDLING.md](./ERROR_HANDLING.md)：`Result`、`try` 与 `AnyError`。
- [TRAITS.md](./TRAITS.md)：trait、`Impl` 与 `Dyn`。
- [GENERATORS.md](./GENERATORS.md)：`gen`、`coro` 与 `resume`。
- [CLOSURES.md](./CLOSURES.md)：作为单操作处理器的闭包。
- [FORMAL_VERIFICATION.md](./FORMAL_VERIFICATION.md)：契约、观察者与调用规则。
