# 错误处理

Yo 程序如何报告与处理失败。可能失败的函数返回 `Result(T, E)`；可能不存在的值是
`Option(T)`；`try(expr)` 把失败传递出去；`Error` trait 与 `AnyError` 承载调用者不需要
知道具体类型的错误。程序无法继续执行下去的失败是 panic（运行时在溢出、越界等情况下中止：
[SYNTAX.md](./SYNTAX.md#算术与失败语义)）。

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
真实的错误枚举（文件、进程、套接字以及所有 `Reader` 与 `Writer` 用 `IoError`，地址解析
与域名查询用 `NetError`，以及
`CryptoError`、`JsonError`、`EncodingError`、`UrlError` 等）。异步函数返回一个
`Result` 的 future，即 `Impl(Future(Result(T, E)))`，用 `io.await(f)` 等待。

## 用 `try` 传播

`try(expr)` 解包 `Result` 或 `Option`，或者带着失败结束它所在的体：

- 对 `Result(T, E)`，`.Ok(v)` 得到 `v`，`.Err(e)` 则从外围的函数、闭包或
  `io.async` 体返回 `.Err(e)`；
- 对 `Option(T)`，`.Some(v)` 得到 `v`，`.None` 则返回 `.None`。

外围体必须返回同一种类：`Result` 操作数要求外围体的结果是 `Result`，`Option`
操作数要求结果是 `Option`（E0934）。二者之间用 `opt.ok_or(err)` 和 `res.ok()`
转换。当外围体的错误类型与操作数的不同时，错误经由外围体错误类型的 `From`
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

这个提前退出就是普通的 `return(...)`。此处仍存活的局部变量会被释放（操作数已移走的值不会再次释放），
函数的运行时 `ensures` 也会在它返回的值上检查。在闭包或 `io.async` 体内，`try` 从该闭包或体返回，
而不是从外围的函数返回；在 `io.async` 体内它也可用于等待得到的结果，即 `try(io.await(f))`。
`test(...)` 体不返回值，因此其中不能使用 `try`：请 `match` 该值，或调用 `expect`。

在 `gen` 体中，`try` 会结束生成器，而生成器不返回任何值：项的类型必须是 `Result`（否则是 E0946），
遇到 `.Err(e)` 时生成器把 `.Err(From.from(e))` 作为最后一项交出。在 `coro` 体中，它以该失败作为结果
完成协程（[GENERATORS.md](./GENERATORS.md)）。

若要就地恢复而不是把失败传递出去，就在调用处 `match`。各分支能看到调用者的局部变量：

```yo ignore
entries := match(
  io.await(read_dir(&dir, io)),
  .Ok(entries) => entries,
  .Err(_) => ArrayList(DirEntry).new()
);
```

## `Error` trait 与 `AnyError`

`Error` 是错误类型实现的 trait（它要求 `Display`）。`AnyError` 是
`Box(Dyn(Error))`：任何实现了 `Error` 的类型的一个自有、只能移动的错误，用于失败
来自多个来源的函数，相当于 Rust 程序中的 `Box<dyn Error>` 或 `anyhow::Error`。

```yo
{ Error, AnyError } :: import("std/error");
{ Display, println } :: import("std/fmt");

// 错误枚举手写它的 `Display` impl（每个变体一条消息）以及 `Error()`。
// 变体的负载在它的分支里按位置绑定：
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
// `try` 可以把 MathError 从错误类型为 AnyError 的体中传递出去，这里无需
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
blanket `From` 实现负责装箱——因此 `try` 能从错误类型为 `AnyError` 的体中把任何这样
的错误传递出去，无需按类型手写实现。`source()` 以 `Option(&Dyn(Error))` 借出错误的
原因；`root_cause(&err.*)` 与 `error_chain(&err.*)`（`std/error`）沿这条链遍历而不
拷贝，`Context` 为错误附加一条消息。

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
- **处理仍然是 `match`。** 只处理一个成员、其余继续传出的调用者，匹配那个成员，
  其他一切原样返回。
- **嵌套的结果每层一个 `try` 展平。** 对可失败 future 加超时得到
  `Result(Result(T, E), TimeoutError)`。若外围体的错误类型有 `From(E)` 和
  `From(TimeoutError)`，`try(try(io.await(timeout(f, d, io))))` 会把任一失败传出。
- 当源的集合是开放的，或调用者只需报告失败时，改为返回 `AnyError`，下面仍保留
  有类型的枚举。

## 只有一种退出

函数只通过它自己的 `return` 离开，`try(...)` 也是一种：它的失败分支从写着它的
函数返回。没有别的东西会把值交给调用者，所以函数的结果类型，以及它带有的
`ensures`，覆盖了调用者收到的每一个值
（[FORMAL_VERIFICATION.md](./FORMAL_VERIFICATION.md#只有一种退出)）。

这就是失败是一个 `Result` 值、而不是跳到另一个栈帧的原因：调用者在类型中看到它，
决定如何处理它，契约也像描述其他结果一样描述它。这也是作为参数传入的处理器
（[CAPABILITIES.md](./CAPABILITIES.md#处理器)）不能结束其调用者的原因：它的操作
会返回，可能失败的操作返回一个 `Result`，由调用者用 `try` 传下去。panic 不是向
调用者的退出：无论发生在哪个线程或任务，它都结束整个进程。`Thread.join` 和
`JoinHandle` 永远不会把 panic 作为值返回；必须在某段工作失败后继续运行的程序，应把这段工作放进子进程（`std/process`）。

更多示例见 `tests/error.test.yo` 与 `tests/try.test.yo`。
