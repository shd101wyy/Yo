# 处理器：`ctl` 与 `unwind`

## 概述

Yo 的能力是显式的：函数把它可以使用的东西作为参数接收，
调用方按名字传入。**处理器**就是作为这种参数传入的函数，其类型是控制
函数 `ctl(args) -> ret`。在处理器中，`return(value)` 回答这次调用，
调用方以 `value` 继续执行；`unwind(value)` 结束构造该处理器的函数，
并以 `value` 作为该函数的结果。不捕获任何续延：处理器以普通调用的方式
运行，unwind 经由处理器与构造它的函数之间的各帧返回。

代码生成策略为**证据传递**（evidence passing）— 处理器函数指针作为
额外的 C 参数传递。

## 设计

| 原则       | 决策                                         |
| ---------- | -------------------------------------------- |
| 显式参数   | 每个函数参数在每次调用时都显式传递           |
| 证据传递   | 处理器函数指针作为 C 参数                    |
| 回答或退出 | `return` 回答调用，`unwind` 结束安装者       |
| 处理器类型 | `ctl(args) -> ret` 与 `fn(args) -> ret` 并列 |
| 逃逸纪律   | 类型层检查（`typeIsControlBound`）           |
| 效应多态   | `generic(E : Type.Struct)` + `e : E`         |
| 效应捆绑   | 匿名结构体 `{ raise, log }` 或具名结构体类型 |

## 语法

### 声明与使用效应

处理器是**控制函数**，记作 `ctl(args) -> ret`：

```yo
// 声明处理器类型
Raise :: (ctl(msg : String) -> i32);

// 把处理器作为常规参数的函数
safe_divide :: (fn(x : i32, y : i32, raise : Raise) -> i32)(
  cond(
    (y == 0) => raise(`div-by-zero`),
    true => (x / y)
  )
);

// 安装处理器 — 类型已注解为 ctl，函数体可用 `unwind`。
// 注意：Yo 没有运算符优先级，等号右边的 lambda 需要额外的括号。
(raise : Raise) = (
  msg -> {
    unwind(i32(42));
  }
);

// 调用点 — 显式传参
result := safe_divide(1, 0, raise);
```

### 续延控制

- **`unwind(value)`** — 丢弃续延，以 `value` 从所在函数返回。
- **`return(value)`** — 以 `value` 在效应调用处恢复续延。

```yo
Raise :: (ctl(msg : String) -> i32);

// Unwind 处理器：丢弃续延。所在函数最终以 i64(42) 返回。
(raise : Raise) = (
  msg -> {
    println(&msg);
    unwind(i64(42));
  }
);

// Resume 处理器：继续执行效应调用之后的代码，效应调用处的结果是 i32(0)。
(raise : Raise) = (
  msg -> {
    println(&msg);
    return(i32(0));
  }
);
```

### 效应传播

函数通过把效应作为参数并转发给被调用者来传播效应。**仅仅转发**
`ctl` 参数的函数自身**不必**是 `ctl` — unwind 跳回的目标是处理器
的安装帧，位于这一层之上。

```yo
// `wrapper` 是普通 fn，即使它转发了 ctl 处理器。
wrapper :: (fn(x : i32, raise : Raise) -> i32)(
  safe_divide(x, 0, raise)
);
```

#### 安装点 vs 传播点

`unwind` 跳回的是**处理器被本地绑定**的帧 — 这就是安装点。如果当前
函数是通过参数拿到处理器的，那它就是**传播点**：unwind 会越过它，
继续往上传播，直到到达真正的安装帧。Yo 完全按照绑定所在的帧来判定：

| 处理器值的来源                           | 站点   |
| ---------------------------------------- | ------ |
| 当前函数体内 `(raise : Raise) = …`       | 安装点 |
| `r2 := r`，且 `r` 本身就是本地绑定       | 安装点 |
| `record.handler`，且 `record` 是本地绑定 | 安装点 |
| 当前函数的参数 `raise : Raise`           | 传播点 |
| 来自外层作用域的捕获值                   | 传播点 |
| `record.handler`，且 `record` 是参数     | 传播点 |

