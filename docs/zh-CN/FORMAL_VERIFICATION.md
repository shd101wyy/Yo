# 形式化验证

Yo 拥有 Dafny/SPARK 传统的编译期验证器：带契约注解的函数（以及
**未注解**的函数）会被符号执行，其证明义务由固定版本的
[Z3](https://github.com/Z3Prover/z3) SMT 求解器判定。证明会替代运行期
检查；被驳倒则是带着具体反例的编译错误。`yo check`、`yo compile`、`yo build`
与 `yo verify` 各自证明它们所指向的模块，没有开关，也没有 pragma
（[哪些模块被证明](#哪些模块被证明)）。

```bash
# 验证一个文件（或目录）—— 任何失败都以非零退出码结束
yo verify ./src/my_spec.yo

# 查看单个函数的完整明细（按 fn@路径:行号 子串匹配）
yo verify ./src/my_spec.yo --explain abs

# JSON 报告
yo verify ./src/my_spec.yo --format json
```

## 契约

契约是函数签名里的内建调用。返回值通过 `-> (name : T)` 的标签命名
—— 没有 `result` 这种魔法标识符。

```yo
abs_i32 :: (fn(x : i32, requires(x >= i32(-2147483647)), ensures(r >= i32(0))) -> (r : i32))(
  if(x < i32(0), i32(0) - x, x)
);

safe_div :: (fn(x : i32, y : i32, requires(y != i32(0)), ensures(r == (x / y))) -> (r : i32))(
  x / y
);
```

`abs_i32` 必须带上 `requires`：当 `x = i32(-2147483648)` 时，`i32(0) - x`
没有非负结果，而验证器严格按生成的 C 建模。去掉这个前置条件，`yo verify`
就会驳倒 `ensures`，并给出 `counter-example: x = #x80000000`。

验证是**模块化**的（Dafny 模型）：

| 位置 | `requires(P)` | `ensures(E)` |
| --- | --- | --- |
| 函数自己的文件 | 入口处**假设**成立 | 每条退出路径都要**证明** |
| 任意调用点 | 在调用方路径条件下**证明** | 调用后**假设**成立 |

调用方从不展开被调方的函数体 —— 只读签名。当前命令不证明的模块（std、
依赖）中的函数，在它所证明的调用点仍然提供可用的契约；只是它自己的函数体
不被证明。

在上述每个位置，子句的含义都是它在**声明处**的含义。它可以使用函数的参数、结果
标签、函数自己的以及所在 `impl` 的 `generic(...)` 绑定名、`Self`，以及声明它的模块
所绑定的名字。调用方模块或实现该 trait 的模块中同名的常量或函数永远不会被读取；
声明作用域没有绑定的名字是 E0401。

由 `extern(...)` 或 `c_include(...)` 声明的函数没有函数体，因此不带契约：写在那里的
`requires`、`ensures`、`decreases` 或 `assumed()` 是 E0947，因为没有任何东西会检查它。
请在于 `unsafe(...)` 中调用该声明的 Yo 函数上写契约，它的 `ensures` 会在每次返回处被断言。

调用除结果之外可能改变的东西称为它的**框架（frame）**，调用的框架就是它的
`&mut` 实参。传给 `&mut` 参数的实参，以及契约用 `old(...)` 关联的列表实参，
会被重新绑定为被调方返回后的值。调用方拥有或借用的其他值都保持调用前遍历
已知的内容：值只有一个所有者，没有收到它的被调方无法触及它。绕开这一点的
途径都在子集之外：被遍历的函数体不读取模块级全局变量，经由闭包或函数值的
调用不被遍历，`&mut` 实参必须是一个普通名字。不经过 `&mut` 实参到达的值 ——
单元（cell）的负载、闭包对 `&mut` 的捕获、类型带有 origin 的按值持有者 ——
不会被重新绑定；只有这些途径都留在子集之外时这才是可靠的；把它们纳入时，
必须把框架扩展到它们（类型带有 origin 的按值参数，`type_carries_origin`；
闭包的捕获位置）。

重新绑定描述的是被调方退出时的 `&mut` 实参，所以结果可能保留该借用的调用
属于子集错误：结果的 origin 写出了这个 `&mut` 参数（`-> Writer(buf)`、
`-> &mut(i32, buf)`），或省略了 origin（即所有引用参数的并集），或者结果
持有一个不透明的 `Impl(...)` 值。调用返回之后经由结果的写入会到达该实参，
而遍历不会跟踪它。结果只保留另一个参数的借用（`-> &(i32, s)`）时，调用不受影响
（`issues/fixed/2026-12-14-the-verifier-pins-a-mut-argument-whose-borrow-a-non-generator-result-carries-past-the-call.md`）。

### Trait 契约（可变性 + 继承）

trait 方法可以在签名里携带契约，`impl` 方法也可以为同一方法声明
自己的契约。二者在 impl 注册时相互校验：

| 义务 | 方向 | 原因 |
| --- | --- | --- |
| `trait.requires ⇒ impl.requires` | 逆变（可放宽） | 分发调用方只证明 trait 的前置条件，因此 impl 只能放宽、不能收紧 |
| `impl.ensures ⇒ trait.ensures` | 协变（可加强） | trait 的承诺是下限，因此 impl 只能加强、不能削弱 |

```yo
ClampBound :: trait(
  get : (
    fn(self : Self, i : i32, requires(i >= i32(0)), ensures(result >= i)) -> (result : i32)
  )
);

// 可证明：requires 放宽为 i >= -1，ensures 加强为 result == i。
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

在 `impl` 中写成函数字面量、且**不**声明任何自己契约的方法会**继承**
trait 方法的契约 —— 它们像自己声明的一样注册到方法值上，并以该方法
自己的参数名与返回标签拼写（trait 的第 i 个参数即方法的第 i 个参数）。
方法体像对待自己声明的契约一样在运行时断言它们：入口处与每个返回处，
因此经由 trait、`Dyn` 或泛型约束的调用同样受检；该方法自己的验证任务
要用函数体证明它们（依赖继承来的 `requires` 的证明在没有继承时必然
失败）。以闭包字面量写成的方法与 trait 的 `?=` 默认实现以同样方式继承。
绑定到该成员的具名函数不继承：如上面的 `get_impl`，它自己声明契约，
可变性义务再对照 trait 的契约检查它。绑定一个未声明契约的具名函数是
错误（E0633），因为没有任何东西会检查该成员的契约。
可变性义务注册为一个合成的 `impl-variance@module:row:label` 验证
任务 —— 每个蕴涵一条断言，在 impl 的参数上证明、返回标签作为额外
的符号值 —— 走普通流水线。impl 的谓词必须使用 trait 的参数与标签
拼写；不一致会在义务处以未绑定名字报错。收紧前置条件的 impl 会被
以分发的反例驳倒（上例的孪生版本在 `i = 0` 处驳倒）。

### 观察者：关于处理器状态的契约

若 trait 的契约要谈论 `self` 背后的状态，就通过**观察者**来指称该状态：
receiver 为 `self : &Self`、没有 `&mut` 参数、有结果、不带 `requires` 或
`ensures`、并且被同一 trait 中某个成员的子句读取的成员。受该 trait 约束的
函数的子句可以读取观察者，但不会使成员成为观察者。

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

- **在具体 receiver 上，观察者的含义是它在该类型 `impl` 中的函数体**：
  `i64` 上的 `count` 就是 `self.*`。`tick` 自己的验证任务借此证明它继承的
  `ensures`（加二的 `tick` 会被驳倒）；`twice` 由 `tick` 的契约证明自己的
  `ensures`：每次调用之后，`&mut` receiver 是一个新项，`old(...)` 读取调用
  之前的项。
- **观察者的每个实现都具有 `logic` 函数的形式**：在每条路径上都有值的单个
  表达式，没有循环、赋值、`return`、`panic` 和 `unsafe(...)`，不读取模块级
  `mut` 绑定，并且只调用规约可以调用的东西：运算符、字段读取、`logic` 函数、
  列表读取 `len`、`is_empty` 和 `get`、观察者，以及函数体（传递地）通过同一
  检查、不带契约的函数（E0637，无论模块是否被证明都检查）。正是这一点使观察者成为其
  receiver 的函数。没有被 trait 的任何子句读取的
  `&Self` 成员不是观察者，其实现不受此限制。
- **观察者会运行**：读取观察者的子句与其他子句一样在运行时断言，无论调用是
  直接的还是经由泛型约束。
- **经由类型变量或 trait 对象，观察者是 receiver 的函数**，除此之外对它
  一无所知：相等的 receiver 项给出相等的值。泛型执行者只凭成员的契约即可
  证明，对每个实现都成立：

  ```yo
  twice :: (
    fn(generic(C : Type), c : &mut C, where(C <: Counter), requires(c.count() < i64(10)), ensures(c.count() == (old(c.count()) + i64(2)))) ->
      unit
  )({
    c.tick();
    c.tick();
  });
  ```

  断言更多（两次调用得到 `+ 3`）的执行者会被驳倒。没有被其 trait 的任何
  子句读取、不带契约的成员不是观察者，经由约束读取它的子句在验证子集之外。

### 泛型函数

**泛型**函数的契约在其调用点结算 —— 仍是 Dafny 模块化模型：泛型
函数体被抽象地验证一次（`T` 是只被透传的不透明排序；作用在 `T` 上的
`==`、`!=` 以及其他运算符都超出该抽象范围，因为实例的 `Eq` 既不必自反（如
`f64`），也不必只取决于操作数本身（如经由共享的 cell）），并且每个单态化调用点会针对调用
方路径条件**证明**泛型的 `requires`，并把它的 `ensures` 作为新结果
项**假设**下来。两处机制支撑这一点：特化会把契约表再键到特化函数
id 上；调用点会以**具体**实参类型求值签名谓词（在泛型自己的定义
处，谓词无法求值 —— 作用在类型变量上的运算符没有编译期实现 ——
正是调用点求值给了验证器带类型的谓词节点）。

```yo
pick :: (
  fn(generic(T : Type), flag : bool, a : T, b : T, where(T <: Eq(T)), ensures((result == a) || (result == b))) -> (result : T)
)(if(flag, a, b));

// pick 自己的函数体在运行时检查：它的 ensures 比较两个 T 值。
// 调用方的后条件通过在 i32 上求值的 pick ensures 得到证明。
caller :: (fn(ensures((r == i32(1)) || (r == i32(2)))) -> (r : i32))(
  pick(true, i32(1), i32(2))
);
```

违反泛型 `requires` 的调用方（给 `requires(flag)` 的被调方传
`flag = false`）会在调用点被以反例驳倒。

在泛型函数体内，约束提供的方法就是该 trait 的成员，对每个实例化都相同。
对 trait 声明了契约的成员的调用，按该契约证明一次：函数体在成员参数绑定到
实参后证明成员的 `requires`，把成员可能写入的每个实参（`&mut` 参数，
包括接收者）重绑定为新项，并在新的结果项上假设成员的 `ensures`。
不读取任何实现；每个 `impl` 在自己的任务中为自己的函数体负责。对 trait
对象（`&Dyn(Tr)`、`&mut Dyn(Tr)`，其值不透明）的调用也一样：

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

声称超出成员 `ensures` 所给出的结论、或在其 `requires` 之外调用它的函数体，
会在自己的任务中被驳倒，与实现无关。trait 未声明契约的成员在这样的调用处
位于子集之外，除非它是观察者（§观察者）。

泛型函数的契约子句在函数自身的类型上求值。在那里无法求值的子句（它读取
类型变量的任何约束都不提供的成员）不会被丢弃：该函数被报告为子集之外，
并附带错误信息，无论其他子句证明了什么。

### 循环不变式

`while` 循环通过不变式来验证。循环的子句是循环头部的参数，写在条件与循环体之间：
`invariant(...)` 接受以逗号分隔的谓词；其后可以跟一个只含单个测度的 `decreases(M)`：

```yo
sum_to :: (
  fn(
    n : i32,
    requires(n >= i32(0), n <= i32(1000)),
    ensures(r == ((n * (n + i32(1))) / i32(2)))
  ) -> (r : i32)
)({
  mut(i) := i32(0);
  mut(acc) := i32(0);
  while(
    i < n,
    invariant(i >= i32(0), i <= n, acc == ((i * (i + i32(1))) / i32(2))),
    decreases(n - i),
    {
      i = (i + i32(1));
      acc = (acc + i);
    }
  );
  acc
});
```

头部只有一种形状：`while(cond, [step,] [invariant(...),] [decreases(M),] body)`。
每个子句至多写一次，`invariant` 在 `decreases` 之前，循环体是最后一个参数。子句不是
语句：写在循环体里的 `invariant(...)` 或循环的 `decreases(...)` 是编译错误，错误信息
给出头部的写法。带步进的 `while` 把子句写在步进之后，这样的循环对验证器是子集错误。
写在一行的头部，`yo fmt` 保持一行；跨行书写的头部，`yo fmt` 排成每行一个参数。

验证器先证明不变式在入口处成立（`loop-invariant-entry`），然后**抹除（havoc）**
循环体赋值的每个变量，这里是 `i` 与 `acc`：每个都变成一个新值，除了不变式和
循环条件之外对它一无所知。它在这个状态上把循环体走一遍，再次证明不变式
（`loop-invariant-iterate`）。循环结束后，它只知道 `invariant && !(i < n)`。
循环从不赋值的变量（如 `n`）保留原有的事实。因此，后条件需要的关于循环变量的
一切，都必须写进不变式：正是 `i <= n` 把 `!(i < n)` 变成了 `i == n`。

`decreases(n - i)` 增加 `loop-variant-nonneg` 与 `loop-variant-decreases` 两个
义务。去掉它，循环仍能验证，只是终止性没有被证明。

过弱的不变式通常表现为后条件被**驳倒**，而不是循环本身报错。去掉上面关于
`acc` 的那一项，运行会报告：

```
    fn@sum_to.yo:7/ensures#0: REFUTED  counter-example: __yo_hv2_acc = #xffffffff, __yo_hv2_i = #x00000000, n = #x00000000
```

`__yo_hv<N>_<名字>` 这些绑定就是被抹除的循环状态：不变式允许、但循环永远到不了
的值。落在它们上面的反例指向的是不变式，而不是代码。入口处就不成立、或者无法
保持的不变式，被驳倒的则是 `loop-invariant-entry` 或 `loop-invariant-iterate`。
当缺失的事实位于量词之下或非线性算术之中时，求解器回答 `unknown`，该义务的结果
是 **`unproven`** 而不是被驳倒（§可验证的 `for` 循环中的复制循环调用 std 的
`push` 时就是这样）；修法相同。`n <= i32(1000)` 这个界是断言的一部分：去掉它，
迭代步会因 `acc` 溢出而被驳倒。

### 字典序测度

`decreases(M1, M2, ...)` 是字典序测度（即 ATS 的 `.<m, n>.`）：每次递归调用
必须降低 `M1`，或保持 `M1` 不变而降低 `M2`，依此类推。每个分量在入口处都必须
是非负整数。它能证明任何单一测度都证明不了的递归，例如降低 `i` 的同时重置
`j` 的调用：

```yo
walk :: (fn(i : u32, j : u32, decreases(i, j)) -> u32)(
  cond(
    ((i == u32(0)) && (j == u32(0))) => u32(0),
    (j == u32(0)) => walk(i - u32(1), u32(100)),
    true => walk(i, j - u32(1))
  )
);
```

验证器把元组编码为各分量的位向量拼接，因此递减义务只是一次无符号比较。
`while` 循环的 `decreases(M)` 仍只接受一个测度。

### 互递归

当互递归函数组的每个成员都带 `decreases(M)`，且组内每一次调用都证明
被调方的测度在实参上严格小于调用方当前测度时，递归终止 —— 共享一个
良基域（当各成员的测度分量结构相同时，也可以是字典序测度）。函数组由验证器从任务集的调用图自动推导，因此
没有递减的边（原样传递 `n`）会被驳倒：

```yo
is_even :: (fn(n : i32, requires(n >= i32(0)), decreases(n)) -> (r : bool))(
  if(n == i32(0), true, is_odd(n - i32(1)))
);
is_odd :: (fn(n : i32, requires(n >= i32(0)), decreases(n)) -> (r : bool))(
  if(n == i32(0), false, is_even(n - i32(1)))
);
```

### 引理：归纳证明

Z3 不做归纳。递归 `logic` 函数的某些性质需要归纳才能证明，例如"在 `[0, n)` 上一致的两个列表在该区间内有相同的成员"。这类性质会一直是 `unknown`，直到你把它作为**引理** `lemma(...)` 证明一次：引理是返回 `unit` 且带 `ensures` 的函数（即 ATS 的 `prfun`、Dafny 的 `lemma`）。

```yo
member :: logic(
  (fn(xs : ArrayList(i32), n : usize, v : i32, decreases(n)) -> bool)(
    cond(
      (n == usize(0)) => false,
      true => (member(xs, n - usize(1), v) || (xs(n - usize(1)) == v))
    )
  )
);

member_frame :: lemma(
  (
    fn(
      a : ArrayList(i32),
      b : ArrayList(i32),
      n : usize,
      v : i32,
      requires(n <= a.len(), n <= b.len(), forall(i : usize, (i < n) ==> (a(i) == b(i)))),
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

引理自己的报告按 `decreases` 对函数体做归纳证明。其中的递归调用先证明度量下降、其 `requires` 成立，再假设其 `ensures`，这个假设就是归纳假设。

使用引理时，把它写成幽灵语句：`ghost(member_frame(xs, out, xs.len(), v));`。这次调用在这些实参上证明引理的 `requires`，此后假设其 `ensures`。错误的引理证不出来；`requires` 不成立的使用会被反驳。

引理是证明步骤。可执行代码只能以上述语句调用它。引理体和 law 的证明块（§法则）本身就是证明，因此在其中直接调用，正如上面的递归调用。规约不能调用引理：应在需要该事实之前，在证明中引用它（§被擦除的代码可以调用什么）。

用于规约的函数是**逻辑函数** `logic(...)`，且是全函数。其函数体就是其含义：一个在每条路径上都有值的表达式，使用处会内联它，递归时则通过定义公理读取它。它有值（断言是引理），不带 `requires`（用 `cond(...)` 守卫函数体，正如 `member` 在 `n == 0` 处所做的），不带 `ensures`（把性质写成引理），也不带 `assumed()`；违反其中任何一条，以及函数体中的循环、赋值、`panic`、`assert` 或 `return`，都是 `E0930`。其中的下标或除法是逻辑中的运算，处处有定义，因此不产生义务：当 `n > xs.len()` 时 `member` 读取的是未指定的元素。不递归的逻辑函数不断言任何东西，没有报告；递归的逻辑函数只需证明其终止性，且由函数体自身的守卫证明。

引理的函数体是证明，而证明在每条路径上都正常结束：`panic` 与提前 `return` 都是 `E0930`（不可能发生的情形写 `assert(false)`），其中每个 `while` 都需要 `decreases(...)`。引理必须断言某些东西，因此带有 `ensures`。公理是标记了 `assumed()` 的引理，其函数体是 `()`。

引理返回 `unit`，或者返回它找到的东西：一个带标签的幽灵值，由其 `ensures` 命名。使用处绑定该值（`ghost(k := half_witness(x));`），证明引理的 `requires`，并得到其关于 `k` 的 `ensures`：

```yo
half_witness :: lemma(
  (fn(x : u32, requires((x % u32(2)) == u32(0)), ensures((k + k) == x)) -> (k : u32))(x / u32(2))
);
```

引理从不运行，因此没有运行时回退。未证明的函数保留其运行时断言；未证明的引理什么也不留下，所以它使运行失败，与未证明的 law 相同（[没有后备就不通过](#没有后备就不通过)）。若某个证明的路径上带有本次运行未能证明的引理的 `ensures`，该证明会被降为 `unproven`（"rests on the lemma …"），该函数保留自己的运行时断言。验证报告以 id 标明每种形式：`fn@<file>:<row>`、`lemma@<file>:<row>`，递归的逻辑函数为 `logic@<file>:<row>`。

### 列表上的序列：`seq_of`

`seq_of(xs)` 把 `ArrayList(T)` 的元素当作幽灵 Seq。`seq_append`、`seq_len`、`seq_nth` 都可作用于它，因此 ATS 的 `append` 性质只需一行：

```yo
append :: (
  fn(
    a : ArrayList(i32),
    b : ArrayList(i32),
    requires((a.len() + b.len()) >= a.len()),
    ensures(seq_of(r) == seq_append(seq_of(a), seq_of(b)))
  ) -> (r : ArrayList(i32))
)({ ... });
```

以列表为载体的 Seq 留在列表域中，即 contents 数组加长度。两个列表（或两个以列表为载体的 Seq）之间的相等是外延的：长度相等，且长度以内的每个元素相等。Z3 自带的 `Seq` 理论对这个目标给出 `unknown`，换到数组上就能证出。把以列表为载体的 Seq 与字面 Seq 混用（`seq_append(seq_of(xs), seq_unit(x))`）是子集错误。

`ArrayList.push` 的契约写明新元素，并保持旧元素不变。该子句带量词，因此只用于证明，从不作为断言运行。正因如此，复制循环的 `forall(k, (k < i) ==> (out(k) == xs(k)))` 不变式才能证出。

### 可验证的 `for` 循环：`produced`

对 `ArrayList` 变量的 `for` 像一个幽灵下标上的 `while` 那样验证。它的 `invariant(...)` 子句写在头部，位于来源与绑定之间，其中的 `produced(xs)` 表示目前已消费的元素：`xs` 截到该下标为止，与 Creusot 相同。复制循环无需自己的下标：

```yo
{ ArrayList } :: import("std/collections/array-list");

copy :: (fn(xs : &ArrayList(i32), ensures(seq_of(r) == seq_of(xs.*))) -> (r : ArrayList(i32)))({
  mut(out) := ArrayList(i32).new();
  for(&xs.*, invariant(out == produced(xs.*)), x => {
    out.push(x.*);
  });
  out
});
```

`copy` 可以证出：std 的 `push` 写明了追加的元素，并保持旧元素不变
（§列表上的序列），这正是不变式所需要的。

`produced(xs).len() <= xs.len()` 是隐式不变式。`break` 以 break 处的状态退出。`continue` 仍会消费当前元素，因此不变式在多产出一个元素的状态上证明。不变式是可选的：对列表的 `for` 自身不欠任何不变式、下标或 `decreases` 义务（若 `ensures` 需要一条关于循环所构建内容的事实，仍需写出陈述它的不变式）。`invariant(...)` 是 `for` 唯一接受的子句：`for` 不欠测度，头部写 `decreases(...)` 是编译错误。该子句在绑定的名字可见的作用域中做类型检查，因此可以使用 `x =>` 绑定的名字；子句中的某个名字若同时被绑定和外层作用域绑定，则是 E0949，改法是给其中一个改名。读遍历 `for(&xs, x => …)` 以同样方式验证，元素以 `x.*` 读取。改变所遍历列表的循环体、原地形式 `for(&mut xs, x => …)`，以及对区间、映射或列表变量与生成器调用以外的任何迭代器的 `for`（生成器调用的 `for` 见 §生成器的项：`yields`，它需要 `invariant(...)` 子句），目前都是子集错误；`for` 与 `while` 并存，验证器遍历更多来源在计划中（`plans/backlog/VERIFIED_FOR_LOOPS.md`）。

### 两个列表：`distinct`

列表模型让每个名字各自拥有一个列表，它不借助借用规则区分两个列表。变更两个同类型列表参数之一（`&mut ArrayList(T)` 与一个 `&ArrayList(T)` 或另一个 `&mut` 并列）的函数体是子集错误，除非 requires 为这对参数写明 `distinct`。`distinct` 接收的是列表本身，因此引用参数要带上星号：

```yo
{ ArrayList } :: import("std/collections/array-list");

append_all :: (
  fn(
    src : &ArrayList(i32),
    dst : &mut ArrayList(i32),
    requires(distinct(src.*, dst.*), (dst.len() + src.len()) >= dst.len()),
    ensures(dst.len() == (old(dst.len()) + src.len()))
  ) -> unit
)({
  mut(j) := usize(0);
  while(j < src.len(), invariant(j <= src.len(), dst.len() == (old(dst.len()) + j)), {
    dst.push(src(j));
    j = (j + usize(1));
  });
});
```

调用处根据两个实参的来源证明它：两者必须是不同的名字，且都不能从已有列表绑定而来；其中一个必须是新建的 `ArrayList(T).new()` 局部变量，或者调用方自身的 requires 为这对名字写明了 `distinct`。把同一个列表同时传给两者在验证器运行之前就是编译错误（`append_all(&xs, &mut xs)` 是 E0910）。`distinct` 只能出现在 `requires` 中，运行时从不检查。

### 生成器的项：`yields`

`ensures` 中的 `yields(g, v => P)` 表示函数带标签的结果 `g` 返回的每一项都满足 `P`。`v` 指代其中一项；`P` 读取该项以及生成器按原样捕获的参数，其他值要通过 `old(...)` 读取，它在调用函数时取一次：

```yo
below :: (
  fn(limit : &mut i32, ensures(yields(g, v => ((v >= i32(0)) && (v < old(limit.*)))))) -> (g : Impl(Iterator(Item := i32)))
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

无论其模块是否被证明，该子句都是每个 `yield` 处的断言，`try` 交出的 `.Err` 项处也是；`--proved-checks erase` 只移除已证明的 `ensures` 断言，从不移除 `yields` 断言。断言在交出该项之前运行，所以针对非 `Copy` 项的子句要通过借用读取它：`yields(g, r => match(&r, .Ok(d) => (d.* <= i32(9)), .Err(_) => true))`。该子句在函数体末尾的生成器中检查，函数体在它之前可以有其他语句。没有任何检查会到达的子句是 E0948：位于更大表达式之中的子句（`ensures(A && yields(...))`；应写作 `ensures(A, yields(...))`），无法运行的子句（含 `forall`、`exists` 或 `logic` 调用），以及函数体在其 `gen` 表达式之前就返回的子句。子句在 `old(...)` 之外读取 `&mut` 参数，或读取生成器没有按原样捕获的参数，也是 E0948：`{ n }`、`{ &n }` 和 `{ n : n }` 捕获的是参数 `n`，而名为 `n` 却持有其他值的捕获（`{ n : m }`）不是子句所说的那个参数。

在命令所证明的模块中，验证器在项的两端证明该子句：

- **生产者**在每个 `yield(e)` 处 —— 以及 `try` 交出的每个 `.Err` 项处 —— 欠下 `P[e/v]`，义务名为 `yields#K@row:col`，`K` 是该子句在 `ensures` 中的序号。项是一个声明常量 `__yo_yield_item<n>`，等于 `e`，所以反例会指出它。生成器函数体在函数的状态中遍历：`yield` 不改变验证器的状态，因为生成器借用的位置在它存活期间被冻结，其他代码也触及不到它的局部变量（所以没有 `yield requires`，见 `plans/backlog/GENERATORS.md` §7），生成器中的 `return` 结束生成器，不欠任何义务。`P` 读取的每个参数都是调用开始时的值，也就是消费者绑定给它的值。
- **消费者**在对该生成器的调用（或持有生成器的名字）之上的 `for(f(args), x => …)` 每次迭代的开头，以及 `next` 的 `.Some(x)` 分支中，假定 `P[x/v]`。对生成器的 `for` 需要 `invariant(...)` 子句 —— 没有就是 `subset-error` —— 因为每次迭代的项都是新的常量：循环就是对其脱糖后的迭代器应用 havoc 规则，开头有一个隐式的 `break`（生成器可能在任意一项处结束）。`f(args).next()` 是 `Option` 数据类型的一个新值，因此 `.None` 仍然可达。

以下每一种都是 `subset-error`，绝不会成为无人证明的假设：

- 手写迭代器结果上的 `yields` 子句（函数体不以 `gen` 表达式结尾），以及对这种结果的 `for` 或 `next()`：没有任何 `yield` 欠下它的子句；
- 对带 `&mut` 参数的生成器函数的调用，例如上面的 `below`：它的生成器可能在调用返回之后、在每次 `next` 时写入该实参，无论在哪里被消费，而调用的 `ensures` 只描述函数退出时的实参；
- 经适配器或 `Dyn` 传递的子句。

第一天边界中的其余部分见 `plans/backlog/GENERATORS.md` §7。

### 协程的步骤：`accepts`、`yields`、`completes`

返回 `coro` 的函数，在带标签结果的 `ensures` 中用三个子句陈述每一步做什么：`accepts(c, a => P)`（每次恢复的
实参）、`yields(c, (a, v) => P)`（每次恢复交出的值）和 `completes(c, (a, r) => P)`（函数体结束时的结果），
`a` 是该步所属那次恢复的实参
（[GENERATORS.md](./GENERATORS.md#逐步契约acceptsyieldscompletes)）。

```yo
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
```

- 每个子句都是它所属那一步发生处的断言，无论模块是否被证明：`accepts` 在每次恢复进入之处，`yields` 在每个 `yield`
  之前，`completes` 在每个 `return` 之前、函数体末尾以及失败的 `try` 处。在 `--proved-checks erase` 下，已证明的
  `yields` 或 `completes` 断言会离开函数体；`accepts` 检查像 `requires` 入口守卫一样保留。
- 在命令所证明的模块中，验证器遍历 `coro` 函数体（CV-1b）：第一次恢复的实参是新的常量，假定满足每个 `accepts`；
  每个 `yield(e)` 欠下 `e` 的每个 `yields` 子句以及当前实参的子句，并把下一个实参重新绑定为新的常量；每个 `return`、
  失败的 `try` 与函数体末尾欠下每个 `completes` 子句。使用者的 `c.resume(a)` 欠下 `a` 的每个 `accepts` 子句
  （被传给另一次调用的协程欠下任意实参的 `accepts`），其结果从恢复之后起携带状态子句。没有子句的 `coro` 体在子集
  之外，对函数并未创建的协程的 `resume` 也在子集之外。协程完成之后，`resume` 是一个永不被擦除的运行时陷阱。
- 这些形式错误是 E0948：子句是更大谓词的一部分、所在函数的函数体不以 `coro` 表达式结尾、位于手写协程上（把契约写在
  `resume` 上），或者读取 `&mut` 实参或自有实参而不用 `old(...)`。

### 规约中的纯函数

没有契约、函数体可被验证器表达、不改变任何实参、且不调用带契约函数的函数是透明的：规约可以调用它，调用的含义就是其函数体。因此对 `sq :: (fn(x : i32) -> i32)(x * x)`，`r = x * x` 时 `ensures(r == sq(x))` 能证出，无需把 `sq` 重写成 `logic` 函数。递归函数只有带 `decreases(...)` 时才透明：其自身任务证明度量递减，因此其定义会终止。其他函数保持不透明，子集错误会指出缺少的性质（"not spec-transparent: it changes an argument"、"... its body is outside the verifier subset (...)"、"... it calls itself without decreases(...)"、"... it calls 'f', which has a contract"、"... its body can panic"、"... its body has a loop"）。

### 被擦除的代码可以调用什么

规约与证明从不运行。代码生成会擦除它们，已证明的 `ensures` 也会失去运行时检查。因此它们有自己的调用规则，由求值器在每个模块中检查：

| 上下文 | 位置 |
| --- | --- |
| 规约 | `requires`、`ensures`、`invariant` 或 `decreases` 子句；`logic` 函数体；`ghost(name := e)` 的右侧；命令所证明的模块中的 `assert`；law 的子句 |
| 证明 | 引理体；`ghost(...)` 语句；law 的证明块 |

| 被调方 | 从可执行代码 | 从规约 | 从证明 |
| --- | --- | --- | --- |
| `logic` 函数 | 不可 | 可以 | 可以 |
| 引理 | 只能写成 `ghost(lemma(args));` | 不可 | 可以 |
| 带契约的函数 | 可以 | 不可，law 的子句除外 | 不可 |
| 不带契约的函数 | 可以 | 可以：调用的含义就是其函数体 | 可以 |

带契约的函数只对能返回的运行才正确：永不返回的函数满足任何 `ensures`。运行中的代码到达这样的调用就不会越过它；而被擦除的代码若假设了它的 `ensures`，就会从一个没有任何运行确立过的事实继续推下去。因此规约或证明只调用 `logic` 函数或不带契约的函数。law 的子句是例外：它们陈述的是关于契约的断言，且没有任何东西能引用 law。每种违例都是 `E0928`。

`ghost(...)` 接受幽灵绑定 `ghost(name := e)` 或证明步骤 `ghost(lemma(args))`。其他任何东西都是 `E0929`：该语句会被擦除，因此像 `ghost(xs.push(v))` 这样的步骤会让验证器证明一个程序从未有过的长度。幽灵绑定只命名一个值，从不被赋值：`ghost(g = e)` 与 `ghost(mut(g) := e)` 都是 `E0929`，新的值用新的名字。跨循环变化的值由关于循环变量的 `invariant` 陈述，或由这些变量的 `logic` 函数陈述。在规约或证明内部，代码本来就是幽灵的，那里的 `ghost(...)` 同样是 `E0929`。

### std 的受信契约：`assumed()`

std 中 `ArrayList` 的核心操作（`new`、`with_capacity`、`push`、`insert`、`remove`、`swap_remove`、`swap`、`drain`、`assume_init`）带有标记为 `assumed()` 的契约（`get` 与 `pop` 不需要：验证器直接对它们建模）。验证器从不走查这些函数体。它们的契约是受信的：每个调用方的证明都使用它们，而凡是能在运行时检查的子句都会作为断言执行，因此错误的子句会让 std 测试套件中止，而不会悄悄通过。

这是一个决定，而不是等待填补的缺口。证明这些函数体需要一个原始缓冲区模型（容量、已初始化前缀、元素所有权），对已有边界测试的代码而言，这意味着数周的验证器工作。在某个 std 缺陷被追溯到错误的 `assumed()` 子句之前，这些函数体保持受信（`issues/fixed/verified-unsafe-std-needs-a-raw-buffer-model.md`）。

### 证明依赖什么

调用方的证明假定被调方的 `ensures` 成立，而一次运行只证明其中一部分被调方：`assumed()` 契约是受信的；验证无法进入其函数体的有契约函数是 `runtime-checked`（其子句在每个返回处断言）；被调方可能以 `unproven` 结束；依赖（包括 std）中的函数从不由其使用方证明。一个任何输入都无法满足的契约，会让调用它之后的每个义务都"得证"。因此对于本次运行未证明的每个契约，验证器向求解器提出两类可满足性问题，并报告每个证明用到了什么：

- **契约探测。** 对本次运行未证明的每个有契约函数，一次查询询问：是否存在满足其 `requires` 与参数精化的输入，同时存在满足其 `ensures` 的结果。如果不存在，该函数的结果为 `contradictory`，这是失败。
- **调用探测。** 每次调用一个未以 `ok` 结束的被调方之后，一次查询询问：加上被调方的 `ensures` 后，调用方的路径是否仍然可满足。如果不可满足、而调用之前可满足，说明该契约与调用方已知的事实矛盾。这条路径上证明的每个义务其实什么都没证明：它的判定为 `infeasible`，所在函数的结果为 `infeasible`，该函数保留其运行时断言。如果路径在调用之前就已不可满足，那是死代码，探测给出 `dead-path`，不导致任何失败。调用以 `ok` 结束的被调方不需要探测：它的 `ensures` 已被证明。
- **`ok` 依赖什么。** `ok` 行会列出其证明用到的 `assumed()` 契约（`rests on assumed: …`）以及本次运行未证明的契约（`rests on run-time checked: …`）：出现在已证明义务路径上的那些，以及（经由同一次运行中已证明的每个被调方）该被调方的证明所用到的那些。

```yo
oracle :: (fn(x : i32, ensures(r > x, r < x), assumed()) -> (r : i32))(x);

bad :: (fn(x : i32, ensures(r == i32(42))) -> (r : i32))(oracle(x));
```

```text
  contradictory  fn@main.yo:0 [verify+] — its contract is unsatisfiable: no input meets its requires while a result meets its ensures, so every proof that uses it is void
  infeasible  fn@main.yo:2 [verify+]
    fn@main.yo:2/ensures#0: INFEASIBLE  proved only because the unproved contract of fn@main.yo:0 makes the path infeasible
    fn@main.yo:2/feasible@3:58: INFEASIBLE after the call to fn@main.yo:0: its unproved ensures contradict the facts the path held before the call
    rests on assumed: fn@main.yo:0
```

若契约可满足（只有 `ensures(r > x)`），`oracle` 报告为 `assumed … ; contract satisfiable`，而一个在 `ensures(r > x)` 下返回 `oracle(x)` 的调用方报告为 `ok … — 1 obligation(s) proved; rests on assumed: fn@main.yo:0`。

不用 `assumed()` 也一样：给 `oracle` 一个验证无法进入的函数体（对区间的 `for`），矛盾的契约会以同样方式被找出；而可满足的契约让 `oracle` 成为 `runtime-checked`，其调用方报告为 `ok … ; rests on run-time checked: fn@main.yo:0`。

### 精化类型 —— `refine(T, p)`

`refine(T, p)` 注解"满足谓词 `p` 的 `T`"。注解求值为 `T` —— 已擦除、
零运行期开销；值绑定、分发和 lowering 都与普通类型完全一致 —— 而精化
条件附着在函数签名上。谓词是单参数的 `logic` 函数；验证器以模块化
方式消解它 —— 被调方在入口**假设**每个精化参数的精化条件，而每个调用
点为实参**证明** `refine#N` 义务：

```yo
non_zero :: logic((fn(x : i32) -> bool)(x != i32(0)));

// 无需手写 `requires`：除零义务由假设的 `denom` 精化条件直接证得。
safe_div :: (fn(num : i32, denom : refine(i32, non_zero)) -> (r : i32))(num / denom);

// 调用方在自己的 requires 下证明 `refine#1`（x != 0）。
caller :: (fn(x : i32, requires(x != i32(0))) -> (r : i32))(safe_div(i32(7), x));
```

无法证明谓词的调用方会被以反例驳倒（`d = 0`），而被调方仍保持已验证
状态 —— 一个坏的调用方不会污染被调方。不带谓词的 `refine(T)` 是无义务
的裸别名。精化条件既可内联写在参数注解中，也可通过具名别名使用 ——
`NonZeroI32 :: refine(i32, non_zero)` 然后写 `d : NonZeroI32`（别名
绑定的就是精化类型本身）。

**std/spec 各族现在都是真正的精化类型。** `NonZero(T)`、
`Bounded(T, lo, hi)`、`Positive(T)`、`Even(T)`……通过在别名体内书写
谓词 ghost 来附着具体谓词 —— 别名的 comptime 参数（`T`、`lo`、`hi`）
在 ghost 创建时就在作用域内，因此每次 `NonZero(i32)` 求值都会创建一个
完全具体的谓词。每个族及其闸门都声明其谓词所需的约束：`NonZero`、
`Positive`、`Negative`、`NonNegative`、`NonPositive`、`Even` 和 `Odd`
带 `where(T <: Integer)`，`Bounded` 带 `where(T <: (Comptime, Ord(T)))`，
因此 `Positive(bool)` 或 `Positive(f64)` 在使用处报 E0602：

```yo
NonZero :: (fn(comptime(T) : Type, where(T <: Integer)) -> comptime(Type))(refine(T, logic((fn(x : &T) -> bool)(x.* != T.from_int_literal(0)))));
```

组合 —— `refine(refine(T, p), q)` —— 表现为合取：验证器对链上每一条
谓词进行假设/证明（类型本身保持嵌套可区分）。值经运行期闸门构造 ——
`check_non_zero(x)` / `check_bounded(x, lo, hi)` 返回
`Option(Refined)` —— 或经可信强转 `unchecked_non_zero(x)` /
`unchecked(p, x)`（配合 `pragma(Pragma.AllowUnsafe)`）。返回 comptime
的函数要求所有参数均为 comptime，因此通用包装器的谓词参数写作
`comptime(p)`；而 comptime 谓词永远无法在运行期被*调用* —— 这正是各
族闸门将谓词内联书写、而非以运行期值接收 ghost 的原因。

**字面量实参直接折叠 —— 不经过求解器。** 当精化参数的实参是字面量
（`takes_nz(i32(5))`）时，`refine#N` 义务在发射阶段就被常量折叠：
字面量之上的谓词（`5 != 0`）求值为布尔值，判定被直接记录，不发起
SMT 调用（汇总中计入 `folded`，绝不算作查询）。折叠是保守的 ——
除法/取余（除零正是待证明的 AoRTE 义务本身）与超过位宽的移位保持
符号化。

**编辑器集成。** LSP 在悬停时展示函数的契约 —— requires/ensures 子句、
返回值标签，以及 `logic` 或 `lemma`（仅规格）标记。验证运行
驳倒义务时，反例以普通诊断的形式呈现；逐函数的判定属于
`yo verify --explain` 查询，而非悬停计算（那需要求解器）。

## 哪些模块被证明

一个模块要么被当前命令证明，要么不被证明。由一条规则决定，没有 pragma（只有一个
整条命令的退出开关 `yo compile --no-verify`，见下文）：

| 命令 | 证明 |
| --- | --- |
| `yo check <file\|dir>` | 它检查的每个文件 |
| `yo compile <entry>` | 它的入口文件 |
| `yo build` | 它所构建的包的每个模块：包根（最近的 `yo.toml` 所在目录）下的每个模块，不含 std、依赖，以及位于自带 `yo.toml` 的嵌套包中的模块 |
| `yo verify <path>` | 它所指向的内容 |

没有任何命令证明的模块（std、依赖、目标之外被导入的模块）不由其使用方证明：
它的契约是使用方的假设，并作为断言运行。

`yo compile --no-verify` 是唯一的退出开关：它不把任何东西记录为验证目标，
因此什么也不证明，所有契约保留其运行期断言。测试运行器（`yo test`）对每批
编译都传入它，因为运行器检查的是运行期行为；`check`、`build` 与 `verify` 没有
这样的开关。

测试文件（`*.test.yo`）是被运行的，而不是被证明的：在 `check`、`compile` 与
`build` 下只证明其中的 `law`、`lemma` 与 `logic` 定义，其 `test(...)` 函数体与
辅助函数照常运行。`yo verify <file>` 则证明它所指向的文件中的一切。

每个被证明的函数以一个结果结束，而仅凭结果就决定运行是否通过：

| 结果 | 含义 | 通过？ |
| --- | --- | --- |
| `ok` | 每个义务都已证明 | 是 |
| `runtime-checked` | 带契约、但验证器进不了函数体（在可验证子集之外）的函数：每条子句都在运行期断言，通过它完成证明的调用方会注明 `rests on run-time checked: <id>` | 是 |
| `assumed` | `assumed()` 契约：受信，函数体从不走查 | 是 |
| `outside-subset` | 没有契约、验证器进不了函数体的函数：它什么也没承诺 | 是 |
| `unproven` | 求解器回答 `unknown`：预算耗尽，或缺少目标所需的事实 | 是：运行期检查保留 |
| `infeasible` | 证明之所以成立，只是因为某个本次运行未证明的契约与调用点的事实矛盾（§证明依赖什么） | 是：运行期检查保留 |
| `solver-error` | 求解器无法运行或返回错误 | 是：运行期检查保留 |
| `contradictory` | 没有任何输入能满足的契约 | 否 |
| `refuted` | 求解器找到了反例 | 否 |
| `subset-error` | 函数欠下运行期无人检查的证明，而验证器进不了它的函数体（`cannot verify: <construct>`） | 否 |
| `load-error` | 模块加载时函数体没有通过类型检查（`the body did not load`）：无论有没有契约，都没有任何东西运行它 | 否 |

`unproven`、`infeasible` 或 `solver-error` 函数的报告行后面跟着
`(not proved: the runtime check stays)`。没有运行期检查的东西除非是 `ok`
否则失败：`law`、`lemma`、递归 `logic` 函数的终止性、trait 变型义务，以及
无法运行的子句（[没有后备就不通过](#没有后备就不通过)）；带 `assumed()` 的
引理是例外，因为它受信。无契约函数中被驳倒的自动义务保留其守卫并通过
（[自动义务](#自动义务aorte)）。

证明不会移除任何运行期检查。无论是否已证明，每条 `requires` 都在入口断言，
每条 `ensures` 都在每个出口断言；验证器已证明的检查只有在构建以 `--proved-checks erase`
要求时才会离开二进制（[由证明移除的检查](#由证明移除的检查--proved-checks)）。
即便如此 `requires` 也保留入口检查，因为验证器看不到的调用方（子集之外、导出符号的
外部调用方、经函数值的调用）什么也证明不了。

无法在运行期执行的子句只用于证明，不会变成断言：含量词、
`==>` 或 std/spec 幽灵集合（`seq_*`、`seq_of`、`ms_*`、`set_*`、`str_bytes`）、
`distinct`，或调用 `logic` 函数的子句。`logic` 函数与 `lemma` 从不运行，因此
也不会向其中插入任何断言。

### 没有后备就不通过

被证明模块中的每个声明要么已证明，要么在运行期检查，绝不是两者都不。没有
运行期检查可以回退的证明必须成功：

- `law` 与 `lemma`，它们从不运行；
- 递归 `logic` 函数的终止性（`decreases`），它同样从不运行；
- 每个写出的 `decreases` 度量，无论属于递归函数还是循环：运行期没有任何东西检查
  终止性，因此未被证明的度量，或含有度量而走查进不了的函数体，都会失败；
- 无法在运行期执行的 `ensures` 子句（见上文）：没有为它插入任何断言；
- 调用对被调函数 `requires` 所欠的义务，当被调函数入口处没有任何东西检查该子句时：
  该子句无法运行，或被调函数是 `lemma`；
- impl 的契约相对其 trait 契约的变型（`impl-variance@` 报告）：没有任何运行期检查
  比较二者；
- 协程中无法运行的 `yields` 或 `completes` 子句：它的各个位置上没有插入检查。这样的
  子句只在命令所证明的模块中被接受，且验证器未在每个位置证明它时该命令失败；在没有任何
  命令证明的模块（`yo test` 下的测试文件、依赖）中，它是 E0948，正如无法运行的 `accepts`
  子句在任何地方都是 E0948。

它们不是 `ok` 时（`unproven`、`infeasible`、`solver-error`，或走查进不了的函数体，
即 `subset-error`）都会使运行失败。走查进不了的函数体同样欠它其中各个调用的义务：其中对 `requires`
没有任何检查的被调函数的调用会使该函数失败，正如无法运行的 `ensures` 那样。
无法运行的 `ensures` 只有在它就是未被证明的那条子句时才失败：
未证明的子句可以运行的函数保留该子句的断言并通过，附带说明
`(not proved: the runtime check stays)`；对 `requires` 可以运行的被调函数的
未证明调用保留被调函数的入口断言。报告会给出原因：
`(no run-time fallback: a lemma never runs, so it fails unless proved)`，JSON 条目
带有 `"no_fallback"`（`law`、`variance`、`lemma`、`logic`、`decreases`、`ensures#N`、
`yields#N`、`completes#N`，或对位于 `row:col` 的调用为 `requires#N@row:col`）。
带 `assumed()` 的引理（公理）是唯一的例外：它被信任，并计为 `assumed`。

这条规则约束有求解器的运行。没有求解器时什么也不证明，`check`、`compile` 与
`build` 以说明这一点的那一行通过（[求解器](#求解器)）；没有求解器的 `yo build`
不证明任何东西，并保留全部运行期检查。`--require-solver` 则让这样的运行失败：
CI 只把它传给两个规约基线门禁命令——`check ./std`（verify 任务）与
`check ./src`（spec-src 任务）。

运行期的 `ensures` 在每个出口上检查：函数体的值，以及每个离开该函数的
`return(...)`（嵌套的函数或闭包字面量中的 `return` 离开的是那个字面量，
不在此列）。`try(...)` 放入函数体中的 `return(...)`，按写在函数体中的同样
对待。这些就是函数的全部出口（[只有一种退出](#只有一种退出)）。
每条路径都返回的函数体永远到不了末尾，因此没有要检查的值：它的
`return` 就是它仅有的出口。返回引用的函数（`-> (r : &T)`、
`-> (r : &mut T)`）以同样的方式检查：`r` 就是它返回的引用，因此子句通过它
读取值（`r.* > 0`），子句也可以读取结果所指向的参数。

验证器在同样的出口上证明 `ensures`：函数体的值（义务 `ensures#N`），以及
每个 `return(v)`，以 `v` 作为结果（`ensures#N@行:列`，即该 `return` 的位置）。
返回的路径不再继续，因此分支之后的代码只在该分支未被选中处遍历；每条路径
都返回的函数体在末尾不欠任何义务。`try(expr)` 是失败分支返回的 `match`，
使用它的函数以同样方式证明。在 `--proved-checks erase` 下，只有当某条 `ensures`
子句在每个出口上的义务都得到证明时，它的断言才会被省去。

## 只有一种退出

函数只通过它自己的 `return` 离开，`try(...)` 也是一种：它的失败分支是写在该函数
体中的 `return`。没有别的出口，所以调用者收到的恰好是该函数返回的值，在每个出口
上检查（或证明）的 `ensures` 覆盖了任何调用者可能收到的每一个值。调用者的证明可以
依赖它。

这就是失败是一个 `Result` 值的原因。`ensures` 像描述其他结果一样描述 `Err`，所以
契约可以说明一次失败意味着什么，而错误的恢复会被反例驳倒，而不是逃出证明：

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

// 第一次失败由 `try` 传下去，它是本函数体中的 `return`，
// 所以也要满足本函数的 `ensures`。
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

这也是作为参数传入的处理器不能结束其调用者的原因：处理器是一个值，它的操作被调用
然后返回（[CAPABILITIES.md](./CAPABILITIES.md#处理器)）。无法作答的操作返回一个
`Result`，函数用 `try` 通过它自己的 `return` 把它传下去。`panic` 结束进程，不把任何
值交给任何人。

## 法则（law）：写在代码之外的断言

契约写在它约束的函数里，这意味着代码的作者同时拥有它的规约。**法则（law）**
是另一半：关于代码的断言，写在实现碰不到的文件里。

```yo
{ abs_value } :: import("./math.yo");

// 法则：在契约限定的定义域内，绝对值加倍后仍非负。
abs_doubles_nonneg :: law(
  fn(
    x : i64,
    requires((x > i64(-1000)) && (x < i64(1000))),
    ensures((abs_value(x) + abs_value(x)) >= i64(0))
  ) -> unit
);
```

参数是一个带契约子句、**没有函数体**的函数**类型**。它的 `ensures` 是义务；
它的 `requires` 在入口处被假定，并正是它在每个调用点讨还被调用者自己的
`requires`。法则求值为 `unit`，因此 `name :: law(...)` 绑定 unit，代码生成不产出
任何东西。

被调用者可以位于另一个文件中，如上例：文档约定的 `spec/` 目录布局
正是把法则与它所描述的代码分开存放。

**法则只从被调用者的契约出发证明，绝不打开其函数体。** 这既是要点，也是约束：
如果 `abs_value` 只承诺 `ensures(r >= 0)`，上面的法则无法证明 —— 两个只知道非负
的值相加可能溢出。让断言可证的，是被调用者 `ensures` 中的上界。法则以这种方式
失败时，通常是在告诉你：契约比你以为的更弱。

以下每一条都是编译错误，而不是悄悄通过：

| 被拒绝的写法 | 原因 |
| --- | --- |
| 返回类型不是 `unit` | 法则没有值；断言应写在 `ensures(...)` 里 |
| 没有 `ensures(...)` | 什么都不断言的法则会报告一次空洞的通过 |
| `assumed()` | 它会让断言不经证明就通过 |
| `decreases(...)` | 法则没有可度量的递归 |
| 用别名而非就地写出的 `fn(...)` 类型 | 无法扫描其子句，隐藏的 `assumed()` 会被忽略 |

law 的子句是唯一可以调用带契约函数的规约（§被擦除的代码可以调用什么）。规约不能调用引理，因此需要引理的 law 带一个**证明块**，即作用于 law 参数之上的可选第二个实参：

```yo
same_members :: law(fn(
  a : &ArrayList(i32),
  b : &ArrayList(i32),
  v : i32,
  requires(a.len() == b.len(), forall(i : usize, (i < a.len()) ==> (a(i) == b(i)))),
  ensures(member(a, a.len(), v) == member(b, b.len(), v))
) -> unit, {
  member_frame(a, b, a.len(), v);
});
```

证明块是证明：其中直接调用引理，引理的 `requires` 在 law 的 `requires` 之下被证明，其 `ensures` 在证明 law 的 `ensures` 之前被假设。

法则以自己的 `law@<文件>:<行>:<列>` 标识报告，因此同一行上的两条法则不会混淆：

```
  ok       law@spec/math_laws.yo:8:21 [verify+] — 3 obligation(s) proved
  refuted  law@spec/math_laws.yo:16:19 [verify+]
    law@spec/math_laws.yo:16:19/ensures#0: REFUTED  counter-example: x = #x0000000000000000
```

### 约定：由人类拥有的 `spec/` 目录

编译器并不知道什么是「法则文件」—— 这是一条约定，而这正是该特性的意义所在。
它有待上面的同文件限制解除（`spec/` 中的法则要导入被调用者，所以目前会报告
子集错误）：

1. 把法则放在 `spec/`，由决定软件必须做什么的人来写。实现不得修改它们。
2. 用 `yo verify ./spec` 作为门禁：法则除非得到证明否则失败，所以运行不会在
   无人讨还的声明上通过（[用于法则的门禁](#用于法则的门禁yo-verify-spec)）。
3. 如果你的托管平台支持，把 `spec/` 加入 CODEOWNERS。

没有任何东西会运行法则，所以它没有可退回的运行时断言：不是 `ok` 的法则
（`unproven`、`infeasible`、`solver-error`）会使运行失败。

在当前命令不证明的模块（依赖、目标之外被导入的模块）中，法则是被接受的空标记，
因此别的包的规约文本永远不会破坏其使用方的构建。注意由此带来的后果：法则的谓词
只在其模块被证明时才做名字解析，所以引用了不存在的东西的法则由证明其文件的命令
（对它运行的 `yo check`、`yo build` 或 `yo verify`）发现，而不是由使用方发现。

## 用于法则的门禁：`yo verify ./spec`

函数报告 `runtime-checked`、`assumed` 或 `outside-subset` 时仍然通过
（[哪些模块被证明](#哪些模块被证明)）。对于渐进式采用验证，这是对的；但这也意味着
绿色的退出码说明不了覆盖情况：改代码的智能体可以加上 `assumed()`、删掉
`ensures`，或者把函数体推出子集，而运行依旧全绿。法则不会这样变绿：它不能是
`assumed()`，也没有任何东西运行它，所以它除非得到证明否则失败。用下面的命令
为 `spec/` 法则目录把关：

```bash
yo verify ./spec
```

绿色的运行意味着其中每个声明都已讨还。目标中根本没有函数时（路径拼错、文件中
没有函数），运行同样以退出码 1 结束。若每个函数都是 `outside-subset`、`assumed`
或空洞的，运行以退出码 0 结束（宽松默认保留运行期检查），因此请改看汇总里的
`covered` 计数，以及在包有基线文件时看 `unspecified` 计数。

### 阅读报告

`vacuous`（空洞）不是一种结果。它标记的是一个完全没有产生任何义务的 `ok`
函数：没有 `ensures`，没有 `assert`，也没有除数、移位或下标守卫。什么都没证明，
因为什么都没问。报告行写作 `ok … — no obligations`，JSON 条目带有
`"vacuous": true`，它照常通过。请留意汇总行里的
`(N of the ok vacuous; M of T functions covered, K inside the subset)` 计数（`covered` 即 `ok` 且非 vacuous）。

对于自身没有契约、函数体里也没有任何验证器要检查之物的函数（`outside-subset`
函数，或完全没有义务的 `ok`），`yo check` 和 `yo compile` 不打印任何行（验证器
没能证明的守卫不算“没有东西”，仍会报告）。`yo verify` 会在文本报告和
`--format json` 中列出每个函数。

每次运行都会以一行汇总结尾 —— 十种结果的计数（包含 0，便于 grep）、其中
有多少 `ok` 是**空洞的**（完全没有讨还任何义务）、`unspecified` 函数与基线中的
函数（§书面规约）、`trivial`、`unprobed` 与 `restated` 子句的数量、`transparent`、
`by trait` 与 `observers` 的计数、为被驳倒的定义域保留的守卫数、求解器查询数与缓存
命中率、经常量折叠讨还（不经求解器）的义务数、可满足性探测发出的查询数，
以及墙上时间：

```
verify: 2 ok, 0 runtime-checked, 1 assumed, 0 outside-subset, 0 unproven, 0 infeasible, 0 contradictory, 0 refuted, 0 solver-error, 0 subset-error, 0 load-error (1 of the ok vacuous; 1 of 3 functions covered, 2 inside the subset; 0 unspecified, 0 in the baseline: 0 debt, 0 waived; 0 trivial, 0 unprobed, 1 restated; 0 transparent, 0 by trait, 0 observers; 0 guards kept) — 3 queries, 2 cached (66%), 1 folded, 2 probe queries (1 cached), 46 ms
```

`--format json` 在 `summary` 对象中给出同样的数字：

```json
"summary": { "total": 3, "ok": 2, "runtime-checked": 0, "assumed": 1,
             "outside-subset": 0, "unproven": 0, "infeasible": 0,
             "contradictory": 0, "refuted": 0, "solver-error": 0,
             "subset-error": 0, "load-error": 0, "vacuous": 1, "covered": 1, "inside_subset": 2,
             "trivial": 0,
             "unprobed": 0, "restated": 1, "unspecified": 0,
             "baseline_debt": 0, "baseline_waived": 0, "transparent": 0,
             "by_trait": 0, "observers": 0, "guarded": 0, "queries": 3,
             "cached": 2, "folded": 1, "probe_queries": 2,
             "probe_cached": 1, "elapsed_ms": 46 }
```

每个函数条目（`functions[]`）携带 `fn_id`、`mode`、`outcome`、
`vacuous`、`subset_construct`/`subset_source`，以及它的
`obligations[]` —— 每个义务一个对象，含 `name`、`verdict`
（`proved` / `refuted` / `unproven` / `solver-error` / `infeasible`，最后一种带
`infeasible_by`，给出那个 `assumed()` 函数）、`cached`、
`folded`、`goal`（按 SMT-LIB 渲染的义务本体 —— 求解器被问的东西）
与 `model`（反例绑定，仅 `refuted`），以及 `site`。对应运行期守卫（`divisor-nonzero`、`shift-in-width`、`index-in-bounds`）的义务会给出该守卫：`"site": {"module", "row", "column", "class"}`，与守卫自身的 `(at file:row:col)` 消息一样从 1 开始计数。契约、循环与 assert 义务为 `"site": null`。义务名在函数内唯一：守卫义务带上其位置（`…/divisor-nonzero@12:9`），仍然重复的名字（同一被调用方的 `requires#0` 被调用两次）按遍历顺序加上 `~2`、`~3`……加 `--elision` 时，报告还会列出溢出义务（`div-no-overflow`、`no-overflow`、`neg-no-overflow`），每条都带 `"elision_only": true`；它们从不改变函数的 `outcome` 或 `vacuous`。另有两个字段说明证明依赖什么（§证明依赖什么）：`assumes` 是函数的证明所用到的 `assumed()` 函数 id（已排序）；`probes[]` 每个探测一个对象，含 `name`、`kind`（`contract-sat` / `call-feasible` / `ensures-trivial` / `requires-sat`）、`callee`、`result`（`sat` / `unsat` / `dead-path` / `unknown` / `solver-error` / `outside-subset`；对 `ensures-trivial` 而言，`unsat` 表示该子句对任何函数体都成立）、`detail`、`queries` 与 `cached`。`trivial` 列出函数的平凡子句（`ensures#N (<原因>)`），`unprobed` 与 `restated` 统计函数中这两类子句的数量（§平凡的 `ensures`）。

`--explain <模式>` 把报告收窄到 id 匹配（id 的子串 —— id 形如
`fn@<文件>:<行>` / `law@<文件>:<行>:<列>`，因此匹配文件路径或
`文件:行号`；裸函数名匹配不到任何东西，函数名不在 id 里）的函数，并强制输出明细：每个义务列出判定**及其目标
项**，`ok` 的函数也一样 —— 已验证函数的 VC 集合是可检视的，而不只是
失败才可见：

```
  ok  fn@src/my_spec.yo:12 [verify+]
    fn@src/my_spec.yo:12/refine#1: PROVED (folded)
      goal: (not (= (_ bv5 32) (_ bv0 32)))
```

### 平凡的 `ensures`

对任何函数体都成立的 `ensures` 对函数本身什么也没断言，它是 `trivial`（平凡的）。会运行的
函数（`logic` 函数、`lemma` 与 `law` 是规约，不按这种方式检查）所写的每条子句都只依据
签名检查，因此函数体在子集之外也不影响结果：

- **按形状，不需要求解器：** 既不提及结果、也不提及任何 `&mut` 参数的子句是平凡的。
  对 `x : i32` 参数写 `ensures(x > 0)`，只是重复了调用方传入的东西。
- **按探测：** 否则由 `ensures-trivial` 探测请求求解器在 `requires` 之下证明该子句，
  其中结果以及函数可能改变的每个参数都不受约束。证出即表示它对任何函数体都成立：
  `ensures((r > 0) || (r <= 0))` 是平凡的。若 `requires` 本身没有任何输入能满足，
  该函数则是 `contradictory`。

平凡子句是一条警告，打印在函数那一行之下（`warning: ensures#0 (holds for any body):
a trivial ensures claims nothing about the function`）。只有在包带有
`spec-baseline.tsv` 而该文件没有列出该函数时（§书面规约），它才会让该函数失败，即使
函数是 `ok`。这些探测使用小预算、从不升级预算，其缓存键不含函数体，
所以只有修改契约才会重新求解。

另有两个计数会被报告，但从不导致失败：`unprobed`，即探测无法编码的子句（它提及了子集
之外的值，例如浮点数）；`restated`，即形如 `r == e`、而 `e` 正是函数体按原样产出的
表达式的子句。复述的子句不算平凡，但它没有说出读函数体的人不知道的任何东西。

### 书面规约

每个有函数体的函数都有规约，方式有四种：

- **契约：** 至少一条不平凡的 `ensures` 子句，并由求解器证明或在每个返回处断言；
- **定义：** 它没有契约，且调用方的证明可以把函数体当作其含义来读（`transparent`：函数体在子集之内，没有循环、没有 panic，也不改变参数）；
- **trait：** trait 的 `impl` 成员或 trait 的默认实现继承 trait 的契约（观察者的函数体按其定义检查，E0637）；
- **规约本身：** `logic` 函数、`lemma`、`law`。

以下函数不欠规约：测试文件中的函数、`main`、闭包或在函数体内绑定的函数、没有值可陈述的函数（结果为 `unit`、`Result(unit, E)` 或 `Option(unit)`，且没有 `&mut` 参数），以及结果是挂起的函数（future、生成器、协程）。其余函数都是 `unspecified`（未给出规约），泛型函数也不例外：它的契约以其约束陈述一次，写在定义上。每份报告的 JSON 带有函数的 `name`、`module` 与 `spec_class`，汇总统计 `unspecified`、`transparent`、`by trait` 与 `observers`。

**基线文件。** 在 `yo.toml` 旁（std 则在 std 根目录）有 `spec-baseline.tsv` 的包受此规则约束：一个 `unspecified` 函数或带平凡子句的函数，若文件中没有一行列出它，`check`、`compile`、`build` 与 `verify` 都失败。每个函数一行，`<module>⇥<name>[⇥<reason>]`：相对于包根的模块路径、函数的限定名（`f`、`Type.method`），以及豁免的理由；没有理由的行是待还的债务。名字为 `*` 的行覆盖该模块的每个函数，以 `/` 结尾的模块覆盖该目录下的每个模块，所以一行就能豁免一个测试夹具目录。`yo verify <path> --write-baseline` 依据一次运行写出该文件，并保留其中已有的理由与 `*` 行。该文件只能缩短。

```text
src/parser.yo	Parser.peek
src/token.yo	is_operator_char	a byte classifier: the table is its spec
tests/	*	test programs and verifier fixtures: each states only what its test needs
```

## 自动义务（AoRTE）

在命令所证明的模块中，验证器会对每个函数证明**契约没有要求**的东西：

- 每个 `/` 与 `%`：除数非零；
- 每个 `<<`/`>>`：移位量不超过操作数位宽。

索引边界检查将随切片进入子集而加入。这样在完全未注解的代码上也能
抓住经典的越界/除零类错误：

```yo
// 没有契约，依然有发现：y = 0 时除以零。
divide_bugged :: (fn(x : i32, y : i32) -> (r : i32))(x / y);
```

没有契约（没有 `requires`、没有 `ensures`、没有精化参数；`decreases` 是义务而不是契约）的函数不会因此失败："某个调用方可能传入坏值"不是该函数的缺陷。它的运行期守卫保留，报告给出位置、反例，以及能让求解器证明掉该守卫的 `requires`：

```text
  ok       fn@src/math.yo:1 [verify+] — 0 obligation(s) proved; 1 guard(s) kept for a refuted domain
    fn@src/math.yo:1/divisor-nonzero@2:56: REFUTED  counter-example: y = #x00000000 (guard kept at run time; state the domain with requires(y != i32(0)))
```

函数只要写了任何契约，就已说明调用方可以传入什么，因此其中被驳倒的自动义务会失败。给 `divide_bugged` 加上 `requires(x > i32(0))`，同一义务就被驳倒：

```text
  refuted  fn@src/math.yo:1 [verify+]
    fn@src/math.yo:1/divisor-nonzero@2:78: REFUTED  counter-example: x = #x00000001, y = #x00000000
```

同一规则也覆盖调用的 `requires`。没有契约的函数不会因为一个它未能证明的部分操作而被拒绝——运行期检查会保留，报告给出能证明它的 `requires`——而调用的 `requires` 由被调函数的入口断言在运行期检查，因此同样保留。下面的 `drop_at` 调用 `ArrayList.remove`（其 `requires` 为 `idx < self.len()`）却没有声明该定义域；报告会保留被调函数的入口断言，并用调用方自己的名字写出该子句，而如果 `drop_at` 写了契约，该反驳就是失败：

```yo
{ ArrayList } :: import("std/collections/array-list");

drop_at :: (fn(xs : &mut ArrayList(i32), i : usize) -> unit)({
  _ := xs.remove(i);
});
```

```text
  ok       fn@src/math.yo:2 [verify+] — 0 obligation(s) proved; 1 guard(s) kept for a refuted domain
    fn@src/math.yo:2/requires#0: REFUTED  counter-example: i = #xffffffffffffffff, xs = (List_bv32_mk ((as const (Array (_ BitVec 64) (_ BitVec 32))) #x00000000) #xffffffffffffffff) (guard kept at run time in the callee; state the domain with requires(i < xs.len()))
```

该子句必须是真正的被调函数在入口检查的。无法运行的 `requires`（调用了 `logic` 函数，或属于 `lemma`）没有入口断言可保留，未证明时仍然失败（D17）；报告为保留守卫的是可运行的那一类。违反该子句的常量参数同样被保留（提示写出绑定的值，例如 `requires(usize(3) < xs.len())`）；折叠得到的否证与其他否证一样计为否证。有两条规则仍会在适用时使这样的函数失败：在带有 `spec-baseline.tsv` 的包中，D11a 的书写规约规则拒绝 `unspecified` 函数（有求解器时 rc 为 1，没有时 rc 为 0）；写了自身契约的函数会因被驳倒的调用而失败。

### 由证明移除的检查：`--proved-checks`

安全模式会给每个定长数组下标、整数除法和移位加上运行期守卫，每条能在运行期执行的
契约子句也都会被断言。默认（`yo compile --proved-checks keep`）它们全部保留，无论
是否已证明：一个已被验证器证明却仍然触发的检查，就是在运行期发现的验证器缺陷。
`yo compile --proved-checks erase` 在入口文件（`yo compile` 所证明的模块）中移除证明已经
覆盖的检查：已证明的守卫直接生成为裸运算，已证明的 `ensures` 子句去掉其断言。编译会
报告 `verify: N guard(s) elided (proved safe)` 与
`verify: N ensures assert(s) erased (proved)`。两种检查由同一条规则决定。只有同时
满足以下条件，检查才会被移除：

- 函数的结果是 `ok`（每条义务都已证明）；
- 对 `ensures` 子句而言，它在每个出口上的义务都已证明；
- 证明路径上没有运行期不检查的假设：没有入口检查的 `requires`（调用了 `logic` 函数
  的，或 `lemma` 的任何 `requires`）、`refine` 参数，或被调用函数的 `ensures`
  （包括 `assumed()` 的）；
- 函数体是具体验证的，而不是作为泛型函数体抽象验证的；
- 对守卫而言，目标平台是 64 位。

已证明但不满足其中某条的子句保留其断言，编译会在报告行后加上 `; M proved but kept`。
`requires` 的入口检查从不移除。

覆盖下标、`/` 与 `%`、移位、`+ - *` 以及取负，且只在入口文件中生效。`ArrayList` 的下标 `xs(i)` 同样可以省去检查：它的边界检查写在 std 的 `Index` 实现里，而不是代码生成的守卫，所以已证明的位置改为调用该列表的 `IndexUnchecked` 孪生方法（即去掉长度检查的 `index`；写入时为 `IndexUncheckedMut`）。该孪生方法是投影，而投影只能经由下标到达，所以安全代码无法直接调用它。有符号 `/` 或 `%`
只有在两种陷阱都被排除时才会移除守卫：除数为零，以及 `MIN / -1`。溢出检查（`MIN / -1`、
`+ - *`、取负）是*仅用于移除守卫*的义务，在 `erase` 下生成：没被证明时守卫照常保留，
它从不导致编译失败，也不影响函数的结果。`yo verify` 只在加 `--elision` 时证明它们，
因此普通运行的报告不变。没有求解器时什么都证明不了，因此什么也不移除。
`scripts/check-guard-elision.py` 检查每个被移除的守卫都有一条指明其位置的证明，
且每个被移除的 `ensures` 断言都属于结果为 `ok` 的函数。

这一设置属于构建，从不属于源文件。在 `build.yo` 中，它是构件的
`proved_checks : build.ProvedChecks.Erase`（默认为 `Keep`），写在
`build.executable`、`build.static_library` 与 `build.shared_library` 上，
`yo build` 把它传给该构件的编译（[构建系统](BUILD_SYSTEM.md#已证明的检查)）。

## 可验证子集（当前状态）

验证定义在一个随阶段增长的 Yo 子集上；使用了子集外构造的函数，若契约可以运行
则是 `runtime-checked`（每条子句都在运行期断言），若什么也没承诺则是
`outside-subset`，若欠下运行期无人检查的证明则是带有精确
`cannot verify: <构造>` 消息的 `subset-error`。

| 构造 | 状态 |
| --- | --- |
| 整数/布尔算术、比较、逻辑运算、`cond`/`if` | ✅ 已支持 |
| 绑定（`:=`、`=`）、begin 块、对带契约/可折叠被调方的调用 | ✅ 已支持 |
| `assert(P)` 位点（先证明，之后的路径假设它成立）、`panic` 路径（到达 `panic` 的路径无需满足 `ensures`）、`old(...)`（双态：函数入口快照；函数体内局部名被拦截——无入口值） | ✅ 已支持 |
| 值枚举上的 `match`（测试器、投影、构造）；分支体在其模式（及守卫）成立、且之前无守卫分支的模式都不成立处遍历 | ✅ 已支持（V3） |
| 结构体 / 元组 / 引用枚举 | 🚧 进行中 |
| 头部带 `invariant(...)` 子句的 `while`（havoc 规则）；带步进的 `while`，即 `while(cond, step, …)`，是子集错误 | ✅ 已支持（V4） |
| `decreases(M)` —— 循环的度量（头部的子句）+ 递归度量 | ✅ 已支持（V4） |
| `cond` 分支内赋值（phi 合并）；`continue` 作为循环体最后一条语句 | ✅ 已支持（V4.1） |
| `break`（退出路径析取）；任意位置的 `continue`（在位点处证明）；`while(true, ...)` | ✅ 已支持（V4.2） |
| 提前 `return(v)`：一个出口，以 `v` 作为结果满足 `ensures`（§哪些模块被证明）；按含义遍历的函数体（内联的 `logic` 函数、细化谓词、规格透明的被调方）中的 `return` 在子集之外 | ✅ 已支持 |
| `Box(Dyn(...))` 值（`AnyError`）：不透明，可以传递、被 `match` 绕过，但从不被读取或比较；`dyn(Box.new(e))` 在检查 `e` 之后构造一个 | ✅ 已支持 |
| 对 `ArrayList` 变量的 `for(xs, …)` 或 `for(&xs, …)`，可选的 `invariant(...)` 子句中可用 `produced(xs)`（§可验证的 `for` 循环）；对生成器调用的 `for`，需要 `invariant(...)` 子句（§生成器的项：`yields`）；`for(&mut xs, …)` 以及对区间、映射和其他迭代器的 `for` | ✅ 已支持（R2、G15b）；其余在 `plans/backlog/VERIFIED_FOR_LOOPS.md` 落地前是子集错误 |
| 契约中的 `forall`/`exists`/`==>`（仅限幽灵上下文；SMT 量词，MBQI 实例化） | ✅ 已支持（V5） |
| 生成器上的 `yields(g, v => P)`（§生成器的项） | ✅ 已支持（G15b） |
| 协程上的 `accepts`、`yields`、`completes`（§协程的步骤） | ✅ 已支持（CV-1b）：函数体子句已证明，每次恢复处欠 `accepts` |
| `&mut` 参数 —— 可重赋值的双态绑定（`old(v)` 读入口快照） | ✅ 已支持（V5） |
| `std/spec` 幽灵集合 —— Seq（`seq_unit`/`seq_append`/`seq_len`/`seq_nth`，SMT `Seq`）、Multiset（`ms_single`/`ms_add`/`ms_count`，元素→计数 `Array`）、Set（`set_single`/`set_add`/`set_contains`，成员 `Array`）、`str_bytes`（字符串内容即 `Seq(u8)`） | ✅ 已支持（V5） |
| 定长 `Array(T, N)` 值 —— `a(i)` 读取（`select`）、`a(i) = v` 下标写（经 `store` 的 SSA 重绑定）、`index-in-bounds` AoRTE 义务，以及 `ms_of(a)`（数组元素折叠为幽灵 Multiset —— `permutation` 规格的原料） | ✅ 已支持（V5 任务 6） |
| 元素为整数/布尔的 `ArrayList(T)` 值 —— 建模为幽灵二元组（contents, len）：`xs.len()`、`xs.is_empty()`、在 `index-in-bounds`（`i < xs.len()`）义务下的 `xs(i)` 读取、列表类型的参数与被调方返回值，因此 `requires(i < xs.len())` 与 `ensures(r.len() == (a.len() + b.len()))` 可模块化结算（ATS/DML 的长度索引列表）。通过 std 的 `assumed()` 契约建模变更（`new`/`with_capacity` 保证 `len() == 0`；`push`/`insert`/`remove`/`swap_remove`/`swap`/`drain` 把 `len()` 与 `old(len())` 关联起来；从不提及 `old(self)` 的契约即承诺列表不变）：方法调用把接收者重绑定为一个新的列表项，其与旧项的关系就是被调方的 `ensures`；该 `ensures` 里的 `old(...)` 读调用前状态；对 `push` 的循环把接收者纳入 havoc 集 —— 于是 `concat` 的函数体能证明 `r.len() == (a.len() + b.len())`。调用可能改变哪些实参由契约中的 `old(<param>)` 与 `&mut` 参数推断，其他东西都不会改变（见上文 §模块化中的框架）。`xs.get(i).copied()`（或 `.cloned()`）是全定义的读取（越界为 `None`，界内为 `Some(select)`，无义务）；`xs.pop()` 在非空时返回 `Some(末元素)` 并把接收者重绑定为长度减一，为空时返回 `None` 且不变；二者都是该调用自身的 `Option(T)` 数据类型。模型把每个名字当作独立的列表，因此只要还有第二个名字可能指向同一个列表，变更列表的函数体就是子集错误：从 `ArrayList(T).new()`/`with_capacity(n)` 以外的表达式绑定的列表类型局部变量，或与被变更参数同列表类型的另一个参数，除非 requires 为这对参数写明了 `distinct`（`issues/fixed/verifier-list-model-ignores-aliasing.md`，§两个列表）。带契约的泛型函数被抽象验证：其类型参数是只支持透传的未解释排序。带 `decreases` 的 `logic` 函数可以递归：它成为由带触发器的公理定义的未解释函数，其自身任务证明度量递减（R2 第 1 片）。`lemma` 被归纳证明，并通过 `ghost(lemma(...))` 使用（§引理）。列表相等是外延的，`seq_of(xs)` 给出以列表为载体的 Seq（§列表上的序列）。在 `a ==> b` 中，以及循环不变式靠后的合取项中，遍历 `b`（或靠后的合取项）时产生的义务只在 `a`（前面的合取项）成立处才需证明。嵌套列表仍在子集之外 | ✅ 已支持（R1 第 1–3 片、R2） |
| `str` 与 `String` 值及其引用 —— 列表模型的字节二元组（contents, len）：`s.len()`、`s.is_empty()`、在 `index-in-bounds`（`i < s.len()`）义务下的字节读取 `s.byte_at(i)`、`s(i)` 或 `s.as_bytes()(i)`、按字节比较的 `==` 与 `!=`、`a + b`（两者的字节相接，其 `len()` 为两者之和）、字面量（解码转义后的字节），以及 `s.as_str()`、`s.clone()`、`String.from(s)` 与 `&s.*`（同样的字节）。因此 `requires(s == "match")` 推出 `s.len() == 5`，`(a.clone() + b.clone()).len()` 能证明 `ensures(r == (a.len() + b.len()))`。`<` 等排序运算符，以及上述之外的方法（除非方法带有契约）都在子集之外 | ✅ 已支持（L1） |
| Ghost 代码（`ghost`、`logic` 与 `lemma` 擦除） | ✅ 已支持（V5 任务 3） |
| Trait 方法契约 —— 无契约 impl 方法的**继承** + **可变性**义务（`trait.requires ⇒ impl.requires` 逆变、`impl.ensures ⇒ trait.ensures` 协变，合成为 `impl-variance@…` 任务） | ✅ 已支持（V6 任务 1） |
| trait 子句中的观察者（§观察者）：被子句读取、不带契约的 `&Self` 成员在具体 receiver 上的含义是它的函数体，经由约束或 `Dyn` 时是 receiver 的未解释函数；每个实现都是只（传递地）调用规约可以调用的函数的单个表达式（E0637） | ✅ 已支持（LH-2） |
| 带契约的**泛型**函数在调用点 —— 每个单态化调用点结算 `requires` 并假设 `ensures`（泛型函数体本身在其自身任务中被抽象地验证一次） | ✅ 已支持（V6 任务 2） |
| 互递归 —— 函数组每个成员都带 `decreases(M)`；组内调用证明被调方测度在实参上递减（函数组由调用图推导） | ✅ 已支持（V6 任务 4） |
| 泛型函数体的抽象验证：类型参数是未解释排序（透传），对约束中带契约成员的调用、以及对 `&Dyn(Tr)` 上成员的调用，即该 trait 的契约（§泛型函数） | ✅ 已支持（GCM-4） |
| trait 约束公理（约束陈述的、不经成员调用的定律）、`Refine` | V6 |
| `object`/堆、字符串修改（`push_str`、`push_byte` 等）、浮点、效应、`unsafe`、FFI | 子集之外 |

整数按**确宽二补码位向量**建模。在安全代码中，会溢出的算术在运行时
中止而不是回绕，因此在每一次正常返回的运行上，模型都与程序一致：
只要函数返回，已证明的 `ensures` 就成立。证明溢出陷阱*永远不会触发*
目前还不是一项义务。

值枚举按 **SMT 数据类型**建模：每个查询用一个
`declare-datatypes` 块声明义务涉及的全部枚举，构造器与访问器都
混淆为模块限定名（它们共享数据类型的整个 SMT 命名空间）。
`match` 降级为嵌套在 `(is-<构造器> ...)` 测试器上的 `ite`；
模式绑定成为访问器投影；`.Variant(args...)` 构造成为构造器
应用。

`while` 降级为 **havoc-不变式规则**：入口处证明不变式；在
havoc 状态（每个被赋值名都换成全新无约束常量）上假设
`不变式 ∧ 条件` 并符号执行循环体；在结果状态上重新证明不变
式；退出路径假设 `不变式 ∧ ¬条件`。循环头部的 `decreases(M)` 子句额外
在 havoc 状态上证明度量非负、跨迭代严格递减；签名中的
`decreases(M)` 子句在每个递归自调用处做同样的事 —— 这正是递归
可验证的根基。退出状态是**全新一代 havoc 常量** ——
零迭代的循环保持入口状态，循环体的输出无法表示它，因此退出
事实是无约束常量上的 `不变式 ∧ ¬条件`。`break` 增加自己的
退出析取支：一个新布尔量为 break 位点的状态快照（含完整路径
条件）做选择，循环之后的代码在析取下证明。任意位置的
`continue` 在该语句处就地证明不变式（和度量步）。
`while` 的条件总是运行时表达式，因此 `while(true,
invariant(...), { ...; if(done, { break; }) })` 是"循环直到
完成"的可验证写法；`runtime(e)` 是恒等标记（写成 `runtime(c)`
的条件与 `c` 走法相同）。
`forall((k : T), P)`/`exists((k : T), P)` 降级为带注解
绑定器的 SMT 量词（这些小目标由 z3 的基于模型的实例化求解；
显式 `:pattern` 触发器推迟到有基准需要时），`a ==> b` 是布尔
蕴含。三者都**仅限幽灵上下文** —— 只允许出现在规约与证明中
（§被擦除的代码可以调用什么），其他位置是编译错误（它们
没有运行期语义）。`&mut` 参数是子集中唯一可重赋值的绑定：
函数体内的 `=` 重绑定当前值，而 `old(v)` 始终读入口快照。
定长 `Array(T, N)` 值按 **BV64 下标的 SMT 数组**建模：`a(i)`
读取 `select(a, i)`（下标零扩展到 64 位），下标写 `a(i) = v`
把名字**重绑定**为 `store(a, i, v)` —— 值语义，与其他 `=` 相同
的 SSA 纪律。运行位置上的读写携带 `index-in-bounds` AoRTE 义务
（`i u< N`，长度来自编译期）；量词体内的读取不携带 —— 那里
的界由规格自身的守卫承担。`ms_of(a)` 把数组 N 个元素折叠为
幽灵 Multiset（元素→计数），于是 `permutation(s, old(s))` 就是
`forall(x, ms_count(ms_of(s), x) == ms_count(ms_of(old(s)), x))`
—— N 展开后是纯粹的数组合同推理。V5 出口样例 —— 对
`Array(i64, 8)` 的原地插入排序，通过这两条量词式不变式同时证明
有序性与置换性 —— 见
`tests/spec/fixtures/valid/spec-insertion-sort.yo`。

## 求解器

单一固定版本的 Z3（见 `src/verifier/z3.yo` 的 `Z3_VERSION`；当前为
5.1.0）。每个 Yo 版本都从源码为它发布的每个平台构建一个自包含的 `z3`
可执行文件（Linux 上为静态链接，glibc 与 musl 系统都能运行），并以
`yo-v<版本>-<目标三元组>-z3.tar.gz` 的名字与编译器一同发布。它位于求解器缓存
`~/.cache/yo/solvers/z3-<固定版本>-<目标三元组>/bin/z3`（Windows 上为
`%LOCALAPPDATA%\yo\cache\solvers\…`，设置了 `$YO_CACHE_DIR` 时为
`$YO_CACHE_DIR/solvers/`）。

它如何到位：

| 命令 | 何时下载求解器 |
| --- | --- |
| `install.sh`、`install.ps1` | 与编译器一同下载（`--no-solver` / `-NoSolver` 跳过） |
| `yo version install <v>` | 与该版本一同下载 |
| `yo build` | 首次需要时：某次构建的编译有证明要做而完全找不到求解器时，在构建结束时下载，下一次构建即可证明（`--offline` 不下载任何东西） |
| `yo verify` | 找不到求解器时 |
| `yo check`、`yo compile`、`yo lsp` | 从不：它们不访问网络 |

解析顺序：`--solver-path <路径>`（`yo verify`）→ `YO_Z3_PATH` → 求解器缓存。
不存在的 `--solver-path` 是硬错误（`verify: solver path '…' does not exist`），
绝不会退回自动发现。

**没有求解器时。** 求解器缺失、`YO_Z3_PATH` 指向不存在的文件、求解器无法运行
（例如另一平台的可执行文件）是同一种情况。每次运行只探测一次求解器，
`yo check`、`yo compile` 与 `yo build` 为整次运行只报告一行，而不是每个函数、
文件或产物各一行：

```text
verify: no Z3 solver found — contracts keep their runtime asserts, so nothing is proved. Run 'yo verify <file>' once to fetch Z3 5.1.0, or point YO_Z3_PATH at one.
```

此时每个契约都保留其运行期断言，命令通过；没有求解器的 `yo build` 不证明任何
东西。`--require-solver`（`check`、`compile`、`build` 均支持）或
`YO_REQUIRE_SOLVER=1` 让这一行成为错误：CI 只把它传给两个证明门禁 `check ./std`
与 `check ./src`，而其树内构建的 `yo build`（stage 1、stage 2、fixpoint）在没有
求解器时运行，不证明任何东西。求解器是否运行、运行的是哪一个，
是每个 `yo build` 产物缓存戳的一部分：没有求解器时构建的产物，在安装求解器后会
重新构建。判定结果按义务缓存在项目内，位于
`<project>/yo-out/verify-cache/e<EPOCH>/<key>.json`（以查询内容、求解器二进制自身的
`--version` 输出与运行选项的 sha256 为键）；传 `--no-cache` 可跳过。项目是被检查、
编译或验证的文件所在位置向上最近的 `yo.toml` 所在的目录（即 `import("dep")` 解析所
依据的根），因此删除 `yo-out/` 只会清掉该项目的判定；不属于任何项目的文件使用每用户
的 `<cache>/verify-cache/`（`yo cache path`）。`YO_VERIFY_CACHE_DIR` 会同时取代这两者，
让 CI 或同一仓库的多个工作树有意共用一个目录（否则两个工作树之间不共享判定）。
`<EPOCH>` 是缓存格式的纪元：验证器发生查询文本无法体现的改动时会递增它，旧目录不再被
读取。命中会重写其条目，因此条目的修改时间表示“最近一次使用”；`yo cache gc` 删除全局
目录中的旧纪元和 30 天未使用的条目，`yo cache clean` 将其整个删除。判定总是可以重新
计算，所以清理损失的只有时间。这里的查询就是求解器
收到的查询：编译器生成的名字按出现顺序编号，查询只声明它用到的 sort 与数据类型，
因此在函数上方插入行、以另一路径指定其文件、单独验证它或与其他模块一起验证，
都不会让它失去已缓存的判定。确定性来自
`:rlimit` 预算（而非墙上时钟）与固定的 `:random-seed 0`，因此只缓存可复现的
判定：`proved`、`refuted`，以及因 rlimit 耗尽而得到的 `unknown`。被墙上时钟
兜底超时截断的 `unknown`（机器负载高时）显示为
`UNPROVEN  unknown: wall-clock timeout (…); not cached`，下次运行会重新询问
求解器。缓存命中的 `unknown` 会带上 `(cached; --no-cache asks the solver again)`，
因为本次运行没有再次询问求解器。缓存键中的 `--version` 文本只标明 Z3 的发行版本，
不标明平台或构建；同一版本的不同构建可能以不同方式计数 rlimit（分配器与体系结构
路径不同）。缓存按用户、按机器存放，因此只有在多台机器之间共享缓存时这一点才有影响。

`--rlimit <n>` 设置每次查询的这一预算（默认 5000000）。预算内得到 `unknown`
的查询，会先以 20 倍预算自动重试一次，然后才报告为 `unproven`。大目标以
`UNPROVEN  unknown: rlimit exhausted (…)` 结束时，就调高 `--rlimit`；预算是缓存键的一部分，因此重新
运行会再次询问求解器。

自动义务只得到这一预算的二十五分之一（默认为 200000），且不重试。自动义务是指运行时守卫的义务（`index-in-bounds`、
`divisor-nonzero`、`shift-in-width`、溢出义务）或调用处的 `refine#N`，且所在函数
没有写 `requires`、`ensures` 或精化参数。求解器对它放弃时，守卫保留。

```bash
yo verify ./src --solver-path /usr/bin/z3 --rlimit 20000000
```

缓存没有命中的查询以独立的求解器进程运行，最多同时运行 `--jobs <n>` 个（默认每个
硬件线程一个；`yo compile` 使用它自己的 `--jobs`，`yo check` 每个硬件线程一个）。
每个查询仍是在确定性预算下的独立进程，因此判定结果与 `--jobs` 无关。在 Windows
上查询逐个运行。

### 故障排查

| 症状 | 第一步 |
| --- | --- |
| 带模型的 `refuted` | 读反例；通常是缺了 `requires`，或者断言本身就是错的 |
| 反例里出现极端值（`#x80000000`、`#xffffffff`） | 算术溢出了：断言需要一个范围 `requires`，而不是更多证明 |
| 反例落在 `__yo_hv…` 名字上，或循环之后的 `ensures` 为 `unproven` | 循环不变式太弱（§循环不变式） |
| `UNPROVEN  unknown: rlimit exhausted (…)` | 先确认所需的事实都在，再调高 `--rlimit` |
| `UNPROVEN  unknown: wall-clock timeout (…)` | 机器负载过高：重新运行即可（该结果没有缓存）；总是超时的目标需要拆小断言 |
| 代码没错，法则或调用方却证不出 | 被调用者的 `ensures` 比断言所需的弱：加强契约 |
| `ok … — no obligations` | 空洞：补上你本想写的 `ensures` |
| `cannot verify: <构造>` | 函数体在子集之外，且它所欠的东西没有运行期检查：重构函数体，或把声明写成可以运行的子句（函数随之成为 `runtime-checked`） |

## 试一试

仓库自带的验证集就是一个可用示例 —— 其中每个函数都可证明，旁边的
每个负例夹具都配有一个必然被驳倒的孪生错误版本：

```bash
yo verify ./tests/spec/verify-straight-line.test.yo
```

`yo check` 证明它检查的每个文件，`yo build` 证明它所构建的包的每个模块
（[哪些模块被证明](#哪些模块被证明)）：被驳倒的义务会带着反例让它们失败。要把
`yo verify` 作为构建 DAG 的一个步骤在某个源码根上运行，在 `build.yo` 里声明一个
验证步骤 —— 见 [BUILD_SYSTEM.md § 验证步骤](BUILD_SYSTEM.md#验证步骤)。

## 检查 Lean 证明：`yo kernel check`

`yo` 内含一个 Lean 4 类型论的证明内核：一个小程序，它检查已经完成的证明，
而不信任产生该证明的任何东西。它读取
[`lean4export`](https://github.com/leanprover/lean4export) 写出的文件（格式 3.2，
Lean v4.38 起）。它从不读取 Yo 源码，也没有任何 Yo 契约由它证明。

```bash
yo kernel check Nat.ndjson
yo kernel check Nat.ndjson --axioms propext,Classical.choice,Quot.sound
```

退出码就是判定：

| 退出码 | 判定 | 含义 |
| --- | --- | --- |
| 0 | 已接受 | 文件中的每个声明都成立 |
| 1 | 已拒绝 | 某个声明或文件本身违反了规则；会打印行号和名字 |
| 2 | 未判定 | 内核到达了自身的限制，或不认识该格式 |

被接受的文件建立在它所声明的公理之上，报告会列出这些公理。使用 `--axioms` 时，
任何其他公理都会被拒绝。标记为 `unsafe` 或 `partial` 的声明会被跳过并计数，
其他声明不得引用它。

自然数运算（`Nat.add`、`Nat.mul` 等）只有在证明了文件中的定义确实是该运算之后，
才会在大数上直接计算。把 `Nat.add` 定义成别的东西的文件，会按其原样检查。
