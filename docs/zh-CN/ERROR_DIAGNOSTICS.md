# 错误诊断 —— 错误码、`yo explain` 与机器可读输出

本页说明出错时编译器打印什么：输出格式、它给出的修复、警告和错误码。每个错误都是结构化诊断：严重级别、消息、精确的源码区间，以及适用时的错误码、帮助行和修复。

## 渲染格式

默认（human）格式采用 rustc 风格 —— 每个条目一个块，第 0 条是主错误，其余条目是附注：

```bash
$ yo check ./src
error[E0401]: Variable "undefined_fn_xyz" not found.
  --> src/main.yo:12:3
   |
12 |   undefined_fn_xyz();
   |   ^^^^^^^^^^^^^^^^
help: run `yo explain E0401` for more information
```

`--error-format` 选择渲染方式。每个命令都接受它，写在子命令之前或之后均可；`YO_ERROR_FORMAT` 环境变量以更低的优先级设置同样的内容：

```bash
yo --error-format short check ./src     # 每个条目一行
yo --error-format json compile app.yo   # 机器可读
YO_ERROR_FORMAT=json yo build           # 通过环境变量设置
```

- `human`（默认）—— 上面的块状渲染。
- `short` —— `path:row:col: error[CODE]: message`，便于 grep。
- `json` —— 每条诊断一行，即一个 JSON 对象，位置从 0 开始计数，并附带 human 渲染文本（`rendered`），使用方可以直接展示任一形式。展开成多行是这样：

```json
{
  "code": "E0401",
  "severity": "error",
  "message": "Variable \"countr\" not found.",
  "span": { "file": "src/main.yo", "row": 4, "col": 11, "end_col": 17 },
  "labels": [],
  "notes": [],
  "repair": {
    "file": "src/main.yo",
    "row": 4,
    "col": 11,
    "end_col": 17,
    "replacement": "counter",
    "description": "rename to \"counter\""
  },
  "help": "did you mean \"counter\"?",
  "rendered": "error[E0401]: ..."
}
```

