# 版本管理

Yo 支持通过 `.yo-version` 文件实现项目级别的版本固定，类似于 `.nvmrc`（Node.js）或 `.python-version`（Python）。这让构建在不同机器上保持可重复。

## 快速开始

```bash
# 将项目固定到当前 Yo 版本
yo version pin

# 固定到特定版本
yo version pin 0.2.4

# 显示当前版本和固定版本
yo version

# 安装特定版本（不固定）
yo version install 0.2.9

# 列出本地缓存的版本
yo version list

# 列出所有已发布的版本
yo version list --remote

# 将本 yo 与最新 release 比较
yo version check

# 安装最新 release 并设为默认 yo
yo upgrade
```

## `.yo-version` 文件

`.yo-version` 文件包含一行 semver 版本号：

```
0.2.9
```

`v` 前缀是可选的，会被自动去除：

```
v0.1.14
```

### 文件查找

当你运行任何 `yo` 命令时，CLI 会从当前工作目录开始向上查找 `.yo-version` 文件——与 `.nvmrc` 或 `.python-version` 的行为相同。找到的第一个文件将被使用。

```
my-project/
├── .yo-version      ← 在这里找到
├── build.yo
├── src/
│   └── main.yo      ← 从这里运行 `yo compile src/main.yo`
└── tests/
    └── test.test.yo
```

### 自动版本调度

当 `.yo-version` 文件指定的版本与当前安装的版本不同时，`yo` CLI 会自动：

1. 下载并缓存指定版本（如果尚未缓存）
2. 将命令重新调度到缓存的版本

这一切是透明进行的——你不需要手动切换版本。

## 命令

### `yo version`

显示当前 Yo 版本和固定版本：

```
$ yo version
Yo 0.2.9
.yo-version: 0.2.4 (current: 0.2.9)
```

### `yo version pin [version]`

创建或更新 `.yo-version` 文件。不带版本参数时，固定到当前安装的版本：

```bash
yo version pin           # 固定到当前版本（如 0.2.9）
yo version pin 0.2.4    # 固定到特定版本
```

指定的版本会在写入前通过已发布的 GitHub Releases 验证。

### `yo version install <version>`

下载并缓存特定版本，不进行固定：

```bash
yo version install 0.2.9
```

这对于在切换项目前预获取版本很有用。

### `yo version list [--remote]`

列出缓存的版本：

```
$ yo version list
Cached versions:
  0.2.4
  0.2.9
```

使用 `--remote` 列出所有已发布的 release。该列表来自仓库的 `vX.Y.Z` 标签，用
`git ls-remote --tags` 读取（因此需要 `git`）；不使用 GitHub REST API，因为它对每个
地址每小时只允许 60 次匿名请求，在共享网络和 CI 上很快耗尽：

```
$ yo version list --remote
Available releases:
  0.0.2
  0.0.3
  ...
  0.2.9
```

### `yo version clean [version]`

删除缓存的版本：

```bash
yo version clean 0.2.4   # 删除特定版本
yo version clean           # 删除所有缓存版本
```

### `yo version check [--offline]`

立即向 GitHub 查询最新 release，并与正在运行的 `yo` 及项目的锁定版本比较：

```
$ yo version check
yo 0.2.83 (this binary)
Latest release: v0.2.85 (checked 2026-12-02T09:14:03Z) https://github.com/shd101wyy/Yo/releases/tag/v0.2.85
An update is available: run `yo upgrade`.
This project pins 0.2.83 in .yo-version, and the pin wins here: run `yo version pin 0.2.85` to move it.
Update notice: on
```

无论结果如何都以 0 退出，只有连不到 release 时才以 1 退出。`--offline` 打印上次
记录的结果（`<cache>/latest.json`），不联网。最后一行说明更新提示是否开启，关闭时
给出原因。

## `yo upgrade`

`yo upgrade` 安装最新 release 并把它设为默认 `yo`，做法与安装脚本相同：release 包
放到 `<prefix>/lib/yo/v<version>/`，`<prefix>/bin/yo`（Windows 上为 `yo.cmd` 包装
脚本）指向它。旧版本保留在旁边。

- 只替换由安装脚本安装的 `yo`。来自包管理器、源码构建或版本缓存的 `yo` 保持不变，
  `yo upgrade` 会说明如何安装该 release（安装脚本，或 `yo version install <version>`
  加 `yo version pin <version>`）。
- 如果 `<prefix>/bin/yo` 是普通文件而不是脚本创建的符号链接，不会覆盖它。
- 项目的 `.yo-version` 锁定在该项目内仍然优先；`yo upgrade` 会打印用来更新它的
  `yo version pin <version>`。

## 更新提示

有更新的 release 时，其他命令会在 stderr 上打印一行：

```
yo：v0.2.85 已发布（当前为 v0.2.83）。运行 `yo upgrade` 升级，或查看 https://github.com/shd101wyy/Yo/releases/tag/v0.2.85。
```

（`--lang zh-CN` 或 `YO_LANG=zh-CN` 时为中文，否则为英文。）在锁定了旧版本的项目中，
这一行改为指出锁定版本：`yo：v0.2.85 已发布；本项目锁定在 v0.2.83（yo version pin 0.2.85）。`

更新提示从不拖慢命令。命令只读取 `<cache>/latest.json`（最新版本、检查时间和发布
说明地址）。该结果缺失或超过一天时，命令会启动一个分离的后台 `yo`，以 10 秒超时
向 GitHub 查询，并原子地重写该文件；之后的命令再显示查询结果。查询的是
`https://github.com/<repo>/releases/latest`，其重定向指出最新标签：这不是 REST API，
请求使用通用的 user agent，不携带任何标识，也不上报其他任何信息。

