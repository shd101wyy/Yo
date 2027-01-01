# Yo 语言语法

本文档描述了 Yo 编程语言在词法分析器和解析器（`src/lexer.yo`、`src/token.yo`、
`src/parser.yo`）中实现的语法规则。

## 源代码文本

源文件是 UTF-8 编码，一行以 LF 或 CR LF 结尾。每个 CR LF 首先被读作一个 LF，因此
无论文件以哪种行尾保存或检出，含义都相同；`yo fmt` 写出 LF。后面没有换行符的回车符
无论出现在哪里都是错误（E0013）。文件开头的字节顺序标记会被跳过。

## 核心语法

```abnf
;; 顶层程序结构
;; 解析器扫描 token 流，跳过空白、注释和分号，逐个解析表达式。
;; 两个表达式之间必须有 `;`：换行或注释不会结束一个表达式（E0008）。
;; 最后一个表达式之后的 `;` 会向程序追加一个结尾的 unit `()` 表达式。
Program ::= (WsOrComment | ';')* [Expression (WsOrComment* ';' (WsOrComment | ';')* Expression)*] (WsOrComment | ';')*

;; 表达式 — 最基本的构造
;; Yo 中一切皆为表达式
Expression ::=
  | PrefixExpression                 ;; -x、!flag、&v、*T、?T
  | PrimaryExpression PrimaryEnd*

;; 前缀表达式 — 裸前缀运算符只绑定恰好一个后缀表达式：
;; 主表达式加上其紧随（无空白）的调用和点链。嵌套前缀递归：
;; `**T` = `*(*(T))`，`?*T` = `?(*(T))`。
PrefixExpression ::= PrefixOperator Operand
PrefixOperator   ::= '-' | '!' | '~' | '&' | '&mut' | '*' | '?'

;; 主表达式 — 任何表达式的起始点
PrimaryExpression ::=
  | Atom
  | ParenExpression
  | ArrayExpression
  | CurlyBracketExpression
  | DotExpression
  | TemplateString

;; 后缀操作 — 可跟在主表达式后面的后缀操作
PrimaryEnd ::=
  | FieldAccess           ;; obj.field 或 .variant
  | InfixOperator         ;; expr + expr
  | FunctionCall          ;; func(args)，且 '(' 前不能有空白
```

## 原子

