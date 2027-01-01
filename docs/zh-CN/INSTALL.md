# 安装 Yo

本页安装 `yo` 编译器以及它使用的 C 工具链。面向 Linux、macOS 或 Windows 目标时，Yo 生成 LLVM IR 加 C；
面向 WebAssembly 时生成 C11（[`--backend`](#c-还是-llvm-ir--backend)）。无论哪种方式，
每次安装都需要一套可用的 C 工具链。

## 安装脚本

```bash
# macOS / Linux
curl -sSL https://shd101wyy.github.io/Yo/install.sh | sh
```

```powershell
# Windows（PowerShell）
irm https://shd101wyy.github.io/Yo/install.ps1 | iex
```

脚本安装预编译的编译器（位于 `~/.local`，Windows 上为 `%LOCALAPPDATA%\Yo`）。在 Linux 和 Windows 上它还会下载
[Yo 自己的 C 工具链](#yo-自己的-c-工具链)，并在缺少 git 时安装它（Linux 上还有 pkg-config）；在 macOS 上，
缺少 clang 和 git 时一并安装。每个发行版本位于 `<prefix>/lib/yo/<tag>`，标准库、手册和上下文包
与它并列，`<prefix>/bin/yo` 链接到它。
`curl -sSL https://shd101wyy.github.io/Yo/install.sh | sh -s -- --help` 列出全部选项：

| 选项                       | 作用                                                   |
| -------------------------- | ------------------------------------------------------ |
| `--version=<tag>`          | 安装该版本而不是最新版本                               |
| `--prefix=<dir>`           | 安装前缀（默认 `$HOME/.local`）                        |
| `--from-source`            | 从发布的单文件 `yo.c` 构建（见下文）                   |
| `--no-deps`、`--no-verify` | 跳过系统软件包安装，跳过 hello-world 检查              |
| `--no-toolchain`           | 不下载 Yo 自己的 C 工具链（Linux）                     |
| `-f`、`--force`            | 重新安装已经安装过的版本                               |
| `-u`、`--uninstall`        | 卸载                                                   |
| `--dry-run`                | 只显示将要执行的操作，不做任何改动                     |

发行版本中最大的文件是 `std.img`，约 230 MB（占下载量的 32 MB）：它是编译器求值
标准库之后的状态。`yo` 在 `std/` 旁边找到它时就从那里开始，因此检查一个小程序只需
几分之一秒，而不是大约十秒。只有编译器、目标平台和 `std/` 都与生成它时相同才会使用
它；其他情况下，或者该文件不存在时，编译器自行求值标准库，结果相同。
`YO_IMAGE_VERBOSE=1` 会打印是否使用了它，`YO_IMAGE=off` 则不使用它。

本页其余部分用于手动配置 C 工具链或排查安装失败。

## C 工具链

### Linux

不需要安装任何东西：无论机器上有没有 C 编译器，`yo` 都用[它自己的 C 工具链](#yo-自己的-c-工具链)编译。
**pkg-config** 用于查找系统库，`yo` 通过它查找 OpenSSL：

```bash
# Ubuntu/Debian
$ sudo apt-get install pkg-config

# Fedora/RHEL
$ sudo dnf install pkgconf-pkg-config

# Arch Linux
$ sudo pacman -S pkgconf
```

异步 I/O 不需要任何额外的库：运行时通过生成的 C 代码中 Yo 自有的环形层直接使用 io_uring，需要 Linux 内核 5.6 及以上（要让所有文件系统操作都走 io_uring 需 5.15 及以上——各操作的版本下限见 [STD_SYS_MODULE.md](./STD_SYS_MODULE.md)；io_uring 不可用时由 epoll 回退接管）。

要使用系统的 C 编译器以及它自己的头文件和库，请指明它：`--cc clang`（17 或更新版本）或 `--cc zig`。`gcc` 只能通过 C
编译程序：`--backend c --cc gcc`（[C 还是 LLVM IR](#c-还是-llvm-ir--backend)）。
在 Windows arm64 上请使用 `clang` 或自带的工具链：zig 0.16 在那里会崩溃，也无法为该平台构建未经优化的程序。

使用 14.4 之前的 `gcc`，以及 15 和 16 时，`yo` 会打印一条警告。这些版本的一项优化（指向分析）可能为
正确的程序生成错误的代码（[#2977](https://github.com/shd101wyy/Yo/issues/2977)）。Yo 生成的 C 在开头几行
关闭了它，因此你的程序是正确的，只是可能运行得更慢。我们测得的最坏情况是向 `ArrayList` 反复 push 的
循环：耗费三倍的周期。你自己的 C 源文件（`--extern`）按你给的标志编译。
只有使用 `--cc gcc` 或 `--cc cc` 时才会出现这条警告。

在 Linux 上，如果 `clang` 旁边装有 LLVM 的 `ld.lld`（`lld` 软件包），用 `clang` 编译的程序就由它链接，比 GNU 的 `ld`
更快。`--verbose` 会打印所用的链接器。`--cflags` 中若有你自己给链接器的标志（`-fuse-ld=…`、`-Wl,…`、`-Xlinker`），
则由 `clang` 自行选择链接器。

#### Yo 自己的 C 工具链

发行版本可以带有自己的 C 工具链：一个程序里的 clang 和 lld，加上各 Linux 目标和 Windows 的 C 库。
它是单独的下载，由所有使用它的已安装 `yo` 版本共享，`yo` 会用自己内置的哈希校验它。
`yo toolchain path` 会说明它在哪里，或者说明该版本没有。

```bash
$ yo toolchain install                  # 下载（约 45 MB）
$ yo toolchain install <file>           # 或者取自文件，不需要网络
$ yo compile main.yo --cc bundled -o app
$ yo compile main.yo --cc bundled --target aarch64-unknown-linux-musl -o app
```

- 在 Linux 和 Windows 上，不带 `--cc` 时 `yo` 就使用它，`--cc bundled` 是它的名字。在 macOS 上，
  不带 `--cc` 时 `yo` 使用 `PATH` 上 `clang`、`cc`、`zig` 中第一个能读取 LLVM IR 的；都没有时使用自带的工具链。
- 机器上没有工具链时，第一次构建会下载它。`YO_OFFLINE=1` 时这是一个错误，错误信息会给出需要带来的文件。
- `yo version install` 和 `yo upgrade` 安装的版本需要另一个工具链时会一并下载；`yo cache gc` 删除
  没有任何已安装版本使用的工具链。
- 它为 Linux x86_64 和 aarch64（各有 `-gnu` 和 `-musl`）以及两种架构的 `*-pc-windows-gnullvm` 构建，在它能运行的任何机器上都可以。
  `-gnu` 程序运行时需要 glibc 2.31 或更新；`-musl` 程序是静态的，包含 musl 的代码
  （MIT 许可证），其声明要随程序一起分发
  （[程序所含的内容](./BUILD_SYSTEM.md#程序所含内容的许可证)）。
- 只有为本机自己的目标构建时，才会查找本机的库，包括 `std/crypto/tls` 使用的 OpenSSL。
  在 musl 机器上需要它们的静态形式（Alpine：`openssl-libs-static`）。
- `--sanitize address|leak|thread|undefined` 可用于本机自己的 `-gnu` 目标；`-musl` 只支持
  `undefined`。`undefined` 需要 `--backend c`。要得到可读的堆栈，请设置
  `ASAN_SYMBOLIZER_PATH="$(yo toolchain path)/bin/llvm-symbolizer"` 再运行程序；
  `yo test` 会自动设置。
- 在 Mac 上，它还可以用 Apple 的 SDK 为 macOS（arm64 和 x86_64）构建。Apple 不允许分发 SDK，
  所以它不在下载里：它随命令行工具（`xcode-select --install`）或 Xcode 安装，也可以用
  `SDKROOT` 指定。为 Linux 构建的程序两者都不需要。`--sanitize address|thread|undefined`
  可用于 Mac 自己的目标；要查找内存泄漏，请用 `address`，并在
  `ASAN_OPTIONS=detect_leaks=1` 下运行程序。
- 在 NixOS 上和 Nix shell 里，为本机构建的程序使用 Nix 的加载器和该 shell 的库链接。
- 在 Alpine 等 musl 机器上，为本机构建的程序是静态的，因此只有 `.so` 形式的库需要 `--cc gcc` 或 `--cc clang`。
- `YO_TOOLCHAIN_DIR` 指定解压在别处的工具链。

#### C 还是 LLVM IR：`--backend`

`yo compile`、`yo build` 和 `yo test` 接受 `--backend c` 或 `--backend llvm`，它决定程序的函数如何编译。
`llvm` 把函数写成 LLVM IR，其余部分（运行时、C 头文件定义的内容）写成 C，并由同一个 C 编译器编译两者。
`c` 把整个程序写成 C。

不带该选项时，Linux、macOS 和 Windows 目标使用 `llvm`，其他目标使用 `c`。由目标决定，与机器上安装了什么无关。

```bash
$ yo compile main.yo --emit-llvm out/app.ll -o app   # 同时指定 IR 的位置
$ yo compile main.yo --backend c -o app
```

- `llvm` 需要能读取 LLVM IR 的编译器：clang 17 或更新版本（Apple clang 16）、`zig` 或自带的工具链。使用
  其他编译器时构建会报错（E1507）：请换用其中之一，或使用 `--backend c`。
- 它支持 Linux、macOS 和 Windows 的 64 位 x86 与 Arm 目标。WebAssembly 经由 C 构建。
- `yo` 从不自行改用另一个后端。LLVM 后端尚不能编译某个函数时，构建会停止并指出该函数（E1510）；`--backend c`
  可以编译同一个程序。
- 有一件事只有 C 能做：按值传递、返回或读取 C 头文件中带位域的结构体。构建会以 E1510 停止并指出该结构体；
  请使用 `--backend c` 和 clang。
- `--emit-llvm <path>` 把 IR 写到 `<path>`，属于它的 C 写在旁边（`out/app_chunk000.c` 等）。`--emit-c`、
  `--emit-c-to`、`--line-directives` 和 `--sanitize undefined` 用于 `--backend c`；其他清理器两者都可用。

### macOS

Clang 和 Apple 的 SDK 包含在 Xcode 命令行工具中。`yo` 需要 Apple clang 16 或更新版本：

```bash
$ xcode-select --install

# 同时安装 pkgconf 用于系统库发现
$ brew install pkgconf
```

`--cc bundled` 用 [Yo 自己的工具链](#yo-自己的-c-工具链)代替 Apple 的 clang 编译。它的 SDK
也来自同一个安装。

或者通过 Homebrew 安装 LLVM：

```bash
$ brew install llvm pkgconf
```

### Windows

不需要安装任何东西：无论机器上有没有 C 编译器，`yo` 都用[它自己的 C 工具链](#yo-自己的-c-工具链)编译。
程序只加载 Windows 10 及以上自带的库。

不带 `--target` 时，命令行指定的编译器决定为哪个目标构建：

| 命令 | 目标 | C 库 |
| --- | --- | --- |
| 不带 `--cc`，或 `--cc bundled` | `<arch>-pc-windows-gnullvm` | 工具链自带的 mingw-w64 |
| `--cc clang`，或系统的其他编译器 | `<arch>-pc-windows-msvc` | Visual Studio 的微软 C 库 |

`--target` 优先于两者；机器上装了什么不影响结果。`yo build` 输出到 `yo-out/<target>/`，所以两者不会混在一起。

要链接用 Visual Studio 构建的 C 库（vcpkg 的 `x64-windows`），或在 x64 上使用 AddressSanitizer（工具链没有
Windows 版），请用 `--cc clang`。它需要 **Visual Studio**（社区版免费）或 **Build Tools for Visual Studio**，以及 LLVM：

1. 从 [https://visualstudio.microsoft.com/downloads/](https://visualstudio.microsoft.com/downloads/) 下载
2. 在安装程序中选择 **"Desktop development with C++"**（包含 MSVC、Windows SDK 和链接器）
3. 然后安装 LLVM/Clang：

```bash
# 使用 Chocolatey
$ choco install llvm

# 使用 Scoop
$ scoop install llvm

# 或从 https://releases.llvm.org/ 下载
```

对于系统库发现，安装 **vcpkg**：

```bash
$ git clone https://github.com/microsoft/vcpkg.git
$ .\vcpkg\bootstrap-vcpkg.bat
# 然后将 VCPKG_ROOT 环境变量设置为 vcpkg 目录

# 或使用 Scoop
$ scoop install vcpkg
```

更多信息，请参阅 [vcpkg 文档](https://learn.microsoft.com/en-us/vcpkg/get_started/get-started)。

### WebAssembly

编译到 WebAssembly 还需要在上述工具链之外安装 Emscripten：[WASM.md](./WASM.md#配置)。

## 从可移植的 C 源码构建

每个发行版本还会以 C 源码 `yo.c` 的形式发布编译器，任何有 C 编译器的地方都能构建它，gcc 也可以（由它构建出的 `yo` 编译你的程序时，
仍使用 [C 工具链](#c-工具链)中列出的工具）。
`install.sh --from-source` 下载它，用你的工具链编译，并按预编译发行包的布局安装结果。
在预编译包无法运行的系统上（NixOS；脚本检测到这类系统时会提示）使用它。
`--c-compiler <cc>` 或 `--c-flags '<flags>'` 选择工具链，并隐含 `--from-source`：

```bash
curl -sSL https://shd101wyy.github.io/Yo/install.sh | sh -s -- --from-source
curl -sSL https://shd101wyy.github.io/Yo/install.sh | sh -s -- -cc=gcc -cflags='-march=native'
```

编译器链接 OpenSSL，因此需要它的开发文件（Debian 与 Ubuntu：`libssl-dev`；Fedora：`openssl-devel`；macOS：
`brew install openssl@3`）。在 Linux 上，脚本在安装其他依赖时一并安装它；它通过 `pkg-config` 查找其位置，也知道 Homebrew 的安装位置。

这样构建的安装没有 `vendor/` 目录，因此声明了 `Mimalloc` 的根模块在那里无法构建
（[BUILD_SYSTEM.md](./BUILD_SYSTEM.md#堆)）。

## 升级与固定版本

再次运行安装脚本即可安装最新版本：它把新版本装在旧版本旁边，并让 `<prefix>/bin/yo`
指向它。`--version=<tag>` 安装（并切换到）指定版本。

`yo --version` 输出当前编译器的版本。项目在 `.yo-version` 文件中固定它所用的版本；
之后 `yo` 会下载该版本并用它执行命令：[VERSION_MANAGEMENT.md](./VERSION_MANAGEMENT.md)。
