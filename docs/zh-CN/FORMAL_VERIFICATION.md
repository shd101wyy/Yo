# 形式化验证

**契约**在代码中写明一个函数需要什么、给出什么。Yo 在程序运行时检查契约，不成立的子句会让程序停止。`yo check --report`
还会尝试证明每一个检查，并说明哪些对所有输入都成立。已证明的检查仍然运行。

本页分两部分。[入门](#入门从契约到证明)一步一步写一个小程序，多数程序需要的就是这些。从[证明了什么](#证明了什么)开始是参考，
给出每项功能的规则，每一节都先说明什么时候需要它。

## 入门：从契约到证明

### 第 1 步：写一个契约

水箱里有一些水，有人取走一部分。`take` 给出剩下多少：

```yo
{ println } :: import("std/fmt");

// 从 `level` 中取走 `want` 之后剩下多少。
take :: (
  fn(level : u32, want : u32, requires(want <= level), ensures(r <= level)) -> (r : u32)
)(level - want);

main :: (fn() -> unit)({
  println(take(u32(10), u32(3)));
});
export(main);
```

- `requires(want <= level)` 是函数需要的条件：谁也不能取得比现有的更多。这由调用方负责。
- `ensures(r <= level)` 是函数给出的保证。`r` 是返回值，这个名字来自 `-> (r : u32)`。

它们各是一个**子句**，其中的条件就是类型为 `bool` 的普通代码。把程序保存为 `src/tank.yo`，用
`yo compile src/tank.yo -o tank` 构建，`./tank` 会打印 `7`。

### 第 2 步：运行

子句在程序运行时检查，不需要任何标志：`requires` 在进入函数时检查，`ensures` 在返回时检查。如果要取的比水箱里的多，
即 `take(u32(3), u32(10))`，程序就会停止：

```text
requires failed: want <= level (at src/tank.yo:5:45)
```

这是调用方的错误。现在让函数自己出错：把调用改回 `take(u32(10), u32(3))`，并把函数体写成 `level + want`。

```text
ensures failed: r <= level (at src/tank.yo:5:66)
```

这一次错在函数。消息给出了是哪个子句，所以你知道该看哪一边。测试遇到不成立的子句时同样失败。

### 第 3 步：看看证明了什么

一次运行只检查那一次的数值。`--report` 让编译器对所有数值证明每个检查。再用第 1 步的程序：

```text
$ yo check src/tank.yo --report
src/tank.yo:5:45: take: requires: runs (it is checked at the function's entry, for every caller)
src/tank.yo:5:66: take: ensures: proved
src/tank.yo:6:9: take: overflow: proved
src/tank.yo:9:11: main: requires of take: proved
contracts: 4 check(s): 3 proved (set c9d5f73a), 1 not proved; every check still runs
```

（前面还有以 `check:` 开头的进度行，本页省略。）每个检查占一行：位置、函数、检查的内容、结论。最后一行是汇总。

- `take: requires: runs`。任何代码都可以用任何数值调用 `take`，所以在 `take` 内部无法证明这个检查。函数自己的 `requires`
  那一行总是 `runs`。
- `take: ensures: proved`。没有任何数值会让 `take` 返回大于 `level` 的结果。
- `take: overflow: proved`。这个检查不是你写的。Yo 检查每个无符号减法的结果不小于零，而这里 `want <= level` 保证了这一点。
  去掉 `requires`，这一行就是 `runs`。
- `main: requires of take: proved`。这还是 `take` 的 `requires`，不过是在调用的位置上问的，那里的数值是已知的。

对第 2 步中的调用 `take(u32(3), u32(10))`，最后一行是：

```text
src/tank.yo:9:11: main: requires of take: runs (no proof was found)
```

`runs` 表示编译器没有找到证明，程序执行到那里时会做这个检查。它不是错误，退出码仍是 0。这里的检查确实不成立；
第 6 步有一个成立的例子。

### 第 4 步：说明循环保持什么

`serve` 给几个人各取同样多的水，直到不够为止，并返回他们一共得到多少：

```yo
{ println } :: import("std/fmt");

take :: (
  fn(level : u32, want : u32, requires(want <= level), ensures(r <= level)) -> (r : u32)
)(level - want);

// `people` 个人各取 `want`，直到不够为止，一共得到多少。
serve :: (fn(level : u32, want : u32, people : u32, ensures(r <= level)) -> (r : u32))({
  mut(left) := level;
  mut(given) := u32(0);
  mut(i) := u32(0);
  while(i < people, {
    if(want <= left, {
      left = take(left, want);
      given = (given + want);
    });
    i = (i + u32(1));
  });
  given
});

main :: (fn() -> unit)({
  println(serve(u32(10), u32(3), u32(5)));
});
export(main);
```

```text
src/tank.yo:8:63: serve: ensures: runs (no proof was found; the prover does not know what a loop does)
src/tank.yo:14:14: serve: requires of take: proved
src/tank.yo:15:22: serve: overflow: runs (no proof was found; the prover does not know what a loop does)
src/tank.yo:17:12: serve: overflow: proved
contracts: 7 check(s): 4 proved (set b4c99c40), 3 not proved; every check still runs
```

（`take` 的几行与前面相同。）对 `take` 的调用得到了证明，因为它前面有 `if(want <= left, …)`。`i` 的加法也得到了证明，因为证明器认得计数器。`ensures` 和 `given`
的加法则没有：证明器不会逐轮跟踪循环。你要告诉它每一轮之前什么是成立的，这样的条件叫做**不变式**。这里的不变式是：
给出的水不多于水箱减少的水：

```yo
// `people` 个人各取 `want`，直到不够为止，一共得到多少。
serve :: (fn(level : u32, want : u32, people : u32, ensures(r <= level)) -> (r : u32))({
  mut(left) := level;
  mut(given) := u32(0);
  mut(i) := u32(0);
  while(
    i < people,
    invariant(given <= (level - left)),
    decreases(people - i),
    {
      if(want <= left, {
        left = take(left, want);
        given = (given + want);
      });
      i = (i + u32(1));
    }
  );
  given
});
```

```text
src/tank.yo:8: loop-decreases: cannot run (nothing checks it at run time, and no command proves it in this release)
src/tank.yo:8:63: serve: ensures: proved
src/tank.yo:14:21: serve: invariant: proved
src/tank.yo:14:31: serve: overflow: proved
src/tank.yo:18:16: serve: requires of take: proved
src/tank.yo:19:24: serve: overflow: proved
src/tank.yo:21:14: serve: overflow: proved
contracts: 9 check(s): 8 proved (set 8f41f746), 1 not proved; every check still runs; 1 clause(s) unchecked
```

- `invariant(given <= (level - left))` 在程序第一次到达循环时检查，之后每一轮结束再检查一次。证明器在循环内部和循环之后都使用它：
  `given` 不大于 `level - left`，也就不大于 `level`，而这正是 `ensures`。要找到不变式，就把 `ensures` 对结果的说法，
  换成对循环进行到一半时那些变量的说法。
- `decreases(people - i)` 说明循环为什么会结束：这个数每一轮都变小，又不能小于零。它是写给读者看的：它从不运行，也没有命令证明它，
  所以它那一行是 `cannot run`，汇总把它计为 `unchecked`。可以不写。

### 第 5 步：保持结构体的性质

水箱里的水永远不超过它的容量。子句属于函数或循环，不属于类型，所以把这个性质写成一个方法（这里是 `ok`），并在其他方法的子句中使用它：

```yo
{ println } :: import("std/fmt");

take :: (
  fn(level : u32, want : u32, requires(want <= level), ensures(r <= level)) -> (r : u32)
)(level - want);

Tank :: struct(_level : u32, _size : u32);
impl(
  Tank,
  // 性质：水箱里的水永远不超过它的容量。
  ok : (fn(self : &Self) -> bool)(self._level <= self._size),
  full : (fn(size : u32, ensures(r.ok())) -> (r : Self))(Self(_level : size, _size : size)),
  draw : (
    fn(self : &mut Self, want : u32, requires(self.ok()), requires(want <= self._level), ensures(self.ok())) -> unit
  )({
    self._level = take(self._level, want);
  }),
  // 离装满还差多少。
  room : (fn(self : &Self, requires(self.ok())) -> u32)(self._size - self._level)
);

main :: (fn() -> unit)({
  mut(tank) := Tank.full(u32(10));
  tank.draw(u32(3));
  println(tank.room());
});
export(main);
```

- 创建值的函数保证这个性质（`full`）。
- 修改值的方法要求它，并再次保证它（`draw`）。
- 依赖这个性质的方法要求它（`room`）。
- `_level` 和 `_size` 以 `_` 开头，所以是[私有的](./DATA_TYPES.md#私有成员)：只有这个文件和同一目录下的文件能写入它们、破坏这个性质。

```text
src/tank.yo:12:35: Tank.full: ensures: proved
src/tank.yo:14:51: Tank.draw: requires: runs (it is checked at the function's entry, for every caller)
src/tank.yo:14:73: Tank.draw: requires: runs (it is checked at the function's entry, for every caller)
src/tank.yo:14:102: Tank.draw: ensures: proved
src/tank.yo:16:19: Tank.draw: requires of take: proved
src/tank.yo:19:41: Tank.room: requires: runs (it is checked at the function's entry, for every caller)
src/tank.yo:19:68: Tank.room: overflow: proved
src/tank.yo:24:7: main: requires of draw: proved
src/tank.yo:24:7: main: requires of draw: proved
src/tank.yo:25:15: main: requires of room: proved
contracts: 13 check(s): 9 proved (set b5181c06), 4 not proved; every check still runs
```

对任何水箱和任何 `want`，`draw` 都保持这个性质，`main` 对水箱的使用也符合要求。再看 `room` 中的减法：它得到证明，
是因为有 `requires(self.ok())`。去掉这个子句，那一行就变成：

```text
src/tank.yo:19:47: room: overflow: runs (no proof was found)
```

（没有子句的方法只列出方法名。）减法和之前一样安全，但是在证明器查看的地方，没有写出这个性质。把你知道的事实写下来，往往就能让 `runs` 变成 `proved`。

### 第 6 步：检查没有得到证明时

`share` 把水分给几个人，他们一共得到的不会超过现有的水：

```yo
{ println } :: import("std/fmt");

// 把水平分给 `people` 个人时每人得到多少。
share :: (
  fn(level : u32, people : u32, requires(people > u32(0)), ensures((r * people) <= level)) -> (r : u32)
)(level / people);

main :: (fn() -> unit)({
  println(share(u32(10), u32(3)));
});
export(main);
```

```text
src/tank.yo:5:49: share: requires: runs (it is checked at the function's entry, for every caller)
src/tank.yo:5:71: share: overflow: runs (no proof was found)
src/tank.yo:5:81: share: ensures: runs (no proof was found)
src/tank.yo:6:9: share: division: proved
src/tank.yo:9:11: main: requires of share: proved
contracts: 5 check(s): 2 proved (set 84c42b96), 3 not proved; every check still runs
```

这个 `ensures` 是成立的，但没有得到证明。其中的乘法也没有，它和其他检查一样也是一个检查。出现 `runs` 有三种原因，各有各的做法：

| 这个检查 | 怎么做 |
| --- | --- |
| 对某些输入不成立 | 用这样的输入运行程序或测试。检查会让程序停止，并指出是哪个子句。然后修改代码或子句 |
| 成立，但所依据的事实没有写在任何地方 | 写下来：调用前的 `if`、`requires`、`invariant`，或者给出该值的函数的 `ensures`（第 4、5 步） |
| 成立，但证明器跟不上其中的理由 | 保留它。它在每次调用时运行，万一你错了，它会让程序停止 |

这里是第三种：证明器不跟踪两个变量的乘积。子句保持原样。如果调用方只需要其中一部分，就把那一部分写成单独的子句。
加上 `ensures(r <= level)` 之后，报告多出一行：

```text
src/tank.yo:5:102: share: ensures: proved
```

哪些内容证明器无需帮助，哪些它不跟踪，见[证明了什么](#证明了什么)。

### 第 7 步：知道证明没有说什么

`proved` 只说明一件事：每当程序执行到这个检查，它都成立。它**不**说明：

- **子句表达了你的本意。** 总是返回 0 的 `take` 也满足 `ensures(r <= level)`；
- **函数会返回。** 循环可能永远不结束；带 `runs` 的检查、`panic` 或失败的内存分配，可能让程序在函数返回之前停止；
- **关于其他线程或 C 函数返回值的任何事。** 证明器对它们不作任何假定；
- **`unsafe(...)` 代码和 C 代码遵守了承诺。** 证明依赖[其中五条](#证明了什么)，例如没有人写入已释放的内存；
- **编译器没有错误。** 每个证明都由一个小的[证明内核](#检查-lean-证明yo-kernel-check)检查。但是，把代码变成待证命题的那一步没有东西检查，
  生成的机器码也没有得到证明。

## 证明了什么

看不懂报告中的某一行时，以及在依赖一个证明之前，请读本节。

加上 `--report`，`yo check`、`yo compile` 与 `yo build` 会尝试证明包中函数运行的每个检查：它的
`ensures`、它所做的每次调用的 `requires`、它的循环的 `invariant`、它的 `assert`，以及编译器添加的保护（下标在界内、运算不溢出、
除数不为零、移位量在范围内）。向更窄整数的转换没有检查，也没有对应的行：`u8(n)` 只保留低位。需要时，请在子句中写明范围。

**有没有 `--report`，程序都相同。** 已证明的检查仍然运行。

每个检查占一行，带以下四种状态之一（[入门](#第-3-步看看证明了什么)中有完整的报告）：

| 状态 | 含义 |
| --- | --- |
| `proved` | 编译器找到了一个证明，并且本进程中的[证明内核](#检查-lean-证明yo-kernel-check)针对的正是这个检查接受了它 |
| `runs` | 该检查会运行，且未被证明；括号中的文字说明原因 |
| `nothing to prove` | 无论实参是什么都成立的 `requires`，因此它对该调用没有说明任何东西。映射的 `index` 的 `requires` 就是一例：键不存在是 `index` 内部的 panic，不是检查 |
| `cannot run` | 运行时没有任何东西检查该子句（[运行与计数](#运行与计数)），也没有命令证明它 |

函数自己调用的 `panic` 不是检查，没有对应的行。`unwrap` 和 `expect` 有一行：`requires of unwrap`。编译器不交给证明器的
函数体也没有对应的行：它的检查仍然运行，汇总不计入它们。会挂起的函数体（`io.async`、`gen`、
`coro`）的检查也在其中：函数体自己的局部变量在 `await` 或 `yield` 前后保持原值；`await` 得到的值，对证明器
来说可以是任何值。协程的 `accepts` 列为 `requires`，`yields` 和 `completes` 列为
`ensures`。`logic` 函数和 `lemma`
的函数体同样没有对应的行，因为它们从不运行。泛型函数如果在该命令的文件中没有被任何代码使用，也没有对应的行，
汇总不计入它：把它和一个调用它的文件一起检查。

`proved` 的意思是这个检查永远不会失败，并不是说函数一定会返回：带 `runs` 的行、`panic`、失败的内存分配以及
不结束的循环都可能让它停下。如果某处写 `panic` 是因为那里不可能到达，就在那里写 `assert(false, "why")`：它有
对应的行，当没有任何调用能到达那里时，这一行是 `proved`。

一个证明只针对一个线程中的一次调用。对于其他线程可能写入的值（例如原子变量，或 `Mutex` 所保护的数据），证明器不作
任何假定；对 C 函数的返回值也一样。在这些地方，请把需要的事实写成会运行的检查。

关于“哪些名字指向同一处内存”，证明对 `unsafe(...)` 代码几乎不作任何假定。这样的代码可以把指针保存在私有字段或全局变量中，
可以对同一处内存创建两个 `&mut`，也可以从内存中复制出一个 `&mut` 并在以后通过它写入：在一次可能这样做的调用之后，凡是曾被取过地址的
内存，证明器都不再知道其内容。分配器也是这样的代码：以 `alloc : .Some(a)` 给出的分配器，或根模块的
`global_allocator`，在每次创建和每次释放内存块时都会运行。`thread_local` 的初始化代码（在每个线程第一次使用它时运行）
和 C 头文件中的名字（可能是宏）也是如此。但是，证明依赖每个 `unsafe(...)`（以及它所调用的每个 C 函数和每段 `asm`）都要遵守的五条承诺。违反其中任何一条，
`proved` 的行就可能是错的：

- 它只写仍然有效的内存，并且不超出创建该指针时所指的值或内存块。已离开作用域的局部变量不再有效，已释放的内存块也是如此。`::` 常量永远不会被写入；
- 它创建的值是其类型的合法值：`bool` 是 `true` 或 `false`，枚举是它的某个变体，引用指向一个该类型的值，切片的元素个数与它所说的一致，
  `Box` 或 `Rc` 拥有的是堆上的一个内存块；
- 如果另一个线程同时在读或写某处内存，它不会写那里，除非有原子操作或锁规定了两者的先后；
- 信号处理函数不会写入被它中断的代码所保存的任何内容，除非通过原子操作；
- 在一个得到 `&T` 的函数运行期间，没有人会通过其他途径写入那处内存，`UnsafeCell` 中的内容除外（见[内存安全](MEMORY_SAFETY.md)）。
  这是唯一一条关于名字的承诺。不含 `unsafe(...)` 的代码无法违反它。

`runs` 并不说明代码有问题。对证明的搜索是不完备的，而且一个成立但没有写在任何子句中的事实，对它来说是
未知的：例如模块始终保持在 64 以下的私有字段。把这个事实写成 `requires`，或写成给出该值的函数的
`ensures`，往往就能让检查得到证明。对循环来说，这样的事实是一个会运行的 `invariant`：循环中和循环之后的检查
可以使用它。不变式自己只有一行：只有在进入循环时得到证明，并且在每一轮之后（经由回到循环头的每条路径）也得到证明，
它才是 `proved`；否则该行会指出其中哪一处没有证明。任何结论都不是错误，也不改变退出码。

因此，先写出直接的程序，再在某一行显示 `runs` 的地方添加子句。以下内容证明器无需帮助：

- 各种宽度整数的 `+`、`-` 与比较、宽度之间的转换，以及与常量的乘积（`n * i32(60)`）；
- 除以常量的 `/` 与 `%`：`((t / u32(60)) * u32(60)) + (t % u32(60))` 就是 `t`，有符号的 `x` 的 `x % i32(7)` 在 -6
  与 6 之间。除以变量时，对无符号数它知道 `i % n` 小于 `n`，`a / n` 不大于 `a`；
- 到达某个检查的路上每个 `if`、`cond`、`match` 与 `while` 的条件（包括其中的 `&&` 与 `||`），以及提前的 `return` 所排除的情形；
- 没有被写入的列表的长度、来自 `for(xs.indices(), i => …)` 的下标，以及在小于某个界时每次加 1 的计数器：它不会越过这个界。

循环逐步累积的值，例如总和或目前最好的元素，需要一个 `invariant` 说明每一轮之后它最大是多少：
`invariant(sum <= (u32(i) * u32(255)))`。

证明器通常不跟踪以下内容，每一行会指出它遇到的那些：循环改变而没有 `invariant` 说明的东西、裸指针、通过函数值的调用、
递归的或过长的被调用方、通过引用写入过的内存，以及两个变量的乘积。

在“不可能发生”的地方多写一个返回某个值的分支，确实能让它后面的检查得到证明，但也会把错误变成一个错误的结果。请写出说明它为何不可能发生的子句，
或者写 `panic`。

一次可能通过裸指针写入的调用（例如 `out.push(x)`），可能改变任何引用所指的内容，包括 `&ArrayList(T)`
背后那个列表的长度。每一轮都测试 `i < xs.len()` 的循环会重新得知长度，因此其中的 `out.push(xs(i))` 能得到证明；
把长度保存在局部变量中（`n := xs.len()`）的循环则不能。切片的长度是引用本身的一部分，始终已知，所以在这种情况下请通过
`xs.as_slice()` 读取：

```yo
{ ArrayList } :: import("std/collections/array-list");

copy_into :: (fn(xs : &ArrayList(u8), out : &mut ArrayList(u8)) -> unit)({
  bytes := xs.as_slice();
  n := bytes.len();
  mut(i) := usize(0);
  while(i < n, i = (i + usize(1)), {
    out.push(bytes(i));
  });
});
```

函数自己的 `requires` 总是 `runs`：任何调用方都可能违反它。同一子句在每次调用处是一个单独的检查，名为
`requires of <被调用方>`，在那里它可以被证明。`ensures` 对函数的每个出口各占一行。泛型函数对检查
不同的每个实例各列一次。

- `--explain <function>` 只打印该函数的检查，并列出证明读取了哪些带契约函数的函数体。
- `--format json` 打印一个对象：`summary`（`checks`、`proved`、`nothing_to_prove`、`set`、`unchecked`、
  `not_proving`）与
  `checks`，后者是一个数组，字段为 `at`、`function`、`instance`、`kind`、`callee`、`status`、`why`、`unknown`、
  `through` 与 `obligation`。`obligation` 是向证明器所提问题的哈希；多个哈希以 `+` 连接，未向证明器提问时为 `null`。

两者都是 `yo check` 的标志。`yo compile --report` 与 `yo build --report` 打印与 `yo check --report` 相同的
内容：每个检查一行，再加汇总。`yo build` 为其所有产物打印一份列表和一个汇总，两个产物共享的检查只计一次。

汇总中的 `set` 为已证明检查的集合命名。它是这些检查在包中的位置及其所陈述内容的哈希，所以相同的源码、
编译器与目标在每台机器上给出相同的值。没有结论取决于时间：搜索的每个上限都是步数。

`yo test` 不证明任何东西，并运行每个检查。`yo test --prove-checks` 先证明测试程序的检查，若某个已证明的
检查失败，则该测试失败。这样的失败是编译器的错误，绝不是测试的错误。

## 运行与计数

命令打印 `unchecked` 时，或者需要知道子句究竟在什么时刻检查时，请读本节。

每个命令都对每个子句做类型检查。每个 `requires` 在入口处断言，每个 `ensures` 在每个出口处断言，在每次构建中都是如此。运行时
的 `ensures` 在每个出口检查：函数体的值，以及离开该函数的每个 `return(...)`（嵌套函数或
闭包字面量中的 `return` 离开的是那个字面量，不算其中之一）。`try(...)` 放进函数体的
`return(...)` 视同写在那里。这些就是函数的全部出口（[只有一种退出](#只有一种退出)）。检查
在函数体自己的局部变量被丢弃之后、参数被丢弃之前运行，因此无论局部变量的 `Drop` 写了什么，
子句说的都是调用方看到的状态。协程的 `completes` 按同样的顺序检查。每条
路径都返回的函数体永远到不了结尾，因此没有要检查的值：它的 `return` 是它仅有的出口。返回
引用的函数（`-> (r : &T)`、`-> (r : &mut T)`）以同样方式检查：`r` 是它返回的引用，所以
子句通过它读取值（`r.* > 0`），并且子句可以读取结果所指向的参数。

只涉及编译期值（`generic` 绑定、`comptime` 参数、`::` 常量）的子句没有可在运行时
检查的值：它在编译调用时被判定（E1109）。结果为 `false` 时拒绝该调用，为 `true`
时该实例中不留任何检查。

无法运行的子句从不成为断言：带量词（`forall`、`exists`）、使用 `==>` 或 std/spec 幽灵集合
（`seq_*`、`seq_of`、`ms_*`、`set_*`、`str_bytes`）、使用 `distinct`，或调用 `logic`
函数（包括精化参数的谓词）的子句。从不运行的东西也不会成为断言：`law`、`lemma`、递归
`logic` 函数的终止性、`decreases` 测度，以及 impl 的契约与其 trait
契约之间的对照。无法运行的 `requires` 在其函数的每次调用处计数，而不是在函数处计数：没有任何调用的函数不增加计数。
函数体中的 `assert` 遵循同一规则，读取幽灵名字的 `assert` 也不能运行。
这些都会做类型检查，本次运行会计数它们，并按函数（文件与行）和子句列出前五个，`assert` 则列出其自身位置与原因：

```text
contracts: 3 clause(s) unchecked — nothing checks them at run time, and no command proves them in this release
  fn@src/table.yo:12 ensures#0
  fn@src/table.yo:40 decreases
  law@src/table.yo:58:1 law
```

这份报告每次运行打印一次，在所有其他输出之后，且只在计数不为零时打印。命令计数它视为自身的
模块的子句：

| 命令 | 计数 |
| --- | --- |
| `yo check <file\|dir>` | 它检查的每个文件 |
| `yo compile <entry>` | 它的入口文件 |
| `yo build` | 它所构建的包的每个模块：包根（最近的 `yo.toml` 所在目录）下的每个模块，不含 std、依赖，以及位于自带 `yo.toml` 的嵌套包中的模块；两个产物共享的子句只计一次 |

没有命令视为自身的模块（std、依赖）断言其能运行的子句，不计数任何子句。测试文件
（`*.test.yo`）是被运行的：在 `check`、`compile` 和 `build` 下只计数它的 `law`、`lemma`
与 `logic` 定义。函数体在其模块加载时没有通过类型检查的函数会让本次运行失败（`the body did
not load`），无论是否带契约。

## 自动检查

这些检查不需要你做任何事：无论有没有契约，每个函数中都有它们，报告把它们和你的子句列在一起。

每个函数都会在运行时检查没有任何契约要求的东西：

- 每个整数 `+`、`-`、`*` 以及取负：结果在该类型的范围之内；
- 每个 `/` 和 `%`：除数非零；
- 每个 `<<`/`>>`：移位量在操作数宽度之内；
- 每个索引：它在集合的边界之内。

失败的检查会让程序停止，无论是否有契约：

```yo
// No contract, and still checked: a call with y = 0 stops at the division.
divide_bugged :: (fn(x : i32, y : i32) -> (r : i32))(x / y);
```

`requires` 是说明函数接受哪些输入的方式：向带有 `requires(y != i32(0))` 的 `safe_div`
传入 `y = 0` 的调用方会停在入口断言处，消息中带有该子句，而不是停在除法处。

## 契约

编写 `requires` 和 `ensures` 时请读本节：它说明子句可以使用哪些名字、可以写在哪里，以及调用方可以从中得知什么。

契约是函数签名中的内置调用。返回值由 `-> (name : T)` 中的标签命名——没有特殊的
`result` 标识符。

```yo
abs_i32 :: (fn(x : i32, requires(x >= i32(-2147483647)), ensures(r >= i32(0))) -> (r : i32))(
  if(x < i32(0), i32(0) - x, x)
);

safe_div :: (fn(x : i32, y : i32, requires(y != i32(0)), ensures(r == (x / y))) -> (r : i32))(
  x / y
);
```

`abs_i32` 需要它的 `requires`：在 `x = i32(-2147483648)` 处，`i32(0) - x` 没有非负结果。
没有这个前置条件，在那里的调用会在返回处使 `ensures` 断言失败。

子句中有几个其他代码没有的词：

| 写法 | 含义 |
| --- | --- |
| `old(e)` | 进入函数时 `e` 的值 |
| `P ==> Q` | 只要 `P` 成立，`Q` 就成立 |
| `forall(x : T, P)`、`exists(x : T, P)` | `P` 对该类型的每个 `x` 成立，或至少对一个成立 |
| `logic(...)`、`lemma(...)`、`ghost(...)` | 只供子句和证明使用的函数、证明和语句（[引理](#引理归纳证明)）。它们都不在编译出的程序里，本页称这样的代码为**幽灵**代码 |

带 `old` 的子句会运行，使用其他几个词的子句不会（[运行与计数](#运行与计数)）。

作为规约，契约是**模块化**的（Dafny 模型）：每个函数单独证明，证明时使用它所调用函数的契约。

| 位置 | `requires(P)` | `ensures(E)` |
| --- | --- | --- |
| 函数自己的文件 | 在入口处**假定** | 在每条退出路径上**证明** |
| 任意调用处 | 在调用方的路径条件下**证明** | 调用之后**假定** |

作为规约，调用方只读取签名，从不读取被调用方的函数体。`--report` 可以用得更多：它可以读取被调用函数的函数体，
`--explain` 会列出证明读取了哪些函数。

在上述每个位置，子句的含义都是它在**声明处**的含义。它可以使用函数的参数、结果
标签、函数自己的以及所在 `impl` 的 `generic(...)` 绑定名、`Self`，以及声明它的模块
所绑定的名字。调用方模块或实现该 trait 的模块中同名的常量或函数永远不会被读取；
声明作用域没有绑定的名字是 E0401。

由 `extern(...)` 或 `c_include(...)` 声明的函数没有函数体，因此不携带契约：在那里写
`requires`、`ensures`、`decreases` 或 `assumed()` 是 E0947，因为没有任何东西会检查它。
在 `unsafe(...)` 中调用该声明的 Yo 函数陈述契约，它的 `ensures` 在每次返回时断言。

函数类型同样不是写契约的地方。任何具有该签名的函数都是这个类型的值，因此写在参数、局部变量、
字段或别名的类型上，或写在 `Fn(...)` 上的子句，没有任何东西会检查：这也是 E0947。请在传入的函数上
写该子句，或者在调用该值之处断言它：

```yo
apply :: (fn(f : (fn(d : i32) -> i32), n : i32, ensures(r > n)) -> (r : i32))(f(n));
```

一次调用除结果之外可能改变的东西是它的**框架**，调用的框架就是它的 `&mut` 实参：调用方
拥有或借用的其他每个值都保持调用前的样子，因为一个值只有一个所有者，没有传给被调用方的
值，被调用方就访问不到。有两类位置例外：`Cell`、`RefCell`、`Mutex` 或原子变量所持有的内容，可能在任何能够到达它的
调用中改变，无论是通过 `&`、`Rc` 这样的句柄，还是模块级绑定；模块级 `mut` 变量可能在任何调用中改变。

**编辑器集成。** LSP 在悬停时显示函数的契约——requires/ensures 子句、返回标签，以及仅用于
规约的函数的 `logic` 或 `lemma` 标记。

### 每个子句一个条件

一个函数有多个条件时，或者编译器报告 E0957 或 E0959 时，需要这一节。

一个子句只陈述一件事：`requires(P)`、`ensures(E)`、循环的 `invariant(I)`、`where(T <: Tr)`、
`duck(T)`。请为每个条件各写一个子句，依次排列。它们构成合取，按书写顺序检查，失败的检查会指出
是哪一个失败：

```yo
clamp :: (
  fn(x : i32, lo : i32, hi : i32, requires(lo <= hi), ensures(r >= lo), ensures(r <= hi)) -> (r : i32)
)(cond((x < lo) => lo, (x > hi) => hi, true => x));
```

子句中出现第二项是 E0957。`decreases(M1, M2)` 是一个按字典序比较的测度，因此只写一次。

子句不改变任何东西。`requires`、`ensures`、`invariant` 或 `decreases` 给在它之外绑定的位置赋值，或以
`&mut` 借出它，是 E0959：子句是否运行不能改变程序的行为。子句自己声明的局部变量可以写入，它所调用函数的
局部变量也可以。`assert` 是语句而不是子句，可以写入。

编译器只检查子句本身，不检查子句所调用的函数。会写入模块级 `mut` 变量的函数可以出现在子句中，子句每次
运行时它都会写入：请只调用不改变任何东西的函数。

### `requires` 的消息

只看条件，调用方还不明白哪里出了错，这时就需要一条消息。

`requires` 失败是调用方的错误，因此它可以说明要求是什么。它的第二个参数就是消息，类型为 `&str`，
与 `assert(cond, msg)` 相同：

```yo
{ ArrayList } :: import("std/collections/array-list");

// requires failed: xs.len() > usize(0): the average of nothing (at main.yo:4:56)
average :: (fn(xs : &ArrayList(i32), requires(xs.len() > usize(0), "the average of nothing")) -> i32)({
  mut(sum) := i32(0);
  for(xs, x => {
    sum = (sum + x.*);
  });
  sum / i32(xs.len())
});

// 每个子句都可以带自己的消息，消息可以读取参数。
pick :: (
  fn(lo : usize, hi : usize, why : &str, requires(lo < hi, why), requires(hi <= usize(64), "at most 64")) -> usize
)(lo + ((hi - lo) / usize(2)));
```

报告先显示条件，再显示消息。消息只在检查失败时求值，证明不读取它。它可以借用参数，但不能移走
参数：函数体在检查之后运行，并拥有这些参数。在编译期判定的条件，如果那时消息文本已知，会在
E1109 中显示它。继承 trait 的 `requires` 的实现也继承它的消息。

只有 `requires` 能带消息。`ensures`、`invariant` 或 `decreases` 失败是函数自身的 bug，它的报告就是
子句本身。写在这些子句上的消息，以及写在只有证明才读取的条件（调用 `logic` 函数、含量词，或属于
`lemma`）上的消息，都是 E0956。

### 只有一种退出

函数从多处返回或者可能失败时，需要这一节：它的 `ensures` 对每个结果都要检查，包括失败。

函数只通过它自己的 `return` 离开，`try(...)` 也是一种 `return`：它的失败分支是写在函数体
中的 `return`。没有别的出路，所以调用方收到的正是函数返回的值，在每个出口检查的
`ensures` 覆盖了任何调用方可能收到的每个值。

这就是失败是一个 `Result` 值的原因。`ensures` 像描述其他结果一样描述 `Err`，所以契约可以
说明失败意味着什么，错误的恢复会在把它传出去的 `return` 处使 `ensures` 失败：

```yo
Odd :: enum(Odd);
derive(Odd, Copy, Clone);

half :: (
  fn(
    x : i32,
    requires(x >= i32(0)),
    ensures(match(result, .Ok(q) => (q == (x / i32(2))), .Err(_) => ((x % i32(2)) != i32(0))))
  ) -> (result : Result(i32, Odd))
)(
  cond(
    ((x % i32(2)) != i32(0)) => .Err(.Odd),
    true => .Ok(x / i32(2))
  )
);

// The first failure is passed on by `try`, a `return` in this body,
// so it owes this `ensures` too.
quarter :: (
  fn(
    x : i32,
    requires(x >= i32(0)),
    ensures(match(result, .Ok(q) => (q <= x), .Err(_) => ((x % i32(4)) != i32(0))))
  ) -> (result : Result(i32, Odd))
)({
  a := try(half(x));
  half(a)
});
```

这也是作为参数传入的处理器无法结束其调用方的原因：处理器是一个值，它的操作被调用然后返回
（[CAPABILITIES.md](./CAPABILITIES.md#处理器)）。无法给出答案的操作返回 `Result`，函数用
`try` 通过它自己的 `return` 把它传出去。`panic` 结束进程，不把任何值交给任何人。

### Trait 契约（型变 + 继承）

如果每个实现都必须遵守同样的承诺，就把契约写在 trait 上。通过 trait 调用的代码只知道 trait 的契约，别的一概不知。所以实现可以比 trait 要求得更少、承诺得更多，但不能反过来。这条规则叫做**型变**。

trait 方法可以在签名中携带契约，`impl` 方法也可以为同一方法声明自己的契约。注册 impl
时会对这两者相互检查：

| 义务 | 方向 | 原因 |
| --- | --- | --- |
| `trait.requires ⇒ impl.requires` | 逆变 | 动态分派的调用方只证明 trait 的前置条件，所以 impl 可以放宽它，但不能加强 |
| `impl.ensures ⇒ trait.ensures` | 协变 | trait 的承诺是底线，所以 impl 可以加强它，但不能削弱 |

```yo
ClampBound :: trait(
  get : (
    fn(self : Self, i : i32, requires(i >= i32(0)), ensures(result >= i)) -> (result : i32)
  )
);

// Sound: requires weakened to i >= -1, ensures strengthened to result == i.
get_impl :: (
  fn(self : i32, i : i32, requires(i >= i32(-1)), ensures(result == i)) -> (result : i32)
)(i);

impl(
  i32,
  ClampBound(
    get : get_impl
  )
);
```

写成函数字面量且**没有**声明自己契约的 `impl` 方法会**继承** trait 方法的契约——它们像
声明的契约一样注册到方法值上，并用方法自己的参数名与返回标签拼写（trait 的第 i 个参数就是
方法的第 i 个参数）。方法体像对待声明的契约一样在运行时断言它们，在入口处和每次返回时，
所以通过 trait、`Dyn` 或泛型约束的调用也会检查它们。写成箭头函数（`(self, i) -> i`）的方法以及
trait 的 `?=` 默认实现也以同样方式继承；逐步子句（`yields`、`accepts`、`completes`）也一样，它们在
该方法结尾的 `gen` 或 `coro` 表达式的每一步运行。绑定到该成员的具名函数不会继承：像上面的 `get_impl`
那样，它自己声明契约，型变义务把它与 trait 的契约对照。绑定一个没有声明契约的具名函数
是错误（E0633），因为没有任何东西会检查该成员的契约。
写了子句的方法不继承任何子句。如果它写了 `requires`，却漏掉 trait 所承诺的 `ensures` 或
逐步子句，同样是 E0633：把承诺也写上，或者什么都不写，继承整个契约。
impl 的谓词必须使用 trait 的参数与标签拼写；不一致就是未绑定的名字。运行时没有任何东西
比较这两个契约，所以型变义务计为 `unchecked`；加强前置条件的 impl 在上例的对应
版本中，会破坏传入 `i = 0` 的动态分派调用方。

### 观察者：关于处理器状态的契约

如果 trait 的契约要谈论值内部保存的东西，例如每次 `tick` 都加一的计数，就需要观察者。

如果 trait 的契约谈论 `self` 背后的状态，它就通过**观察者**指代该状态：一个接收者为
`self : &Self`、没有 `&mut` 参数、有结果、没有 `requires` 或 `ensures` 的成员，且同一
trait 的某个成员的子句读取它。以该 trait 为约束的函数的子句可以读取观察者，但不会因此
产生一个观察者。

```yo
Counter :: trait(
  count : (fn(self : &Self) -> i64),
  tick : (fn(self : &mut Self, requires(self.count() < i64(1000)), ensures(self.count() == (old(self.count()) + i64(1)))) -> unit)
);

impl(
  i64,
  Counter(
    count : (fn(self : &Self) -> i64)(self.*),
    tick : (fn(self : &mut Self) -> unit)({
      self.* = (self.* + i64(1));
    })
  )
);

twice :: (fn(c : &mut i64, requires(c.count() < i64(10)), ensures(c.count() == (old(c.count()) + i64(2)))) -> unit)({
  c.tick();
  c.tick();
});
```

- **在具体接收者上，观察者的含义就是它在该类型 `impl` 中的函数体**：`i64` 上的 `count`
  是 `self.*`，所以加二的 `tick` 会使它继承的 `ensures` 失败，而 `twice` 的 `ensures`
  由 `tick` 的契约得出：`old(...)` 读取第一次调用之前的接收者。
- **观察者的每个实现都具有 `logic` 函数的形式**：一个在每条路径上都有值的表达式，没有
  循环、赋值、`return`、`panic` 和 `unsafe(...)`，不读取模块级 `mut` 绑定，只调用规约
  可以调用的东西：运算符、字段读取、`logic` 函数、列表读取 `len`、`is_empty` 与 `get`、
  观察者，以及函数体（传递地）通过同样检查的无契约函数（E0637）。正是这一点让观察者成为
  其接收者的函数。trait 中没有任何子句读取的 `&Self` 成员不是观察者，它的实现不受限制。
- **观察者会运行**：读取观察者的子句像其他子句一样在运行时断言，无论调用是直接的还是
  经由泛型约束。
- **经由类型变量或 trait 对象时，观察者是接收者的函数**，除此之外对它一无所知：相等的
  接收者项给出相等的值。执行这些操作的泛型函数，其契约仅由各成员的契约得出，对每个实现都成立：

  ```yo
  twice :: (
    fn(generic(C : Type), c : &mut C, where(C <: Counter), requires(c.count() < i64(10)), ensures(c.count() == (old(c.count()) + i64(2)))) ->
      unit
  )({
    c.tick();
    c.tick();
  });
  ```

  如果泛型函数声称得更多（两次调用 `+ 3`），它的 `ensures` 就会失败。trait 中没有任何子句读取的
  无契约成员不是观察者。

### 泛型函数

带契约的函数有 `generic(...)` 参数，或者接受 trait 对象时，需要这一节。

**泛型**函数的契约同样遵循 Dafny 模块化模型：函数体为所有 `T` 一次性负责它们；每个调用处
在自己的具体类型下须满足 `requires`，并可以依赖 `ensures`。每个特化在它自己的类型下断言子句。一个
实例的 `Eq` 既不必自反（如 `f64`），也不必只是其操作数的函数（如经由共享单元），所以对
`T` 使用 `==` 的子句表达的就是该实例所表达的。

```yo
pick :: (
  fn(generic(T : Type), flag : bool, a : T, b : T, where(T <: Eq(T)), ensures((result == a) || (result == b))) -> (result : T)
)(if(flag, a, b));

// pick's ensures compares two values of T and is asserted at i32 here; the
// caller's ensures follows from it.
caller :: (fn(ensures((r == i32(1)) || (r == i32(2)))) -> (r : i32))(
  pick(true, i32(1), i32(2))
);
```

违反泛型 `requires` 的调用方（向 `requires(flag)` 的被调用方传入 `flag = false`）会使
被调用方的入口断言失败。

在泛型函数体内，约束提供的方法是 trait 的成员，对每次实例化都相同，调用它须满足该成员
的 `requires`，并可以依赖它的 `ensures`。不读取任何实现；每个 `impl` 为它自己的函数体负责。
对 trait 对象（`&Dyn(Tr)`、`&mut Dyn(Tr)`）的调用，其值是不透明的，是同样的调用：

```yo
Clock :: trait(
  now : (fn(self : &Self, floor : i64, ensures(t >= floor)) -> (t : i64))
);

deadline :: (
  fn(generic(C : Type), clock : &C, floor : i64, where(C <: Clock), requires(floor >= i64(0)), ensures(d >= i64(0))) -> (d : i64)
)(clock.now(floor));

deadline_dyn :: (fn(clock : &Dyn(Clock), floor : i64, requires(floor >= i64(0)), ensures(d >= i64(0))) -> (d : i64))(
  clock.now(floor)
);
```

声称多于成员 `ensures` 所给的，或在其 `requires` 之外调用它的函数体，无论实现如何都是错的。

泛型函数的子句在函数自己的类型下求值。无法在那里求值的子句（它读取了类型变量的任何约束
都不提供的成员）是错误。

### 规约中的纯函数

想在子句中调用自己的函数，例如用 `sq(x)` 代替较长的公式时，需要这一节。

没有契约、不改变任何实参、也不调用任何带契约函数的函数是透明的：规约可以调用它，调用的
含义就是它的函数体。所以在 `sq :: (fn(x : i32) -> i32)(x * x)` 下，`ensures(r == sq(x))`
对 `r = x * x` 成立，无需把 `sq` 重写为 `logic` 函数，并且该子句会运行。递归函数只有带
`decreases(...)` 时才是透明的，这样它的定义才会终止。

## 循环与递归

重复执行的代码需要本节的子句。证明器不会逐轮跟踪循环，也不会逐次跟踪递归函数的调用，所以要用子句说明每一轮或每一次保持了什么。

### 循环不变式

如果循环中或循环之后的某个检查取决于各轮做了什么，就需要不变式。[入门的第 4 步](#第-4-步说明循环保持什么)给出了一个例子，这里是规则。

`while` 循环用不变式陈述它始终保持成立的东西。循环的子句是循环头中的参数，位于条件与循环体
之间：每个条件一个 `invariant(P)`，其后可以跟一个带单个测度的 `decreases(M)`：

```yo
sum_to :: (
  fn(
    n : i32,
    requires(n >= i32(0)),
    requires(n <= i32(1000)),
    ensures(r == ((n * (n + i32(1))) / i32(2)))
  ) -> (r : i32)
)({
  mut(i) := i32(0);
  mut(acc) := i32(0);
  while(
    i < n,
    invariant(i >= i32(0)),
    invariant(i <= n),
    invariant(acc == ((i * (i + i32(1))) / i32(2))),
    decreases(n - i),
    {
      i = (i + i32(1));
      acc = (acc + i);
    }
  );
  acc
});
```

循环头只有一种形状，`while(cond, [step,] [invariant(P),]... [decreases(M),] body)`：每个
条件一个 `invariant`，然后至多一个 `decreases`，循环体是最后一个参数。子句不是语句：
循环体内的 `invariant(...)` 或循环的 `decreases(...)` 是编译错误，错误会给出循环头形式。
带步进的 `while` 把子句放在步进之后。`yo fmt` 让写在一行上的循环头保持在一行，把跨行的
循环头写成每行一个参数。

不变式在进入时以及每一轮之后成立。循环之后，对循环体赋值的变量（这里是 `i` 和 `acc`）
所知的只有 `invariant && !(i < n)`。循环从不赋值的变量（如 `n`）保留其事实。所以不变式
必须陈述后置条件需要的关于循环变量的一切：`i <= n` 正是把 `!(i < n)` 变成 `i == n` 的
那一条。

`decreases(n - i)` 陈述循环会结束：测度非负，并且每一轮都下降。`n <= i32(1000)` 这一
界限是论断的一部分：没有它，`acc` 可能溢出。测度不会运行：它做类型检查并计为 `unchecked`
（[运行与计数](#运行与计数)）。

能够运行的不变式在循环头处检查，每次到达那里都检查：进入时、测试条件之前，以及每一轮之后。
失败会结束进程，并显示不成立的子句：

```text
invariant failed: i <= n (at sum.yo:14:17)
```

| 一轮去往何处 | 检查什么 |
| --- | --- |
| 运行到末尾 | 先运行步进，再检查不变式，然后测试条件 |
| `continue` | 相同：先步进，再检查 |
| 通过 `break`、`return` 或离开函数的 `try` 离开 | 不检查：中途离开的循环不要求不变式成立 |

一轮都不执行的循环在进入时检查一次；因条件为假而结束的循环，在那次测试之前刚刚检查过。检查在
原处读取循环的变量，不移动任何东西，也不保留任何借用。不变式中的 `old(e)` 是包含该循环的函数
（闭包，或者生成器、协程的函数体）开始时 `e` 的值。在 `io.async`、`gen` 或 `coro` 的函数体中也是
如此：循环到达循环头时就运行检查，无论那发生在哪一步或哪一次恢复中。`while(comptime(c), …)` 在它
展开成的各轮的相同位置检查。

### 可验证的 `for` 循环：`produced`

如果 `for` 的不变式要谈论循环到目前为止取过的元素，就需要 `produced`。

对 `ArrayList` 变量的 `for` 读起来就像对一个幽灵索引的 `while`。它的 `invariant(...)`
子句写在循环头中，位于源与绑定之间，其中的 `produced(xs)` 表示到目前为止已消费的元素：
在该索引处截断的 `xs`，与 Creusot 相同。复制循环不需要自己的索引：

```yo
{ ArrayList } :: import("std/collections/array-list");

copy :: (fn(xs : &ArrayList(i32), ensures(seq_of(r) == seq_of(xs.*))) -> (r : ArrayList(i32)))({
  mut(out) := ArrayList(i32).new();
  for(xs, invariant(out == produced(xs.*)), x => {
    out.push(x.*);
  });
  out
});
```

std 的 `push` 陈述它追加的元素并保留旧元素（[列表上的序列](#列表上的序列seq_of)），这正是不变式所需要的。

`produced(xs).len() <= xs.len()` 是一个隐式不变式。`break` 以中断处的状态退出。`continue`
仍然消费该元素，所以不变式在多产出一个元素后成立。不变式是可选的（需要关于循环构建内容
的事实的 `ensures` 仍然需要陈述它的不变式）。`invariant(...)` 是 `for` 唯一接受的子句，可按需要写多个：
它不需要测度，循环头中的 `decreases(...)` 是编译错误。子句在绑定名可见的作用域中做类型检查，
所以它可以使用 `x =>` 绑定的名字；其中一个名字如果同时被绑定和外层作用域绑定，就是
E0949，修复方法是重命名其中之一。能够运行的不变式在取每个元素之前检查，包括最后没有剩余
元素的那一次。使用绑定名所绑定名字的不变式在每一轮开始时检查，针对该轮的元素；循环结束处没有
元素，所以那里不检查它。请借出你拥有的列表，写成 `for(&xs, x => …)`，元素读作 `x.*`：这时 `for(xs, …)` 会把列表移入循环，
所以在它的子句中写 `produced(xs)` 是 E0901。

### 字典序测度

如果递归调用使一个数变小，同时使另一个数变大，就需要由几部分组成的测度。

`decreases(M1, M2, ...)` 是字典序测度（ATS 的 `.<m, n>.`）：每次递归调用必须降低 `M1`，
或保持 `M1` 并降低 `M2`，依此类推。每个分量在进入时都必须是非负整数。它能表达单一测度
无法表达的递归，例如降低 `i` 同时重置 `j` 的调用：

```yo
walk :: (fn(i : u32, j : u32, decreases(i, j)) -> u32)(
  cond(
    ((i == u32(0)) && (j == u32(0))) => u32(0),
    (j == u32(0)) => walk(i - u32(1), u32(100)),
    true => walk(i, j - u32(1))
  )
);
```

`while` 循环的 `decreases(M)` 只接受一个测度。

### 互递归

两个或更多函数互相调用，而你要说明它们会结束时，需要这一节。

当每个成员都带有 `decreases(M)`，并且**这组互递归函数之间**的每次调用在实参处的被调用方测度都
严格低于调用方当前的测度时，互递归函数会终止——一个共享的良基域（当每个成员的测度分量
相同时，也包括字典序测度）。没有下降的边（原样传递 `n`）会破坏这一论断：

```yo
is_even :: (fn(n : i32, requires(n >= i32(0)), decreases(n)) -> (r : bool))(
  if(n == i32(0), true, is_odd(n - i32(1)))
);
is_odd :: (fn(n : i32, requires(n >= i32(0)), decreases(n)) -> (r : bool))(
  if(n == i32(0), false, is_even(n - i32(1)))
);
```

## 只有证明才读取的规约

多数程序用不到本节。它用于任何一次运行都无法检查的论断，例如关于列表中每个元素的论断，以及帮助证明它们的代码。这些写法做类型检查，
但不运行，命令把它们计为 `unchecked`。`--report` 只证明会运行的检查。引理、法则以及无法运行的子句，只在编译器自己的 CI 中得到证明，
范围是 std 与语言的测试。因此在你的程序中，它们是编译器会读取但不会确认的陈述。

各节说到证明必须做到什么时，说的是子句的含义。

### 引理：归纳证明

如果关于递归函数的论断对任意大小都成立，而理由是对这个大小作归纳，就需要引理。

递归 `logic` 函数的某个需要归纳的性质，例如“在 `[0, n)` 上一致的两个列表在那里有相同的
成员”，要作为**引理** `lemma(...)` 陈述一次：一个返回 `unit` 并带有 `ensures` 的函数
（ATS 的 `prfun`、Dafny 的 `lemma`）。

```yo
member :: logic(
  (fn(xs : &ArrayList(i32), n : usize, v : i32, decreases(n)) -> bool)(
    cond(
      (n == usize(0)) => false,
      true => (member(xs, n - usize(1), v) || (xs(n - usize(1)) == v))
    )
  )
);

member_frame :: lemma(
  (
    fn(
      a : &ArrayList(i32),
      b : &ArrayList(i32),
      n : usize,
      v : i32,
      requires(n <= a.len()),
      requires(n <= b.len()),
      requires(forall(i : usize, (i < n) ==> (a(i) == b(i)))),
      ensures(member(a, n, v) == member(b, n, v)),
      decreases(n)
    ) -> unit
  )(
    cond(
      (n == usize(0)) => (),
      true => member_frame(a, b, n - usize(1), v)
    )
  )
);
```

函数体是按 `decreases` 进行的归纳证明：递归调用就是归纳假设。

使用引理时，把它作为幽灵语句调用，`ghost(member_frame(xs, out, xs.len(), v));`：它在这些
实参处的 `ensures` 从此成立。

引理是一个证明步骤。可执行代码只能以这种语句调用它。引理体和法则的证明块（[法则](#法则law写在代码之外的论断)）本身
已经是证明，所以它们直接调用引理，就像上面的递归调用那样。规约不能调用引理：在需要该事实
之前，在证明中引用它（[被擦除的代码可以调用什么](#被擦除的代码可以调用什么)）。

用于规约的函数是**逻辑函数** `logic(...)`，它是全函数。它的函数体就是它的含义：一个在
每条路径上都有值的表达式，使用处内联它，递归时则通过定义公理读取它。它有值（论断要写成引理），
并且不接受 `requires`（用 `cond(...)` 保护函数体，就像 `member` 在 `n == 0` 处那样）、
`ensures`（把性质写成引理）或 `assumed()`；这些以及函数体中的循环、赋值、`panic`、
`assert` 或 `return` 都是 `E0930`。其中的索引或除法是逻辑上的运算，处处有定义，所以它没有
任何证明义务：当 `n > xs.len()` 时，`member` 读取的是未指定的元素。不递归的逻辑函数不作
任何论断，只是一个定义；递归的逻辑函数则必须证明自己会终止，依据是其函数体自己的守卫。

引理体是证明，证明在每条路径上都正常结束：`panic` 和提前 `return` 都是 `E0930`（不可能
的情况写作 `assert(false)`）。其中的 `while` 需要一个 `decreases(...)`；缺少时编译器不会报告。引理必须有所论断，所以它有 `ensures`。公理是标记了 `assumed()` 的引理，其函数体是 `()`。

引理返回 `unit`，或者返回它找到的东西：一个带标签的幽灵值，由其 `ensures` 命名。使用处
绑定该值，`ghost(k := half_witness(x));`，证明引理的 `requires` 并得知其关于 `k` 的
`ensures`：

```yo
half_witness :: lemma(
  (fn(x : u32, requires((x % u32(2)) == u32(0)), ensures((k + k) == x)) -> (k : u32))(x / u32(2))
);
```

引理从不运行，递归 `logic` 函数的终止性也不运行，所以它们都计为 `unchecked`
（[运行与计数](#运行与计数)）。

### 列表上的序列：`seq_of`

如果契约谈论的是列表的全部内容，而不只是长度，就需要 `seq_of`。

`seq_of(xs)` 把 `ArrayList(T)` 的元素作为幽灵 Seq。`seq_append`、`seq_len` 与 `seq_nth`
作用于它，所以 ATS 的 `append` 性质只需一行：

```yo
append :: (
  fn(
    a : &ArrayList(i32),
    b : &ArrayList(i32),
    requires((a.len() + b.len()) >= a.len()),
    ensures(seq_of(r) == seq_append(seq_of(a.*), seq_of(b.*)))
  ) -> (r : ArrayList(i32))
)({
  mut(out) := a.clone();
  for(b.iter(), x => {
    out.push(x.*);
  });
  out
});
```

两个列表之间、或两个基于列表的 Seq 之间的相等是外延的：长度相等，并且长度以下的每个元素
相等。

`ArrayList.push` 的契约陈述新元素并保留旧元素。这个子句带有量词，所以它从不作为断言运行。
复制循环的 `forall(k, (k < i) ==> (out(k) == xs(k)))` 不变式所依赖的正是这一事实。

### 两个列表：`distinct`

函数接受两个列表并写入其中一个时，需要 `distinct`。

为两个同类型的列表参数（`&mut ArrayList(T)` 与 `&ArrayList(T)` 或另一个 `&mut` 并列）
陈述 `distinct` 的 `requires` 表示它们是两个列表，所以对其中一个的写入不影响另一个。
`distinct` 接受列表本身，所以引用参数要带星号书写：

```yo
{ ArrayList } :: import("std/collections/array-list");

append_all :: (
  fn(
    src : &ArrayList(i32),
    dst : &mut ArrayList(i32),
    requires(distinct(src.*, dst.*)),
    requires((dst.len() + src.len()) >= dst.len()),
    ensures(dst.len() == (old(dst.len()) + src.len()))
  ) -> unit
)({
  mut(j) := usize(0);
  while(j < src.len(), invariant(j <= src.len()), invariant(dst.len() == (old(dst.len()) + j)), {
    dst.push(src(j));
    j = (j + usize(1));
  });
});
```

把同一个列表同时作为两者传入是编译错误（`append_all(&xs, &mut xs)` 是 E0910）。请把
`distinct` 写在 `requires` 中，在那里它向函数体说明实参的情况。它从不运行：该子句计为 `unchecked`。

### 精化类型 —— `refine(T, p)`

许多函数对参数有同样的要求，而 `NonZero(i32)` 这样的名字比在每个函数上写 `requires` 更清楚时，就需要精化类型。`requires` 在运行时检查，精化则不检查。

`refine(T, p)` 标注“满足谓词 `p` 的 `T`”。该标注求值为 `T`——被擦除，零运行时开销；
值的绑定、分派与降级与普通类型完全相同——而精化附着在函数签名上。谓词是一个单参数的
`logic` 函数，所以它从不运行：函数可以依赖每个精化参数的精化，每个调用处须保证它传入的实参
满足它，运行时没有任何东西检查两者。写有精化类型的地方也接受普通的 `T`，包括违反谓词的字面量。每个精化参数计为
`unchecked`：

```yo
non_zero :: logic((fn(x : i32) -> bool)(x != i32(0)));

// The refinement states what a `requires(denom != i32(0))` would, but it
// erases: the division's own run-time check stays.
safe_div :: (fn(num : i32, denom : refine(i32, non_zero)) -> (r : i32))(num / denom);

// The caller owes the refinement (x != 0); its own requires gives it.
caller :: (fn(x : i32, requires(x != i32(0))) -> (r : i32))(safe_div(i32(7), x));
```

不带谓词的 `refine(T)` 是不携带义务的裸别名。精化可以内联写在参数标注中，也可以通过**具名**
别名书写——`NonZeroI32 :: refine(i32, non_zero)`，然后 `d : NonZeroI32`（别名绑定的就是
精化类型本身）。

**std 提供了现成的精化。** `std/spec/refine` 有 `NonZero(T)` 与 `Bounded(T, lo, hi)`；
`std/spec/numeric` 有 `Positive(T)`、`Negative(T)`、`NonNegative(T)`、`NonPositive(T)`、`Even(T)` 与
`Odd(T)`。`Odd` 的谓词是 `(x % 2) == 1`，任何负数都不满足它。它们通过在别名体**内部**拼写谓词幽灵来附加具体谓词——别名的编译期参数在创建幽灵时
可见，所以每次求值 `NonZero(i32)` 都会创建一个完全具体的谓词。每个类型族及其门函数声明其
谓词需要的约束：`NonZero`、`Positive`、`Negative`、`NonNegative`、`NonPositive`、`Even`
与 `Odd` 接受 `where(T <: Integer)`，`Bounded` 接受 `where(T <: (Comptime, Ord(T)))`，
所以 `Positive(bool)` 或 `Positive(f64)` 在使用处是 E0602：

```yo
NonZero :: (fn(comptime(T) : Type, where(T <: Integer)) -> comptime(Type))(refine(T, logic((fn(x : &T) -> bool)(x.* != T.from_int_literal(0)))));
```

精化不属于建立在它之上的类型：`ArrayList(NonZeroI32)` 就是 `ArrayList(i32)`，
`*NonZeroI32` 就是 `*i32`。这样的容器里存放的值既不检查也不计数；请用 `requires`
或 `ensures` 写明。函数类型保留其参数和结果的精化。

组合——`refine(refine(T, p), q)`——作为链中每个谓词的合取（类型本身保持嵌套区分）。值由
运行时的门函数构造：`check_non_zero(&x)` 与 `check_bounded(&x, lo, hi)` 返回精化类型的
`Option`，`std/spec/numeric` 的每个类型族也有自己的门函数，例如 `check_positive(&x)`。受信转换不做任何检查：
`unsafe(unchecked_non_zero(&x, addr_of(x)))`，`unchecked_bounded` 与 `unchecked(p, …)` 的用法相同。这个指针
不会被读取，它的作用是让只有 unsafe 代码才能调用该转换。返回编译期值的函数要求所有参数都是编译期的，所以
通用包装把它的谓词参数写成 `comptime(p)`；编译期谓词永远不能在运行时被*调用*，这就是类型族
的门函数内联拼写谓词、而不是把幽灵作为运行时值接收的原因。



### 法则（law）：写在代码之外的论断

如果要由函数作者以外的人来陈述函数做什么，就需要法则。

契约位于它所约束的函数中，这意味着代码的作者也拥有它的规约。**法则**是另一半：一个*关于*
代码的论断，写在实现不会触碰的文件里。

```yo
{ abs_value } :: import("./math.yo");

// LAW: doubling an absolute value over the contracted domain stays non-negative.
abs_doubles_nonneg :: law(
  fn(
    x : i64,
    requires((x > i64(-1000)) && (x < i64(1000))),
    ensures((abs_value(x) + abs_value(x)) >= i64(0))
  ) -> unit
);
```

参数是一个带有契约子句、没有函数体的函数**类型**。它的 `ensures` 谓词是义务；它的
`requires` 在入口处被假定，并在每个调用处用来满足被调用方自己的 `requires`。法则求值为
`unit`，所以 `name :: law(...)` 绑定 unit，代码生成不产生任何东西。

被调用方可以位于另一个文件中，如本例。法则从不运行，所以每个读取它的命令都把它计为
`unchecked`。

**法则由被调用方的契约证明，从不由其函数体证明。** 这正是关键，也是约束：如果 `abs_value`
只承诺 `ensures(r >= 0)`，上面的法则就无法得证，因为两个只知道非负的值相加可能溢出。被调用方
`ensures` 中的上界才使该论断可证。以这种方式失败的法则通常是在告诉你：契约比你以为的
更弱。

以下规则每条都是编译错误，而不是静默通过：

| 被拒绝的写法 | 原因 |
| --- | --- |
| 非 `unit` 的返回 | 法则没有值；它的论断属于 `ensures(...)` |
| 没有 `ensures(...)` | 什么都不主张的法则会报告没有意义的通过 |
| `assumed()` | 它会让论断未经证明就通过 |
| `decreases(...)` | 法则没有要度量的递归 |
| 用具名别名代替写出的 `fn(...)` 类型 | 它的子句无法被扫描，隐藏的 `assumed()` 会被忽略 |

法则的子句是唯一可以调用带契约函数的规约（[被擦除的代码可以调用什么](#被擦除的代码可以调用什么)）。规约不能调用引理，
所以需要引理的法则接受一个**证明块**，即作用于法则参数的可选第二个实参：

```yo
same_members :: law(fn(
  a : &ArrayList(i32),
  b : &ArrayList(i32),
  v : i32,
  requires(a.len() == b.len()),
  requires(forall(i : usize, (i < a.len()) ==> (a(i) == b(i)))),
  ensures(member(a, a.len(), v) == member(b, b.len(), v))
) -> unit, {
  member_frame(a, b, a.len(), v);
});
```

该块是一个证明：引理被直接调用，它的 `requires` 在法则的 `requires` 下得证，它的
`ensures` 在证明法则的 `ensures` 之前被假定。

### 被擦除的代码可以调用什么

编译器报告 E0928 或 E0929 时，请查这里的表：子句或证明可以调用的函数，与其他代码可以调用的函数并不相同。

证明从不运行，无法运行的规约也不运行。代码生成会擦除它们。所以它们有自己的调用规则，
求值器在每个模块中检查这些规则。在运行时断言的 `requires` 或 `ensures` 是第二个表的第三列：

| 上下文 | 位置 |
| --- | --- |
| 规约 | `requires`、`ensures`、`invariant` 或 `decreases` 子句；`logic` 函数体；`ghost(name := e)` 的右侧；法则的子句 |
| 证明 | 引理体；`ghost(...)` 语句；法则的证明块 |

| 被调用方 | 从可执行代码 | 从会运行的子句 | 从其他规约 | 从证明 |
| --- | --- | --- | --- | --- |
| `logic` 函数 | 否 | 该子句无法运行 | 是 | 是 |
| 引理 | 只能作为 `ghost(lemma(args));` | 否 | 否 | 是 |
| 带契约的函数 | 是 | 是，它自己的契约除外 | 否，法则的子句除外 | 否 |
| 无契约的函数 | 是 | 是 | 是：调用的含义是它的函数体 | 是 |

带契约的函数只对会返回的运行是正确的：从不返回的函数满足每个 `ensures`。运行并到达这种
调用的代码永远不会越过它。假定了该 `ensures` 的被擦除代码会从一个没有任何运行确立的事实
继续，所以它只调用 `logic` 函数或无契约的函数。法则的子句是例外：它们陈述关于
契约的论断，而没有任何东西能引用法则。每次违反都是 `E0928`。

在运行时断言的子句会真正进行调用，所以它可以调用带契约的函数，后者自己的子句也随之被检查：

```yo
is_prime :: (fn(n : i32, ensures(!r || (n >= i32(2)))) -> (r : bool))({
  mut(d) := i32(2);
  while((d * d) <= n, d = (d + i32(1)), {
    if((n % d) == i32(0), {
      return(false);
    });
  });
  n >= i32(2)
});
next_prime :: (fn(n : i32, ensures(is_prime(r) && (r > n))) -> (r : i32))({
  mut(k) := (n + i32(1));
  while(!is_prime(k), {
    k = (k + i32(1));
  });
  k
});
```

契约不能调用它自己的函数，无论直接调用，还是通过它所调用函数的契约：检查它会再次检查它，没有
尽头。这同样是 `E0928`。

`ghost(...)` 接受幽灵绑定 `ghost(name := e)` 或证明步骤 `ghost(lemma(args))`。其他任何
东西都是 `E0929`：该语句会被擦除，所以像 `ghost(xs.push(v))` 这样的步骤会陈述一个程序
从未有过的长度。幽灵绑定命名一个值并且从不被赋值：`ghost(g = e)` 和
`ghost(mut(g) := e)` 都是 `E0929`，新值取新名字。跨循环变化的值由关于循环变量的
`invariant` 或它们的 `logic` 函数陈述。在规约或证明内部，代码本身已经是幽灵代码，在那里
写 `ghost(...)` 也是 `E0929`。

`forall` 与 `exists` 先写一个或多个绑定 `name : Type`，再写条件。`forall` 是保留名字；
`exists` 是普通名字（`std/fs/file` 导出了函数 `exists`）：在子句和 `assert` 中，第一个实参是绑定时，
`exists(...)` 是量词，否则就是对程序自己的 `exists` 的调用。

`assert` 可以读取幽灵名字、使用量词或调用 `logic` 函数。这时它整体都是规约，任何部分都不会运行，
即使其条件中有一部分本可以运行；本次运行把它计为 `unchecked`，并指出该 `assert` 与原因。
要保留能运行的部分，请写成两个 `assert`：

```yo
{ assert } :: import("std/assert");

bump :: (fn(x : i32) -> i32)({
  ghost(before := x);
  y := (x + i32(1));
  assert(y == (before + i32(1)));
  assert(y > i32(0));
  y
});
```

```text
contracts: 1 clause(s) unchecked — nothing checks them at run time, and no command proves them in this release
  fn@src/bump.yo:3 assert@6:3: `before` is a ghost name
```

### std 的受信契约：`assumed()`

想知道 std 的哪些契约只是被相信而没有得到证明时，请读这一节。

std 的 `ArrayList` 核心操作（`new`、`with_capacity`、`push`、`insert`、`remove`、
`swap_remove`、`swap`、`drain`、`assume_init`）带有标记为 `assumed()` 的契约：
`assumed()` 契约是受信的，没有证明会遍历它的函数体。在子句能运行的地方，它的子句作为
断言运行，所以错误的子句会让 std 测试套件中止，而不会蒙混过关。

## 生成器与协程

函数返回生成器或协程时，需要这些子句：`ensures` 在函数返回时检查，而值是之后才产生的。

### 生成器的项：`yields`

要对生成器给出的每一项作出承诺，就需要 `yields`。

`ensures` 中的 `yields(g, v => P)` 陈述函数带标签结果 `g` 返回的每个项都满足 `P`。`v`
表示一个项；`P` 读取它以及生成器按原样捕获的参数，其他一切通过 `old(...)` 读取，`old`
在函数被调用时取一次：

```yo
below :: (
  fn(limit : &mut i32, ensures(yields(g, v => ((v >= i32(0)) && (v < old(limit.*)))))) -> (g : Impl(Iterator(Item :: i32)))
)(
  gen({ limit }() => {
    mut(i) := i32(0);
    while(i < limit.*, {
      yield(i);
      i = (i + i32(1));
    });
  })
);
```

该子句是每个 `yield` 处的断言，也是 `try` 产出的 `.Err` 项处的断言。断言在产出该项之前
运行，所以针对非 `Copy` 项的子句要通过借用读取它：
`yields(g, r => match(&r, .Ok(d) => (d.* <= i32(9)), .Err(_) => true))`。子句在函数体
结尾处的那个生成器中检查，在它之前的任何语句之后。没有任何东西会检查的子句是 E0948：位于
更大表达式内部的子句（`ensures(A && yields(...))`；应写作 `ensures(A), ensures(yields(...))`）、
无法运行的子句（`forall`、`exists` 或 `logic` 调用；在 `check`、`compile` 或 `build`
视为自身的模块中，它被接受并改为计为 `unchecked`），以及位于在 `gen` 表达式之前就返回、
或把该表达式交给 `return` 的函数体上的子句：函数体应以 `gen` 表达式本身结尾。不带 `old(...)` 读取 `&mut` 参数的子句，或读取生成器没有按原样捕获的参数
的子句，也是如此：`{ n }`、`{ &n }` 和 `{ n : n }` 捕获参数 `n`，而名为 `n` 却持有另一个
值的捕获（`{ n : m }`）不是该子句所说的那个参数。

### 协程的步骤：`accepts`、`yields`、`completes`

协程的调用方与函数体在每一步都对彼此负有责任时，需要这三个子句。

返回 `coro` 的函数用其带标签结果的 `ensures` 中的三个子句陈述每一步做什么：
`accepts(c, a => P)`（每次恢复的实参）、`yields(c, (a, v) => P)`（每次恢复产出的值）和
`completes(c, (a, r) => P)`（函数体最终的结果），`a` 是该步骤所属那次恢复的实参
（[GENERATORS.md](./GENERATORS.md#逐步契约acceptsyieldscompletes)）。

```yo
exchange :: (
  fn(
    ensures(accepts(c, a => ((a >= i64(0)) && (a < i64(1000))))),
    ensures(yields(c, (a, v) => (v == (a * i64(2))))),
    ensures(completes(c, (a, r) => (r >= a)))
  ) -> (c : Impl(Coroutine(i64)(Yield :: i64, Return :: i64)))
)(
  coro((first : i64) => {
    second := yield(first * i64(2));
    first + second
  })
);
```

- 每个子句都是其步骤发生处的断言：`accepts` 在每次恢复进入处，`yields` 在每个 `yield`
  之前，`completes` 在每个 `return` 之前、函数体结尾处和失败的 `try` 处。协程完成后再
  `resume` 会在运行时 panic。
- 以下形式是 E0948：作为更大谓词一部分的子句、位于函数体不以 `coro` 表达式结尾的函数上
  的子句、位于手写协程上的子句（把它的契约写在 `resume` 上），或者不带 `old(...)` 读取
  `&mut` 实参或拥有所有权的实参的子句。

## 书面规约

如果一个包的每个函数都应当有契约或一行定义，请读本节。

一个包可以要求每个函数都有书面规约：说明它返回什么，或者通过 `&mut` 参数写入什么。包在
`yo.toml` 旁放一个文件 `spec-baseline.tsv`，即开启该规则：

```bash
yo fix . --spec-baseline
```

写出该文件，为每个尚无书面规约的函数列一行。此后，对于没有规约且没有任何一行指名的函数，
`yo check`、`yo compile` 与 `yo build` 会报告 E0953。没有任何标志。没有基线文件的包，以及
上方没有 `yo.toml` 的文件，都不需要规约。

有函数体的函数由以下三种方式之一给出规约：

```yo
{ ArrayList } :: import("std/collections/array-list");
// 由其定义：函数体是一个表达式。
square :: (fn(x : i32) -> i32)(x * x);
// 由契约：一条提到结果、并在运行时断言的 `ensures`。
count_even :: (fn(xs : &ArrayList(i32), ensures(r <= xs.len())) -> (r : usize))({
  mut(n) := usize(0);
  for(xs, x => {
    if((x.* % i32(2)) == i32(0), {
      n = (n + usize(1));
    });
  });
  n
});
// 由其 trait：trait 方法上的子句属于每个 `impl`。
Measured :: trait(
  size : (fn(self : &Self, ensures(r <= usize(100))) -> (r : usize))
);
```

- **契约**：有一条 `ensures` 子句在运行时断言，并且提到结果，或在 `old(...)` 之外提到某个
  `&mut` 参数时，才算数。只涉及输入的子句（`ensures(old(n.*) > i32(0))`）没有说明函数做了什么。
- **定义**：函数没有契约子句，也没有 `&mut` 参数，并且函数体是一个表达式（需要时可带 `:=`
  绑定）时，才算数：不含 `mut(...)` 绑定、循环、赋值、`return`、`try`、`panic`、`assert` 或 `unsafe(...)`，也不在
  没有 `decreases` 的情况下调用自身。
- **trait 方法**在 trait 上给出规约。子句由 trait 承担，`impl` 不需要。

以下函数不需要规约：没有值可陈述的函数（结果为 `unit`、`Result(unit, E)` 或 `Option(unit)`，且
没有 `&mut` 参数）、不返回的函数（`never`）、结果被挂起的函数（future、生成器、协程）、闭包或
在函数体内绑定的函数、`main`、`*.test.yo` 文件，以及 `extern(...)` 或 `c_include(...)` 声明。

文件的每一行是 `<模块><TAB><名称><TAB><理由>`；方法的名称是 `Type.method`，理由可以省略。带理由
的行是豁免，用于无可陈述的函数；不带理由的行是欠账。名称 `*` 覆盖该模块的每个函数，以 `/` 结尾
的模块覆盖其下的每个模块。文件只能缩短：若某行的函数已有规约、不需要规约或并不存在，同样是
E0953。`yo fix <path> --spec-baseline` 删除这样的行，从不添加行；`--dry-run` 打印它将写出的文件。

该规则只看函数的形式。它不判断子句是否说得足够。

## 检查 Lean 证明：`yo kernel check`

检查用 Lean 写成的证明时，需要这个命令。本页其他内容都不要求你调用它。

`yo` 内含一个 Lean 4 类型论的证明内核：一个小程序，它检查已经完成的证明，
而不信任产生该证明的任何东西。它读取
[`lean4export`](https://github.com/leanprover/lean4export) 写出的文件（格式 3.2，
Lean v4.38 起）。这个命令不读取 Yo 源码。`--report` 找到的证明由同一个内核接受（[证明了什么](#证明了什么)）。

这个内核接受了整个 [Mathlib](https://github.com/leanprover-community/mathlib4)（提交 `59eeb892`）：
573,487 个定理和 235,623 个定义，所用公理只有 `propext`、`Classical.choice` 和 `Quot.sound` 三条，
在一个核心上用了 72 分钟 CPU 时间和 5.5 GB 内存（x86_64 Linux，2027-01-01）。这说明有效的证明能通过；无效的证明是否会被拒绝是另一个问题，
Yo 的测试用改动过的证明和专门为骗过内核而写的文件来检验它。

```bash
yo kernel check Nat.ndjson
yo kernel check Nat.ndjson --axioms propext,Classical.choice,Quot.sound
lean4export Init | yo kernel check -
```

文件以流的方式逐行读取，其文本不会保留在内存中。文件名为 `-` 时从标准输入读取，因此可以在
导出的同时进行检查。在一行中间结束的文件会被拒绝。在两行之间结束的文件是一个较短的导出，
内核看不出缺少了内容：请在脚本中设置 `pipefail`，使导出器失败时也算作错误。

退出码就是判定：

| 退出码 | 判定 | 含义 |
| --- | --- | --- |
| 0 | 已接受 | 文件中的每个声明都已检查并且成立 |
| 1 | 已拒绝 | 某个声明或文件本身违反了规则；会打印行号和名字 |
| 2 | 未判定 | 内核到达了自身的限制，或不认识该格式 |
| 3 | 部分接受 | 没有违反规则，但文件中有 `unsafe` 或 `partial` 声明，它们未被检查 |

只有退出码 0 表示通过。“未判定”不是较弱的“已接受”：内核对该文件没有作出任何判断，
无效的证明和有效的证明都可能停在这里。因此脚本应当判断退出码是否为 0，而不是判断它
“不是 1”。对未被接受的文件，报告会用单独一行说明这一点。

内核只实现一种理论，即 Lean v4.38 的理论。更早的 Lean 写出的 3.1 格式文件可以读取，
但其中的归纳类型缺少该理论所需的信息，因此含有归纳类型的文件不作判定。请用
Lean v4.38 或更高版本重新导出。

被接受的文件建立在它的声明所使用的公理之上，报告会列出这些公理。使用 `--axioms` 时，
在类型或值中使用了任何其他公理的声明会被拒绝，它之后的内容不再检查。文件声明了但没有
声明使用的公理会在报告中单独占一行。没有声明建立在它之上，因此列表不会拒绝它：Lean 的
整个 `Init` 的导出文件声明了 `sorryAx`（它代表缺失的证明），但没有任何地方使用它。这样的
公理不是定理，无论它叫什么名字。`propext`、`Classical.choice` 和 `Quot.sound` 还必须与它们在
Lean 中的陈述一致。对列表中的其他名字，列表只限定名字，不限定它陈述什么：报告会打印
该名字，它陈述的内容需要你在文件中查看。

标记为 `unsafe` 或 `partial` 的声明会被跳过并计数，其他声明不得引用它。对它不作任何
论断，因此含有这种声明的文件以退出码 3 结束，绝不会是 0。

任何常量都不会因为它的名字而获得含义：凡是内核对某个名字有特殊处理的地方，它都会先把
文件中的声明与所指的声明作比较。自然数运算（`Nat.add`、`Nat.mul` 等）只有在证明了文件中的
定义确实是该运算之后，才会在大数上直接计算；把 `Nat.add` 定义成别的东西的文件，会按其原样检查。

按 Lean 内核的源码，有三类文件在这里被接受而被 Lean 自己的内核拒绝，它们都不证明任何假命题：
只含四个商类型常量中一部分的文件；构造子结果类型外带有标注的文件；以及陈述对文件自己的
`Nat.add` 成立、对 Lean 的 `Nat.add` 不成立的文件。
