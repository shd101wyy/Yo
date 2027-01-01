# 测试

测试用语言本身的形式 `test(...)` 编写，用 `yo test` 运行。本页介绍如何编写测试、测试放在哪里、如何运行、测试何时失败、
断言，以及如何测试不应通过编译的代码。`yo test --help` 列出测试运行器的参数。

## 基本测试语法

```yo
{ assert } :: import("std/assert");
{ sleep } :: import("std/sys/timer");

test("Test description", {
  // 测试代码
  x := (1 + 1);
  assert(x == 2, "x should be 2");
});

// 所有测试体中都可以直接使用 `io`（类型为 Io）
test("With io", {
  io.await(sleep(u64(1000), io));
});
```

第二个参数是要运行的代码，类型为 `unit`：一个块，或一次返回 `unit` 的调用。写任何其他值都是错误 E0601，因为没有任何代码会使用它：没有人调用的函数，如 `test("...", (fn() -> unit)(...))` 或 `test("...", my_fn)`，没有人等待的 future，没有人读取的 `Result`。

`test` 是所在文件的顶层形式。写在其他表达式内部的 `test`（位于 `if`、`cond`、`match` 的分支中、函数体中或另一个测试中）是错误 E0410：测试运行器永远不会运行它。若某个测试依赖某个条件，请把条件放进它的测试体里。

## 测试文件

`yo test <目录>` 运行其下每个 `*.test.yo` 文件中的测试，以及其他在顶层写有 `test(...)` 的 `.yo` 文件中的测试。

- **单独的文件** `stack.test.yo` 导入它要测试的内容。与 `stack.yo` 放在同一目录时，它可以使用 `stack.yo` 中的类型
  以 `_` 开头的成员；在别处这些成员是私有的（E0405）。
- **写在模块内部**的 `test(...)` 能看到模块定义的一切，无论是否导出。构建或导入该模块时不包含它。

一个文件的所有测试一起编译：只要其中一个无法编译，同一文件的其他测试也会失败。

## 运行测试

可以使用 Yo CLI 运行测试：

```bash
# 运行文件中的所有测试
$ yo test path/to/file.test.yo

# 按模式运行特定测试
$ yo test path/to/file.test.yo --test-name-pattern "Test addition"

# 首次失败时停止
$ yo test path/to/file.test.yo --bail

# 把每个测试的时限从默认的 60 秒改为十分钟
$ yo test ./tests --timeout 600

# 显示失败的测试打印的内容，包括失败的 assert 的消息
$ yo test path/to/file.test.yo -v

# 只列出路径 + 模式选中的测试，不编译任何东西
$ yo test ./tests --list

# 每行一个 JSON 对象：每个测试一条 "test" 事件（file、name、status、
# duration_ms；失败时附 message 与捕获的输出），最后一条 "summary" 事件
$ yo test ./tests --json

# 运行另一个目标的测试
$ yo test ./tests --target wasm32-wasip1

# 工作区的每个成员
$ yo test --workspace
```

一次运行如果没有运行任何测试，会以退出码 1 结束，并说明什么没有匹配上：路径下没有测试文件
（拼错的文件名、只有其他文件的目录）、`--exclude` 排除了全部文件、测试文件中没有声明
任何测试、`--test-name-pattern` 没有匹配到测试、测试根目录为空的 `build.test` 步骤。
唯一的例外是超出文件列表末尾的 `--shard i/n`（四个文件上的 `--shard 5/9`）：它仍算成功，
并说明这些文件由其他分片运行。对空集合执行 `--list` 只是一次列举，退出码为 0。

## 多个文件编译为一个程序

```bash
$ yo test tests/parser.test.yo tests/lexer.test.yo tests/fmt --together
```

`yo test` 接受一个路径，并单独编译每个测试文件。加上 `--together` 后可以给出多个文件或目录，它们的测试会编译进
同一个程序：各文件共用的模块只求值、编译一次。适合导入同一个大程序的多个测试文件。

- 每个文件的名称相互独立；两个文件可以各自定义 `helper`。
- 每个测试仍在自己的进程中运行，有各自的时限和泄漏检查。
- `--test-name-pattern`、`--exclude`、`--shard`、`--bail`、`--list` 和 `--json` 的行为不变。
- 只要有一个文件无法编译，整次运行就失败，因为只有一个程序。

`--optimize 0|1|2|3|s` 设置测试程序的优化级别，默认为 `0`。级别越高，耗时长的测试运行得越快，编译则越慢。
地址检查器始终开启；高于 `0` 时，如果读取已释放内存得到的值没有被使用，可能不会报告。