- `sarif` —— 将整组诊断作为一份 [SARIF](https://docs.oasis-open.org/sarif/sarif/v2.1.0/sarif-v2.1.0.html) 2.1.0 日志输出到 stdout：错误码成为 driver 规则，位置按 SARIF 规范从 1 开始计数，机械修复成为 `fixes` 条目 —— 这是 GitHub code scanning 与大多数 CI lint 流水线读取的字段。无论 `--color` 如何设置都不着色。

`yo test` 另外报告测试结果：`yo test --json` 为每个测试打印一个 JSON 对象，最后是一个汇总对象；`yo test --json-summary` 在人类可读的汇总之后加上一行 `{"passed", "failed", "total"}`。

### 颜色

human 渲染在写入终端时会着色：严重级别头部与其插入符携带级别对应的颜色（红/黄/青），`-->` 锚点与边栏为蓝色，`help:` 标签为洋红色。`--color` 的写法与 `--error-format` 相同，`YO_COLOR` 环境变量以更低的优先级设置同样的内容：

```bash
yo --color always check ./src    # 即使输出到管道也强制着色
yo --color never check ./src     # 强制纯文本
YO_COLOR=always yo build         # 通过环境变量设置
```

`auto`（默认）仅当 stderr 是终端、`NO_COLOR` 未设置（https://no-color.org）且 `TERM` 不为 `dumb` 时着色；显式的 `--color always` 覆盖这三者。`short` 输出保持纯文本 —— 它本就是为 grep 而生 —— `json` 输出则从不携带 ANSI 转义序列，包括其 `rendered` 字段内嵌的 human 文本，因此机器使用方无论 `--color` 如何设置，得到的内容都逐字节相同。`yo lsp` 忽略该标志：协议帧是数据通道。

### 修复与 `yo fix`

只有当恰好有一种修改能修复错误时，诊断才会携带 `repair`；编译器从不在多种候选之间猜测，因此一条列出两种可能修法的消息不带修复。JSON 渲染中的 `repair`（0 起始，按字符计列；`col == end_col` 表示插入）正是 `yo fix <path>` 应用的修改，它会格式化每个改写过的文件并反复运行直到某一轮没有改动。`yo fix --dry-run` 只打印修复，不写入。

编译器会算出的部分修复：

| 诊断 | 修复 |
| --- | --- |
| E0401 名字未找到，作用域内有一个接近的候选 | 改这个 token 的名字（`countr` → `counter`） |
| E0401 名字未找到，且恰好由一个 std 模块导出 | 在第一行非注释代码之上插入 `{ name } :: import("std/…");`（帮助文本会指出模块；若有两个导出模块，或同时存在重命名候选，则只给帮助） |
| E0008 缺少 `;`，且下一行不可能属于该语句 | 在语句末尾插入它 |
| E0917 写入没有 `mut` 的绑定 | 给声明名包上 `mut(...)`：`x := v` → `mut(x) := v`，`(x : T) = v` → `(mut(x) : T) = v`，`.Some(v)` → `.Some(mut(v))` |
| E0645 `Iterator(Item : T)`，应用 trait 时用 `::` 以外的运算符固定关联类型 | 写成 `::` |
| E0647 `(x : T) := v` 或 `(x : T) :: v` | `(x : T) = v`、`(comptime(x) : T) = v` |
| E0007 把 `{ a, b }`、`{ k : v }` 用作值——裸表达式花括号是块 | 在 `{` 前插入 `.`（记录 `.{ … }`） |
| E0007 `.{ a } := s`、模式中的 `.V(.{ x })`——绑定一侧带了点 | 删掉 `.` |
| E0007 `.{ a; b }`——带点的块 | 删掉 `.` |
| E0618 把具名的可调用值直接传入 `Dyn(Fn(...))` 槽位 | 按该槽位所接受的指针擦除这个名字：`run(f)` → `run(dyn(Box.new(f)))`（`Rc` 为 `dyn(Rc.new(f))`，引用为 `dyn(&f)`；更长的值只给帮助） |
| E0620 具名普通值上的 `dyn(v)` | 装箱：`dyn(v)` → `dyn(Box.new(v))`（更长的值只给帮助） |
| E0628 `Trait.m(x, …)`，直接在 trait 上调用它要求的方法 | 用第一个参数的类型限定 trait：`View.view(c)` → `(C <: View).view(c)`（不调用的读取，或不接收 `self` 的成员，只给帮助） |
| import 的 kebab-case 写法恰好指向一个模块时的 `Module not found` | 把 import 字符串改写为该写法（`./string_util.yo` → `./string-util.yo`）；只做逐段的 `_` → `-` 与小写化，不做其他猜测。多个匹配，或违反命名规则的路径没有匹配时只给帮助 |

有三个关于写入的错误，其帮助行会指出出路，解释在有关所有权的章节里：E0917，写入没有声明为 `mut(...)` 的绑定（[SYNTAX.md](./SYNTAX.md#绑定默认不可变除非声明为-mutname)）；E0916，把 `mut(...)` 全局变量借给调用（[模块级位置](./OWNERSHIP_AND_BORROWING.md#模块级位置)）；E0919，经由 `Rc` 或 `Arc` 句柄写入（[写入共享的值](./SHARED_OWNERSHIP.md#写入共享的值)）。

### 按需改写

`yo fix` 的下列选项各做一种改写，不做别的。它们都会格式化改写过的文件，并接受 `--dry-run`：

| 选项 | 改写 |
| --- | --- |
| `--unused-imports` | 删除文件没有用到的导入名（[警告](#警告)） |
| `--module-names` | 把文件和目录重命名为 kebab-case，并改写相应的导入 |
| `--generic-bounds` | 写出 E0634 要求的约束 |
| `--rest-patterns` | 把 `.V(_, _)` 写成 `.V(..)` |
| `--unsafe-wraps` | 给写在 `unsafe(...)` 之外的原始操作包上它（E1001），并去掉不含原始操作的包裹（E1002）：[内存安全](./MEMORY_SAFETY.md#unsafe哪些操作写在里面) |
| `--one-clause` | 让 `requires`、`ensures`、`invariant`、`where` 或 `duck` 的每个条件各占一个子句（E0957） |
| `--spec-baseline` | 写出该包的 `spec-baseline.tsv`，它开启书面规约检查 E0953：[书面规约](./FORMAL_VERIFICATION.md#书面规约) |

**`--module-names`** 应用模块的命名规则：`.yo` 文件、目录与 `[modules]` 键都使用 kebab-case（[命名规范](./SYNTAX.md#命名规范)）。

- 给定路径下，名字含 `_` 或大写字母的每个 `.yo` 文件和目录都会被重命名：`_` 写作 `-`，大写转小写，去掉开头或结尾的 `-`（`array_list.yo` → `array-list.yo`，`_fsm.yo` → `fsm.yo`）。
- 所有解析到被重命名文件的位置都会被改写：`import("…")` 字符串、路径之上 `yo.toml` 的 `[modules]` 键与值，以及 `build.yo` 文件中 `root : "…"` 的路径。注释、shell 脚本或测试的字符串字面量中的路径不会改写。
- 重命名会打印出来：`fix: rename old -> new`；键则为 `[modules] old -> new`，下游包正是用这个名字导入的。
- 无法解析的导入会改为指向其 kebab-case 写法所对应的唯一模块，因此依赖重命名了模块的包只需运行一次 `yo fix . --module-names`。有多个候选时列出它们并保持原样。
- 若某个名字的新写法已经存在（`foo_bar.yo` 与 `foo-bar.yo` 并存），或两个名字会变成同一个，整次运行在写入任何内容之前就被拒绝。

**`--generic-bounds`** 针对 E0634 报告的每处用法（[见下文](#泛型约束e0634)），在恰有一个 trait 提供它时写出该约束：`x + y` 是 `Add(T)(Output :: T)`，`x == y` 是 `Eq(T)`，`x < y` 是 `Ord(T)`，`x.clone()` 是 `Clone`，调用的 `where(U <: Hash)` 是 `Hash`。同一参数的多个约束写进声明它的 `fn(...)` 或 `impl(...)` 上的一个 `where(T <: (A, B))`。`T(0)` 改为 `T.from_int_literal(0)` 并添加 `T <: FromIntLiteral`；把 `T` 传给被调用方的 `duck(U)` 参数时，给调用方加上 `duck(T)`。没有已知约束能提供的用法（`T` 的字段、数值转换、没有 trait 或有多个 trait 声明的方法）会被报告并保持原样，此时以非零状态退出。请重复运行，直到不再报告：函数体中第一个失败之后的用法，要等该失败消除后才会出现。

**`--rest-patterns`** 把 `match` 分支中任意深度的、子模式全是 `_` 且不少于两个的变体模式写成 `.V(..)`：`.Rect(_, _)` 变为 `.Rect(..)`，这样 `Rect` 增加字段后该分支仍能编译（[模式匹配](./PATTERN_MATCHING.md#模式的形式)）。`.Some(_)`、绑定或指名了字段的模式，以及元组和结构体模式保持不变。括号内带注释的模式会被报告并保持原样。该命令不做求值，因此不能求值的文件也会被改写。

## 泛型约束（E0634）

泛型函数体在定义处、依照其签名声明的约束检查一次，无论该函数是否被调用：类型变量只提供其 `where(...)` 约束所声明的东西，以及这些约束的父 trait 和以它们为条件的 blanket impl。类型变量上的运算符、方法、字段、`T.member`、`T(...)` 或数值转换，都是错误 E0634。把它传给另一个函数，而那个函数要求的约束无法由调用方的约束推出，也是 E0634。把受检的类型变量传给被调用方的 `duck(...)` 参数同样如此，除非调用方在自己的 `duck(...)` 中写出它：

```text
error[E0634]: no bound of `T` provides `clone` (`T` declares no bound)
  --> main.yo:5:49
  |
5 | twice :: (fn(generic(T : Type), x : &T) -> T)(x.clone());
  |                                                 ^^^^^
help: add `where(T <: Clone)` to the signature that declares `T`, or `duck(T)` to check this use at each instantiation instead
```

函数体中每一处这类用法都会报告。该检查在 `check`、`compile`、`build`、`test` 和语言服务器中运行，覆盖程序到达的每个模块，依赖也包括在内。类型为 `T` 的整数字面量写作 `T.from_int_literal(0)`，并要求 `T <: FromIntLiteral`；`T(0)` 是 E0634，其帮助会给出这种写法。`yo fix <path> --generic-bounds` 会写出它能确定的约束。只有实例化才能判断其用法的参数由签名的一个 `duck(...)` 子句指出，它的用法随后在每次实例化时检查（[FUNCTIONS.md](./FUNCTIONS.md#泛型函数)）。

## 泛型 `impl` 中 `Self` 的成员

如果类型构造器的所有 `impl`（不论针对哪些实参）都没有给出 `Self` 的某个方法或字段，使用它就在定义处报错，不论该类型是否被实例化：`self.no_such()` 与 `Self.no_such()` 是 E0610，不存在的字段是 E0406，与非泛型函数中相同。若某个 `impl` 在 `where` 条件下或针对其他实参给出了该成员，定义处接受，由各个实例判断。该判断在程序中所有 `impl` 注册完毕后进行，因此靠后的 `impl` 或其他模块中的 `impl` 同样算数。

## 警告

`check`、`compile` 与 `build` 还会携带警告级别的诊断，针对能编译但看起来有问题的代码。第一类是**未使用的变量**：已初始化但没有任何读取的局部变量，会在其作用域结束时警告一次：

```text
warning: unused variable `x`
 --> src/main.yo:3:3
  |
3 |   x := i32(7);
  |   ^
help: prefix the name with `_` to silence this warning
```

读取变量即视为使用；仅赋值不算（`x := 1; x = 2;` 仍会警告 —— 该值从未影响任何东西）。名称加 `_` 前缀可消除警告；参数与模块级绑定从不警告；警告绝不改变退出码。在 `json` 渲染中它们以 `"severity":"warning"` 的 JSON Lines 出现，`short` 中则是 `warning:` 行。

第二类是**未使用的导入**：顶层 `{ … } :: import("…")` 绑定了一个名称，而文件中再也没有写到它：

```text
warning: unused import `B`
 --> main.yo:1:6
  |
1 | { A, B } :: import("./lib.yo");
  |      ^
help: `yo fix main.yo --unused-imports` removes it, or rename it `B : _B` to keep it
```

判断依据是文件的文本，因此模板字符串、契约子句、`test(...)` 体或针对其他目标平台的分支中的使用都算数。只出现在 `.` 之后（成员、变体）的名称视为未使用。以 `_` 开头的绑定名称不会被警告，单独的 `import("…");` 也不会。命令指定的文件会被警告，它们导入的、属于同一项目（在其 `yo.toml` 之下）的模块同样会被警告。

`yo fix <path> --unused-imports` 删除这些名称；不带选项的 `yo fix` 对能通过检查的文件也会这样做。删到一个名称都不剩的列表会变为 `import("…");`，因为加载模块会注册它的 `impl` 并运行它的初始化代码。花括号内带注释的列表只会指出，保持原样。

第三类是**模块名**。`check` 与 `compile` 对其求值过的、名字含 `_` 或大写字母的每个 `.yo` 文件或目录警告一次，前提是它属于项目本地：其所在位置或上方有 `yo.toml`，且它不是内容存储中的依赖 ——

```text
warning: module file name `string_util.yo` is not kebab-case
 --> src/string_util.yo:1:1
help: rename it `string-util.yo`: `yo fix . --module-names` renames every such file and directory under the project and rewrites the imports, `[modules]` entries and `build.yo` roots that reach them
```

`yo fmt` 不会重命名文件，`yo fix <root> --module-names` 会（[见上文](#按需改写)）。

编译器还会警告两种情况：某个 `match` 分支被前面的几个分支共同覆盖；模式中的名称同时也是 `comptime` 参数或编译期变量的名称——这样的名称会绑定，而不是比较（[模式匹配](./PATTERN_MATCHING.md)）。

## 错误码与 `yo explain`

属于已知类别的错误在头部带有稳定的 `EXXXX` 错误码，末尾的 `help:` 行指向 `yo explain`。错误码属于错误本身，而不属于措辞：报告错误的代码会指明它的类别，因此同一个底层错误无论由哪个阶段报告都得到相同的错误码（类型不对的实参无论是函数实参还是变体载荷都是 E0601），改写消息也不会改变它的错误码。没有类别的错误不带错误码。

错误码按区段分配：E00xx–E02xx 语法，E03xx–E05xx 名称/作用域/模块解析，E06xx–E08xx 类型与 trait，E09xx–E10xx 所有权与异步，E11xx–E12xx 编译期，E13xx 内部代码生成，E15xx CLI/构建/依赖工具链。其中两个区段的错误没有源码区间。`E1301` 包装编译器内部错误（ICE）：那是编译器的缺陷，请报告它，不要在自己的程序里找原因。E15xx 大多来自 `yo install` / `yo add` / `yo update` —— 智能体在全新克隆上最先遇到的抓取、清单与锁的失败；其余的与后端有关：

| 错误码 | 失败 |
| --- | --- |
| E1501 | 依赖无法抓取（`--offline` 且缓存为空、仓库不可达、不存在或是私有的、`PATH` 中没有 `git`） |
| E1502 | 工作目录及其上级目录中没有 `yo.toml` |
| E1503 | `yo.lock` 与 `yo.toml` 不一致（`--locked` 下过期、缺失或不可用） |
| E1504 | 依赖树（刚抓取的，或存储中的）哈希与 `yo.lock` 记录不符 |
| E1505 | 依赖没有任何标签能满足对它的全部要求 |
| E1506 | 包名（`[package] name`、依赖键、`yo add --name`）不在 `[A-Za-z0-9_-]+` 之内 |
| E1507 | 经由 LLVM 后端构建时，没有能读取 LLVM IR 的 C 编译器（[C 还是 LLVM IR](./INSTALL.md#c-还是-llvm-ir--backend)） |
| E1508 | LLVM 后端不支持的目标 |
| E1509 | 只有另一个后端才有的选项，例如 C 后端下的 `--emit-llvm` |
| E1510 | LLVM 后端不编译的函数；`--backend c` 可以编译它 |
| E1511 | 编译器给了同一个值两个类型：编译器的缺陷，请报告 |
| E1512 | `build.c_library` 的源文件不是包内的 `.c` 或 `.m` 文件 |
| E1513 | 为 macOS 以外的目标编译 Objective-C，或者没有 Apple 的 SDK |
| E1514 | 为 macOS 以外的目标使用 `build.framework` |
| E1515 | 模块链接了由 Yo 代码构建的库：请把它链接到程序，或者导入那个模块 |

它们与其他错误一样带错误码和 `explain` 尾行渲染，`--error-format json` 也会携带错误码，因此处理错误的程序可以按类别分支，而不必匹配消息文字。

```text
$ yo explain E0401
E0401 — name not found

No binding with this name is visible at this point.

Check the spelling first. [...]

Example — this fails:
  main :: (fn() -> unit)({
    helpr();
  });
  helper :: (fn() -> unit)(());

Example — write this instead:
  [...]
```

- `yo explain --list` —— 列出所有已注册的错误码及其一行标题。
- `yo explain E0401 --format json` —— 以 JSON 输出完整条目（供工具使用）。
- `yo explain E0401 --lang zh-CN` —— 该条目的中文版本；环境变量 `YO_LANG=zh-CN` 的作用相同。

错误码不存在时，`yo explain` 会给出最接近的已有错误码。

## 错误报告在哪里

错误指向引起它的代码：与形参不符的那个实参、构造器调用缺少的那个字段。在检查你写的调用时于标准库内部引发的错误，会报告在那个调用处，并以附注给出标准库中的位置：

```text
error[E0602]: Type P does not implement required trait Display.
   --> main.yo:6:3
   |
 6 |   println(&p);
   |   ^^^^^^^
help: run `yo explain E0602` for more information

note: raised here, inside the standard library
   --> /…/std/fmt/index.yo:59:53
   |
59 | println :: (fn(generic(T : ?Sized), v : &T, where(T <: Display)) -> unit)({
   |                                                     ^^
```

## 诊断出现的位置

- `yo check`、`yo compile`、`yo build`、`yo test`、`yo install` —— 每个命令都按所选格式打印诊断，每条恰好打印一次。
- `yo lsp` —— 语言服务器通过结构化通道接收诊断（精确区间，无需重新解析文本），即使错误源于被导入的文件，编辑器也能得到精确的波浪线。
- 运行时 panic 携带位置后缀：`message (at app.yo:5:3)`，路径相对于文件所在包的根目录。经由标准库的 `panic`、`assert`
  系列以及 `Option`/`Result` 的 `unwrap`/`expect` 时，位置是调用方的 —— 它们都接受
  `(loc : SourceLocation) ?= caller_location()`。

## C 编译器诊断（`--line-directives`）

使用 [`--backend c`](./INSTALL.md#c-还是-llvm-ir--backend) 时，程序经由 C 编译。若不加处理，
C 编译器自己的诊断会指向生成的 `yo.c` 的某一行，而那是一个没人阅读的机器生成文件。
`yo compile --backend c --line-directives` 为它提供 Yo 位置：生成的 C 携带 `#line` 指令，把每条语句
映射回它的 `.yo` 源码；恢复指令则让编译器生成的代码（drop、异步状态机、
运行时支撑代码）保持真实的 C 行号：

```c
#line 42 "root:/app.yo"
  len := __yo_strlen(...);
#line 2603630 "out.c"
```

开启该标志后：

- C 调试器（编译产物上的 lldb/gdb，建议配合 `-g`）可以单步调试 `.yo`
  文件 —— 在 Yo 的行和文件上打断点都是有效的；
- 来自 Yo 代码的 C 编译器诊断报告 `.yo` 位置，并且编译失败时会把它们
  重新渲染为所选 `--error-format` 下的常规结构化诊断 ——
  `error: incompatible pointer types` 会像任何 Yo 错误一样带
  `--> app.yo:12:9` 锚点；
- 项目的文件写作 `root:/<路径>`，标准库的文件写作 `std:/<路径>`，包的文件写作
  `store:/<哈希>/<路径>`，因此生成的 C 与它们所在的目录无关。`yo compile -g` 无需其他设置：它把真实
  目录告诉 C 编译器，调试器便能找到这些文件。自行编译生成的 C 时，需要说明这些目录：
  可以告诉 C 编译器（`-fdebug-prefix-map=root:/=<项目目录>/`、
  `-fdebug-prefix-map=std:/=<std 目录>/`；`yo compile -g -v` 会打印它使用的选项），
  也可以之后告诉 gdb（`set substitute-path root: <项目目录>`）；
- `--emit-chunks` 同样支持：每个翻译单元的恢复指令指向该单元自己的
  chunk 文件。

该标志默认关闭（它会增大生成的 C，属于调试辅助）；想要源码级调试会话时
请与 `-g` 一起使用。

## 退出码

任何格式下，错误退出码为 `1`，成功为 `0`。机器使用方应以退出码判断结果、以 JSON 输出获取细节，而不是解析文字。