```abnf
;; 原子 — 表达式的最小单元
Atom ::= Literal | Identifier | Operator

;; 字面量
Literal ::=
  | BooleanLiteral
  | NumberLiteral
  | StringLiteral
  | TemplateString
  | CharLiteral

BooleanLiteral ::= "true" | "false"

;; 数值字面量 — 一个数字是一个 token。
;; 只有十进制数字允许 `_` 分隔符；十六进制/二进制/八进制形式只接受裸数字。
NumberLiteral ::= IntegerLiteral | FloatLiteral

IntegerLiteral ::=
  | DecimalInteger
  | HexInteger
  | BinaryInteger
  | OctalInteger

DecimalInteger ::= Digit (Digit | '_')*
HexInteger     ::= '0' ('x' | 'X') HexDigit+
BinaryInteger  ::= '0' ('b' | 'B') ('0' | '1')+
OctalInteger   ::= '0' ('o' | 'O') OctalDigit+

;; Float token 需要小数部分或指数 —— C/Rust/Go 规则：`1e5` 是 Float
;; （f64 100000.0）。只有当 '.' 后面是数字时才开始小数部分：
;; `1.foo` 词法分析为 `1` `.` `foo`；`1..2` 分析为 `1` `..` `2`。
FloatLiteral ::= Digit (Digit | '_')* '.' Digit (Digit | '_')* Exponent?
               | Digit (Digit | '_')* Exponent

Exponent     ::= ('e' | 'E') ('+' | '-')? Digit (Digit | '_')*
;; 带符号但无数字（`1e+`）不是指数：token 保持为 Integer `1`，
;; `+` 作为运算符进行词法分析。

Digit          ::= '0'..'9'
HexDigit       ::= '0'..'9' | 'a'..'f' | 'A'..'F'
OctalDigit     ::= '0'..'7'

;; 字符串与字符字面量
;; 双引号字符串只占一行：闭合引号前出现原始换行符是"未终止的字符串字面量"
;; 错误（多行请用模板字符串）。转义在求值时解码；未知转义原样保留
;; （连反斜杠一起保留）。
StringLiteral  ::= '"' StringChar* '"'
StringChar     ::= [^"\n\r\\] | EscapeSequence

EscapeSequence ::= '\\' AnyChar
;; "" 字符串中可识别的转义：
;;   \n \t \r \\ \" \' \0 \b \f \v
;;   \uXXXX        —— 恰好四个十六进制数字
;;   \u{X..XXXXXX} —— 一到六个十六进制数字；最大码点是 10FFFF，拒绝代理区
;;   \uXXXX 高代理紧跟 \uXXXX 低代理会合并为一个星面码点（JSON 规则）

;; 模板字符串（反引号）— 多行字面量。可以跨行，`${expr}` 插值一个 Yo
;; 表达式（跟踪嵌套花括号；插值文本由子解析器解析）。模板由词法分析器
;; 解码 —— 这正是它与 "" 字符串的区别，后者的转义在求值时才解码。
TemplateString ::= '`' TemplateChar* '`'
;; TemplateChar ::= 除未转义的 '`' 之外的任意字符
;; 可识别的转义：上面 "" 列表中的全部，外加
;;   \`（字面反引号）   \$（字面美元符 —— 抑制插值）
;; Interpolation ::= '${' Expression '}'
;;                | '${' Expression ':' FormatSpec '}'
;; FormatSpec    ::= 一个或多个 [0-9A-Za-z] 或 . < > ^ + - # * _ = ~ ?
;; （不含空格、括号或引号 —— 这样 spec 回溯永远不会越出插值）。
;; `${expr:spec}` 在模板 formatter 的 `spec_begin("<spec>")` 与 `spec_end`
;; 之间用 `fmt` 写入 `expr`；以 `?` 结尾的 spec 用 `debug_fmt` 写入，
;; 并使用 `?` 之前的 spec。
;; 剥离出的 spec 还必须是格式文法
;; [[fill]align][+][#][0][width][.precision][kind]（align 为 < > ^，kind 为
;; x X b o）的一个完整实例：它在编译期检查，不符合的 spec 是 E0931。

CharLiteral ::= "'" (CharChar | EscapeSequence) "'"
;; 内容必须恰好是一个字符（或反斜杠加一个字符）：'ab' 是词法错误。
;; 值是该字符的码点，类型是 comptime_int：'a' 是 97。可识别的转义：
;; \n \t \r \\ \' \" \0 \a \b \f \v；其他转义（包括 \u）是错误。
;; 在文件末尾被截断的字面量保留其单个字符（文件末尾的 'a 是合法 char token）。
CharChar ::= 除 ("'" | '\\') 之外的任意字符
```

## 标识符与运算符

```abnf
;; 标识符
;; 码点 U+00A0 及以上的任意字符都可以出现在标识符中（无论是否为字母），
;; 另加 ASCII 字母和 `_`。没有结尾的 `!` 或 `?` —— `foo?` 是标识符 `foo`
;; 后跟运算符 `?`。名字 `∀` 与 `∃` 是词法错误：量词写作 `forall(...)` 与
;; `exists(...)`。
Identifier ::= IdentifierStart IdentifierContinue*

IdentifierStart    ::= '_' | 'a'..'z' | 'A'..'Z' | Rune(≥ U+00A0)
IdentifierContinue ::= IdentifierStart | Digit
Digit              ::= '0'..'9'

;; 运算符 — Yo 拥有封闭运算符集。
;; 运算符字符串会按下面的表贪婪切分（最长匹配优先）；某个字符处没有任何表内
;; 运算符开始即为词法错误。因此 `**x` 词法分析为 '*' '*' 'x' —— 不存在 `**`
;; token。新运算符像关键字一样被慎重地加入编译器。
;; `@`、`$` 和 `\` 是运算符字符（会开启一个串）但不在任何表中，
;; 因此任何使用都是 "unknown operator" 词法错误。
Operator      ::= DotOperator | TableOperator

;; `.` 有自己的 TokenKind；其余是 Operator token。`#` 与 `...#` 不是 token：
;; `#` 是词法错误。
DotOperator   ::= '.' | '..' | '..=' | '...'

