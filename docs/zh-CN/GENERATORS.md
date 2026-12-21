# 生成器与协程

函数体可以在中途挂起、稍后再继续，这样的函数体叫**可挂起体**。Yo 为它提供两种写法，两者都构造
同一种帧——编译器在函数体书写处为它布局的一个值：

| 写法 | 每一步接收 | 交出 | 结束时给出 | 该值实现 |
| --- | --- | --- | --- | --- |
| `gen(() => body)` | 无 | `yield(v)` | 无 | `Iterator(Item := Y)` |
| `coro((first : R) => body)` | 一个 `R` 类型的值 | `yield(v)` | 一个 `T` 类型的值 | `Coroutine(R)(Yield := Y, Return := T)` |

生成器是使用者用 `next` 或 `for` **拉取**的序列。协程是一场对话：函数体用 `yield(request)`
发问，并带着持有者传给 `resume` 的答案继续。两者都不会给函数增加颜色：只有写成它们的那个函数体会挂起，
它调用的函数在一步之内运行到结束，而一步总是返回到发起它的调用之后的语句。

## 生成器：拉取一个序列

`gen` 接收一个没有参数的闭包字面量；捕获列表写出函数体从外部取用的内容。创建生成器不会运行它的函数体，
也不分配内存。`yield(v)` 把 `v` 交给使用者并挂起；下一次 `next()` 从它之后继续。`return()` 或函数体
结束时生成器完成，完成后的生成器每次都返回 `.None`。

```yo
{ assert } :: import("std/assert");
{ String } :: import("std/string");
{ ArrayList } :: import("std/collections/array-list");

// 生成器函数：结果是生成器的普通函数。
evens :: (fn(n : i32) -> Impl(Iterator(Item := i32)))(
  gen({ n }() => {
    mut(i) := i32(0);
    while(i < n, {
      yield(i);
      i = (i + i32(2));
    });
  })
);

// 函数体遍历的局部变量被消耗，因此不会有对随生成器移动的位置的借用跨 `yield` 存活。
// `split` 的片段是 `text` 的视图，因此生成器拥有它的词：逐个 `to_owned()` 后 yield。
words :: (fn(text : String) -> Impl(Iterator(Item := String)))(
  gen({ text }() => {
    // The split iterator borrows the capture `text`, and a suspended
    // generator is a value that can move (E0942): own the words first.
    parts := text.split(" ").map(w => w.to_owned()).collect(ArrayList(String));
    for(parts, p => {
      yield(p);
    });
  })
);

// 捕获的引用指向生成器之外：可以跨 `yield` 遍历它。
flatten :: (fn(rows : &ArrayList(ArrayList(i32))) -> Impl(Iterator(Item := i32)))(
  gen({ rows }() => {
    for(rows, row => {
      for(row, x => {
        yield(x.*);
      });
    });
  })
);

main :: (fn() -> unit)({
  mut(sum) := i32(0);
  for(evens(i32(10)), v => {
    sum = (sum + v);
  });
  assert(sum == i32(20), "0 + 2 + 4 + 6 + 8");
  // 生成器是 Iterator：`next`、适配器和移动都可以用。
  mut(g) := evens(i32(6));
  assert(g.next() == Option(i32).Some(i32(0)), "first");
  mut(h) := g;
  assert(h.next() == Option(i32).Some(i32(2)), "second");
  mut(n) := usize(0);
  for(words(String.from("a bc d")), w => {
    n = (n + w.len());
  });
  assert(n == usize(4), "1 + 2 + 1");
  mut(r1) := ArrayList(i32).new();
  r1.push(i32(1));
  r1.push(i32(2));
  mut(rows) := ArrayList(ArrayList(i32)).new();
  rows.push(r1);
  mut(total) := i32(0);
  for(flatten(&rows).map(x => (x * i32(10))).take(usize(2)), v => {
    total = (total + v);
  });
  assert(total == i32(30), "10 + 20");
});
export(main);
```

- 该值是一个匿名的、只能移动的类型，实现 `Iterator(Item := Y)`。函数把它作为
  `Impl(Iterator(Item := Y))` 返回。`for`、所有适配器、`next` 以及 `where(I <: Iterator(Item := Y))`
  约束接收它，就像接收手写的迭代器一样。它可以在第一次 `next` 之前、两次调用之间以及结束之后移动。
  它不是 `Clone`。
