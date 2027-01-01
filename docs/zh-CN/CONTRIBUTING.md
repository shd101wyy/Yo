# 为 Yo 做贡献

本页带你从克隆仓库走到一个构建好的编译器和一个通过的测试。Yo 编译器是用 Yo 写的，代码在 [`src/`](../../src/)，
因此构建它需要一个已经安装好的 `yo`。

## 需要什么

- 最新发布的 `yo`，用[安装脚本](./README.md#安装)安装。它自带 C 工具链；还能使用哪些 C 编译器，见
  [INSTALL.md](./INSTALL.md#c-工具链)。
- 启用了 flakes 的 [nix](https://nixos.org/download.html)，以及 [direnv](https://direnv.net/)：它们提供
  [shell.nix](../../shell.nix) 中列出的工具。你也可以手动安装这些工具。构建本身只需要 pkg-config 和 OpenSSL 的开发文件。

## 准备

```bash
git clone https://github.com/shd101wyy/Yo.git && cd Yo
direnv allow .                           # 只需一次：在此目录启用 nix shell
git submodule update --init --recursive  # vendor/mimalloc，编译器在 Linux 上使用的堆
yo install                               # yo.toml 中声明的包
```

## 检查、构建、测试

`--std-path ./std` 让 `yo` 使用本仓库的标准库；不加它时，用的是安装时自带的那一份。

```bash
yo check ./src --std-path ./std   # 类型检查，最先运行（加 --watch 则每次修改后重新检查）
yo build --std-path ./std         # 构建编译器，产物是 yo-out/<target>/bin/yo
```

你构建的编译器会自己找到 `./std`。先用它编译一个你自己的程序（git 忽略 `tmp/`），再运行一个测试：

```bash
yo-out/<target>/bin/yo compile tmp/fixme.yo -o tmp/fixme && tmp/fixme
yo-out/<target>/bin/yo test ./tests/try.test.yo
```

更大的测试套件也用这个编译器运行：

```bash
yo-out/<target>/bin/yo test ./tests --exclude tests/internal --exclude tests/cli-cases --bail   # 语言；两个 exclude 都不能少
yo-out/<target>/bin/yo test ./std --bail                                                        # 标准库
yo-out/<target>/bin/yo test ./tests/internal/parser.test.yo                                     # 编译器
```

`tests/internal` 中的每个文件都会编译一遍编译器：只运行你需要的文件，一次一个，不要运行整个目录。

`yo check` 看不到异步代码的全部规则。改动异步代码后，还要运行
`yo compile src/main.yo --skip-c-compiler --std-path ./std`。

每一步的更多说明见 [AGENTS.md](../../AGENTS.md) 和[测试说明](../../.github/instructions/testing.instructions.md)。

## 提交 Pull Request 之前

- 对你改动的每个 `.yo` 文件运行 `yo-out/<target>/bin/yo fmt`。
- 运行覆盖你的改动的测试。
- 修复 bug 时，在 [`issues/`](../../issues/README.md) 中留下记录，并在 `tests/` 中加一个没有该修复就会失败的测试。
- 用户文档要同时写在 [`docs/en-US/`](../en-US/) 和 [`docs/zh-CN/`](./) 中。
- 在描述中写明你运行了什么，包括失败的和跳过的。

## LLM 与 AI Agent 的贡献

Yo 是为语言模型编写代码而设计的，欢迎借助模型完成的贡献。规则对所有人都一样：理解你提交的改动，并验证它。
Pull Request 模板会询问使用了哪个模型。Agent 应当先阅读 [AGENTS.md](../../AGENTS.md)。

## 许可证与签名

Yo 采用 [Apache License 2.0 with LLVM Exceptions](../../LICENSE.md) 许可证，你的贡献也以同一许可证接受。无需签署
CLA，著作权仍归你所有。请用 `git commit -s` 为每个提交签名，它会加上这一行：

```
Signed-off-by: Your Name <your.email@example.com>
```

它表示你有权提交这份工作（见 [Developer Certificate of Origin](https://developercertificate.org/)）。
如果改动是 Agent 写的，请以你本人的名义签名。