以下情况不显示更新提示：

- 设置了 `YO_NO_UPDATE_CHECK=1`（也是永久关闭它的方法）；
- 设置了 `CI`；
- stderr 不是终端（管道、文件、编辑器）；
- 机器可读输出：`--format json`、`--json`、`--error-format json` 等；
- `yo lsp`、`yo version …`、`yo upgrade` 中，以及由另一个 `yo` 启动的 `yo`
  中（每条命令至多打印一次）。

## 使用代理

`yo upgrade`、`yo version check`、`yo version install`、后台更新检查以及锁定版本的
下载都会经过环境变量指定的 HTTP 代理，规则与 curl 相同：

| 变量                         | 含义                                            |
| ---------------------------- | ----------------------------------------------- |
| `https_proxy`、`HTTPS_PROXY` | `https` URL 使用的代理；`yo` 的下载都是 `https` |
| `all_proxy`、`ALL_PROXY`     | 上面两个都未设置时使用的代理                    |
| `no_proxy`、`NO_PROXY`       | 逗号分隔的主机列表，这些主机直接连接            |

- 小写名称优先。变量设置为空值表示不使用代理。
- 代理的写法是 `http://[user:password@]host[:port]`；可以省略协议，不写端口时为
  1080。SOCKS 或 `https://` 代理会报错，并指出是哪个变量。
- `no_proxy` 的每一项是一个主机、一个域名（`example.com` 与 `.example.com` 都包含
  `example.com` 及其下的所有名称）、一个 IP 地址，或表示所有主机的 `*`。除 `*` 外，
  每一项都可以以 `:port` 结尾。
- 连接是一个 `CONNECT` 隧道：代理能看到主机名，TLS 在 `yo` 与目标主机之间进行。

`git` 使用同样的环境，并自行读取这些变量（用于 `yo version list --remote` 和依赖）。

Yo 程序用 `FetchOptions.with_proxy` 得到同样的行为；`std/http` 自身从不读取环境变量：

```yo
{ fetch_with, FetchOptions, ProxyConfig } :: import("std/http");
{ println } :: import("std/fmt");
{ AnyError } :: import("std/error");

show :: (fn(io : Io) -> Result(unit, AnyError))({
  opts := FetchOptions.new().with_proxy(ProxyConfig.from_env());
  resp := try(io.await(fetch_with("https://example.com/", &opts, io)));
  println(&resp.status);
  .Ok(())
});
```

`ProxyConfig.from_env()` 还会读取 `http_proxy`（仅小写），用于 `http` URL。
`ProxyConfig.new("http://127.0.0.1:8080")` 在程序中指定一个代理，
`.with_no_proxy("localhost,.internal")` 列出不经过它的主机。

## `yo init` 集成

使用 `yo init` 创建的新项目默认**不**包含 `.yo-version` 文件。初始化后如需固定版本：

```bash
yo init my-project
cd my-project
yo version pin
```

## LSP 集成

`yo lsp` 不做版本调度：语言服务器就是编辑器启动的那个 `yo` 二进制（`PATH` 上的，或扩展的 `yo.binPath`），使用该二进制自带的 `std/`。若要让悬停、跳转到定义和补全来自固定的版本，请让编辑器指向该版本的二进制。详见 [LSP.md](./LSP.md)。

## 版本缓存

下载的版本存储在全局 Yo 缓存目录中，每一个都是该版本原生发布包的直接解压结果 —— 与 `scripts/install.sh` 安装出来的布局完全一致：

```
~/.cache/yo/versions/
├── 0.2.4/
│   ├── bin/yo
│   ├── std/
│   ├── vendor/
│   ├── docs/en-US/
│   ├── pack/
│   ├── LICENSE.md
│   └── THIRD-PARTY-NOTICES.txt
└── 0.2.9/
    ├── bin/yo
    ├── std/
    ├── vendor/
    ├── docs/en-US/
    ├── pack/
    ├── LICENSE.md
    └── THIRD-PARTY-NOTICES.txt
```

`vendor/` 必须与 `std/` 保持同级 —— 二进制文件通过从可执行文件向上查找来定位标准库，并按 `<std>/../vendor` 定位 mimalloc。缺少它时，声明了 `Mimalloc` 的根模块会构建失败，并给出缺失的路径。

缓存位置可通过环境变量自定义：

- `$YO_CACHE_DIR` — 设置自定义缓存根目录
- `$XDG_CACHE_HOME` — 遵循 XDG 规范（默认：`~/.cache`）

## 注意事项

- `.yo-version` 中**不支持** `latest` 关键字，请始终使用具体的版本号。
- `yo version`、`yo upgrade`、`yo lsp` 子命令以及 `--help` / `--version` 会跳过版本调度。
- 版本以对应宿主平台的原生发布包形式从 [GitHub Releases](https://github.com/shd101wyy/Yo/releases) 下载。设置 `$YO_REPO` 可以指向某个 fork。
- 可以安装 `0.2.1` 及之后的版本；更早的版本没有原生发布包。
- 下载需要 `PATH` 中有 `tar`。HTTP 请求由编译器通过 `std/http` 和编译器内置生成的 TLS 后端直接完成，因此不需要 `curl`。**Windows 通过 Schannel（SSPI）支持 TLS**，它随操作系统提供，无需安装任何东西。在没有 OpenSSL 的 unix 机器上，远程子命令会报告 `TLS is unavailable in this build` 并给出安装指引（`brew install openssl@3`，或发行版的 `libssl-dev`）。