- `Y` 来自 `gen` 所在位置（函数的结果类型），否则来自第一个 `yield`。`yield` 的操作数不能借用函数体内部的位置：
  `yield(&local)` 是 E0923。
- 函数体没有参数也没有结果：`gen((x : i32) => ...)` 和 `return(v)` 都是 E0943。请通过捕获列表传入值。
  需要交还一个值的序列，或每一步都被告知些什么的序列，是协程。
- 必须存放在只能容纳一种类型的位置（同一位置的两个生成器、结构体字段）的生成器，用擦除形式
  `Box(Dyn(Iterator(Item := Y)))`。
- **帧里装什么。** 在会 yield 的循环之前绑定的局部变量是生成器的字段；在循环内读取、并在 `yield`
  之前最后一次使用的值不是。挂起的生成器按 `memcpy` 移动，因此对它自己的局部变量或按值捕获的借用不能
  跨 `yield` 存活（E0942）：请消耗集合（`for(xs, ...)`）、遍历下标（`for(xs.indices(), i => ...)`），
  或捕获体外的引用。丢弃一个挂起的生成器，会丢弃它仍然拥有的局部变量和捕获。
- 递归的生成器把递归调用经由 box 遍历，`for(Box.new(walk(...)), v => yield(v))`；否则帧会包含它自身
  （E0944，`yo fix` 会写出这个 box）。借用的生成器（例如捕获了 `t : &Tree` 的生成器）以同样方式装箱：
  box 恰好携带其载荷的来源，因此 box 持有该生成器对 `t` 的借用（见下面的 `walk`）。在一个生成器里用显式的栈
  （见下面的 `in_order`）是更快的形式：装箱的每一层都是一次分配，每一项都要穿过每一层。
- 遍历借用来源的生成器可以交出指向来源内部的引用：`for(rows, row => for(row, s => yield(s)))`
  配合 `-> Impl(Iterator(Item := &String))`，不复制任何字符串（见下面的 `strings`）。
- 在 `gen` 体中用 `try(e)`，其项应当是 `Result`：遇到 `.Err(x)` 时，生成器把 `.Err(From.from(x))`
  作为下一项交出并结束。项不是 `Result` 时，`try` 是 E0946。
- 体内的 `io.await` 是 E0945。需要 await 的函数体是 `io.async` 体或 `Stream`
  （[ASYNC_AWAIT.md](./ASYNC_AWAIT.md)）。

```yo
{ assert } :: import("std/assert");
{ String } :: import("std/string");

// 递归的生成器把递归调用经由 box 遍历，因此每一层的帧是它自己的分配。
countdown :: (fn(n : i32) -> Impl(Iterator(Item := i32)))(
  gen({ n }() => {
    if(n > i32(0), {
      yield(n);
      for(Box.new(countdown(n - i32(1))), v => {
        yield(v);
      });
    });
  })
);

ParseError :: enum(Bad);
parse :: (fn(s : &String) -> Result(i32, ParseError))(
  cond((s.len() == usize(0)) => .Err(.Bad), true => .Ok(i32(1)))
);

// `try` 把失败作为最后一项交出并结束生成器。
numbers :: (fn(a : String, b : String) -> Impl(Iterator(Item := Result(i32, ParseError))))(
  gen({ a, b }() => {
    yield(.Ok(try(parse(&a))));
    yield(.Ok(try(parse(&b))));
  })
);

main :: (fn() -> unit)({
  mut(sum) := i32(0);
  for(countdown(i32(3)), v => {
    sum = (sum + v);
  });
  assert(sum == i32(6), "3 + 2 + 1");
  mut(items) := i32(0);
  for(numbers(String.from("1"), String.from("")), _r => {
    items = (items + i32(1));
  });
  assert(items == i32(2), "one value, then the failure");
});
export(main);
```

