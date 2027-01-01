# 错误处理

Yo 程序如何报告与处理失败。可能失败的函数返回 `Result(T, E)`；可能不存在的值是
`Option(T)`；`try(expr)` 把失败传递出去；`Error` trait 与 `AnyError` 承载调用方不需要
知道具体类型的错误。程序无法继续执行下去的失败是 panic，而
[panic 会结束整个进程](#panic-会结束整个进程)。

## 这是哪一种失败？

| 失败 | 例子 | 结果 |
| --- | --- | --- |
| 机器故障 | 断电、硬件内存错误 | 程序无能为力 |
| 栈耗尽 | 无穷递归 | 操作系统结束进程（在 Linux 与 macOS 上是 SIGSEGV，退出状态 139），程序中不再有任何代码运行。在 Linux 与 macOS 上，stderr 中会有一行指出线程：`stack overflow in the main thread, whose stack has 8 MiB`（[调用能有多深](./FUNCTIONS.md#调用能有多深)） |
| 违反契约 | `requires` 或 `assert` 为假、整数溢出、索引越界、同一线程对同一把锁加锁两次 | panic：消息及其位置写到 stderr，进程中止（在 Linux 与 macOS 上退出状态为 134） |
| 内存不足 | 分配器拒绝请求 | 能够报告它的操作（`try_push` 及其他 `try_` 方法）返回带 `AllocError.OutOfMemory` 的 `.Err`；不能报告它的操作（`push`、`Box.new`）panic |
| 操作失败 | 文件不存在、连接已关闭、文本无法解析、键不在映射中 | 一个值：`Result(T, E)`；如果唯一的失败是“不存在”，则为 `Option(T)` |
| 任务被中止 | `handle.abort()`、超时的 `timeout` | 一个值：任务的局部变量被丢弃，等待其句柄得到 `.None`（[ASYNC_AWAIT.md](./ASYNC_AWAIT.md#取消任务)） |

前三种结束程序。最后两种是由调用方处理的值。内存不足属于哪一边，由调用方选择。

你自己的函数的失败属于哪一边，由一个问题决定：**调用方能否通过检查参数来排除它？**

- **能：它是违反契约。** 调用方有 bug。把条件写成 `requires`，它为假时 panic。
  条件之后的消息会一起打印：`requires(i < xs.len(), "no such row")`。
- **不能，它取决于外部世界**（文件、网络、用户输入的内容）：它是 `Result`。调用方
  无法避免它，所以由类型要求调用方处理它。

```yo
{ ArrayList } :: import("std/collections/array-list");

EmptyInput :: struct();

// 调用方可以把 `i` 与 `xs.len()` 比较：这是契约。
nth :: (fn(xs : &ArrayList(i32), i : usize, requires(i < xs.len())) -> i32)(xs(i));

// 列表来自外部，空列表是普通情况：这是值。
largest :: (fn(xs : &ArrayList(i32)) -> Result(i32, EmptyInput))({
  if(xs.is_empty(), return(.Err(EmptyInput())));
  mut(best) := xs(usize(0));
  for(xs, x => {
    if(x.* > best, {
      best = x.*;
    });
  });
  .Ok(best)
});
```

会 panic 的操作及其消息列在[算术与失败语义](./SYNTAX.md#算术与失败语义)中。

## Result

```yo
{ assert } :: import("std/assert");
{ println } :: import("std/fmt");

DivisionError :: enum(DivideByZero, Overflow);

safe_div :: (fn(a : i32, b : i32) -> Result(i32, DivisionError))(
  cond(
    (b == i32(0)) => .Err(.DivideByZero),
    true => .Ok(a / b)
  )
);

main :: (fn() -> unit)({
  match(
    safe_div(i32(10), i32(2)),
    .Ok(value) => assert(value == i32(5), "10 / 2"),
    .Err(.DivideByZero) => println("cannot divide by zero"),
    .Err(.Overflow) => println("overflow")
  );
  // 与 Rust 相同的方法：unwrap、expect、unwrap_or、map、map_err、and_then、ok、is_err……
  assert(safe_div(i32(1), i32(0)).unwrap_or(i32(-1)) == i32(-1), "fallback");
});
export(main);
```

标准库中凡是可能失败的函数都返回 `Result`；有一个错误枚举能覆盖该函数时，使用这个
真实的错误枚举（文件、进程、套接字以及所有 `Read` 与 `Write` 用 `IoError`，地址解析
与域名查询用 `NetError`，以及
`CryptoError`、`JsonError`、`EncodingError`、`UrlError` 等）。异步函数返回一个
`Result` 的 future，即 `Impl(Future(Result(T, E)))`，用 `io.await(f)` 等待。

## 用 `try` 传播

`try(expr)` 解包 `Result` 或 `Option`，或者带着失败结束它所在的函数体：

- 对 `Result(T, E)`，`.Ok(v)` 得到 `v`，`.Err(e)` 则从外围的函数、闭包或
  `io.async` 体返回 `.Err(e)`；
- 对 `Option(T)`，`.Some(v)` 得到 `v`，`.None` 则返回 `.None`。

所在的函数体必须返回同一种类：`Result` 操作数要求函数体的结果是 `Result`，`Option`
操作数要求结果是 `Option`（E0934）。二者之间用 `opt.ok_or(err)` 和 `res.ok()`
转换。当函数体的错误类型与操作数的不同时，错误经由函数体错误类型的 `From`
实现按值转换，与 Rust 的 `?` 相同；没有该实现则是 E0935（见[一个错误枚举覆盖多个](#一个错误枚举覆盖多个)）。

```yo
{ assert } :: import("std/assert");

ParseError :: enum(Empty, NotADigit);
ConfigError :: enum(Bad(e : ParseError), Missing);
impl(ConfigError, From(ParseError)(from : (e -> ConfigError.Bad(e : e))));

digit :: (fn(s : &str) -> Result(i32, ParseError))(
  cond(
    (s.len() == usize(0)) => .Err(.Empty),
    (s == "7") => .Ok(i32(7)),
    true => .Err(.NotADigit)
  )
);

// 两个 `try` 都把 `ParseError` 作为 `ConfigError` 返回（经由 `From`）。
sum :: (fn(a : &str, b : &str) -> Result(i32, ConfigError))({
  x := try(digit(a));
  y := try(digit(b));
  .Ok(x + y)
});

main :: (fn() -> unit)({
  assert(match(sum("7", "7"), .Ok(v) => (v == i32(14)), .Err(_) => false), "both digits");
  assert(match(sum("7", ""), .Err(.Bad(.Empty)) => true, _ => false), "the second failed");
});
export(main);
```

这个提前退出就是普通的 `return(...)`。此处仍存活的局部变量会被丢弃（操作数已移走的值不会再次丢弃），
函数的运行时 `ensures` 也会在它返回的值上检查。在闭包或 `io.async` 体内，`try` 从该闭包或该体返回，
而不是从外围的函数返回；在 `io.async` 体内它也可用于等待得到的结果，即 `try(io.await(f))`。
`test(...)` 体不返回值，因此其中不能使用 `try`：请 `match` 该值，或调用 `expect`。

在 `gen` 体中，`try` 会结束生成器，而生成器不返回任何值：元素类型必须是 `Result`（否则是 E0946），
遇到 `.Err(e)` 时生成器把 `.Err(From.from(e))` 作为最后一个元素交出。在 `coro` 体中，它以该失败作为结果
完成协程（[GENERATORS.md](./GENERATORS.md)）。

若要就在调用处恢复，而不是把失败传递出去，就对调用的结果 `match`。各分支能看到调用方的局部变量：

```yo ignore
entries := match(
  io.await(read_dir(&dir, io)),
  .Ok(entries) => entries,
  .Err(_) => ArrayList(DirEntry).new()
);
```

## `Error` trait 与 `AnyError`

`Error` 是错误类型实现的 trait（它要求 `Display`）。`AnyError` 是
`Box(Dyn(Error))`：任何实现了 `Error` 的类型的一个拥有所有权、只能移动的错误，用于失败
来自多个来源的函数，相当于 Rust 程序中的 `Box<dyn Error>` 或 `anyhow::Error`。

```yo
{ Error, AnyError } :: import("std/error");
{ Display, println } :: import("std/fmt");

// 错误枚举手写它的 `Display` impl（每个变体一条消息）以及 `Error()`。
// 变体的载荷在它的分支里按位置绑定：
//   .NotFound(path)  =>  `not found: ${path}`
MathError :: enum(DivisionByZero, NegativeSqrt);
impl(
  MathError,
  Display(
    fmt : (
      (self, f) -> f.write(
        &match(
          self,
          .DivisionByZero => `Division by zero`,
          .NegativeSqrt => `Square root of a negative number`
        )
      )
    )
  ),
  Error()
);
derive(MathError, Clone);
// `try` 可以把 MathError 从错误类型为 AnyError 的函数体中传递出去，这里无需
// 手写任何实现：每个实现了 `Error` 和 `Clone` 的错误都会转换为
// `AnyError`（std/error 的一个 blanket `From` 实现负责装箱）。

checked_div :: (fn(a : i32, b : i32) -> Result(i32, MathError))(
  cond((b == i32(0)) => .Err(.DivisionByZero), true => .Ok(a / b))
);

run :: (fn(a : i32, b : i32) -> Result(i32, AnyError))({
  q := try(checked_div(a, b));
  .Ok(q + i32(1))
});

main :: (fn() -> unit)({
  match(
    run(i32(1), i32(0)),
    .Ok(v) => println(`${v}`),
    .Err(err) => {
      println(`error: ${err.*}`); // error: Division by zero
      // 向下转换回具体类型（借用）：
      match(downcast(&err.*, MathError), .Some(_) => println("a MathError"), .None => ());
    }
  );
});
export(main);
```

每个实现了 `Error` 和 `Clone` 的错误都会转换为 `AnyError`——`std/error` 中的一个
blanket `From` 实现负责装箱——因此 `try` 能从错误类型为 `AnyError` 的函数体中把任何这样
的错误传递出去，无需按类型手写实现。`source()` 以 `Option(&Dyn(Error))` 借出错误的
原因；`root_cause(&err.*)` 与 `error_chain(&err.*)`（`std/error`）沿这条链遍历而不
复制，`Context` 为错误附加一条消息。

## 一个错误枚举覆盖多个

一个函数调用了以不同错误枚举失败的函数时，它返回第三个枚举：每个源一个持有它的
变体，每个源一个 `From`。一个 `impl` 语句列出这些转换，因此它也是这个枚举所吸收的
错误的清单：

```yo
{ assert } :: import("std/assert");
{ Display } :: import("std/fmt");
{ Error } :: import("std/error");

ParseError :: enum(Empty, NotADigit);
impl(ParseError, Display(fmt : ((self, f) -> f.write(&match(self, .Empty => `empty input`, .NotADigit => `not a digit`)))));
impl(ParseError, Error());
NetError :: enum(Down);
impl(NetError, Display(fmt : ((self, f) -> f.write(&match(self, .Down => `network down`)))));
impl(NetError, Error());

// 每个源错误一个变体，变体持有它。
AppError :: enum(Parse(e : ParseError), Net(e : NetError), Timeout);
impl(
  AppError,
  Display(fmt : ((self, f) -> f.write(&match(self, .Parse(e) => `parse: ${e}`, .Net(e) => `net: ${e}`, .Timeout => `timed out`))))
);
impl(AppError, Error());
// `try` 可能做的每个到 `AppError` 的转换，写在一个语句里。
impl(AppError, From(ParseError)(from : (e -> .Parse(e))), From(NetError)(from : (e -> .Net(e))));

digit :: (fn(s : &str) -> Result(i32, ParseError))(
  cond(
    (s.len() == usize(0)) => .Err(.Empty),
    (s == "7") => .Ok(i32(7)),
    true => .Err(.NotADigit)
  )
);
fetch :: (fn(n : i32) -> Result(i32, NetError))(
  cond((n > i32(7)) => .Err(.Down), true => .Ok(n * i32(2)))
);

run :: (fn(s : &str, limit : i32) -> Result(i32, AppError))({
  n := try(digit(s));
  m := try(fetch(n + limit));
  .Ok(m)
});

// 处理一个成员，其余的继续传出。
run_or_zero :: (fn(s : &str) -> Result(i32, AppError))(
  match(
    run(s, i32(0)),
    .Err(.Parse(.Empty)) => .Ok(i32(0)),
    other => other
  )
);

main :: (fn() -> unit)({
  assert(match(run("7", i32(0)), .Ok(v) => (v == i32(14)), .Err(_) => false), "both succeed");
  assert(match(run("x", i32(0)), .Err(.Parse(.NotADigit)) => true, _ => false), "a ParseError");
  assert(match(run("7", i32(1)), .Err(.Net(.Down)) => true, _ => false), "a NetError");
  assert(match(run_or_zero(""), .Ok(v) => (v == i32(0)), .Err(_) => false), "handled");
  assert(match(run_or_zero("x"), .Err(e) => (`${e}` == "parse: not a digit"), .Ok(_) => false), "passed on");
});
export(main);
```

- **转换是受检查的。** 构造错误变体的 `from` 是构造处的类型错误；变体增加字段，
  构造它的那一行就会出错。缺少转换是 `try` 处的 E0935；当恰好有一个变体持有操作数
  的错误时，它会打印要添加的那一行：
  `` impl(AppError, From(ParseError)(from : (e -> .Parse(e)))); ``。
- **叶子枚举保持不变。** `ParseError` 不接收任何其他失败：没有为它编写来自枚举或
  结构体的 `From`，也没有变体持有实现了 `Error` 的类型。当函数体的错误类型是这样的
  枚举时，E0935 不会要求给它加变体，而是打印覆盖两种失败的枚举和它的 `impl`，可以
  直接粘贴。
- **没有 `ParseError | NetError` 这种写法。** 两个类型之间的 `|` 是 E0642，它的帮助
  信息会打印同样的两行。
- **处理仍然是 `match`。** 只处理一个成员、其余继续传出的调用方，匹配那个成员，
  其他一切原样返回。
- **嵌套的结果每层一个 `try` 展平。** 给可能失败的 future 加上超时，得到
  `Result(Result(T, E), TimeoutError)`。若函数体的错误类型有 `From(E)` 和
  `From(TimeoutError)`，`try(try(io.await(timeout(f, d, io))))` 会把任一失败传出。
- 当源的集合是开放的，或调用方只需报告失败时，改为返回 `AnyError`，下面仍保留
  有类型的枚举。

### 扩大与缩小

调用一个已经合并了多种失败的函数时，调用方常常会再加上自己的一种，或者处理其中一种、
把其余的继续传出。两者同样都是声明的枚举：

```yo
{ println } :: import("std/fmt");

DbError :: enum(ConnectionLost);
RenderError :: enum(BadTemplate);
UserError :: enum(Db(e : DbError), NotFound(id : i32));
impl(UserError, From(DbError)(from : (e -> .Db(e))));

// 扩大：`UserError` 的各个变体，再加一个。`UserError` 的 `From` 逐个变体地匹配，
// 因此没有枚举嵌套在另一个枚举里。
PageError :: enum(Db(e : DbError), NotFound(id : i32), Render(e : RenderError));
impl(
  PageError,
  From(UserError)(from : (e -> match(e, .Db(d) => .Db(d), .NotFound(id) => .NotFound(id)))),
  From(RenderError)(from : (e -> .Render(e)))
);

find :: (fn(id : i32) -> Result(i32, DbError))(cond((id < i32(0)) => .Err(.ConnectionLost), true => .Ok(id)));
user :: (fn(id : i32) -> Result(i32, UserError))({
  v := try(find(id));
  cond((v == i32(7)) => .Ok(v), true => .Err(.NotFound(id)))
});
render :: (fn(u : i32) -> Result(i32, RenderError))(cond((u > i32(100)) => .Err(.BadTemplate), true => .Ok(u + i32(1))));
page :: (fn(id : i32) -> Result(i32, PageError))({
  u := try(user(id));
  .Ok(try(render(u)))
});

// 缩小：`NotFound` 已被处理，类型表明它不会再出现。
RestError :: enum(Db(e : DbError), Render(e : RenderError));
page_or_404 :: (fn(id : i32) -> Result(i32, RestError))(
  match(
    page(id),
    .Ok(v) => .Ok(v),
    .Err(.NotFound(_)) => .Ok(i32(404)),
    .Err(.Db(e)) => .Err(.Db(e)),
    .Err(.Render(e)) => .Err(.Render(e))
  )
);

main :: (fn() -> unit)({
  println(`${page_or_404(i32(7)).is_ok()} ${page_or_404(i32(8)).is_ok()} ${page_or_404(i32(-1)).is_err()}`);
});
export(main);
```

- **扩大** 也可以嵌套枚举：`User(e : UserError)`，配上
  `` From(UserError)(from : (e -> .User(e))) ``。这是一行而不是一个 `match`，
  调用方则要多看一层，`.Err(.User(.NotFound(_)))`。
- **新增的失败会被发现。** 给 `UserError` 再加一个变体，`From` 里的 `match` 就是
  E0607，直到写明这个变体变成什么。
- **缩小** 在调用方依赖“这种失败已经不存在”时值得单独声明一个枚举。否则就返回较宽的
  枚举，用 `other => other` 把其余的传出。

## 只有一种退出

函数只通过它自己的 `return` 离开，`try(...)` 也是一种：它的失败分支从写着它的
函数返回。没有别的东西会把值交给调用方，所以函数的结果类型，以及它带有的
`ensures`，覆盖了调用方收到的每一个值
（[FORMAL_VERIFICATION.md](./FORMAL_VERIFICATION.md#只有一种退出)）。

这就是失败是一个 `Result` 值、而不是跳到另一个栈帧的原因：调用方在类型中看到它，
决定如何处理它，契约也像描述其他结果一样描述它。这也是作为参数传入的处理器
（[CAPABILITIES.md](./CAPABILITIES.md#处理器)）不能结束其调用方的原因：它的操作
会返回，可能失败的操作返回一个 `Result`，由调用方用 `try` 传下去。panic 不是向
调用方的退出：它结束整个进程。

## panic 会结束整个进程

panic 把消息和位置写到 stderr，刷新 stdout，然后中止进程。无论它发生在哪里都是如此：
`main` 中、`Thread` 的函数体中、`ThreadPool` 的任务中，还是异步任务中。

- **它之后没有任何代码运行。** 其他线程和任务停在原地。`Drop` 也不会运行，所以临时
  目录或锁文件会留在磁盘上。
- **没有任何东西把它返回。** `Thread.join`、`ThreadPool.join_all` 和 `JoinHandle`
  给出的是函数体返回的值；发生 panic 的函数体什么都不返回，本来在等待它的线程也随之结束。标准库
  没有任何函数把 panic 变成值。
- **没有人会看到做了一半的工作。** 由于进程结束，没有线程能读到 panic 的线程在锁后面
  只写了一半的数据，锁也没有需要检查的“中毒”状态。

如果程序必须在某段工作失败后继续运行，就把这段工作放进子进程，并读取退出状态：

```yo
{ Command } :: import("std/process/command");
{ println } :: import("std/fmt");

main :: (fn(io : Io) -> unit)({
  match(
    io.await(Command.new("./convert-one-file").arg("input.txt").status(io)),
    .Ok(status) => cond(
      status.success() => println("converted"),
      true => println("the converter failed; the next file goes on")
    ),
    .Err(e) => println(`the converter did not start: ${e}`)
  );
});
export(main);
```

更多示例见 `tests/error.test.yo` 与 `tests/try.test.yo`。
