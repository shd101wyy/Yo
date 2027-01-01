# 构建系统

Yo 内置了一个声明式构建系统，灵感来自 [Zig 的构建系统](https://ziglang.org/learn/build-system/) 和 [Nix](https://nixos.org/)。构建配置写在 `build.yo` 文件中，在编译期求值——无需额外的配置格式。

## 快速上手

```bash
# 创建新项目
yo init my-project
cd my-project

# 构建并运行
yo build run

# 运行测试
yo build test

# 构建所有产物（默认步骤）
yo build
```

## 项目结构

`yo init` 会创建如下布局的项目：

```
my-project/
├── yo.toml               ← 包清单：名称、模块、依赖（由 yo add 编辑）
├── build.yo              ← 构建配置
├── src/
│   ├── main.yo           ← 可执行文件入口
│   └── lib.yo            ← 库代码
├── tests/
│   ├── main.test.yo      ← 可执行文件的测试
│   └── lib.test.yo       ← 库的测试
├── .gitignore
├── .gitattributes
├── AGENTS.md             ← AI 编码代理的指引（以 `yo context` 开头）
├── CLAUDE.md             ← 一行：@AGENTS.md
└── README.md
```

这些 agent 文件仅在不存在时创建。它们不携带语言知识的副本：`yo context` 从已安装的工具链打印与版本匹配的指南包，所以升级后不会过期。

构建输出位于 `yo-out/<target>/` 目录下，按目标三元组组织（类似 Cargo）：

```
yo-out/
├── x86_64-unknown-linux-gnu/         ← 宿主目标
│   ├── bin/
│   │   └── my-project
│   └── lib/
│       └── libmy-project-lib.a
└── wasm32-unknown-emscripten/           ← 交叉编译目标（Emscripten）
    └── bin/
        ├── my-project.html
        ├── my-project.js
        └── my-project.wasm
```

## `build.yo`

构建文件是一个普通的 Yo 源文件，通过导入 `std/build` 模块来使用。所有构建函数在编译期执行，用于注册产物和步骤。包本身是什么（它的名称、其他包可以导入的模块、它的依赖）写在旁边的数据文件 `yo.toml` 里（见[依赖管理](#依赖管理)）；`build.yo` 只说明如何构建它。

```yo
build :: import("std/build");

// 定义产物——每个都返回一个 Step 用于依赖连接
exe :: build.executable(.{
  name : "my-project",
  root : "./src/main.yo"
});

lib :: build.static_library(.{
  name : "my-project-lib",
  root : "./src/lib.yo"
});

tests :: build.test(.{ name : "tests", root : "./tests/" });

// 注册运行步骤（编译 + 执行）
run_exe :: build.run(exe);

// 命名步骤——使用 depend_on 来连接依赖
install :: build.step("install", "Build all artifacts");
install.depend_on(exe);
install.depend_on(lib);

run_step :: build.step("run", "Run the application");
run_step.depend_on(run_exe);

test_step :: build.step("test", "Run unit tests");
test_step.depend_on(tests);
```

## 配置结构体

构建产物使用带有默认字段值的结构体类型（类似 Zig 的 options 模式）。只有 `name` 和 `root` 是必填的——其余都有合理的默认值：

### `Executable`

| 字段        | 类型           | 默认值             | 描述                                   |
| ----------- | -------------- | ------------------ | -------------------------------------- |
| `name`      | `comptime_str` | _（必填）_         | 产物名称                               |
| `root`      | `comptime_str` | _（必填）_         | 主源文件路径                           |
| `target`    | `comptime_str` | `target_host`      | 目标三元组（如 `"wasm32-unknown-emscripten"`） |
| `optimize`  | `Optimize`     | `Optimize.Debug`   | 优化级别                               |
| `sanitize`  | `Sanitize`     | `Sanitize.None`    | 检测器                                 |
| `emit_c_to` | `comptime_str` | `""`               | 生成的 C 文件的位置；空表示 `<output>.c` |
| `emit_chunks` | `comptime_int` | `0`              | 把 C 拆成这么多个并行编译的单元（见[分块 C 输出](#分块-c-输出)）；`0` 表示单个文件。优化构建时，如果 C 编译器不能用 ThinLTO 链接这些单元，也使用单个文件 |
| `backend`  | `Backend`      | `Backend.Default` | 后端（见[后端](#后端)） |

### `StaticLibrary`

| 字段       | 类型           | 默认值           | 描述         |
| ---------- | -------------- | ---------------- | ------------ |
| `name`     | `comptime_str` | _（必填）_       | 产物名称     |
| `root`     | `comptime_str` | _（必填）_       | 库源文件路径 |
| `target`   | `comptime_str` | `target_host`    | 目标三元组   |
| `optimize` | `Optimize`     | `Optimize.Debug` | 优化级别     |
| `backend`  | `Backend`      | `Backend.Default` | 后端（见[后端](#后端)） |

### `CLibrary`

`build.c_library` 的参数（见 [C 与 Objective-C 源文件](#c-与-objective-c-源文件)）。路径相对于 `build.yo` 所在的目录。

| 字段           | 类型                         | 默认值           | 说明                        |
| -------------- | ---------------------------- | ---------------- | --------------------------- |
| `name`         | `comptime_str`               | _（必填）_       | 产物名称                    |
| `sources`      | `ComptimeList(comptime_str)` | _（必填）_       | `.c` 与 `.m` 文件，都在本包之内 |
| `include_dirs` | `ComptimeList(comptime_str)` | 无               | 头文件所在的目录，用于它自己的源文件，也用于链接它的一切 |
| `defines`      | `ComptimeList(comptime_str)` | 无               | 它自己源文件的宏，`"NAME"` 或 `"NAME=value"` |
| `c_flags`      | `comptime_str`               | `""`             | 它自己源文件的其他 C 编译器选项，以空格分隔 |
| `target`       | `comptime_str`               | `target_host`    | 目标三元组                  |
| `optimize`     | `Optimize`                   | `Optimize.Debug` | 优化级别                    |

### `SharedLibrary`

| 字段       | 类型           | 默认值           | 描述         |
| ---------- | -------------- | ---------------- | ------------ |
| `name`     | `comptime_str` | _（必填）_       | 产物名称     |
| `root`     | `comptime_str` | _（必填）_       | 库源文件路径 |
| `target`   | `comptime_str` | `target_host`    | 目标三元组   |
| `optimize` | `Optimize`     | `Optimize.Debug` | 优化级别     |
| `backend`  | `Backend`      | `Backend.Default` | 后端（见[后端](#后端)） |

共享库使用 `-shared -fPIC` 编译，在 `yo-out/<target>/lib/` 下生成 `lib<name>.so`（Linux）、`lib<name>.dylib`（macOS）或 `lib<name>.dll`（Windows）。它采用与静态库相同的产出方式——顶层导出获得普通的、对外链接的 C 名称，且没有 `main` 包装——因此程序通过 `extern("Yo", name : (fn(…) -> …))` 调用它们。链接共享库的产物在编译时会带上 `-L <目录> -l<名称>`，并在 macOS 与 Linux 上附加该目录的 `-Wl,-rpath`，使程序在**运行**时也能找到这个库。Windows 在程序所在目录查找库，因此 `yo build` 会把所链接的每个 `.dll` 复制一份到 `yo-out/<target>/bin/`。

### `TestSuite`

| 字段       | 类型           | 默认值        | 描述                                                           |
| ---------- | -------------- | ------------- | -------------------------------------------------------------- |
| `name`     | `comptime_str` | _（必填）_    | 测试套件名称                                                   |
| `root`     | `comptime_str` | _（必填）_    | 测试文件或目录路径                                             |
| `target`   | `comptime_str` | `target_host` | 目标三元组                                                     |
| `exclude`  | `comptime_str` | `""`          | 以逗号分隔、相对项目根的路径，遍历时跳过                       |
| `verbose`  | `bool`         | `false`       | 逐个打印测试名（`yo test --verbose`）；`yo build --verbose` 会强制开启。`--verbose` 下批量编译还会打印自己的 C 编译命令行（`Compiling with: …`），转发标志是否真正到达 C 编译器在日志里可见 |
| `bail`     | `bool`         | `false`       | 遇到第一个失败的测试即停止（`yo test --bail`）                 |
| `parallel` | `usize`        | `1`           | 以 `yo test --parallel N` 传给子进程；该选项被接受但不起作用：测试文件逐个运行 |
| `timeout`  | `usize`        | `60`          | 每个测试的时间上限（秒，即 `yo test --timeout`）；`0` 表示不限时 |
| `backend`  | `Backend`      | `Backend.Default` | 后端（见[后端](#后端)） |

### 优化级别

| 值                      | 编译器标志 | 描述                 |
| ----------------------- | ---------- | -------------------- |
| `Optimize.Debug`        | `-O0 -g`   | 无优化，包含调试符号 |
| `Optimize.ReleaseSafe`  | `-O2`      | 优化并保留安全检查   |
| `Optimize.ReleaseFast`  | `-O3`      | 最大性能             |
| `Optimize.ReleaseSmall` | `-Os`      | 优化二进制体积       |

### 后端

| 值                | C 编译器编译的内容                         |
| ----------------- | ------------------------------------------ |
| `Backend.Default` | 编译器的默认值，与不带该标志的 `yo compile` 相同 |
| `Backend.C`       | C                                          |
| `Backend.Llvm`    | LLVM IR（见 INSTALL.md 的“C 还是 LLVM IR”） |

`yo build --backend <c|llvm>` 对每个步骤都优先于该字段。

### 堆

堆不是构建设置。可执行文件的根模块用 `global_allocator` 声明它
（[显式分配器](EXPLICIT_ALLOCATORS.md#进程堆global_allocator)），没有声明时程序使用 C 库的
堆。std 提供四个：`System`、`Mimalloc`、`Tlsf`（一块静态区域）和 `Debug`（在另一个堆
之上做检查和计数）。`yo test --allocator debug` 是测试的泄漏检查
（[内存安全](MEMORY_SAFETY.md#yo-test---allocator-debug运行时的泄漏与堆误用)）。

`Mimalloc`（`std/heap/mimalloc`）链接与 `std/` 同级的 `vendor/mimalloc` 中捆绑的
mimalloc：每个发布包都附带它，源码检出中它是一个 git 子模块。缺少它时编译失败，并给出
查找的路径；不会退回到系统分配器。在源码检出中运行
`git -c protocol.file.allow=always submodule update --init`。`scripts/install.sh`
由发布的单文件 `yo.c` 构建的安装（没有发布包的平台，或使用 `--from-source`、`--c-compiler`、`--c-flags`
时）不含 `vendor/`，因此那里无法使用 mimalloc。wasm 目标上同样没有 mimalloc，在那里导入
它同样是错误。

对每个 C 编译器和每组标志，mimalloc 只编译一次，结果放在 `<cache>/objects/`，以后这样构建的
每个程序都链接同一个目标文件。它的名字是编译器及其版本、标志和预处理后源码的哈希，其中任何一项
变化都会重新编译。`YO_BUILD_NO_CACHE=1` 改为随程序一起编译它，
[`yo cache clean`](#yo-cache-参考) 会删除这些目标文件。

链接 Yo 库（`exe.link(lib)`）的程序使用 `System`：库的块来自 C 库的堆，所以声明了其他堆
的根模块会构建失败，并指出该库（E0966）。

### 程序所含内容的许可证

编译出的程序含有 Yo 自己的一部分代码：运行时，以及程序用到的那部分 `std`。这些代码对你没有任何要求：
Yo 的许可证（`LICENSE.md`）中的 LLVM 例外为它免除了附带声明的义务。

程序里也可能有他人的作品，它们的许可证要求你把声明随程序一起分发。全部文本都在 Yo 下载包中
`LICENSE.md` 旁边的 `THIRD-PARTY-NOTICES.txt` 里，可以直接复制：

| 程序中的内容 | 何时 | 许可证 |
| --- | --- | --- |
| mimalloc | 根模块声明了 `Mimalloc` | MIT |
| musl | 静态 musl 构建：`--target *-unknown-linux-musl`，或在 musl 机器上静态链接 | MIT |
| Unicode 数据 | 自己或通过 `std` 调用了字符串的 `to_lowercase` 或 `to_uppercase` | Unicode License v3 |
| WHATWG 的字符名称 | 使用了 `std/encoding/html` | BSD-3-Clause |
| mingw-w64 的运行时 | 为 `*-pc-windows-gnullvm` 或 `-gnu` 构建 | Zope Public License 2.1，以及 MIT 和 BSD 声明 |

mingw-w64 的文本在 C 工具链里：`yo toolchain path` 打印的目录中的 `NOTICES/mingw-w64*.txt`。

你自己链接的库（包括 `std/crypto/tls` 用到的 OpenSSL）有它自己的许可证；静态链接会把它的代码放进程序。
WebAssembly 构建含有 Emscripten 或 WASI SDK 的 C 库的一部分，其许可证文本在这些工具里。以上是我们对许可证的
理解，不是法律意见。

### 检测器

| 值                 | 描述                               |
| ------------------ | ---------------------------------- |
| `Sanitize.None`    | 不使用检测器（默认）               |
| `Sanitize.Address` | AddressSanitizer 内存错误/泄漏检测 |
| `Sanitize.Leak`    | LeakSanitizer 仅检测泄漏           |

### 编译目标

`CompilationTarget` 为支持的目标三元组提供了符号名称。推荐使用这些常量，而不是硬编码目标字符串：

| 值                                       | 目标三元组             | 说明                       |
| ---------------------------------------- | ---------------------- | -------------------------- |
| `CompilationTarget.X86_64_Unknown_Linux_Gnu`     | `x86_64-unknown-linux-gnu`     | Linux x86-64（glibc）      |
| `CompilationTarget.X86_64_Unknown_Linux_Musl`    | `x86_64-unknown-linux-musl`    | Linux x86-64（musl，原生） |
| `CompilationTarget.Aarch64_Unknown_Linux_Gnu`    | `aarch64-unknown-linux-gnu`    | Linux ARM64                |
| `CompilationTarget.Aarch64_Unknown_Linux_Musl`   | `aarch64-unknown-linux-musl`   | Linux ARM64（musl，原生）  |
| `CompilationTarget.Aarch64_Apple_Darwin`        | `aarch64-apple-darwin`        | macOS Apple Silicon        |
| `CompilationTarget.X86_64_Apple_Darwin`         | `x86_64-apple-darwin`         | macOS Intel                |
| `CompilationTarget.X86_64_Pc_Windows_Msvc`  | `x86_64-pc-windows-msvc`  | Windows x86-64             |
| `CompilationTarget.Aarch64_Pc_Windows_Msvc` | `aarch64-pc-windows-msvc` | Windows ARM64              |
| `CompilationTarget.X86_64_Pc_Windows_Gnullvm` | `x86_64-pc-windows-gnullvm` | Windows x86-64 (mingw-w64) |
| `CompilationTarget.Aarch64_Pc_Windows_Gnullvm` | `aarch64-pc-windows-gnullvm` | Windows ARM64 (mingw-w64) |
| `CompilationTarget.Wasm32_Unknown_Emscripten`    | `wasm32-unknown-emscripten`    | WebAssembly（Emscripten）  |
| `CompilationTarget.Wasm32_Wasip1`          | `wasm32-wasip1`          | WebAssembly（独立 WASI）   |

宿主目标也可通过 `build.target_host` 获取。`build.target` 是本次构建所面向的三元组：即 `--target` 给出的那个，没有它时是宿主的。`build.platform_of(triple)` 是三元组的平台（见[代码中的平台检测](#代码中的平台检测)）。

## 构建步骤

步骤是命名的目标，定义了 `yo build <step>` 的行为。每个构建函数（`executable`、`static_library`、`test`、`run`）都返回一个 `Step` 值。使用 `step.depend_on(dep)` 来连接依赖：

```yo
build :: import("std/build");

// 每个构建函数都返回一个 Step
exe :: build.executable(.{ name : "my-app", root : "./src/main.yo" });
lib :: build.static_library(.{ name : "my-lib", root : "./src/lib.yo" });
tests :: build.test(.{ name : "tests", root : "./tests/" });
run_exe :: build.run(exe);

// 创建命名步骤并连接依赖
install :: build.step("install", "Build all artifacts");
install.depend_on(exe);
install.depend_on(lib);

run_step :: build.step("run", "Run the application");
run_step.depend_on(run_exe);

test_step :: build.step("test", "Run unit tests");
test_step.depend_on(tests);
```

### 基于 DAG 的执行

构建系统将项目建模为步骤的**有向无环图（DAG）**。当你运行 `yo build install` 时，构建运行器会：

1. 根据步骤依赖和链接的产物构建 DAG
2. 检测环并报告错误
3. 按层级顺序执行每一层的节点

例如，如果 `install` 同时依赖 `exe` 和 `lib`（且它们之间互相独立），则它们位于同一个 DAG 层级。如果 `exe` 链接了 `lib`，则 `lib` 先编译。

```
Level 0: lib-a, lib-b, tests   （互相独立）
Level 1: app                    （依赖 lib-a, lib-b）
Level 2: install                （依赖 app, tests）
```

**依赖失败的节点不会执行**：它会被标记为 `FAILED` 且没有耗时，整个构建以非零码退出——这样一个编译错误就不会再引出"运行一个根本没构建出来的程序"的第二个错误。

**名字共用一个命名空间。** 步骤、产物、测试套件、运行步骤与文档步骤都用裸名字标识，而 `depend_on` 是按注册表逐个查找、取第一个命中——因此重名会让其中一个永远无法被解析到。重复的名字会在注册时报错，并指出该名字已经被哪一类占用。

命令行上 `--` 之后的所有内容都会传给 `run` 步骤所执行的程序，排在构建文件自己给出的参数之后：

```bash
yo build run -- --port 8080 --verbose
```

默认情况下，同一层级内的节点**逐个执行**，因此它们的输出按 DAG 顺序到达终端。`-j N`（`--jobs N`）让其中最多 N 个同时运行：

```bash
yo build -j 4
```

并发的节点会交错输出，就像 `make -j` 一样——之后的 `--summary` 树仍按 DAG 顺序打印，并带上每个节点自己的耗时。

### `Step`

| 字段   | 类型           | 描述                                                                                                    |
| ------ | -------------- | ------------------------------------------------------------------------------------------------------- |
| `name` | `comptime_str` | 步骤名称（产物名称，或 `build.step` 的自定义名称）                                                      |
| `kind` | `StepKind`     | 步骤类型：`Executable`、`StaticLibrary`、`SharedLibrary`、`SystemLibrary`、`TestSuite`、`Run`、`Custom`、`Documentation` |

### Step 方法

| 方法                            | 描述                                                |
| ------------------------------- | --------------------------------------------------- |
| `step.depend_on(other)`         | 添加依赖——`other` 会在 `step` 之前构建（或运行），任何种类的步骤都可以 |
| `step.link(library)`            | 将库链接到产物：静态库、共享库、C 库、系统库或 framework |
| `step.add_c_flags(flags)`       | 添加自定义 C 编译器/链接器标志（空格分隔的字符串）  |

### `StepKind`

| 值              | 描述                             |
| --------------- | -------------------------------- |
| `Executable`    | 由 `build.executable()` 返回     |
| `StaticLibrary` | 由 `build.static_library()` 与 `build.c_library()` 返回 |
| `SharedLibrary` | 由 `build.shared_library()` 返回 |
| `SystemLibrary` | 由 `build.system_library()` 与 `build.framework()` 返回 |
| `TestSuite`     | 由 `build.test()` 返回           |
| `Run`           | 由 `build.run()` 返回            |
| `Custom`        | 由 `build.step()` 返回           |
| `Documentation` | 由 `build.doc()` 返回            |

列出所有可用步骤：

```bash
yo build --list-steps
```

```
Available steps:
  install (default)    Build all artifacts
  run                  Run the application
  test                 Run unit tests
```

### 构建摘要

使用 `--summary` 可以打印已执行步骤的树形结构及耗时（类似 Zig 的 `--summary all`）：

```bash
yo build --summary
```

```
Build Summary: 3/3 steps succeeded
install ok (0 ms)
├── compile exe my-app ok (1289 ms)
│   └── compile lib math ok (295 ms)
└── compile lib my-app-lib ok (310 ms)
```

每个节点显示：步骤描述、`ok`/`FAILED` 以及该节点耗费的实际时间。树形结构反映了 DAG 的依赖边。依赖失败的节点根本不会执行——它会被标记为 `FAILED` 且没有耗时，并且整个构建以非零码退出。

## 模块

模块是其他代码按名称导入的根文件。模块在 `yo.toml` 的 `[modules]` 表中声明——`default` 就是 `import("<包名>")` 的含义，其余每一项可通过 `import("<包名>/<模块>")` 导入，在包内和每个依赖它的包中都一样：

```toml
[package]
name = "raylib-yo"

[modules]
default = "src/lib.yo"
shapes  = "src/shapes.yo"
```

`build.yo` 在需要给模块附加库时才引用它：[C 库](#c-与-objective-c-源文件)、系统库与 framework。每个直接或通过其他模块导入该模块的程序和测试套件都会用这些库来编译和链接：既包括本包的，也包括依赖本包的其他包的，后者的构建文件无需提到它们：

```yo
build :: import("std/build");

raylib :: build.system_library(.{
  name : "raylib",
  defines : "NOMINMAX NOGDI NOUSER"
});

// 指名 yo.toml [modules] 中的一项，并链接它需要的系统库
mod :: build.module(.{ name : "default" });
mod.link(raylib);

exe :: build.executable(.{ name : "raylib-yo", root : "./src/main.yo" });
exe.link(raylib);

install :: build.step("install", "Build all artifacts");
install.depend_on(exe);
```

### `BuildModule`

由 `build.module()` 和 `dep.module()` 返回。有一个方法：

| 方法            | 说明                       |
| --------------- | -------------------------- |
| `mod.link(lib)` | 声明此模块需要某个 C 库、系统库或 framework |

由 Yo 制成的库（`build.static_library`、`build.shared_library`）链接到程序，而不链接到模块（E1515）：另一个 Yo 模块应当用 import 导入。

### `ModuleConfig`

| 字段   | 类型           | 默认值     | 说明                                                  |
| ------ | -------------- | ---------- | ----------------------------------------------------- |
| `name` | `comptime_str` | _（必填）_ | `yo.toml` `[modules]` 中的一项（根模块为 `"default"`） |

### 导入依赖的模块

`build.yo` 中无需任何接线：在 `yo.toml` 中声明的依赖可按其名称导入，其命名模块按 `name/module` 导入：

```yo
raylib :: import("raylib-yo"); // 依赖的 [modules] default
{ Circle } :: import("raylib-yo/shapes"); // 它的 [modules] shapes
```

这在每个命令中都成立——`yo build`、`yo compile`、`yo check`、`yo test`、`yo doc` 和语言服务器——因为编译器会在被编译文件之上找到最近的 `yo.toml`，并解析清单的依赖闭包（见[导入依赖](#导入依赖)）。

## 链接库

使用 `step.link()` 将任何库链接到产物 —— 支持静态库、共享库、C 库和系统库。类似 Zig 的 `exe.linkLibrary(lib)`：

```yo
build :: import("std/build");

// Yo 库
lib :: build.shared_library(.{
  name : "mylib",
  root : "./src/lib.yo"
});

// 系统库（通过 pkg-config）
openssl :: build.system_library(.{
  name : "openssl"
});

exe :: build.executable(.{
  name : "my-app",
  root : "./src/main.yo"
});

// 使用 Step 方法链接库
exe.link(lib);
exe.link(openssl);

install :: build.step("install", "Build all artifacts");
install.depend_on(exe);
install.depend_on(lib);
```

`step.link()` 会自动判断库类型：

- **静态/共享/C 库** — 先编译，输出传给链接器
- **系统库** — 在构建时通过 `pkg-config` 解析，标志应用于产物

### C 与 Objective-C 源文件

`build.c_library` 把包内的 C 文件制成静态库，在 macOS 上还可以包含 Objective-C 文件。程序、模块或另一个 C 库可以像链接其他库那样链接它：

```yo
build :: import("std/build");
{ Platform } :: import("std/process");

macos :: (build.platform_of(build.target) == Platform.Macos);

shell :: build.c_library(.{
  name : "shell",
  sources : cond(macos => comptime_list("native/shell_mac.m"), true => comptime_list("native/shell_linux.c")),
  include_dirs : comptime_list("native"),
  c_flags : cond(macos => "-fobjc-arc", true => "")
});
cond(macos => shell.link(build.framework("AppKit")), true => ());

// 导入该模块的一切都会链接这个库：程序、它的测试，以及依赖它的包。
mod :: build.module(.{ name : "default" });
mod.link(shell);
```

模块用 `c_include` 声明这些函数（[FFI.md](./FFI.md)），并通过该库的 `include_dirs` 找到头文件；链接该库的程序的每个 C 单元也是如此。`defines` 与 `c_flags` 只用于该库自己的源文件。

- **每个源文件单独编译**，使用该库自己的 `optimize`；只有当该文件、它包含的某个头文件或它的选项发生变化时才会重新编译。结果是 `yo-out/<target>/lib/lib<name>.a`。
- **源文件是包内的 `.c` 与 `.m` 文件**；绝对路径或 `..` 是错误（E1512）。C++ 也是错误：请用它自己的构建系统构建，为它提供 C 接口，再用 `build.system_library` 链接归档。
- **Objective-C 要求目标是 macOS，并且需要 Apple 的 SDK**，它随 Xcode 以及 Apple 的 Command Line Tools 提供。缺少其中之一时，构建以 E1513 停止。
- **C 像程序一样交叉编译**，使用目标的 C 编译器和 C 库（见[交叉编译](#交叉编译)）。
- 程序的检测器不会作用于该库；在它的 `c_flags` 中写 `-fsanitize=address` 则会。
- **本机的 OpenSSL 可供调用它的 C 代码使用**（前提是 `pkg-config` 或 Homebrew 能找到它），只有确实有代码使用时，程序才会记录对这些库的依赖。在 macOS 上使用 `--cc zig` 时，程序总会记录它们。

`build.framework("AppKit")` 是 macOS 的 framework。把它链接到 C 库或模块时，它会随它们一起到达链接它们的一切。目标不是 macOS 的程序链接 framework 是错误（E1514），因此构建文件要像上面那样先询问平台。

### 使用 `extern "Yo"` 进行跨模块链接

静态库导出的 Yo 函数可以通过 `extern "Yo"` 被其他模块调用。这类似于 Zig 的 `@import` 跨模块机制。

**库模块**（`add.yo`）：

```yo
add :: (fn(a : i32, b : i32) -> i32)(
  a + b
);

export(add);
```

**可执行模块**（`demo.yo`）：

```yo
{ println } :: import("std/fmt");

extern("Yo", add : (fn(a : i32, b : i32) -> i32));

main :: (fn() -> unit)({
  println(unsafe(add(i32(3), i32(4))).to_string());
});

export(main);
```

**构建文件**（`build.yo`）：

```yo
build :: import("std/build");

lib :: build.static_library(.{
  name : "add",
  root : "./add.yo"
});

exe :: build.executable(.{
  name : "demo",
  root : "./demo.yo"
});

exe.link(lib);

install :: build.step("install", "Build all artifacts");
install.depend_on(exe);
install.depend_on(lib);
```

运行 `yo build` 产生：

```
yo-out/
└── x86_64-unknown-linux-gnu/
    ├── bin/
    │   └── demo          ← 可执行文件（调用库中的 add 函数）
    └── lib/
        └── libadd.a      ← 静态库（导出 add 函数）
```

在库模式下，编译器会：

1. 对导出函数使用普通的 C 名称（如 `add` 而非 `fn_yo3818ce2d_id_3_add`）
2. 将所有内部运行时函数标记为 `static`，避免链接时的重复符号
3. 跳过 `main()` 包装函数的生成

你也可以通过 CLI 直接编译静态库：

```bash
yo compile add.yo --static-library -o libadd
yo compile demo.yo --extern libadd.a -o demo
```

## 构建选项

类似 Zig 的 `b.option()`，可以声明用户可配置的构建选项，并通过 CLI 的 `-Dname=value` 设置：

```yo
build :: import("std/build");

// 声明带有默认值的构建选项
strip :: build.option(.{
  name : "strip",
  description : "Strip debug symbols",
  default : "false"
});

opt_level :: build.option(.{
  name : "opt",
  description : "Optimization level",
  default : "debug"
});
```

CLI 用法：

```bash
yo build -Dstrip=true -Dopt=release-fast
yo build run -Dstrip=true
```

如果没有提供 `-D` 标志，则使用默认值。布尔选项省略 `=` 时默认为 `"true"`：

```bash
yo build -Dstrip       # 等同于 -Dstrip=true
```

运行 `yo build --list-options` 可以查看此构建文件声明了哪些选项，包括每个选项的描述、默认值以及当前生效的值：

```
$ yo build --list-options
Available options:
  -Dopt=<value>     Optimization level (default: "debug", now: "release-fast")
  -Dstrip=<value>   Strip debug symbols (default: "false", now: "false")
```

构建文件没有声明的 `-D` 名称会**报错**，而不是被默默忽略——否则 `-Dstrip=true` 里的一个拼写错误看起来就只是构建无视了你。依赖的选项有自己的命名空间：`-D<依赖名>.<选项>=<值>` 会传给该依赖的 `build.option("<选项>")`，该依赖未声明的名称同样报错。

### `BuildOption`

| 字段          | 类型           | 默认值     | 描述             |
| ------------- | -------------- | ---------- | ---------------- |
| `name`        | `comptime_str` | _（必填）_ | 选项名称         |
| `description` | `comptime_str` | _（必填）_ | 帮助文本         |
| `default`     | `comptime_str` | `""`       | 未设置时的默认值 |

## 交叉编译

为另一个目标构建，需要该目标的 C 编译器和 C 库：

- **WebAssembly** 可以在任意宿主机上构建，`wasm32-unknown-emscripten` 使用 `emcc`。
- **Linux** 的 x86_64 和 aarch64（各有 `-gnu` 与 `-musl`）可以用 Yo 自己的工具链 `--cc bundled`
  从任一架构的 Linux 机器上构建（[INSTALL.md](./INSTALL.md#yo-自己的-c-工具链)）。
- 其他目标请在目标自己的操作系统和架构上构建。不使用自带工具链时，`-musl` 目标需要 musl 系统，
  例如 Alpine Linux。

目标用三元组命名。可以在 `build.yo` 中或命令行上指定目标：

### 在 `build.yo` 中

```yo
build.executable(.{
  name : "my-app-wasm",
  root : "./src/main.yo",
  target : build.CompilationTarget.Wasm32_Unknown_Emscripten,
  optimize : build.Optimize.ReleaseSmall
});
```

也可以使用原始目标字符串：

```yo
build.executable(.{
  name : "my-app-wasm",
  root : "./src/main.yo",
  target : "wasm32-unknown-emscripten",
  optimize : build.Optimize.ReleaseSmall
});
```

### 在命令行上

```bash
# 为所有产物覆盖目标
yo build --target wasm32-unknown-emscripten
```

### 支持的目标

| 目标三元组             | 说明                       |
| ---------------------- | -------------------------- |
| `x86_64-unknown-linux-gnu`     | Linux x86-64（glibc）      |
| `x86_64-unknown-linux-musl`    | Linux x86-64（musl，原生） |
| `aarch64-unknown-linux-gnu`    | Linux ARM64                |
| `aarch64-unknown-linux-musl`   | Linux ARM64（musl，原生）  |
| `aarch64-apple-darwin`        | macOS Apple Silicon        |
| `x86_64-apple-darwin`         | macOS Intel                |
| `x86_64-pc-windows-msvc`  | Windows x86-64             |
| `aarch64-pc-windows-msvc` | Windows ARM64              |
| `x86_64-pc-windows-gnullvm` | Windows x86-64 (mingw-w64) |
| `aarch64-pc-windows-gnullvm` | Windows ARM64 (mingw-w64) |
| `wasm32-unknown-emscripten`    | WebAssembly（Emscripten）  |
| `wasm32-wasip1`          | WebAssembly（独立 WASI）   |

目标名与 Rust 的拼写完全一致——没有缩写或别名；无法识别的拼写会被拒绝，并列出支持的目标。

### WASM Emscripten 环境

通过 `yo build` 构建 `wasm32-unknown-emscripten` 目标时，默认输出为**浏览器**环境：

- 输出为 `.html` + `.js` + `.wasm`（完整的浏览器页面）
- **不**添加 `-sNODERAWFS`（该选项使用 `require('fs')`，浏览器中不存在）
- 始终添加 `-sEMULATE_FUNCTION_POINTER_CASTS=1`（代码生成所需）
- 通过 `system_library()` 声明的系统库以 `-l<name>` 形式传递给 emcc（跳过 pkg-config/vcpkg 宿主平台解析）

#### 输出格式自动检测

主输出文件的扩展名会自动确定：

| C 标志           | 主输出文件 | 附加文件        | 使用场景                   |
| ---------------- | ---------- | --------------- | -------------------------- |
| （默认）         | `.html`    | `.js` + `.wasm` | 浏览器应用（GitHub Pages） |
| `-sMODULARIZE=1` | `.js`      | `.wasm`         | JS 模块（库/打包工具）     |

- **`.html`（默认）：** emcc 会生成浏览器外壳页面，同时生成 `.js` 胶水代码和 `.wasm` 二进制文件。适用于独立 Web 应用和 GitHub Pages 部署。
- **`.js`（使用 `-sMODULARIZE`）：** emcc 的 `-sMODULARIZE` 标志与 `.html` 输出不兼容，因此构建系统会自动切换为 `.js` 输出。适用于将输出作为 JavaScript 模块使用的场景（如打包工具、动态导入或自定义 HTML 页面）。

通过 `yo build run` 运行 WASM 构件时，无论主输出文件是 `.html` 还是 `.js`，构建系统始终使用 Node.js 执行 `.js` 文件。

要运行输出文件，需使用本地 HTTP 服务器（WASM 需要 HTTP，不支持 `file://`）：

```bash
cd yo-out/wasm32-unknown-emscripten/bin
python -m http.server 8080
# 打开 http://localhost:8080/my-project.html
```

如需 Node.js 执行环境（如无界面/服务端 WASM），可手动添加标志：

```yo
exe_wasm.add_c_flags("-sNODERAWFS=1");
```

> **注意：** `yo test --cc emcc` 始终使用 Node.js 模式（`-sNODERAWFS=1`），因为测试通过 Node 运行。

### 代码中的平台检测

使用 `std/process` 编写平台相关代码：

```yo
{ platform, arch, Platform, Arch } :: import("std/process");

cond(
  (platform == Platform.Linux) => { /* Linux 专用 */ },
  (platform == Platform.Macos) => { /* macOS 专用 */ },
  (platform == Platform.Emscripten) => { /* Emscripten WASM */ },
  (platform == Platform.Wasi) => { /* 独立 WASI */ },
  true => { /* 回退 */ }
);
```

交叉编译时，`platform` 和 `arch` 返回的是**目标**平台而非宿主平台。在 `build.yo` 自身中，它们是宿主平台的：构建文件在宿主上运行，与 `--target` 无关。构建文件应当询问 `build.target`（本次构建所面向的三元组）以及 `build.platform_of(triple)`（三元组的 `Platform`）：

```yo
build :: import("std/build");
{ Platform } :: import("std/process");

windows :: (build.platform_of(build.target) == Platform.Windows);
app :: build.executable(.{ name : cond(windows => "viewer-windows", true => "viewer"), root : "./src/main.yo" });
```

自身带有 `target` 的产物面向它自己的目标，除非给出了 `--target`：`build.target` 是命令行的目标。

## `yo build` 参考

```
yo build [steps] [options]

Arguments:
  steps                  要运行的命名步骤（默认：install）

Options:
  --build-file <path>    构建文件路径（默认：./build.yo）
  --target <triple>      为所有产物覆盖目标
  --sysroot <path>       交叉编译的 sysroot 目录
  --backend <c|llvm>     每个步骤的后端（默认 c；见 INSTALL.md 的“C 还是 LLVM IR”）
  --cc <compiler>        C 编译器：clang, gcc, zig, cc, emcc, bundled
  --verbose, -v          详细构建输出
  --dry-run              解析构建图并打印，不执行任何构建
  --list-options         列出此构建文件声明的选项
  -D<name>=<value>       设置构建文件声明的选项
  -p, --package <name>   构建该工作区成员
  --summary              打印构建摘要树
  -j, --jobs <N>         同一 DAG 层级最多同时运行 N 个节点（默认 1）
  --list-steps           列出可用的构建步骤
  --locked               若解析依赖会改动 yo.lock 则失败
  --offline              若抓取依赖需要联网则失败（亦可设 YO_OFFLINE=1）
  --frozen               同时 --locked 与 --offline
  --proved-checks <keep|erase>  erase：从每个产物中省去已证明的检查（默认：keep）
  --no-cache             全部重新构建，不使用任何缓存
  --watch                源码变化时重新构建
  --poll-ms <ms>         监听轮询间隔（默认 200）
  --profile              配合 --watch：每轮输出一行，包含该轮耗时
```

### 增量构建

只有当某个**输入**发生变化时，产物才会重新编译。输入就是上一次编译真正打开过的
文件——它到达的每一个 `.yo` 模块和项目的每一个 C 头文件，仅此而已——再加上该次编译自身的参数列表、编译器
版本、编译器可执行文件本身（路径、大小与修改时间）、项目的 `yo.toml` 与 `yo.lock`，以及产物所链接
的一切的字节：它的 C 选项中写出的每个 C 源文件连同其打开的项目头文件、交给它的每个静态库归档，以及它链接的每个共享库。改动被链接库
的源码会重建该库，变化后的归档会让链接它的每个可执行文件重新链接。

子编译进程用 `yo compile --emit-deps <file>` 记录这份清单，每行一个路径，写在产物
旁边（`<output>.deps`）。下一次构建只对这些文件求哈希；若哈希与记录的
`<output>.inputs-sha256` 一致且产物仍然存在，就打印

```
  (cached: inputs unchanged, skipping compile)
```

新的输入不可能凭空出现而旧输入毫无变化——总得有谁 import 它，而那个 importer 已经
在清单里——所以上一次构建的清单足以决定这一次。产物的首次构建还没有清单，会退回到
对项目下所有 `.yo` 以及整个标准库求哈希；记录的输入中有文件已被删除时同样如此。

`yo build --no-cache`（或 `YO_BUILD_NO_CACHE=1`）会跳过整套机制：不做任何哈希，每个产物都重新编译。

### 各检出共享构建结果

同一仓库的两个检出（例如两个 git worktree）无论位于哪里，都生成相同的 C 和相同的程序。因此其中一个
已经做过的构建，另一个不会再做：`yo build` 与 `yo compile` 把完成的程序和库保存在 `<cache>/objects/`，
在那里找到自己结果的编译会打印

```
Copied the same build from the shared cache
```

只有当以下各项都与当时相同，构建才会被再次使用：编译器、选项、每个模块、清单、C 头文件与被链接文件的
内容、C 编译器与链接器，以及它们读取的环境变量。只有少数文件不同的检出只会重新编译发生变化的 C 单元
（使用 `--emit-chunks` 时）。

不共享的有：面向 Windows 和 wasm 的交叉构建、使用 `zig` 或 `emcc` 的构建，以及 macOS 上带调试信息的构建。
来自缓存的构建会再次打印它的警告。带调试信息的构建只在同一目录内共享，因为调试信息中写有该目录。
当编译器从已求值的标准库（`std.img`，见 [INSTALL.md](./INSTALL.md)）开始时，小程序（C 不足
1 MB，使用 `--optimize` 时不足 512 KB）不会共享：重新编译它比再次找到它更快。

缓存保持在 1 GB 以内：构建最多每小时清理一次，删除最久未使用的内容。`YO_CACHE_MAX=<兆字节>` 设置其他
上限。`yo cache clean` 清空它，`--no-cache` 既不读取也不写入它。

### 监听模式

`yo build --watch` 先把请求的步骤跑一遍，然后轮询项目的 `.yo` 文件（`--poll-ms`，默认
200 毫秒），每次变化后重新运行这些步骤。每一轮都是一个独立的进程，做的事和参数相同的
`yo build` 一样：重新求值项目，写出相同的 C；记录的输入没有变化的产物会像上一节那样被跳过。
某一轮失败时会打印错误，监听继续进行。Ctrl-C 会结束监听以及正在运行的那一轮。

从第二轮起，构建比不带 `--watch` 时更快：监听进程会求值项目用到的标准库模块，每一轮都从这些
已求值的模块开始。以下情况除外：Windows、`target` 不是本机的产物、依赖包的产物，以及使用
`--report` 或 `--proved-checks erase` 时。

监听的文件包括：当前目录下的 `.yo` 文件（含 `build.yo`，但不含 `vendor/`、`node_modules/` 和
`.git/` 里的文件）；`yo.toml` 和 `yo.lock`；以及编译读取的其他所有文件：`comptime_read_file` 的
文件、依赖的模块、标准库。每一轮都会重新列出这些文件，所以新增的文件从下一轮起就会被监听；某一轮
运行期间所做的编辑会触发新的一轮。标准库文件发生变化时，监听会重新启动。修改 C 头文件不会触发新的
一轮，但下一轮会看到这个修改。

`--profile` 每轮打印一行 `profile: watch round N <ms>`。监听进程保留的标准库内容不会随轮数增长。

### 分块 C 输出

`yo compile` 默认只输出一个 C 文件。`--emit-chunks <n|auto>` 把输出的 C 切成 `n` 个
翻译单元并行编译（`--jobs <n>`；`auto` 根据输出大小和核心数选择数量，`YO_JOBS`
可以覆盖）。没有显式给出 `--jobs` 时，任务数还会被限制，使同时运行的 C 编译器
占用不超过物理内存的一半（Linux 上若 cgroup 限制更低则以它为准），在 Linux 上也不超过当前空闲的内存；
`YO_ASSUME_MEMORY_MB=<n>` 设置这个上限所用的内存数值。目标文件保存在 `<cache>/objects/`，供所有检出使用，
所以再次编译一个改动过的程序时，只有 C 发生变化的单元会重新编译；改变 C 头文件、标志或 C 编译器则全部重新编译：

```
chunks: 10 unit(s), 7 cached, 3 to compile (jobs=8)
```

单元默认按 C 名称分组；`--chunk-by module` 把一个模块的函数放进同一个单元，这样
一处函数体改动只弄脏一个单元。`--emit-chunks` 在任何高于 0 的 `--optimize` 级别下与 LTO 配对
（clang 用 `-flto=thin`，gcc 用 `-flto`）；`--no-chunk-lto` 可以退出。在 `-O0` 下分块并行编译比单文件快约三倍，运行时行为
完全一致。在 `-O2` 下，ThinLTO 链接占了大部分工作：clang 能找到 `lld` 时就使用它，在内存允许的所有核心上运行，
并把结果保存在 `<cache>/objects/`；如果改动的单元有许多其他单元从中取用函数，链接就要重新做一遍。所以分块适合
在多核机器上构建大程序，对小程序收益很小。`--no-cache` 同样会禁用这些缓存。

`--chunk-fallback` 让分块变成一种意愿：使用 gcc，或者 clang 没有能读取 LLVM bitcode 的链接器时，程序是一个 C
文件，并有一行说明原因。`yo build` 对设置了 `emit_chunks` 的产物会传递它。

### 读取环境变量：`build.env`

构建文件可以读取环境变量，其他任何地方都不行：

```yo
build :: import("std/build");

ci :: build.env_is_set("CI");
pkgpath :: build.env("PKG_CONFIG_PATH", "");
```

| | |
| --- | --- |
| `build.env(name, fallback)` | 变量的值；未设置时为 `fallback` |
| `build.env_is_set(name)` | 变量是否存在——否则「值恰好等于 fallback」与「未设置」无法区分 |

**优先使用 `build.option` 与 `-Dname=value`。** option 是显式声明的，会被
`yo build --list-options` 列出，也会体现在产生该次构建的命令里。只有在确实属于
环境的场景才用 `env`：CI 检测、`PKG_CONFIG_PATH`、依赖具体机器的默认值。

两条保证使它足够安全：

- **只有构建文件能读。** 普通模块若读取环境，在 `yo build`、`yo check`、
  `yo test` 和编辑器下会表示不同的程序，因此该 builtin 在其他任何位置都是编译
  错误——错误信息会指出改用 `-D`。
- **每次读取都是输入。** 变量名与取值会并入产物的输入指纹，因此构建文件所依赖的
  变量一旦变化就会重新构建，而不是沿用过期产物。`env_is_set` 探测同样计入：
  变量是否存在正是该次构建所依据的条件。

## `yo init` 参考

```
yo init [dir] [options]

Arguments:
  dir                    要初始化的目录（默认：.）

Options:
  --name <name>          项目名称（默认：目录名），写成 kebab-case
                         （my_App → my-app）
```

创建以下文件：

- `yo.toml` — 包清单：`[package]` 的名称与版本、`[modules] default = "src/lib.yo"`、一个空的 `[dependencies]` 表
- `build.yo` — 构建配置
- `src/main.yo` — 可执行文件入口
- `src/lib.yo` — 库代码
- `tests/main.test.yo`、`tests/lib.test.yo` — 测试文件
- `.gitignore`、`.gitattributes`（所有检出都使用 LF 行尾）、`README.md`

随后会写入两个面向 AI 编码代理的入口文件，均仅在不存在时创建：

- `AGENTS.md` — 工具链配方，第一条命令是 `yo context`（与版本匹配的语言指南包）
- `CLAUDE.md` — 只有一行 `@AGENTS.md`，因为 Claude Code 读取 `CLAUDE.md` 而不是 `AGENTS.md`

## 多目标构建

可以在单个 `build.yo` 中定义针对不同目标的多个产物：

```yo
build :: import("std/build");

// 模块定义
// 原生构建
native :: build.executable(.{
  name : "my-app",
  root : "./src/main.yo",
  optimize : build.Optimize.ReleaseFast
});

// WASM 构建（Emscripten）
wasm :: build.executable(.{
  name : "my-app-wasm",
  root : "./src/main.yo",
  target : build.CompilationTarget.Wasm32_Unknown_Emscripten,
  optimize : build.Optimize.ReleaseSmall
});

// 每个产物的 C 标志——适用于 Emscripten 特定的链接器设置
wasm.add_c_flags("-sASYNCIFY -DPLATFORM_WEB");

run_native :: build.run(native);

install :: build.step("install", "Build all targets");
install.depend_on(native);
install.depend_on(wasm);

run_step :: build.step("run", "Run native build");
run_step.depend_on(run_native);
```

## 工作空间（workspace）

同一个仓库中的多个包，共享一次检出：

```toml
# 仓库根目录的 yo.toml
[package]
name = "my-project"
version = "0.1.0"

[workspace]
members = ["packages/*", "examples/demo"]
```

每个成员都是普通的包，拥有自己的 `yo.toml` 与 `build.yo`；成员之间通过路径依赖
互相引用（`core = { path = "../core" }`）。

| | |
| --- | --- |
| `yo build -p <name>` | 构建某一个成员，效果等同于先 `cd` 进去再构建 |
| `yo test --workspace` | 一次运行所有成员的测试，只输出一份汇总 |

成员用其 `[package] name` 指定，而不是目录名——其他地方（`import("name")`、
`build.dependency("name")`）称呼一个成员时用的也是这个名字。指定不存在的名字时，
错误信息会列出实际存在的成员。

**成员模式**是相对路径，且只允许在**最后一段**使用 `*`：

- `examples/demo`——字面路径。它必须存在且含有 `yo.toml`，否则构建报错并指出该
  模式；成员列表里的拼写错误不应该悄悄地构建出一个更小的工作空间。
- `packages/*`——`packages/` 下所有含 `yo.toml` 的目录。glob 匹配不到任何内容不是
  错误（空的 `packages/` 是合法状态），匹配到但没有清单的目录会被跳过而不报错——
  glob 本身就是一个过滤器。

只有最后一段可以使用 glob，并且模式不能是绝对路径、也不能包含 `..`：成员是指向
工作空间**内部**的路径，这两种写法都会把成员放到根目录之外。

成员按排序后的顺序访问，因此构建与测试的输出在各平台间保持稳定（原始目录顺序并
不稳定）。

## 构建中的契约

`yo build` 把它所构建的包的每个模块视为自身的模块：包根（最近的 `yo.toml` 所在目录）下的
每个模块，不含 std、依赖，以及位于自带 `yo.toml` 的嵌套包中的模块（每个产物的编译都会收到
`--verify-package <root>`）。能运行的子句会在构建出的程序中断言。不能运行的子句（见
[FORMAL_VERIFICATION.md](FORMAL_VERIFICATION.md)）会做类型检查并计数，构建为所有产物打印
一份报告，两个产物共享的子句只计一次，并列出前五个：

```text
contracts: 2 clause(s) unchecked — nothing checks them at run time, and no command proves them in this release
  fn@src/table.yo:12 ensures#0
  fn@src/table.yo:40 decreases
```

`yo build --report` 还会尝试证明包中运行的检查，并用一行说明证明了多少
（[FORMAL_VERIFICATION.md](FORMAL_VERIFICATION.md#证明了什么)）。构建产物不变，也没有构建会调用外部求解器。
`yo build --proved-checks erase` 会从每个产物中省去已证明的检查
（[哪些省去，哪些保留](FORMAL_VERIFICATION.md#省去已证明的检查--proved-checks-erase)）。依赖的子句属于它自己的包：使用方断言其中能运行的子句，不计数任何子句。

## 依赖管理

依赖在包清单 `yo.toml` 中声明——它是数据而不是代码：任何工具都能在不运行任何东西的情况下读取它，`yo add` / `yo remove` 原地编辑它并保留你的注释和格式。

```toml
[package]
name = "tetris-yo"
version = "0.3.0"
description = "Tetris in Yo"
license = "MIT"

[modules]                     # 导入方可写 `import("tetris-yo")` / `import("tetris-yo/board")`
default = "src/lib.yo"
board   = "src/board.yo"

[dependencies]
raylib-yo = { git = "https://github.com/shd101wyy/raylib-yo", version = "^0.0.8" }
json-yo   = { git = "https://github.com/user/json-yo", tag = "v1.2.0" }
utils     = { git = "https://github.com/user/mono", version = "~2.1", path = "packages/utils" }
mylib     = { path = "../mylib" }

[dev-dependencies]            # 只供本包自己的测试使用；不会传播给依赖方
snapshot  = { git = "https://github.com/user/snapshot-yo", version = "^0.4" }
```

### `[package]`

| 键            | 说明                                                             |
| ------------- | ---------------------------------------------------------------- |
| `name`        | 包名——导入方在 `import("name")` 中写的名字。必填。使用 kebab-case（`markdown-yo`、`my-project`）；`-` 与 `_` 是不同的名字；包内的模块文件名也使用 kebab-case。只接受 `[A-Za-z0-9_-]`（E1506） |
| `version`     | 本包的语义化版本（发布标签 `vX.Y.Z` 所携带的版本）                 |
| `description` | 自由文本                                                         |
| `license`     | SPDX 标识符                                                      |
| `yo`          | 最低编译器版本（与 `.yo-version` 对应）                           |

#### 在构建文件中读取 `[package]`：`build.manifest()`

`build.manifest()` 返回正在求值的构建文件旁边那个 `yo.toml` 的 `[package]`
表，类型为带 `name` 和 `version` 的 `Manifest`，这样产物或步骤可以直接用清单
中的名字，而不必重复书写：

```yo
build :: import("std/build");

exe :: build.executable(.{ name : build.manifest().name, root : "./src/main.yo" });

install :: build.step("install", build.manifest().version);
install.depend_on(exe);
```

清单未设置的字段读作 `""`。在依赖自己的 `build.yo` 中，`build.manifest()`
是该依赖的 `[package]` 表，而不是项目的。

### 依赖条目

一个依赖是一个表键（它的导入名，即包名：按约定使用 kebab-case，只能包含 `[A-Za-z0-9_-]`，E1506）加一个内联表：

| 键        | 含义                                                                                     |
| --------- | ---------------------------------------------------------------------------------------- |
| `git`     | 仓库 URL——`https://…`、`git@host:path`、`ssh://…`，或 git 接受的本地路径                  |
| `version` | 覆盖仓库 `vX.Y.Z` 标签的 semver 范围；`yo install` 选取满足范围的最高标签                  |
| `tag`     | 一个精确标签                                                                             |
| `branch`  | 一个分支，在 `yo.lock` 中锁定到某个提交，只由 `yo update` 移动                             |
| `rev`     | 一个精确提交                                                                             |
| `path`    | 与 `git` 同用：包在仓库内的目录。单独使用：本地路径依赖（相对于 `yo.toml`）                 |

git 条目最多锁定 `version` / `tag` / `branch` / `rev` 之一；只有 `git` 时跟随远端默认分支。其他任何键都是错误——拼写错误永远不会悄悄变成"默认分支"。

同一远端的两种写法指同一个包：协议名与主机名按小写比较，末尾的 `/` 以及随后的 `.git` 被忽略，因此 `https://GitHub.com/user/repo.git/` 与 `https://github.com/user/repo` 共用一个锁条目、一个镜像和一份标签列表。本地路径保留其 `.git`（在本地，`x.git` 与 `x` 可能是两个不同的目录）。

### 版本范围

范围语法与 Cargo 相同：

| 范围              | 接受                                                                       |
| ----------------- | -------------------------------------------------------------------------- |
| `^1.2.3`、`1.2.3` | `>=1.2.3, <2.0.0`（`0.x`：`^0.2.3` 是 `<0.3.0`，`^0.0.3` 恰好是 `0.0.3`） |
| `~1.2.3`          | `>=1.2.3, <1.3.0`                                                          |
| `=1.2.3`          | 恰好 `1.2.3`                                                               |
| `>=1.2, <2`       | 用 `,` 连接的比较器（必须全部成立）                                        |
| `1.*`、`1.2.*`、`*` | 该主版本 / 次版本系列，任意版本                                            |

预发布标签（`v1.0.0-rc.1`）也是版本，但只有当范围指名了同一 `major.minor.patch` 的预发布版本时才接受（`^1.0.0-rc.1` 接受 `v1.0.0-rc.2` 和 `v1.0.0`；`^1.0.0` 永远不接受 `v1.5.0-beta.1`）。

### 添加依赖：`yo add`

```bash
yo add shd101wyy/raylib-yo        # 最新发布标签，写成 version = "^X.Y.Z"
yo add user/json-yo@^1.2          # 一个范围
yo add user/json-yo@v1.2.0        # 一个精确标签
yo add codeberg.org/user/repo     # 任意主机，写作 host/owner/repo；https://… 与 git@host:path 也可以
yo add user/mono --path packages/utils --name utils   # 仓库内的一个包
yo add user/tool --branch main    # 跟随分支
yo add user/tool --rev 0123abcd   # 锁定提交
yo add ./libs/mylib               # 本地路径依赖
yo add user/snapshot-yo --dev     # 写入 [dev-dependencies]
```

`yo add` 连同新依赖一起解析并抓取全部 git 依赖，写入 `yo.lock`，再把条目原地写入 `yo.toml`（保留注释与格式）。解析或抓取失败时，两个文件都保持原样。不带 `@…` 时用 `git ls-remote --tags` 查找最新发布标签并写成 caret 范围；没有发布标签的仓库按名字锁定到默认分支。导入名默认是仓库（或目录）名——用 `--name` 覆盖。

`yo remove <name>` 删除条目并剪除 `yo.lock`。

### 安装与更新：`yo install`、`yo update`

```bash
yo install            # 解析依赖图，抓取 yo.toml 声明的依赖，写入 yo.lock
yo install --locked   # CI：若 yo.lock 会改动则失败
yo install --frozen   # --locked 加 --offline：不能改动，也不能下载
yo update             # 在范围内 / 到分支最新提交重新解析全部依赖
yo update raylib-yo   # 只更新一个
yo update --latest    # 并把 yo.toml 中的每个版本范围提升到最新发布版
```

`yo install` 运行**解析器**：从 `yo.toml` 出发遍历依赖图——每个抓取到的包自己的 `yo.toml` 也会读取，因此依赖的依赖以各自的名字加入图——并为**每个包决定一个 ref**，同时满足所有对它的需求。`version` 范围选取落在所有指名该包的范围之内的最高标签；`tag`/`rev`/`branch` 即其本身，且每个需求方必须以同样的方式锁定（是版本号的 `tag` 还必须落在范围内）。两个需求方无法共用一个 ref 时报错并同时点名：

```
Error: no tag of https://github.com/user/utils satisfies every requirement on "utils":
  - <root> requires version "^2"
  - json-yo requires version "^1"
```

每个项目一个扁平的导入命名空间，意味着每个依赖名只有一个版本，因此请锁定其中一个（`tag = "…"`）或放宽另一个的范围。选出的源码树抓取到全局缓存（每个包只抓一个提交，互不依赖的包同时抓取），并记录到 `yo.lock`。仍满足所有需求的锁条目**不访问网络**直接复用，因此新克隆的项目运行 `yo install` 就能得到记录的提交；`yo update` 才会移动它们。对声明了依赖或带有 `yo.lock` 的项目，`yo build` 每次构建都运行同一套解析：仍满足 `yo.toml` 的锁不访问网络直接使用，变化了的清单会被重新解析并改写锁（与 `yo install` 相同），缓存缺失的依赖会被抓取。

| 标志 | 含义 |
| --- | --- |
| `--locked` | 若解析会改动 `yo.lock` 则失败（rc 1，打印差异）——用于 CI，锁的漂移应当被评审，而不是静默更新 |
| `--offline` | 若解析需要联网（标签列表、提交、缓存缺失的克隆）则失败 |
| `--frozen` | 两者兼有 |
| `yo update --latest` | 解析前查找每个指名依赖的最新发布版，若在当前 `version` 范围之外，则把 `yo.toml` 中的范围提升为 `^X.Y.Z`；解析或抓取失败时该文件保持原样 |

`yo build` 也接受 `--locked`、`--offline` 和 `--frozen`，含义相同：`yo.lock` 不再满足 `yo.toml` 时，`yo build --locked` 以 E1503 失败，与 `yo install --locked` 完全一致。

`yo.lock` 记录解析出的依赖图——请提交到版本控制。不再被任何包依赖的条目会在下一次 `yo install` 时剪除。

#### 认证与重试

git 依赖需要 `PATH` 中有 `git`；路径依赖不需要。`yo` 运行 `git` 时禁用了交互提示，因此要求登录的远端会直接失败，而不是等待输入。对于 HTTPS 远端，只要环境中设置了令牌，`yo` 就会发送它：

| 变量 | 发送给 |
| --- | --- |
| `YO_GIT_TOKEN_<HOST>` | 该主机；`<HOST>` 是主机名的大写形式，其余字符都写作 `_`（`codeberg.org` 对应 `YO_GIT_TOKEN_CODEBERG_ORG`） |
| `GITHUB_TOKEN`，其次 `GH_TOKEN` | `github.com`（在 GitHub Actions 中，于该步骤的 `env` 写 `GITHUB_TOKEN: ${{ github.token }}`） |

令牌以 `Authorization` 请求头经由环境变量交给 `git`，从不出现在命令行上，任何消息都不会打印它。仍然要求登录的远端会以 E1501 失败。未发送令牌时，消息会说明仓库不存在或是私有的，以及应设置哪个变量：对于匿名请求，GitHub 在这两种情况下的回答相同。已发送令牌时，消息会说明远端拒绝了它。ssh 地址（`git@github.com:user/repo.git`）则改用你的 ssh 密钥。你自己的 git 配置（凭据助手、`url.<base>.insteadOf`）仍然生效。因其他原因失败的网络抓取会在两秒后再试一次。

#### CI 中的依赖

提交了 `yo.lock` 且存储已有内容时，`yo install --locked` 完全不访问网络：每棵锁定的源码树都按哈希在存储中找到，并在那里重新哈希。因此在多次运行之间缓存存储（以 `yo.lock` 为键），就能让全新的运行器不再克隆任何仓库。在 GitHub Actions 中：

```text
- uses: actions/cache@v4
  with:
    path: |
      ~/.cache/yo/store
      ~/AppData/Local/yo/cache/store
    key: yo-store-${{ runner.os }}-${{ hashFiles('yo.lock') }}
    restore-keys: yo-store-${{ runner.os }}-
- run: yo install --locked
  env:
    GITHUB_TOKEN: ${{ github.token }}
```

恢复出的源码树若与其名字的哈希不符，会被重新抓取，所以过期或损坏的缓存只会多花一次抓取，绝不会造成错误的构建。第二个路径是 Windows 的默认缓存根目录；设置了 `YO_CACHE_DIR` 时，请改为缓存 `$YO_CACHE_DIR/store`（`yo cache path` 会打印缓存根目录）。

### 路径依赖（本地）

```toml
[dependencies]
mylib = { path = "../mylib" }
```

路径相对于 `yo.toml`。不抓取也不锁定：源码直接从原处读取，`../mylib` 中的修改在下次构建时生效。`yo add ./relative/path` 无论你如何输入，都以相对于 `yo.toml` 的形式写入条目。

### 导入依赖

```yo
mylib :: import("mylib"); // 依赖的默认模块
{ triple } :: import("mylib/extra"); // 命名模块，或默认根文件旁的同级文件
```

对依赖 `name`，`import("name")` 解析为：

1. 它的 `yo.toml` `[modules] default`（如果依赖有清单并声明了它）；
2. 否则依次为其目录中的 `src/lib.yo`、`index.yo`、`<name>.yo`。

`import("name/sub")` 是依赖声明的 `[modules] sub`，否则是默认根旁的 `sub.yo`。没有 `yo.toml` 的依赖也可以——按惯例根文件解析，且它没有自己的依赖。

解析在**每个**命令中都由清单驱动：编译器在被编译文件所在目录及以上找到最近的 `yo.toml`，读取闭包——项目自己的 `[modules]`、每个依赖以其名称暴露的模块，以及传递地每个依赖以**它们的**名称暴露的依赖——并在任何 `import` 求值之前完成名称映射。因此 `yo check src/main.yo`、`yo test ./tests`、`yo doc` 和 LSP 看到的导入与 `yo build` 相同。每个项目一个扁平命名空间：同一导入名指向两个不同文件是错误，并会报出两者。已声明但尚未抓取的依赖以 `import("x"): git dependency "x" is not installed — run \`yo install\`` 失败，而不是"module not found"。

在 `yo build` 下，运行器把同一映射写到 `yo-out/<target>/<kind>/<artifact>.imports`，并以 `--imports <file>` 传给子编译（该标志也可手工使用：每行一个 `name=/abs/root.yo`）。

### 传递依赖

每个依赖自己的 `yo.toml` 也会被读取，因此它的依赖可由它的模块按名称导入，整个闭包作为一组抓取；依赖的 git 依赖记录在根项目的 `yo.lock` 中。依赖的 `[dev-dependencies]` 是它自己的事，不会被解析。对某个包的每一项需求——根项目的和各依赖的——由解析器统一为一个 ref（见[安装与更新](#安装与更新yo-installyo-update)）：落在所有范围内的最高标签，或它们一致同意的那个锁定；两个包用同一个名字指向两个**不同**仓库是错误，并同时点名两个需求方（`dependency name "x" refers to two different packages: …`）。

### 依赖产物与 `build.dependency`

`build.dependency("name")` 返回 `yo.toml` 中已声明依赖的句柄——名称必须是清单声明的，否则构建失败。其 `.module("x")` 指名依赖的某个模块（以传播它链接的库），`.artifact("lib")` 指名依赖 `build.yo` 定义的静态库或 C 库：

```yo
build :: import("std/build");

dep :: build.dependency("dep_lib");
add_lib :: dep.artifact("add"); // dep_lib 的 build.yo 中的一个 build.static_library
exe :: build.executable(.{ name : "demo", root : "./src/main.yo" });
exe.link(add_lib);
```

为此，依赖自己的 `build.yo` 会被求值——在独立的注册表中求值，因此它的产物不会变成你的产物——被命名的静态库像其他产物一样构建，且排在链接它的产物之前：

```
Building dep_lib → yo-out/<target>/deps/dep_lib/lib/libadd.a
Building demo    → yo-out/<target>/bin/demo
```

依赖的产物是从**依赖所在目录**构建的：它的 `root` 相对于该包，编译时用的是该包自己 `yo.toml` 的闭包（它的模块与它的依赖，而不是你的），输出落在 `deps/<包名>/` 下，因此两个包可以定义同名的库。命令行上的 `-D<依赖名>.<选项>=<值>` 会去掉前缀后传给该依赖的 `build.option("<选项>")`；你自己的 `-D` 选项对它不可见。若依赖没有 `build.yo`，或它的构建文件没有定义同名产物，构建会直接报错说明；`.artifact()` 接受静态库和 C 库。

依赖自己的构建文件附加到某个模块的库会随该模块的导入一起生效，其中的 C 库同样构建在 `deps/<包名>/` 下，这里不需要写任何内容。`.module("x").link(sys)` 则把本构建文件中声明的另一个系统库附加到依赖的模块 `x`。静态库所需的系统库由链接该静态库的构件来链接。

### 全局缓存

依赖全局存储，每个不同的源码树只存一份，因此两个项目（或内容相同的两个提交）共享同一份拷贝：

```bash
# 显示缓存位置
yo cache path           # 例如 ~/.cache/yo

# 删除依赖存储（包树、镜像、标签列表）；已缓存的 Yo 版本保留
yo cache clean

# 只删除不再被任何已记录项目的 yo.lock 引用的内容
yo cache gc
```

缓存根目录下的布局：

```
~/.cache/yo/
├── store/sha256/<hash>/          # 每个内容哈希（锁的 `integrity`）一棵提取出的包树，只读
├── store/sha256/<hash>.verified  # 完整哈希确认该树之后写入
├── git/<sha256(url)>.git/        # 每个远端一个裸仓库，保存从它抓取的提交
├── git/<sha256(url)>.lock        # 从同一远端抓取的两个 install 轮流持有的锁
├── index/<sha256(url)>.tags      # 每个远端最近一次 `git ls-remote --tags` 的结果（--offline 下的标签来源）
├── objects/                      # 编译好的 C 单元与完成的构建，由所有检出共享，不超过 1 GB（`YO_CACHE_MAX`）
├── store.lock                    # 把源码树重命名进存储时持有的锁
├── projects                      # 运行过 `yo install` 的所有项目——`yo cache gc` 据此保留
└── versions/                     # 已缓存的 Yo 工具链（`yo version`）
```

包树的名字**就是**它的内容哈希，因此 `import("dep")` 只凭 `yo.lock` 就能解析（`integrity` → `store/sha256/<hash>`），新克隆的项目 `yo build` 不访问网络就能找到锁记录的一切，而内容漂移的树不再对应它的名字。`yo build` 还会把 `yo-out/deps/<name>` 链接到每个依赖的存储树，让编辑器能通过稳定路径打开依赖源码（是输出而非输入；Windows 上不创建）。

**解析顺序：**

1. `$YO_CACHE_DIR`（环境变量）
2. `$XDG_CACHE_HOME/yo`（XDG 标准）
3. `~/.cache/yo`（Linux/macOS 默认）
4. `%LOCALAPPDATA%\yo\cache`（Windows 默认）

设为空字符串的变量视为未设置。

### 缓存完整性

`yo.lock`（格式版本 3）记录解析出的依赖图——每个直接或传递依赖一个 `[[package]]`，附带源码树的**完整性哈希**：

```toml
# yo.lock — generated by `yo add` / `yo install` / `yo update`; commit this file.
version = 3

[[package]]
name = "json-yo"
version = "1.2.0"
source = "git+https://github.com/user/json-yo#v1.2.0"
commit = "abc123..."
integrity = "yo1-sha256-7c19c1..."
size = 412345
dependencies = ["utils"]

[[package]]
name = "mylib"
source = "path+../mylib"

[[package]]
name = "utils"
version = "2.1.3"
source = "git+https://github.com/user/mono#v2.1.3"
commit = "def456..."
integrity = "yo1-sha256-9a0b2e..."
size = 88120
```

`source` 是 `git+<url>#<ref>` 或 `path+<相对 yo.toml 的路径>`；`version` 是所选标签的语义化版本（分支、提交或路径没有）；`dependencies` 列出该包自己的依赖名；`size` 是参与哈希的源码树字节数。路径包没有提交和哈希——它是实时的。文件的 `version` 是 3；其他版本的锁不会被读取，由 `yo install` 重新生成。

1. **抓取时** — `yo install` 只把需要的那一个提交抓进远端的裸仓库（`git fetch --depth 1 <url> <commit>`；不肯按 id 发送提交的服务器则改为完整抓取其分支与标签），在存储旁以临时名字检出源码树，对它做哈希（见下文），再重命名为 `store/sha256/<hash>`，设为只读（文件与目录，与 Go 的模块缓存相同）并写入 `.verified` 标记。该哈希就是锁条目的 `integrity`。抓到的树哈希与锁不符则是完整性错误——依赖的历史被重写了，`yo update <name>` 是接受新树的方式。

2. **每次使用时** — 复用锁条目的包按哈希查找，存储树每次都会重新哈希，`yo install` 如此，每次 `yo build` 也如此（`.verified` 标记只说明该树落地时哈希正确）。不再对应其名字的树在落地后被写入过：`yo install` 会删除并重新抓取它；`yo build` 则以 E1504 和修复命令（`yo install`）停止，而不是编译被改动的源码。重新哈希一个 3.7 MB 的依赖（markdown-yo，134 个文件）约耗 60 ms CPU。`yo cache clean` 与 `yo cache gc` 删除树之前会恢复写权限；手工删除时请先 `chmod -R u+w`。

**哈希**（`yo1-sha256-…`）的构造方式与 Go 的 `h1:` 模块哈希相同：每个文件一行 `<文件字节的 SHA-256>  <路径>\n`，各行按路径（字节序）排序，再对这些行求 SHA-256。每个文件都计入，包括点目录下的文件，字节原样计入；仓库中的符号链接检出为一个内容是其目标的普通文件。权限位不计入，存储树也不保留任何权限位：每个文件都以 `0444`、每个目录都以 `0555` 落地，因此在任何主机上，一棵树都只由它的哈希决定。所以依赖中的脚本要通过解释器运行（`sh scripts/x.sh`），而不能写成 `./scripts/x.sh`。同一依赖在任何主机上哈希都相同，是因为源码树以 `core.autocrlf=false` 和 `core.eol=lf` 检出，而不是因为哈希折叠了换行符。这遵循 Zig 对提取内容而非归档字节做哈希的模型。

### 系统库（pkg-config）

通过 `pkg-config` 链接系统 C 库：

```yo
build.system_library(.{
  name : "openssl",
  fallback_include : "/usr/include/openssl",
  fallback_lib : "/usr/lib",
  fallback_link : "ssl crypto",
  defines : "OPENSSL_API_COMPAT=0x10100000L"
});
```

当 `pkg-config` 可用时（Linux、macOS），它会自动使用 `name` 作为 pkg-config 包名来解析头文件路径和链接标志。当 `pkg-config` 不可用时（常见于 Windows），使用 fallback 字段。依赖的构建文件中的相对 fallback 路径相对于该依赖的目录。

`defines` 是一个以空格分隔的预处理器宏定义列表，Yo 会将其传递给 C 编译器（clang/gcc 使用 `-D...`，MSVC 使用 `/D...`），用于链接此系统库的任何产物。这适用于头文件修正、功能开关或属于库集成而非编译器本身的平台特定兼容性宏。

例如，`raylib` 在 Windows 上需要在包含 `raylib.h` 之前定义几个 Win32 宏：

```yo
raylib :: build.system_library(.{
  name : "raylib",
  defines : "NOMINMAX NOGDI NOUSER"
});
```

## `yo add` 参考

```
yo add <spec> [options]

规格：
  user/repo                  GitHub 简写
  user/repo@^1.2             semver 范围（^、~、=、>=、<、*，或裸版本号）
  user/repo@v1.2.0           精确标签
  host/owner/repo            任意主机（codeberg.org/user/repo、git.sr.ht/~user/repo）
  https://…、git@host:path   完整的远端地址
  ./path/to/dep              本地路径依赖

选项：
  --dev                      写入 [dev-dependencies]
  --path <subdir>            包在仓库内的子目录
  --name <name>              导入名（默认：仓库名）
  --branch <branch>          跟随分支（yo.lock 锁定提交）
  --rev <sha>                锁定某个提交
  -v, --verbose              显示详细进度
```

加入新条目后执行与 `yo install` 相同的操作，再把条目原地写入 `yo.toml`；失败时 `yo.toml` 与 `yo.lock` 保持原样。需要当前目录或其上级存在 `yo.toml`（`yo init` 会创建）。

## `yo remove` 参考

```
yo remove <name> [--verbose]
```

从 `yo.toml`（`[dependencies]` 或 `[dev-dependencies]`）删除依赖并剪除其 `yo.lock` 条目。

## `yo install` 参考

```
yo install [options]

选项：
  --locked                   若 yo.lock 会改动则失败（CI）
  --offline                  若需要联网则失败（亦可设 YO_OFFLINE=1）
  --frozen                   同时 --locked 与 --offline
  -v, --verbose              显示详细进度
```

把 `yo.toml` 声明的依赖图——包括每个包自己的 `yo.toml`——解析为每个包一个同时满足所有需求的 ref（复用仍满足需求的 `yo.lock` 条目），抓取全局缓存缺少的内容，校验完整性哈希，剪除过期条目并写入 `yo.lock`。锁完整且缓存完好时不需要网络。

## `yo update` 参考

```
yo update [name...] [options]

选项：
  --latest                   把 yo.toml 中的每个版本范围提升到最新发布版
  --offline                  若需要联网则失败（亦可设 YO_OFFLINE=1）
  -v, --verbose              显示详细进度
```

重新解析指名的依赖（不给名字则全部）：`version` 范围允许的最高标签、`branch` 的最新提交、只有 `git` 的条目的远端默认分支。重写 `yo.lock`。带 `--latest` 时，最新发布版落在范围之外的依赖会先在 `yo.toml` 中把范围改写为 `^X.Y.Z`。

## `yo cache` 参考

```
yo cache <action>

Actions:
  path                   打印全局缓存目录路径
  clean                  删除依赖存储（store/、git/、index/）和已编译的目标文件（objects/）；已缓存的 Yo 版本保留
  gc                     删除没有任何已记录项目的 yo.lock 引用的包树、镜像和标签列表，以及已编译的目标文件
```

`gc` 读取每个运行过 `yo install` 的项目（记录在 `<cache>/projects`；目录或锁已不存在的项目被遗忘）的 `yo.lock`，删除它们都不引用的每棵存储树、镜像和标签列表。它删除的一切都会在下一次需要它的 `yo install` 时重新获取。它还会清空 `<cache>/objects/`，下一次需要目标文件的构建会重新生成。可通过 `YO_CACHE_DIR` 环境变量覆盖缓存位置。

## 文档生成

Yo 内置了文档生成功能，能够从源代码中提取文档注释并生成 API 参考网站。

### 文档注释语法

Yo 支持四种文档注释样式，与 Rust 的约定一致：

| 样式     | 示例                       | 用途                        |
| -------- | -------------------------- | --------------------------- |
| `///`    | `/// 将两个数相加。`       | 外部行文档 — 记录下一个声明 |
| `//!`    | `//! 此模块提供数学工具。` | 内部行文档 — 记录所属模块   |
| `/** */` | `/** 将两个数相加。 */`    | 外部块文档 — 记录下一个声明 |
| `/*! */` | `/*! 模块级文档。 */`      | 内部块文档 — 记录所属模块   |

普通注释（`//`、`/* */`）**不是**文档注释 — 它们是内部注解和属性载体。

````yo
//! Yo 标准库的数学工具模块。

/// 将两个整数相加。
///
/// # 示例
///
/// ```yo
/// result :: add(i32(1), i32(2));
/// assert((result == i32(3)), "1 + 2 = 3");
/// ```
add :: (fn(a : i32, b : i32) -> i32)(a + b);
export(add);
````

### `yo doc` 命令

生成文档的最简方式 — 无需任何配置：

```bash
# 为当前目录生成文档
yo doc

# 为特定文件或目录生成文档
yo doc ./src/lib.yo
yo doc ./std

# 选择输出格式
yo doc --format html        # 默认：静态 HTML 网站
yo doc --format markdown    # Markdown 文件
yo doc --format json        # 机器可读的 JSON

# 其他选项
yo doc -o docs/api          # 自定义输出目录
yo doc --title "My Library" # 站点标题
yo doc --version v1.0.0     # 设置版本号（未指定时自动从 git 检测）
yo doc --allow-token-only   # 对求值器无法加载的模块接受仅词法（token-only）文档
```

求值器无法加载的模块——通常是因为本次运行解析到的 std 与源码所属的
不一致，用 `--std-path <dir>` 指向正确的 std 即可修复——会使运行**失败**
（`doc: N of M module(s) failed to evaluate ...`），而不是悄悄生成没有签名、
成员无类型的页面。仅词法输出需要显式选择：加上 `--allow-token-only`
后，降级模块照常渲染，文档注释挂在对应的条目上，每个模块按导出的
顶层声明计数一次。

路径下没有 `.yo` 文件（根目录拼错或被清空）是错误（`doc: no .yo files found at <path>`，
退出码 1），`yo doc` 与 `build.doc` 步骤相同：什么都没有文档化不算成功。

### 构建系统集成

对于高级项目，可在 `build.yo` 中配置文档生成：

```yo
build :: import("std/build");

// 定义文档配置
docs :: build.doc(.{
  name : "docs",
  root : "./src",
  output : "yo-out/doc",
  format : build.DocFormat.Html,
  title : "My Project API",
  version : "v1.0.0"
});

// 接入构建 DAG
doc_step :: build.step("doc", "Generate documentation");
doc_step.depend_on(docs);

install :: build.step("install", "Build all artifacts");
install.depend_on(doc_step);
```

然后运行：

```bash
yo build doc          # 生成文档
yo build --list-steps # 查看所有步骤（包括 doc）
```

### `DocFormat`

```yo
DocFormat :: enum(
  Html,
  // 完全离线的静态 HTML 网站（默认）
  Markdown,
  // README.md + module/<name>.md 文件
  Json // 机器可读的 doc.json
);
```

### `DocConfig`

```yo
DocConfig :: struct(
  name : comptime_str,
  // 步骤名称
  root : comptime_str,
  // 源码根文件/目录
  (output : comptime_str) ?= "yo-out/doc",
  // 输出目录
  (format : DocFormat) ?= DocFormat.Html,
  // 输出格式
  (title : comptime_str) ?= "",
  // 自定义站点标题
  (version : comptime_str) ?= "",
  // 发布版本；为空时从 git 检测
  (logo : comptime_str) ?= "",
  // 侧边栏顶部图片
  (favicon : comptime_str) ?= "" // 站点图标
);
```

`logo` 渲染为侧边栏顶部的 `<img class="logo">`，`favicon` 渲染为页面的
`<link rel="icon">`；两者都原样写入 HTML，因此路径由浏览器相对生成的页面解析。
命令行上对应 `yo doc --logo <path>` 与 `yo doc --favicon <path>`。

### 输出格式

**HTML**（默认）：生成完全自包含的静态网站，包括：

- 暗色模式、响应式布局
- 客户端搜索
- 侧边栏导航
- 所有 CSS/JS 内联 — 可从 `file://` URL 直接打开，无需 CDN
- 使用 [markdown-yo](https://github.com/shd101wyy/markdown-yo) 进行 Markdown 渲染 —— 它是编译器自身在 `yo.toml` 里声明的依赖，由 `yo install` 解析

**Markdown**：生成 `README.md`（模块索引）和 `module/<name>.md`（每模块页面）。适合嵌入 GitHub 仓库或其他基于 Markdown 的文档系统。

**JSON**：将完整的文档模型序列化为 `doc.json`。适合自定义工具链、IDE 集成或接入其他渲染器。

## `yo doc` 参考

```
yo doc [path]

生成 API 文档

位置参数:
  path                   要文档化的文件或目录（默认："."）

选项:
  -o, --output <dir>     输出目录（默认：./yo-out/doc）
  -f, --format <fmt>     输出格式：html、markdown、json（默认：html）
  --title <s>            文档站点标题
  --version <v>          发布版本（省略时从 git 检测）
  --logo <path>          侧边栏顶部显示的图片
  --favicon <path>       站点图标
  --allow-token-only     求值器无法加载的模块只按词法记号生成文档
  --std-path <dir>       指定 std 库目录
  -v, --verbose          详细输出
```

## 另请参阅

- [Zig Build System](https://ziglang.org/learn/build-system/) — 主要灵感来源