```yo
{ assert } :: import("std/assert");
{ String } :: import("std/string");
{ ArrayList } :: import("std/collections/array-list");

Node :: struct(value : i32, left : i32, right : i32);
Tree :: struct(nodes : ArrayList(Node));

// 借用的生成器与拥有来源的生成器一样装箱：box 携带对 `t` 的借用。每一层都是一次分配，
// 每一项都要穿过每一层。
walk :: (fn(t : &Tree, at : i32) -> Impl(Iterator(Item := i32)))(
  gen({ t, at }() => {
    if(at >= i32(0), {
      for(Box.new(walk(t, t.nodes(usize(at)).left)), v => {
        yield(v);
      });
      yield(t.nodes(usize(at)).value);
      for(Box.new(walk(t, t.nodes(usize(at)).right)), v => {
        yield(v);
      });
    });
  })
);

// 同样的遍历，不用 box：通往下一项的路径放在显式的栈上，整个遍历只有一个帧。
in_order :: (fn(t : &Tree, root : i32) -> Impl(Iterator(Item := i32)))(
  gen({ t, root }() => {
    mut(stack) := ArrayList(i32).new();
    mut(at) := root;
    while(true, {
      while(at >= i32(0), {
        stack.push(at);
        at = t.nodes(usize(at)).left;
      });
      match(
        stack.pop(),
        .None => {
          break;
        },
        .Some(i) => {
          yield(t.nodes(usize(i)).value);
          at = t.nodes(usize(i)).right;
        }
      );
    });
  })
);

// 遍历借用的来源时，一项可以是指向来源内部的引用。
strings :: (fn(rows : &ArrayList(ArrayList(String))) -> Impl(Iterator(Item := &String)))(
  gen({ rows }() => {
    for(rows, row => {
      for(row, s => {
        yield(s);
      });
    });
  })
);

main :: (fn() -> unit)({
  mut(nodes) := ArrayList(Node).new();
  nodes.push(Node(value : i32(2), left : i32(1), right : i32(2)));
  nodes.push(Node(value : i32(1), left : i32(-1), right : i32(-1)));
  nodes.push(Node(value : i32(3), left : i32(-1), right : i32(-1)));
  t := Tree(nodes : nodes);
  mut(order) := i32(0);
  for(in_order(&t, i32(0)), v => {
    order = ((order * i32(10)) + v);
  });
  assert(order == i32(123), "1, 2, 3");
  mut(walked) := i32(0);
  for(walk(&t, i32(0)), v => {
    walked = ((walked * i32(10)) + v);
  });
  assert(walked == i32(123), "1, 2, 3 through the boxes");
  mut(row) := ArrayList(String).new();
  row.push(String.from("ab"));
  row.push(String.from("c"));
  mut(rows) := ArrayList(ArrayList(String)).new();
  rows.push(row);
  mut(n) := usize(0);
  for(strings(&rows), s => {
    n = (n + s.len());
  });
  assert(n == usize(3), "no string is copied");
});
export(main);
```

## 协程：每次恢复接收一个值

`coro` 接收一个带一个参数（或没有参数）的闭包字面量，它的值实现 `Coroutine(R)`。prelude 声明了这两个名字：

```yo
CoroutineState :: (fn(comptime(Y) : Type, comptime(T) : Type) -> comptime(Type))(
  enum(
    Yielded(value : Y),
    Complete(value : T)
  )
);

Coroutine :: (fn(comptime(R) : Type) -> comptime(Trait))(
  trait(
    Yield : Type,
    Return : Type,
    resume : (fn(self : &mut Self, arg : R) -> CoroutineState(Self.Yield, Self.Return))
  )
);
```

约束先应用、再绑定：`Coroutine(i64)(Yield := Y, Return := T)`，可用于 `Impl(...)` 结果、参数或
`where` 约束。单次应用形式 `Coroutine(i64, Yield := Y, Return := T)` 是 E0603。

- 函数体的参数类型是 `R`，接收**第一次**恢复的实参；每个 `yield(v)` 的值是**下一次**恢复的实参。
  没有“预热”调用。没有参数的函数体 `R = unit`，恢复写作 `c.resume(())`。两个或更多参数是 E0943：
  一次恢复只传一个值，请传元组或结构体。
- 只有当所在位置（函数的结果）写明 `Coroutine(R)` 时，才可以省略标注；否则 `R` 未知（E0943）。
- `yield(v)` 交出一个 `Y`，并求值为一个 `R`。函数体的值以及每个 `return(v)` 都是一个 `T`。`Y` 和 `T`
  来自所在位置，否则来自第一个 `yield` 和函数体的值。既没有 `yield` 也没有所在位置给出类型的 `coro`
  是 E0613：那是一个闭包。