重新绑定（`r2 := r`）**不会**改变安装点 — 只有最内层那次绑定所在的
帧才是决定因素。这正是为什么中间层函数可以保持为普通 `fn`，让一个
顶层安装的处理器能够穿过任意多层转发。

#### unwind 会跳过调用之后的代码

`unwind` 在退出途中会释放它所离开的各帧持有的值（它们的 `Drop` 实现会运行），除此之外
不运行任何代码。在安装帧中，抛出效应的那次调用之后的每条语句都会被跳过，中间每个传播帧的
剩余部分也一样。因此，围绕受保护调用对可变状态做的保存/恢复，在失败路径上永远不会恢复：

```yo
{ println } :: import("std/fmt");
{ String } :: import("std/string");

Raise :: (ctl(msg : String) -> i32);
Ctx :: struct(depth : i32);

parse :: (fn(n : i32, raise : Raise) -> i32)(
  cond((n < i32(0)) => raise(`negative`), true => n)
);

// ✗ 处理器就安装在这里，所以它的 unwind 会退出 `try_parse`
try_parse :: (fn(n : i32, ctx : &mut Ctx) -> i32)({
  (raise : Raise) = (
    msg -> {
      unwind(i32(-1));
    }
  );
  saved := ctx.depth;
  ctx.depth = (ctx.depth + i32(1));
  r := parse(n, raise);
  ctx.depth = saved; // parse 抛出时被跳过
  r
});

main :: (fn() -> unit)({
  mut(ctx) := Ctx(depth : i32(0));
  a := try_parse(i32(5), &mut ctx);
  println(`ok: r=${a} depth=${ctx.depth}`); // ok: r=5 depth=0
  b := try_parse(i32(-5), &mut ctx);
  println(`raised: r=${b} depth=${ctx.depth}`); // raised: r=-1 depth=1
});
export(main);
```

把保存/恢复挪到一个只通过参数拿到 `raise` 的函数里也无济于事：那一帧是传播点，unwind 同样
会穿过它。应当把处理器放进一个单独的辅助函数，让 unwind 在这个辅助函数处结束，这样辅助函数
调用之后的代码总会执行：

```yo
// ✓ unwind 只结束 `_parse_or`，永远不会结束负责恢复的那一帧
_parse_or :: (fn(n : i32) -> i32)({
  (raise : Raise) = (
    msg -> {
      unwind(i32(-1));
    }
  );
  parse(n, raise)
});

try_parse :: (fn(n : i32, ctx : &mut Ctx) -> i32)({
  saved := ctx.depth;
  ctx.depth = (ctx.depth + i32(1));
  r := _parse_or(n);
  ctx.depth = saved; // 总会执行
  r
});
// 现在 try_parse(i32(-5), &mut ctx) 返回 -1，且 ctx.depth 保持为 0
```

这种失败在发生处是静默的：残留的状态只会在之后运行的代码里暴露出来。这也意味着，给已有代码
加上一个吞掉错误的处理器是一种行为变化：错误一路传播到顶层时，它留下的状态从未被读取；一旦
处理器把错误吞掉，程序就会带着这份状态继续运行。

### 效应行多态

效应多态函数使用 `generic(E : Type.Struct)`。约束 `Type.Struct` 把
`E` 限定为结构体类型（一个效应捆绑），并在特化时启用结构体函数
指针字段自动展开为独立 C 参数。

```yo
run :: (
  fn(
    generic(T : Type, E : Type.Struct),
    f : (fn(e : E) -> T),
    e : E
  ) -> T
)(f(e));

effects := .{ raise : my_raise, log : my_log };
result := run(might_fail, effects);
```

无效应 → 空结构体 `{}`：

```yo
result := run(pure_func, .{});
```

### 异步 + 效应

`Future` 由返回类型和零个或多个效应类型参数构成。每个效应参数应当
本身是结构体类型（或绑定到结构体的 generic E），调用方传入含实际
处理器的结构体值：

```yo
Raise :: (ctl(msg : String) -> i32);
Ctx :: struct(io : Io, raise : Raise);

// 单个捆绑（最常见）
fut1 : Impl(Future(i32, Ctx));
y := io.await(fut1, Ctx(io : io, raise : raise));

// 单效应 future — 直接传递效应值
fut2 : Impl(Future(i32, Io));
x := io.await(fut2, io);
```