TableOperator ::= ;; 三字符（最先匹配）
                  '==>'
                  ;; 两字符（其次匹配）
                  '!=' | '&&' | '->' | '::' | ':=' | '<:' | '<<' | '<='
                | '==' | '=>' | '>=' | '>>' | '?=' | '||'
                  ;; 单字符
                | '!' | '%' | '&' | '*' | '+' | '-' | '/'
                | ':' | '<' | '=' | '>' | '?' | '^' | '|' | '~'
                  ;; 位于串尾、且紧跟单词 `mut` 的 '&' 与它合为一个 token
                | '&mut'

;; 保留运算符 — 可被词法分析但永远不能被绑定或重载：
;; '=' ':=' '::' ':' '=>' '->' '<:' '?=' '&&' '||' '..' '..=' '...' '==>'
;; （'==>' 是 ghost 专属蕴含：仅用于契约子句 / ghost 绑定）

;; 不存在反引号中缀形式：反引号总是开启模板字符串，
;; 因此 `a `add` b` 是语法错误。
```

### 保留名

绑定不能使用编译器在查看任何绑定之前就解析的名字。每种绑定位置都会检查：`::`、`:=`、带类型的 `(x : T) = v`、参数（包括闭包参数）、闭包捕获项、带标签的返回值、模式绑定、解构绑定以及导入重命名。这样的绑定是错误 E0407，其帮助信息会指出该词并建议改名（`law_`）；当文件中能找到全部用法时，`yo fix` 会重命名该绑定及其所有用法。保留名包括：

- 每个按名字调用的内建：`consume`、`try`、`the`、`size_of`、`type_of`、`requires`、`ensures`、`old`、`law`、`ghost`、`forall`、`begin`、`tuple`、`array`、`struct`、`enum`、`trait`、`impl`、`import`、`match`、`cond`、`while`、`derive` 等（见 `yo explain E0407`），以及调用头 `if`、`for`、`return`、`break`、`continue` 和 `clone`；
- 内建类型名：`i8` `i16` `i32` `i64` `u8` `u16` `u32` `u64` `f32` `f64` `usize` `isize` `bool` `str` `unit` `never` `Type` `Trait` `Origin` `comptime_int` `comptime_str` `comptime_float`；
- `mut`，以及为验证内建保留的词 `logic` 和 `lemma`；
- 所有以 `__yo_` 开头的名字，即编译器的命名空间。

C 互操作类型名（`int`、`char`、`short`、`long`、`void` 等）不是保留名：同名绑定会遮蔽该类型。只在某个位置才是关键字的词（`fn`、`generic`、`where`、`comptime`、`using`、`thread_local`、`export` 等）、`assert`、`exists` 和 `panic` 都是普通名字。结构体字段、方法和具名参数可以使用任何名字：`p.law` 和 `P(law : 1)` 都不是绑定。

## 复合表达式

```abnf
;; 括号表达式
;; 可以是：分组、unit 值、元组值或元组类型。
;; 在同一个 (...) 中混用 `,` 和 `;` 是解析错误。
ParenExpression ::=
  | '(' ')'                                           ;; Unit 值 ()
  | '(' Expression ')'                                ;; 分组
  | '(' Expression (',' Expression)+ ','? ')'         ;; 元组值（逗号分隔）
  | '(' Expression (';' Expression)+ ';'? ')'         ;; 元组类型（分号分隔）

;; 数组表达式
;; 在同一个 [...] 中混用 `,` 和 `;` 是解析错误。
ArrayExpression ::=
  | '[' ']'                                           ;; 空数组值
  | '[' Expression (',' Expression)* ','? ']'         ;; 数组值（逗号分隔）
  | '[' Expression ';' Expression ']'                 ;; 数组类型 [T; N]
  | '[' Expression ']'                                ;; 切片类型 [T]

;; `[T]` 是非定长切片类型 `Slice(T)`，只能位于指针之后：`&[T]`、`&mut [T]`、
;; `*[T]`。`[T;]` 没有给出长度，
;; 是解析错误。单元素数组值用尾随逗号书写：`[expr,]`。