- 每个 `coro` 表达式都有自己的匿名的、只能移动的类型。它没有 `Clone`，也不是迭代器（对它用 `for` 是 E0610，
  为它手写 `Iterator` 的 impl 是 E0612），当它的捕获以及跨 `yield` 保留的局部变量都是 `Send` 时它才是
  `Send`。函数把它作为 `Impl(Coroutine(R)(Yield := Y, Return := T))` 返回。

```yo
{ assert } :: import("std/assert");

// 第一次恢复的实参是函数体的参数。`yield(v)` 把 `v` 交给恢复方，
// 并求值为下一次恢复的实参。
running_mean :: (fn() -> Impl(Coroutine(i64)(Yield := i64, Return := i64)))(
  coro((first : i64) => {
    mut(sum) := i64(0);
    mut(n) := i64(0);
    mut(x) := first;
    while(x >= i64(0), {
      sum = (sum + x);
      n = (n + i64(1));
      x = yield(sum / n);
    });
    n
  })
);

main :: (fn() -> unit)({
  mut(c) := running_mean();
  match(c.resume(i64(10)), .Yielded(m) => assert(m == i64(10), "mean of 10"), .Complete(_) => assert(false, "not done"));
  match(c.resume(i64(20)), .Yielded(m) => assert(m == i64(15), "mean of 10 and 20"), .Complete(_) => assert(false, "not done"));
  // 负值结束循环：函数体的值就是结果。
  match(c.resume(i64(-1)), .Yielded(_) => assert(false, "done"), .Complete(n) => assert(n == i64(2), "two values"));
});
export(main);
```

## 恢复：持有者这一侧

`resume` 是普通的方法调用，所以持有者用 `match` 读取答案，没有新的语句形式。

- 一步正常返回到调用之后的语句：在 `yield` 处是 `.Yielded(v)`，函数体结束时是 `.Complete(r)`，无论是经由
  `return(v)`、最后一个值还是失败的 `try`。panic 会结束进程，和其他地方一样。
- `resume` 在调用期间以 `&mut` 借用协程，而协程是一个值：它可以在两次恢复之间移动（移入另一个绑定、移入 `Box`），
  也可以在挂起时被丢弃，这会丢弃它在该状态下拥有的局部变量和捕获。
- **已完成的协程会陷入陷阱。** 在 `.Complete` 之后再 `resume` 会 panic，退出码 134，和数组越界一样：
  没有 `T` 可以返回。`Coroutine` 没有 `is_complete`；最近一次的答案就是信号，所以可能再被询问的持有者要自己记录
  `.Complete`。
- 协程的 `Impl` 类型没有名字。需要把协程停放起来、稍后再恢复的驱动方，用 `type_of` 写出这个类型：
  `mut(parked) := Option(type_of(c)).None;`，之后 `parked = .Some(c);`。`io.async` 体中的驱动方可以跨
  `await` 持有协程；`coro` 体本身不能 await。