传给 `io.async` 的闭包必须显式标注 `e` 的类型 — 推断器无法从孤立
的闭包字面量推出 `E`。顶层调用点用 `type_of(effects)`；位于带返回
类型注解的函数体内时，可省略闭包参数注解：

```yo
effects := .{ raise, log };

// 顶层：用 type_of(effects) 标注 e
fut := io.async((e : type_of(effects)) => {
  e.raise(`err`);
  e.log(`hello`);
});

result := io.await(fut, effects);
```

```yo
// 函数体内、返回类型已标注 — E 由返回类型固定，闭包参数可不标注：
do_work :: (fn(io : Io) -> Impl(Future(i32, Ctx)))(
  io.async(e => {
    e.io.await(some_io_call(...), e.io);
    e.raise(`failed`)
  })
);
```

宽度匹配是**严格**的 — Yo 的结构体是名义类型。如果调用方持有
`e : Ctx` 但嵌套 future 只需要 `Io`，必须显式投影：

```yo
// fut 需要 Io；投影到 e.io
result := io.await(fut, e.io);
```

## 控制函数的类型规则

`ctl(args) -> ret` 值是**控制函数** — 其体可包含 `unwind`，其值
绑定到本地安装的栈帧。

1. **`unwind` 的位置。** `unwind(value)` 仅在 `ctl(...) -> ret` 体
   内合法。`fn(...) -> ret` 体内含 `unwind` 是类型错误。

2. **行内 lambda 注解。** 行内 lambda 体含 `unwind` 时，必须由绑定
   的 LHS 类型或 lambda 显式注解为 `ctl(...)`。不会从体内容反推。

3. **闭包不能是控制函数。** 闭包体（捕获外层变量、语法为 `=>`）
   不能含 `unwind`。处理器必须是无捕获的匿名函数。

4. **闭包不能捕获控制绑定值。** 即便闭包体中没有 `unwind`，捕获
   `ctl` 类型的值（或其类型传递性含 `ctl` 的值）也会被拒绝 —
   闭包可能逃出当前帧，把处理器带走。

5. **需要 `ctl` 的位置接受 `fn`。** 普通 `fn(T) -> R` 可用在需要
   `ctl(T) -> R` 的位置 — 非 unwind 函数在允许 unwind 的地方使用
   是合法的。反向不安全，会被拒绝。

6. **跨函数种类的泛型。** `generic(T : Type)` 既可绑定到 `fn(...)`
   也可绑定到 `ctl(...)`；`T` 的使用方式不变。

7. **控制绑定类型。** 一个类型是「控制绑定」的，当且仅当它传递性
   包含 `ctl(...) -> ret`（直接，或作为 struct/tuple/enum/union
   字段、array/slice 元素、指针指向类型）。判定函数：
   `typeIsControlBound(T)`。

8. **逃逸边界。** 控制绑定类型不能作为：

   - **函数返回类型** — 处理器会超过安装帧的生命周期。
   - **模块层级绑定的类型** — 模块作用域比任何调用帧都长。
   - **`Rc(T)` / `Arc(T)` 等堆分配的类型参数** — 堆比任何栈帧都长。
   - **闭包捕获的类型**（见规则 4）。
   - **指针指向的类型** — 拒绝 `*(Raise)`，防止处理器通过指针写入
     外层存储。引用在这里不算指针：`&Raise` 参数是被接受的（借用在安装帧结束之前就结束了），
     而上面的返回类型规则仍会拒绝返回它。

9. **中间层传播。** 仅转发 `ctl` 参数（或含 `ctl` 的结构体）的
   函数自身**不必**是 `ctl`。unwind 跳回的目标在传播函数之上的
   安装帧。