;; 花括号表达式
;; `.{ … }` 构造记录，绑定一侧的 `{ names }` 选取字段，其余所有 `{ … }` 都是块。
;; 在表达式位置，裸花括号组是块：`{ e }` 的值是 `e`，`{ s; e }` 的值是 `e`，
;; `{ s; }` 和 `{}` 的值是 unit。裸表达式花括号内直接出现 `,` 或
;; `label : value` 对是 E0007（修复方式是补上点）。绑定位置（`:=`、`::` 和
;; 解构 `=` 的左侧；`match` 分支的模式及其所有子模式；`for` 的元素模式；
;; 闭包的参数和捕获列表）使用不带点的裸字段列表；在那里写点是 E0007。
RecordLiteral ::=                                     ;; 仅表达式位置
  | '.{' (Field (',' Field)* ','?)? '}'               ;; '.' 与 '{' 相邻
Block ::=
  | '{' '}'                                           ;; unit
  | '{' Expression '}'                                ;; 值为 Expression
  | '{' (Expression ';')+ Expression? '}'             ;; 值为最后一个 Expression；尾随 ';' 时为 unit
FieldList ::=                                         ;; 仅绑定位置
  | '{' (Binder (',' Binder)* ','?)? '}'

;; 记录的 Field 是裸标识符（改写为 `name : name`）、`key : value` 对或
;; 借用简写 `&y` / `&mut y`。`.{ 1, 2 }` 是错误，提示写元组 `(1, 2)`；记录值中的 `...` 是 E0012。
Field ::= Identifier | Identifier ':' Expression | '&' Identifier | '&mut' Identifier
Binder ::= Identifier | 'mut' '(' Identifier ')' | Identifier ':' Pattern | '&' Identifier | '&mut' Identifier | '...'

;; `.{}` 是空记录，即零字段结构体的“值”；`{}` 和 `()` 是 unit。

;; 点表达式
;; 前导点用于枚举变体或标签联合
;; 示例：.Some(value) 或 .Ok
DotExpression ::= '.' PrimaryExpression
```

## 函数调用与运算符

```abnf
;; 字段访问
;; 点的两侧都必须紧贴，只有一个例外：位于行首的点会延续表达式
;; （跨行方法链）。以点结尾的行是错误。
FieldAccess ::= Expression '.' PrimaryExpression

;; 中缀运算符
;; Yo 没有运算符优先级。同一运算符的链在任意操作数个数下都左结合；
;; 相邻的不同运算符需要显式括号。显式加括号的右操作数保留其分组：
;; 20 - (5 - 4) - 3 是 (20 - (5 - 4)) - 3，绝不会被重新结合。
InfixOperator ::=
  | Whitespace* Operator Whitespace* Expression       ;; 普通中缀：a + b

;; 函数调用
;; 调用必须使用括号，且 '(' 前不能有空白。
;; 参数列表中 ')' 前不允许尾随逗号。
FunctionCall ::=
  | Expression '(' ArgumentList ')'                   ;; func(arg1, arg2)

ArgumentList ::= [Expression (',' Expression)*]
```

## 函数签名与参数修饰符

参数是 `label : Type`。标签可选地被修饰符调用 `comptime`
包裹，类型可选地带一个借用符号前缀 `&` 或 `&mut`：

```abnf
Parameter ::= ParameterLabel ':' ParameterType
ParameterLabel ::=
  | Identifier                  ;; 按值；类型带符号时为借用
  | 'comptime' '(' Identifier ')' ;; 仅限编译期的参数
ParameterType ::=
  | Type                        ;; 按值：复制（Copy）或移动
  | '&' Type                    ;; 对调用方值的只读借用
  | '&mut' Type                 ;; 对调用方位置的独占借用（写入落在那里）
```

`&mut` 是一个记号。同一个 `ParameterType` 也用于接收者（`self : &Self`、
`self : &mut Self`）、编译期参数（`comptime(x) : &T`）、带注解的闭包参数
（`(v : &T) => ...`），以及带标签的 `Fn(...)` / `fn(...)` 槽位，包括在
`Impl(...)` 和 `Dyn(...)` 之内（`Fn(v : &T) -> R`）。函数类型的槽位总是需要
标签：不接受 `Fn(&T)`。

```yo
swap :: (fn(a : &mut i32, b : &mut i32) -> unit)({ ... });
take :: (fn(victim : Holder) -> unit)({ ... });
```

局部借用把一个名字绑定到某个位置，重指向则把已有的借用移到另一个位置：

```abnf
BorrowPlace ::=
  | '&' Place                   ;; 只读
  | '&mut' Place                ;; 独占