`--backend c|llvm` 选择[测试的编译方式](./INSTALL.md#c-还是-llvm-ir--backend)；不带它时，与该目标的其他构建相同。

## 测试何时失败

每个测试在自己的进程中运行。只要该进程不是从测试体正常返回而结束，测试就失败，报告会写明结束方式：
`Test failed: exit code 3`，或失败的 `assert` 对应的 `Test failed: killed by signal SIGABRT (6)`。

- 在 C 编译器为目标平台提供 **AddressSanitizer** 的情况下，默认会链接它，因此读取已释放的内存会使测试失败。
  Yo 自己的 C 工具链在 Windows 上没有它：在那里测试不带它运行，`yo test` 会说明这一点。
  `--disable-sanitize` 可以去掉它。
- 在 Linux 上，**内存泄漏**会使测试失败：`Memory leak detected`。`--allocator debug` 在每个平台上都能找出泄漏和
  重复释放（[MEMORY_SAFETY.md](./MEMORY_SAFETY.md#yo-test---allocator-debug运行时的泄漏与堆误用)）。
- `yo check` 读取 `test` 的函数体只到第一个错误为止，而且该错误不会使检查失败。它会打印有多少个函数体没有读到末尾，
  以及它们的位置。`yo test` 和 `yo check --test-bodies` 会报告该错误。

## 需要 C 库的测试

`yo build test` 会链接被测模块所链接的一切：构建文件用 `mod.link(...)` 附加的
[C 库](./BUILD_SYSTEM.md#c-与-objective-c-源文件)、系统库或 framework。

单独的 `yo test` 不读取构建文件。它接受 `yo compile` 中用于程序的 C 的那些选项，并用它们编译每个测试程序：
`-I <dir>`、`-D <name[=value]>`、`-L <dir>`、`-l <library>`、`--extern <file>` 与 `--cflags "<flags>"`。
每个选项取一个值；除 `--cflags` 外都可以多次给出。

```bash
$ yo test ./tests -I native --extern yo-out/x86_64-unknown-linux-gnu/lib/libshell.a
```

## 时间限制

`yo test` 会停止运行超过 60 秒的测试，把它记为失败，然后继续运行后面的测试：

```
  ✗ a hangs
    Test timed out after 60 s: "a hangs" in ./tests/hang.test.yo was still running. Raise the limit with --timeout <seconds> (0 = no limit).
```

- `--timeout <seconds>` 设置时限，单位是整秒。`--timeout 0` 取消时限。
- 时限针对每个测试的运行时间，不含测试文件的编译时间；编译时限是
  `--compile-timeout-ms`。
- 停止测试进程时，它启动的进程一并停止（Linux 和 macOS 上用进程组，Windows 上用
  作业对象）。测试体已经返回、但它启动的某个进程仍占着它的输出时，同样算超时，
  提示信息会说明这一点。自行转入新会话的进程不在此列。
- 对所有目标平台都有效，包括 `wasm32-wasip1` 和 `wasm32-unknown-emscripten`：
  此时时限作用于 `wasmtime` 或 `node` 进程。
- 使用 `--verbose` 时，提示信息之后会附上测试在被停止前打印的内容。仍缓存在被停止
  进程内部、尚未写出的输出会丢失。
- `build.test` 测试套件的默认时限相同，可以用 `timeout` 字段另行设置
  （[BUILD_SYSTEM.md](./BUILD_SYSTEM.md#testsuite)）。

## 断言

### 运行时断言

```yo
{ assert } :: import("std/assert");

test("Runtime assertions", {
  x := 42;

  // 基本断言
  assert(x == 42);

  // 带消息的断言
  assert(x > 0, "x should be positive");

  // 复杂断言
  arr := [i32(1), i32(2), i32(3)];
  assert(arr.len() == 3, "Array should have 3 elements");
});
```

### 编译期断言

使用 `comptime_assert` 进行编译期验证：

```yo
test("Compile-time assertions", {
  // 这些在编译期间检查
  comptime_assert((2 + 2) == 4);
  comptime_assert(size_of(Array(i32, 5)) == usize(20));
  comptime_assert(f32(3.14) > f32(3.0));

  // 类型级断言
  T :: i32;
  comptime_assert(Type.to_comptime_string(T) == "i32");
});
```

## 测试预期错误

验证某些代码会产生编译错误：

```yo
test("Expected compile errors", {
  // 预期错误但不指定具体消息
  comptime_expect_error({
    x :: (1 / 0); // 除以零
  });

  // 预期错误并指定具体消息
  comptime_expect_error({
    arr : Array(i32, _);
    arr = [1, 2, 3];
  }, "Array type with inferred length '_' is not allowed in type annotations");

  // 测试某些模式是无效的
  comptime_expect_error({
    a := i32(1);
    b := i32(1);
    // 每个闭包都有自己的类型
    mut(closure) : Impl(Fn(y : i32) -> i32);
    closure = (y => (y + a));
    closure = (y => (y + b)); // 错误：第二个闭包是不同的类型
  }, "Cannot reassign variable");
});
```

借用规则是对整个函数体检查的。违反借用规则的参数会与其所在的函数体一起判断，就像它写在那里一样：

```yo
test("A write under a live borrow", {
  mut(x) := i32(1);
  r := &x;
  comptime_expect_error(x = i32(2), "Cannot write `x` here");
  _y := r.*; // `r` 在调用之后仍被使用，所以这次写入被拒绝
});
```

没有被调用的泛型函数没有这样的函数体。其中的参数如果求值时没有报错，就没有任何检查判断过它，这本身就是一个错误：请调用该函数，
或者把 `comptime_expect_error` 移到函数外面。

## 测试 Drop

析构函数不留下任何值，所以给类型一个计数器，供测试之后读取：

```yo
{ assert } :: import("std/assert");
{ Cell } :: import("std/sync/cell");

Guard :: struct(drops : Rc(Cell(i32)));
impl(
  Guard,
  Drop(
    drop : (fn(self : &mut Self) -> unit)({
      n := self.drops.*.get();
      self.drops.*.set(n + i32(1));
    })
  )
);

test("A guard is dropped at the end of its block", {
  drops := Rc.new(Cell(i32).new(i32(0)));
  {
    _g := Guard(drops : Rc.clone(&drops));
    assert(drops.*.get() == i32(0));
  }; // `drop` 在这里运行；手动调用它是 E0915
  assert(drops.*.get() == i32(1));
});
```