10. **泛型恢复类型不会恢复。** 在 `ctl` 类型中，类型参数只能作为整个
    结果类型出现，即 `ctl(generic(R : Type), ps) -> R`，`Exception.throw`
    就是这样声明的。每个 throw 点各自选定 `R`，而一个处理器函数服务所有
    throw 点，因此该操作不会恢复：其处理器 unwind、发散或以 `()` 结束，
    其中的 `return(...)`（包括 `return(())`）是 E0627。在参数中（`v : R`、
    `v : &R`）或结果内部（`-> Option(R)`）使用类型参数，会在类型书写处
    报 E0627。要带值恢复，请在构造处理器记录时固定恢复类型：

    ```yo
    Recover :: (fn(comptime(E) : Type, comptime(R) : Type) -> comptime(Type))(
      struct(
        throw : (ctl(error : &E, fallback : R) -> R)
      )
    );
    ```

    `Recover(i32, String)` 的处理器在 `String` 下检查：
    `(val, fallback) -> return(fallback)` 把 fallback 移出，`&R` 形式的
    fallback 则用 `.clone()` 恢复。`std/error.yo` 中的
    `ResumableException(T)` 就是这种形式。

11. **处理器会 unwind 出去的函数不能带 `ensures`。** `unwind(value)` 让
    `value` 成为安装处理器的函数的结果，而不经过该函数的 `ensures` 检查，
    因此带 `ensures(...)` 的函数不能安装会 unwind 出该函数的处理器
    （E0932）。请在一个不带 `ensures` 的辅助函数中安装处理器，再从带契约
    的函数调用该辅助函数。

### 完整示例

```yo
Raise :: (ctl(msg : String) -> i32);

// 调用方在帧 F 安装处理器
do_caller :: (fn() -> i32)({
  (raise : Raise) = (
    msg -> {
      println(&msg);
      unwind(i32(0)); // unwind 跳回 do_caller 的帧
    }
  );
  // compute 运行于 F 之下；对 raise 的调用 unwind 回到 F
  compute(raise)
});

// 中间层：普通 fn，转发处理器
compute :: (fn(raise : Raise) -> i32)(safe_divide(1, 0, raise));

safe_divide :: (fn(x : i32, y : i32, raise : Raise) -> i32)(
  cond((y == 0) => raise(`div-by-zero`), true => (x / y))
);
```

### 不允许的形式

```yo ignore
Raise :: (ctl(msg : String) -> i32);

// ❌ 返回处理器 — 安装帧已死。
make_handler :: (fn() -> Raise)({
  (r : Raise) = ((msg) -> { unwind(i32(0)); });
  r          // 拒绝：返回类型是控制绑定
});

// ❌ 模块层级绑定 — 比任何调用帧都活得长。
top_handler :: (raise : Raise) = ((msg) -> { unwind(i32(0)); });

// ❌ 指向处理器的指针 — 可能通过指针写入外层存储。
P :: *(Raise);  // 拒绝

// ❌ 存入 Rc — 堆超过安装帧。
b := Rc(Raise).new((msg) -> { unwind(i32(0)); });

// ❌ 闭包捕获处理器 — 闭包可能逃出，带走处理器。
(r : Raise) = ((msg) -> { unwind(i32(0)); });
cb := (() => r(`hi`));  // 闭包捕获 r；拒绝
```

## 裸 `ctl` 类型效应 vs 结构体效应记录

处理器类型既可以是裸 `ctl(...) -> R`，也可以是字段为 `ctl(...) -> R`
的结构体。两种形态都是一等的 — 选哪一种纯粹是 API 形态的问题：

```yo
// 裸 ctl —— 单方法效应。
Raise :: (ctl(msg : String) -> i32);

// 结构体记录 —— 多方法效应。
Exception :: struct(
  throw : (ctl(generic(T : Type), msg : String) -> T)
);
```

经验法则：

- **直接调用的单方法效应**（`raise(msg)`）：用裸 `ctl(...) -> R`，
  更短也读得清楚。适合像 `Raise`、`Log` 这种一次性效应。
- **多方法效应**（`exn.throw(...)`、`logger.warn(...)`）：把处理器
  包在 `struct(...)` 里，让方法共享同一个命名空间，作为一个值一起
  传递。
- **Future 的效应捆绑**（`Future(T, E)`，`generic(E : Type.Struct)`）：
  捆绑本来就是 struct，处理器自然作为字段存在。

