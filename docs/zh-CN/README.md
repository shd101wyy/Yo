# Yo

<img src="../assets/yo-logo.svg" alt="Yo logo" width=96 height=96 />

[English](../../README.md) | **简体中文**

https://shd101wyy.github.io/Yo

**模型来写，编译器来查，人可审计。**

Yo 是一门编译型系统编程语言，其设计目标是让 LLM 写出安全、正确、快速的程序，并让人读得懂。
它经由 LLVM 或 C 编译为本机代码和 WebAssembly。编译器本身用 Yo 编写，并能自举。

<img src="../assets/yo-mascot.svg" alt="Yo 熊猫柚柚" width=120 align="right" />

名字来自 `柚`（yòu），即柚子，也是我女儿的小名。吉祥物是柚柚（Youyou），一只抱着半个柚子的熊猫。

<br clear="right" />

## 特性

- [所有权与借用](./OWNERSHIP_AND_BORROWING.md) —— 默认是值：一个所有者，最后一次使用时移动，复制要显式写 `.clone()`；`&T`/`&mut T` 引用的类型带有它的来源，像 Rust 的借用检查器一样在编译期检查；共享用 `Rc`/`Arc` 显式表达。
- [默认内存安全](./MEMORY_SAFETY.md) —— 对裸指针的每次使用、C 调用和内联汇编都写在 `unsafe(...)` 里；`yo unsafe-report` 列出 unsafe 表面。
- [显式分配器](./EXPLICIT_ALLOCATORS.md) —— 默认使用全局分配器，也可以在创建处传一个参数指定。
- [形式化验证](./FORMAL_VERIFICATION.md) —— `requires`/`ensures` 契约，在运行时检查；`--report` 显示哪些已被证明；无法运行的子句计为 `unchecked`。
- [证明内核](./FORMAL_VERIFICATION.md#检查-lean-证明yo-kernel-check) —— Lean 4 类型论的检查器，用 Yo 编写，就在 `yo` 里；它接受了整个 [Mathlib](https://github.com/leanprover-community/mathlib4)（573,487 个定理），`--report` 计入的每个证明也由它检查。
- [枚举与模式匹配](./PATTERN_MATCHING.md) —— 带字段的枚举，必须覆盖所有情况的 `match`，以及用 `Option`/`Result` 和 [`try`](./ERROR_HANDLING.md) 表达失败。
- [trait 与泛型](./TRAITS.md) —— 接口、运算符和迭代共用一套 trait 系统；`derive` 生成 `Clone`、`Eq`、`Hash`、`Debug` 等七个 trait 的实现。
- [编译期求值](./CTFE.md) —— 类型是一等值，带 `comptime` 参数的函数在编译器中运行。
- [显式能力](./CAPABILITIES.md) —— 签名写明函数需要什么：I/O 是 `io : Io` 参数，指定的分配器是一个实参，失败是 `Result`；`yo effects` 会列出它们，而[每个函数都能做的事](./CAPABILITIES.md#每个函数都能做的事)是一张封闭的清单。
- [async/await](./ASYNC_AWAIT.md) —— 编译器基于 `Io` 做的变换，运行在单线程事件循环上。
- [生成器与协程](./GENERATORS.md) —— 每次给出一个值、再从停下处继续的函数。
- [并行](./PARALLELISM.md) —— 线程，以及拥有自己工作线程的线程池，每个线程一个事件循环，与 async 相互独立。
- [C 互操作](./FFI.md) —— `c_include(...)` 与 `extern(...)` 绑定 C 头文件和符号。
- [每件事只有一种写法](./GRAMMAR.md) —— 没有运算符优先级，没有函数重载，没有宏。
- [两个后端，一套工具链](./INSTALL.md#c-工具链) —— 在 Linux、macOS 和 Windows 上使用 LLVM；面向 [WebAssembly](./WASM.md) 或由你指定时使用 C。Yo 自带 clang 和链接器，也能为其他 Linux 和 Windows 机器构建。
- [构建系统与包管理](./BUILD_SYSTEM.md) —— `yo init`、`yo build`、[`yo test`](./TESTING.md)，依赖写在 `yo.toml` 中。
- [面向智能体的工具](./CONTEXT.md) —— `yo context`（与已安装版本一致的语言指南），带编号的[诊断](./ERROR_DIAGNOSTICS.md)，以及 `yo explain` 和 `yo fix`。
- [语言服务器](./LSP.md) —— `yo lsp`，[VS Code 扩展](https://marketplace.visualstudio.com/items?itemName=shd101wyy.yolang)使用它。

<img width="855" alt="Yo 中的编译期阶乘；编辑器悬停在 result 上显示 comptime_int = 120" src="../assets/readme-code-example.png" />

## 安装

```bash
# macOS / Linux
curl -sSL https://shd101wyy.github.io/Yo/install.sh | sh
```

```powershell
# Windows（PowerShell）
irm https://shd101wyy.github.io/Yo/install.ps1 | iex
```

脚本安装预编译的编译器（位于 `~/.local`，Windows 上为 `%LOCALAPPDATA%\Yo`）和
[Yo 自己的 C 工具链](./INSTALL.md#yo-自己的-c-工具链)，因此机器上无需已有 C 编译器。缺少 git 时脚本会安装它；
在 macOS 上，它会说明如何安装 Apple 的命令行工具，macOS 程序需要其中的 SDK。
`curl -sSL https://shd101wyy.github.io/Yo/install.sh | sh -s -- --help`
列出全部选项：指定版本 `--version`、安装前缀 `--prefix`，以及用你自己的 C 编译器编译 `yo` 的
`--from-source`。手动配置 C 工具链、升级与 WebAssembly：[INSTALL.md](./INSTALL.md)。

### 让智能体安装

把下面这段话粘贴给 Claude Code、Codex、Cursor 或其他编程智能体：

```text
用官方安装脚本安装 Yo 编程语言（https://github.com/shd101wyy/Yo）：
  macOS/Linux:          curl -sSL https://shd101wyy.github.io/Yo/install.sh | sh
  Windows (PowerShell): irm https://shd101wyy.github.io/Yo/install.ps1 | iex
如果需要 sudo 安装系统软件包，先问我。然后确认 `yo` 在我的 PATH 中，并且 `yo --version` 能运行。
写任何 Yo 代码之前，先运行 `yo context` 并完整阅读输出：它是与所安装版本一致的语言指南。
```

智能体会安装 Yo，并加载与所安装编译器一致的语言指南；Yo 不在模型的训练数据中，所以它需要这份指南。

## 快速开始

```bash
yo init my-project
cd my-project
yo build run          # 输出：Hello, world!
```

`yo init` 生成清单文件（`yo.toml`）、`build.yo`、源码、测试，以及让编程智能体先运行 `yo context` 的
`AGENTS.md`/`CLAUDE.md`。入口文件 `src/main.yo`：

```yo
{ println } :: import("std/fmt");

main :: (fn() -> unit)({
  println("Hello, world!");
});

export(main);
```

`yo build test` 运行测试，`yo fmt` 格式化代码，`yo --help` 列出所有命令。`yo --lang zh-CN`（或
`YO_LANG=zh-CN`）把 CLI 切换为简体中文。

## 文档

- [一页学会 Yo](../../pack/context.md)（英文）：整个语言加可运行的示例，为智能体和熟悉 Rust/C++ 的程序员而写；`yo context` 打印与所安装版本一致的那一份
- [手册](./INDEX.md)：按主题列出每一页，并说明哪类问题该用哪个工具
- [标准库参考](https://shd101wyy.github.io/Yo/std)
- 用 `.yo-version` [固定版本](./VERSION_MANAGEMENT.md)
- 编辑器：[LSP 配置](./LSP.md)；Vim/Neovim 语法文件见 [vscode-extension/syntaxes](../../vscode-extension/syntaxes/README.md)
- 示例：[raylib-yo](https://github.com/shd101wyy/raylib-yo)、[tetris-yo](https://github.com/shd101wyy/tetris-yo)（[在线试玩](https://shd101wyy.github.io/tetris-yo/)）、[http-server-demo-yo](https://github.com/shd101wyy/http-server-demo-yo)、[markdown-it-yo](https://github.com/shd101wyy/markdown-it-yo)、[markdown-yo](https://github.com/shd101wyy/markdown-yo)（[在线试用](https://shd101wyy.github.io/markdown-yo/)）
- [设计哲学与灵感来源](../about/zh-CN/PHILOSOPHY.md)
- [我与编程语言的故事](https://shd101wyy.github.io/blog/zh/my-story-with-programming-languages/)

## 贡献

开发环境、构建流程和测试套件见 [CONTRIBUTING.md](./CONTRIBUTING.md)。欢迎借助 LLM 完成的贡献。

## 许可证

[Apache License 2.0 with LLVM Exceptions](../../LICENSE.md)。其中所含第三方作品的声明见 [THIRD-PARTY-NOTICES.txt](../../THIRD-PARTY-NOTICES.txt)。