LocalBorrow ::=
  | Identifier ':=' BorrowPlace                            ;; y := &mut place;
  | '(' Identifier ':' ('&' | '&mut') Type ')' '=' BorrowPlace ;; (y : &T) = &place;
RePoint ::= Identifier '=' BorrowPlace                     ;; cur = &mut n.next;
```

`cur = &mut place` 重指向 `cur`，`cur.* = v` 则通过借用把 `v` 写入被借出的位置。
右侧是值的 `cur = v` 是 E0926。

闭包的捕获列表和借用形式的 `for` 使用同样的符号：

```abnf
CaptureEntry ::=
  | Identifier                  ;; 按值：{ x }
  | Identifier ':' Expression   ;; 按值：{ n : s.len() }
  | Identifier ':' BorrowPlace  ;; 借用：{ name : &s, z : &mut w }
  | '&' Identifier              ;; y : &y 的简写
  | '&mut' Identifier           ;; z : &mut z 的简写
BorrowedFor ::= 'for' '(' BorrowPlace ',' ClosureLiteral ')' ;; for(&mut xs, x => ...)
```

`&` 与 `&mut` 的位置规则：

- 在槽位中它们是**模式**：作为参数类型和局部借用位置的前缀。在类型单独出现的
  地方（`T :: &i32`、`Option(&T)`、结构体字段 `f : &T`），它们构成
  **引用类型**；`&(&T)` 是指向引用的引用，在槽位中写作 `& &T`，对引用绑定 `r`
  写的 `&r` 就是这种类型。结构体、枚举、元组、数组或 `ArrayList` 可以持有引用；以引用为元素的
  其他集合或计数句柄（`HashMap(K, &T)`、`Rc(&T)`）是错误。
- 双参数形式 `&(T, p)` / `&mut(T, p)` 是**带 origin 的引用**：
  作为参数类型时，`x : &(T, p)` 就是 origin 为 `p` 的 `x : &T`，其中 `p` 是用
  `generic(p : Origin)` 声明的 origin 参数，或它们的并集 `(p, q)`。第二个参数按其
  种类解读：那里出现类型是错误（指向元组的引用是 `&Tuple(A, B)`）。作为投影的
  结果类型时，`-> &(T, o)` 写出结果借自的 origin：origin 参数、引用参数的位置
  （`-> &(T, xs)`）或它们的并集；那里写按值参数是 E0912。在值位置，
  `&(a, b)` 仍是 `a & b` 的运算符调用形式。
- 在**返回类型位置**（`-> &T`、`-> &mut T`、`-> (name : &mut T)`）它们声明一个
  **投影**：函数体产出用结果符号书写的位置（`&self.a`、
  `&mut self.rows(i)`），或引用绑定（`x : &T` 的 `x`；结果是引用位置），其根是函数的某个借用参数。投影通过下标（`x(i)`）
  到达，也可以直接调用（`t.index(i)`），其结果就是那个位置：可作操作数、接收者、
  借用实参、局部借用（`r := t.index(i)`），`&mut` 投影的结果还可作 `=` 的左边
  （[TRAITS.md](./TRAITS.md#投影)）。
- `mut` 是保留字：名为 `mut` 的绑定或参数是错误。
- 语义见 [OWNERSHIP_AND_BORROWING.md](./OWNERSHIP_AND_BORROWING.md)。

在调用处，被借出的实参带有与参数匹配的标记：

```abnf
BorrowArgument ::=
  | '&' Expression              ;; 借给 '&T' 参数：show(&s)
  | '&mut' Expression           ;; 借给 '&mut T' 参数：swap(&mut x, &mut y)
```

`&x` 只表示借用：即这个标记、局部借用、捕获项、借用形式 `for` 的来源、`match` 的被匹配值，
或类型中含有引用的元组元素与字段。裸指针写作 `addr_of(x)`（不安全代码）；`&x` 出现在其他位置，
或传给裸指针参数、类型不是引用的按值参数，都是错误，并给出 `addr_of(x)`
（按值参数还会给出 `x` / `x.clone()`）。

## 注释与空白

```abnf
;; 空白 — 恰好这三种；'\n' 代表文件中的每个 LF 或 CR LF（见“源代码文本”）
Whitespace ::= ' ' | '\t' | '\n'