两种形态在安装点、逃逸约束和代码生成上的语义完全一致。裸 `ctl`
值就是一个函数类型的参数；结构体的 `ctl` 字段在被访问之后表现也
完全相同。

## 结构体效应记录

效应可以组织为结构体记录。处理器字段使用 `ctl(...)` 类型，结构体
值可通过本地绑定安装它们。`std/error` 中的 `Exception` 与
`ResumableException(T)` 就是这种形状的记录：

```yo
Logger :: struct(
  info : (ctl(msg : String) -> unit),
  warn : (ctl(msg : String) -> unit)
);

log_and_check :: (fn(x : i32, logger : Logger) -> i32)({
  logger.info(`checking`);
  cond((x < 0) => logger.warn(`negative`), true => ());
  x
});

(my_logger : Logger) = Logger(
  info : (
    msg -> {
      println(&msg);
      return(());
    }
  ),
  warn : (
    msg -> {
      println(`WARNING: ${msg}`);
      unwind(());
    }
  )
);

result := log_and_check(42, my_logger);
```

## `Exception` 与 `ResumableException`

`std/error` 声明了两个处理器记录，其 `throw` 字段接收一个 `AnyError`。`Exception` 的
`throw` 不能被恢复：它的恢复类型是一个由每个 throw 点各自选定的类型变量，因此处理器必须
`unwind`、发散，或以 `()` 落空返回。带值或带 `()` 执行 `return` 的处理器是 E0627，
该诊断会指向 `ResumableException`。

```yo
{ Exception } :: import("std/error");

safe_divide :: (fn(x : i32, y : i32, exn : Exception) -> i32)(
  cond(
    (y == i32(0)) => exn.throw(dyn(Box.new(`division by zero`))),
    true => (x / y)
  )
);

(exn : Exception) = Exception(
  throw : (
    err -> {
      println(`Error: ${err}`);
      unwind(()); // 丢弃续延，从安装者返回
    }
  )
);

result := safe_divide(6, 3, exn); // result = 2
safe_divide(10, 0, exn); // 处理器执行 unwind：之后的代码不会执行
```

`ResumableException(ResumeType)` 在构造记录时就固定了恢复类型，因此它的处理器可以
`return` 一个恢复值给 throw 点：

```yo
{ ResumableException } :: import("std/error");

safe_divide :: (fn(x : i32, y : i32, exn : ResumableException(i32)) -> i32)(
  cond(
    (y == i32(0)) => exn.throw(dyn(Box.new(`division by zero`))),
    true => (x / y)
  )
);

(exn : ResumableException(i32)) = ResumableException(i32)(
  throw : (
    err -> {
      println(`Error: ${err}`);
      return(i32(0)); // 以恢复值 0 继续
    }
  )
);

result := safe_divide(10, 0, exn); // 处理器以 0 恢复：result = 0
```

## 处理器函数不是闭包

效应处理器函数 — 无论是结构体记录形式还是 `fn` 类型形式 — 都通过证据传递（evidence
passing）编译为独立的 C 函数。它们**不是**闭包：不会生成捕获结构体，处理器体也无法读取
安装它的那个作用域里的本地变量。这是有意为之的设计。

如果处理器需要状态，请显式传入：

- 把它作为效应函数的参数，由调用方在 `ctl` 调用处提供；或者
- 在处理器之外分配一个 `Rc`，把它的地址传进去。

（`.github/instructions/c-codegen.instructions.md` 的 "Handler functions are
standalone, not closures" 一节是同一条规则在实现层面的表述。）

## 语义