- 对协程泛型的函数通过约束接收它，`where(C <: Coroutine(i64)(Yield := String, Return := i64))`，
  [CAPABILITIES.md](./CAPABILITIES.md#会挂起的处理器) 中的驱动函数就是这样做的。
- 恢复的实参被移入调用并由函数体拥有；交出或返回的值被移出。写成语句的 `yield(v);` 会在函数体恢复处丢弃它收到的实参。

## 恢复的实参可以是借用

`R` 可以是引用：`Coroutine(&World)`、`Coroutine(&mut ArrayList(u8))`。每次 `resume` **只在这一次调用中**
出借它的实参，调用方可以在下一次恢复之前再次写这个位置。所以携带该实参借用的值不能跨 `yield` 存活：
参数、每个 `yield` 的值、再借用、持有它们的结构体、临时值。函数体在 `yield` 之前读取所需的内容，并从
`yield` 本身取下一个实参。`R` 不写出来源：省略的来源在每次恢复时都是新的，因此函数体跨 `yield` 保留的值
是自己拥有的。

```yo
World :: struct(tick : u64, load : i64);
shed :: (fn(w : &mut World) -> unit)({
  w.load = i64(0);
});

// `world` 被每个 `yield` 重新绑定：读取的是正在进行的这次恢复的实参。
controller :: (fn(limit : i64) -> Impl(Coroutine(&World)(Yield := bool, Return := unit)))(
  coro({ limit }(first : &World) => {
    mut(world) := first;
    while(true, {
      world = yield(world.load > limit);
    });
  })
);

main :: (fn() -> unit)({
  mut(world) := World(tick : u64(0), load : i64(150));
  mut(ctl) := controller(i64(100));
  // 使用者为一次恢复出借 world，并可以在下一次恢复之前写它。
  while(world.tick < u64(3), {
    match(
      ctl.resume(&world),
      .Yielded(over) => cond(over => shed(&mut world), true => ()),
      .Complete(_) => ()
    );
    world.tick = (world.tick + u64(1));
  });
});
export(main);
```

规则拒绝什么，以及修正：

```yo expect=E0942
World :: struct(tick : u64, load : i64);

controller :: (fn(limit : i64) -> Impl(Coroutine(&World)(Yield := bool, Return := unit)))(
  coro({ limit }(first : &World) => {
    while(true, {
      yield(first.load > limit);
    });
  })
);
```

`first` 在 `yield` 之后又被读取，而那时出借已经结束。修正就是上面的 `controller`。借用的实参也不能离开函数体：
`yield(first)` 和 `return(first)` 都是 E0923。

## 结束协程：`return`、`try` 与结果

结果是协程成功或失败的方式：`Return := Result(U, E)`。`return(v)` 提前结束它。当 `T` 是失败可转换为的
`Result`（或 `Option`）时，可以用 `try(e)`，此次恢复随即返回 `.Complete(.Err(...))`：退出是一个
`return`，所以结果类型描述了持有者收到的每个值。每种退出，函数体都会在结束之前先丢弃它仍然拥有的局部变量。

```yo
{ assert } :: import("std/assert");
{ String } :: import("std/string");

HandshakeError :: enum(BadGreeting, Refused);
derive(HandshakeError, Eq(HandshakeError));
Session :: struct(user : String);

expect :: (fn(line : &String, code : &str) -> Result(unit, HandshakeError))(
  cond(line.starts_with(code) => .Ok(()), true => .Err(.Refused))
);

// `return(v)` 提前结束协程；`try` 以失败完成它。
handshake :: (fn(user : String) -> Impl(Coroutine(String)(Yield := String, Return := Result(Session, HandshakeError))))(
  coro({ user }(greeting : String) => {
    cond(greeting.starts_with("220") => (), true => return(.Err(.BadGreeting)));
    hello := yield(`HELO ${user}`);
    try(expect(&hello, "250"));
    .Ok(Session(user : user))
  })
);

main :: (fn() -> unit)({
  mut(c) := handshake(String.from("ann"));
  match(c.resume(String.from("220 hi")), .Yielded(line) => assert(line == String.from("HELO ann"), "HELO"), .Complete(_) => assert(false, "not done"));
  match(c.resume(String.from("554 no")), .Yielded(_) => assert(false, "refused"), .Complete(r) => assert(r.is_err(), "the failure is the result"));
});
export(main);
```

## 逐步契约：`accepts`、`yields`、`completes`

返回协程的函数在带标签结果的 `ensures` 中陈述每一步做什么。三个子句，各是 `ensures(...)` 的一个完整实参：

| 子句 | 陈述 | 检查位置 |
| --- | --- | --- |
| `accepts(c, a => P)` | 每次恢复的实参 `a` 满足 `P` | 每次恢复进入之处 |
| `yields(c, (a, v) => P)` | 每次恢复交出的值 `v` 满足 `P`，`a` 是该次恢复的实参 | 每个 `yield` 之前 |
| `completes(c, (a, r) => P)` | 函数体结束时的结果 `r` 满足 `P` | 每个 `return` 之前、函数体末尾以及失败的 `try` 处 |

在生成器上，同一个词只有一个绑定名，`yields(g, v => P)`
（[FORMAL_VERIFICATION.md](./FORMAL_VERIFICATION.md#生成器的项yields)）。

```yo
{ assert } :: import("std/assert");

exchange :: (
  fn(
    ensures(accepts(c, a => ((a >= i64(0)) && (a < i64(1000)))), yields(c, (a, v) => (v == (a * i64(2)))), completes(c, (a, r) => (r >= a)))
  ) -> (c : Impl(Coroutine(i64)(Yield := i64, Return := i64)))
)(
  coro((first : i64) => {
    second := yield(first * i64(2));
    first + second
  })
);

main :: (fn() -> unit)({
  mut(c) := exchange();
  match(c.resume(i64(5)), .Yielded(v) => assert(v == i64(10), "5 doubled"), .Complete(r) => assert(r >= i64(5), "completed at once"));
  match(c.resume(i64(7)), .Yielded(v) => assert(v == i64(14), "7 doubled"), .Complete(r) => assert(r >= i64(7), "at least the argument"));
});
export(main);
```

- **它们会运行。** 每个子句都像 `ensures` 一样，是其位置上的断言，违反时程序会停止。在
  `yo compile --proved-checks erase` 下，已证明的 `yields` 或 `completes` 断言会离开函数体；`accepts`
  检查像 `requires` 入口守卫一样保留。
- **验证器会证明它们**（CV-1b）：函数体在每个 `yield` 处欠 `yields`，在每个出口欠 `completes`，协程的参数被假定满足
  `accepts`，每次 `c.resume(a)` 欠 `a` 的 `accepts` 并假定其分支看到的子句。陈述了子句的函数在证明成功时为 `ok`；
  无法运行的 `yields` 或 `completes` 子句只在命令所证明的模块中被接受，且验证器未在每个位置证明它时该命令失败（D17）；
  在其他地方它是 E0948。没有子句的 `coro` 体，以及对函数并未创建的
  协程的 `resume`，仍在子集之外。
- **读取实参。** 子句读取它所针对的那次恢复的实参。`&mut` 实参，以及函数体接过去的自有实参，要通过
  `old(...)` 读取，它在恢复进入时取一次：`old(buf.len())`。子句直接读取函数体按原样捕获的参数（`{ limit }`），
  其他参数只能通过 `old(...)` 读取。
- **形式。** 子句是更大谓词的一部分、指明的不是带标签的结果、所在函数的函数体不以 `coro` 表达式结尾、
  读取了不该读的内容、或者无法作为检查运行，都是 E0948。无法运行的 `yields` 或 `completes` 子句在
  命令所证明的模块中是例外：没有任何位置检查它，验证器未在每个位置证明它则该命令失败
  （DEFAULT_ON_VERIFICATION D17）。在没有任何命令证明的模块（`yo test` 下的测试文件、依赖）中，
  它是 E0948；无法运行的 `accepts` 子句在任何地方都是 E0948。手写协程（带
  `Coroutine` impl 的结构体）上的子句也是 E0948：它的契约写在 `resume` 上。

## 选择哪种写法

| 你想要 | 写 |
| --- | --- |
| 一个惰性的项序列 | `gen`；结果是 `Iterator` |
| 一个会发问并得到回答的计算，一个帧、一个持有者 | `coro`，由持有者调用 `resume` |
| 一个在步骤之间 await I/O 的计算 | `io.async` 体，或 `Stream` |
| 函数调用并从中得到答案的能力 | 处理器：作为参数传入的 trait 值（[CAPABILITIES.md](./CAPABILITIES.md#处理器)） |
| 答案稍后才到的操作 | 交出请求的协程；持有者作答（[CAPABILITIES.md](./CAPABILITIES.md#会挂起的处理器)） |

只有协程的函数体会挂起，只有持有该值的一方会恢复它，而一次恢复总是返回到调用之后的语句。没有函数会
因为参数的类型而挂起。std 没有从协程到 `Iterator` 的适配器：从函数体写出迭代器，就用 `gen`。

## 诊断

| 代码 | 含义 |
| --- | --- |
| E0941 | `yield` 在 `gen` 或 `coro` 体之外，或在嵌套于其中的闭包或 `fn` 字面量里 |
| E0942 | 有值跨 `yield` 存活而不能如此：对函数体自身局部变量或按值捕获的借用、在参数中的 `yield` 之前就被借用的方法接收者，或携带恢复实参出借的值 |
| E0943 | 函数体的形式：不是闭包字面量、带参数或带 `return(v)` 的 `gen`、带两个或更多参数的 `coro`、未知或写出了来源的恢复类型 |
| E0944 | 帧包含它自身；请把递归使用装箱（`yo fix` 会写出这个 box） |
| E0945 | 体内的 `io.await` |
| E0946 | `gen` 体中的 `try`，而其项不是 `Result` |
| E0948 | 格式错误的逐步子句 |
| E0923 | 交出、返回或存储的值持有恢复实参的出借 |
| E0613 | 既没有 `yield` 也没有所在位置给出类型的 `coro` |

`yo explain E0942` 会显示某个代码的说明页。