;; 注释 — `///` 和 `/**`（以及 `//!` / `/*!`）形式是文档注释，
;; 由 `yo doc` 提取。
SingleLineComment    ::= '//' [^\n]* '\n'?
DocLineComment       ::= '///' [^\n]* '\n'?     ;; 但 '////' 是普通注释
InnerDocLineComment  ::= '//!' [^\n]* '\n'?
MultiLineComment     ::= '/*' (MultiLineComment | [^*] | '*' [^/])* '*/'
DocBlockComment      ::= '/**' MultiLineComment '*/'   ;; 但 '/**/' 是普通注释
InnerDocBlockComment ::= '/*!' MultiLineComment '*/'
;; 注意：多行注释支持嵌套

;; token 分隔符
Separator ::= ',' | ';'
```

## 解析规则

### 空白敏感性

1. **字段访问**（`.`）：点的两侧不允许空白，例外是行首的点 —— 它延续
   表达式（跨行方法链）：

   - 合法：`obj.field`、`person.name`
   - 非法：`obj . field`、`obj .field`
   - 合法（方法链）：

   ```yo ignore
   n := list
     .len()
     .to_string();
   ```

   - 非法：以点结尾的行（`list.` 在行尾，`.len()` 在下一行）

2. **函数调用**：调用必须紧跟括号

   - 合法：`func(arg1, arg2)`
   - 非法：`func (arg1, arg2)` 或 `func arg1, arg2`
   - 控制流关键字也是调用：写 `return(value)` 或 `return()`
   - 前缀运算符（`-` `!` `~` `&` `*` `?`）只绑定恰好一个后缀表达式：`-1`、`!ready`、`&x`、`?*T`、`3 - -3` 都合法；中缀操作数仍需括号（`-(1 + 2)`），括号调用形式（`-(x)`）不变

3. **中缀运算符**：没有优先级
   - 同一运算符的链在任意操作数个数下都左结合：`a + b + c` ⇒ `(a + b) + c`，`20 - 5 - 4 - 3` ⇒ `(((20 - 5) - 4) - 3)`
   - 显式加括号的右操作数保留其分组：`20 - (5 - 4) - 3` 是 `(20 - (5 - 4)) - 3`
   - 相邻的不同运算符需要显式括号：`a + b * c` 是错误；写 `(a + b) * c` 或 `a + (b * c)`
   - 当混用只有一种分组时，该错误（E0003）会指明分组：`x := 1 + 2` 附加 "Wrap the right-hand side in parentheses: name := (1 + 2)."，`x : i32 = 5` 附加 "Parenthesize the annotated binding: (name : Type) = value."，`x : i32 => x` 附加 "Parenthesize the annotated parameter: (name : Type) => body."，`n <= i32(1) => v` 附加 "Parenthesize the whole condition: (condition) => value."。存在两种真实分组的混用（`a + b * c`）不给提示
   - 标准中缀：`a + b`

4. **`if(...)` 是语法糖**：`if` 调用在解析期被脱糖为 `cond(...)`
   （`src/expr.yo` 的 `desugar_program_if_calls`）；脱糖无法处理的调用
   （参数个数不对、标签不匹配）是错误。

### 分隔符语义

1. **逗号（`,`）**：构造数组字面量、元组值或记录字面量

   - 在 `[]` 中：数组字面量
   - 在 `()` 中：元组值
   - 在 `.{}` 中：记录字面量（匿名结构体）；在绑定位置的 `{}` 中：字段列表

2. **分号（`;`）**：构造类型表达式或 begin 块
   - 在 `()` 中：元组类型
   - 在 `[]` 中：数组类型 `[T; N]`
   - 在 `{}` 中：begin 块（语句序列）

### 特殊情形

1. **空构造**：

   - `()` - unit 值
   - `[]` - 空数组
   - `.{}` - 空记录
   - `{}` - 空块（unit）

2. **记录简写**：

   - `.{ x, y }` 脱糖为 `_( x: x, y: y )`
   - 没有冒号的标识符把名字同时用作键和值

3. **前导点**：
   - `.Something` 是枚举变体或标签联合的简写
   - 可带可不带参数：`.Ok(value)` 或 `.None`