- 处理器体通过证据传递被编译为**独立的 C 函数**，因此**不能**引用外层作用域中的变量 —
  不会生成闭包/捕获结构体。参见[处理器函数不是闭包](#处理器函数不是闭包)。
- `return(value)` 是**一次性**的 — 捕获的续延最多恢复一次。
- `unwind(value)` 退出**安装**该处理器的那一帧：处理器字面量所在的函数或 `io.async`
  块。中间的帧会被展开穿过，安装者以内联方式等待的任务也一样（`io.await(task, ctx)`：
  任务被中止，安装者退出）。**用 `io.spawn` 启动的任务是一道边界，而不是要被展开穿过的帧：**
  在其中发出的 `unwind` 只会中止该任务（`FutureState.Aborted`），不会影响其他任何东西。
  安装者会越过它的 `spawn` 继续运行，等待 `JoinHandle` 得到 `.None`，因此安装者既不会退出，
  也拿不到被 unwind 的值。当安装者是一个
  `io.async` 块时，这个值会**兑现该块的 future**，因此它必须是该块的结果类型：

  ```yo
  guarded := io.async((e : Ctx) => {
    (local : Raise) = (
      msg -> {
        unwind(Result(i32, String).Err(msg));
      }
    );
    v := e.io.await(may_fail(e.io), Ctx(io : e.io, raise : local));
    Result(i32, String).Ok(v)
  });
  // may_fail 调用 raise 时得到 .Err("...")：失败按任务被捕获。
  r := io.await(guarded, e);
  ```

  只是把处理器传下去的帧永远不会捕获它的 unwind，因此没有哪一帧会把另一帧的值当作
  自己的结果读取。
- **同一时刻只有一个 `unwind` 值在途中。** 如果某个 `Drop` 实现在另一个 unwind 正在传播时
  又执行了 unwind 操作，它会悄悄替换前一个值：设计没有规定谁胜出，2026-11-11 的审计报告
  后者会胜出。不要在 `Drop` 实现里执行 unwind。
- 没有被任何处理器捕获的 `unwind` **绝不会丢失**。
  - 结束了某个异步任务的 unwind 会中止该任务，且只有在无人观察到这次中止时才会报告。观察是静默的：`JoinHandle.await` 返回 `.None`、等待方的 `io.await`（unwind 会传播到等待方，等待方自身的中止随后以同样方式被跟踪）、`JoinHandle.state()` / `is_finished()`，或 `io.state`。
  - 无人观察的任务会打印一次 `unhandled effect unwind aborted an async task that was never awaited`。打印时机是该任务的最后一个引用被释放时（fire-and-forget 的 spawn），或程序主体返回时（绑定了但从未被 await 的句柄）。
  - 逃逸出 `main` 的 unwind 会打印 `unhandled effect unwind escaped to top level` 并中止进程。
  - 通过 `JoinHandle.abort()` 取消的任务（`race` 与 `timeout` 的落败者）从不被报告，因为这里并没有发生 unwind。
- 处理器类型在类型层通过 `ctl(...)` 强制约束。求值器不会从体内容
  推断 `ctl`；用户必须显式注解。

## 代码生成

证据传递与隐式模型保持不变：

- 处理器函数作为 fn-ptr C 参数传递。
- 效应调用点生成：
  ```c
  __yo_effect_escaped = 0;
  result = (fn_ptr_call)(args);
  if (__yo_effect_escaped) { /* 传播 unwind */ }
  ```
- `unwind` 置 `__yo_effect_escaped = 1` 并把值存入 `__yo_unwind_value`。
- `return` 正常恢复 — 不设置标志。

## 报告能力：`yo effects`

由于效应以普通参数传递，函数签名就是它的能力清单，而类型检查器保证被调用者
无法使用未被交给它的能力。`yo effects <file-or-dir>` 从每个导出的顶层 `fn`
的函数类型中读出这份清单，因此代理或沙箱无需阅读函数体就能回答"这个程序会不会
抛出 / 触碰异步运行时"：

```
lib.yo
  add: (none)
  parse_or_throw: exn : Exception [ctl]
  tick: io : Io [io]
  run: e : Ctx [io, ctl]
  later: io : Io [io]; future Ctx [io, ctl]
```

当参数类型（沿结构体字段传递地）是处理器记录（带 `ctl(...)` 字段的结构体——
`Exception`、`ResumableException(T)`：种类 `ctl`）或 prelude 的 `Io`（种类 `io`）
时，该参数即为效应。返回的 `Impl(Future(T, E))`
把 `E` 列在 `future` 下，因为等待者必须提供它。`--json` 每个模块输出一个对象：
`{"file", "functions": [{"name", "effects": [{"param", "type", "via": "param" |
"implicit" | "future", "kinds"}]}]}`。
