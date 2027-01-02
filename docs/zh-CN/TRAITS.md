# Trait

Trait 与 `impl`：定义与实现 trait、静态方法、关联类型、一致性、调用有歧义的方法、
`Impl(Trait)` 类型、下标 trait `Index`/`IndexMut` 以及 `Deref`。Trait 对象（`Dyn`）见
[TRAIT_OBJECTS.md](./TRAIT_OBJECTS.md)；派生 impl 见 [DERIVE_TRAITS.md](./DERIVE_TRAITS.md)。

## 定义与实现 trait

trait 是一组可以由类型实现的函数、常量和类型，与 Rust 的 trait 类似。它写作 `trait(...)`，成员写在里面。`impl` 先写接收者类型，再写它所实现的 trait。

带参数的 trait（例如 `Eq(T)`）是一个返回 `Trait` 的函数（[`Index`](#index-trait-的定义) 就是这样写的）。

```yo
// 定义一个 trait
Summary :: trait(
  summarize : (fn(self : &Self) -> String)
);

Titled :: trait(
  title : (fn(self : &Self) -> String),
  where(Self <: Summary) // 约束
);

NewsArticle :: struct(
  headline : String,
  location : String,
  author : String,
  content : String
);

// 为 NewsArticle 实现 Summary trait
impl(
  NewsArticle,
  Summary(
    summarize : (
      self ->
        `${self.headline}, by ${self.author} (${self.location})`
    )
  )
);

// 为 NewsArticle 实现 Titled trait
impl(
  NewsArticle,
  Titled(
    title : (
      self ->
        `Headline: ${self.headline}\n`
    )
  )
);

// 传入函数
notify :: (fn(item : &NewsArticle) -> unit)({
  println(`Breaking news! ${item.summarize()}`);
});

// 带 trait 约束的泛型函数
notify2 :: (fn(generic(T : Type), item : &T, where(T <: Titled)) -> unit)({
  println(`Breaking news! ${item.summarize()}`);
  println(`Breaking news! ${item.title()}`);
});
```

trait 声明它的成员 `name : Type`，由每个 `impl` 给出它们。函数或常量可以有默认值 `(name : Type) ?= value`；没有写出该成员的 `impl` 就用默认值：

```yo
Limited :: trait(
  Item : Type,
  (LIMIT : usize) ?= usize(8),
  (has_room : (fn(self : &Self, used : usize) -> bool)) ?= ((self, used) -> (used < Self.LIMIT))
);
Pool :: struct(id : i32);
Page :: struct(id : i32);
impl(Pool, Limited(Item : i32)); // Pool.LIMIT 是 8
impl(Page, Limited(Item : u8, LIMIT : usize(4096)));
```

- 关联类型没有默认值：每个 `impl` 给出自己的类型。
- 常量的默认值对每个类型都是同一个值，因此不能写 `Self`。函数的默认实现可以。
- 泛型 `impl` 的常量可以读取该 `impl` 的参数，每个类型有自己的值：`impl(generic(T : Type), Shelf(T), …)` 中的 `LIMIT : size_of(T)`。
- 不允许任何 `impl` 改变的常量不是成员。请在 trait 旁边用 `::` 定义它。

用其他方式写的成员，例如 `LIMIT := usize(8)` 或 `Item ?= i32`，是错误 E0646。

在接收者之后，`impl` 接受：

- 类型自身的成员 `name : value`；
- trait 及其给出的成员 `Trait(name : value)`：所有成员都有默认实现时写 `Trait()`，trait 带参数时写 `Conv(i32)(...)`；
- 标记 trait 的否定 impl `!(Send)`；
- 在 `generic(...)` 之后，子句 `where(...)` 和 `duck(...)`。

其他任何参数都是错误 E0640，重复给出同一个成员也是。特别是，成员用 `:` 书写；`name :: value` 是在代码块或模块中定义名字，不会给 `impl` 带来任何内容。trait 没有声明的成员是 E0602；trait 条目缺少没有默认实现的成员（包括关联类型）时同样是 E0602，泛型 `impl` 也不例外。

写成字面量的成员（例如 `self -> ...`）从 trait 取得参数类型。成员也可以是一个带有自己签名的函数，其签名必须与 trait 的一致（E0602）。在泛型 `impl` 中，类型连同其中的类型变量一起比较：对于 trait 的 `-> T`，返回 `i64` 的成员不符合要求，无论调用处的 `T` 是什么。只有接收者可以不同，并且只限于通过 trait 的每次调用仍然成立的情形：

| trait 的声明 | 成员可以接收 |
| --- | --- |
| `self : &Self` | `self : &Self`；类型是 `Copy` 时也可以是 `self : Self` |
| `self : &mut Self` | `self : &mut Self`、`self : &Self`；类型是 `Copy` 时也可以是 `self : Self` |

通过 trait 的调用传递的是 trait 所声明的借用。在那里接收 `self : Self` 的成员使用的是一份副本，因此对于不是 `Copy` 的类型是 E0602；成员写入 trait 以只读方式借出的接收者是 E0908。

### 约束

`<:` 是约束运算符：`T <: Trait` 读作“`T` 实现了 `Trait`”。同一类型上的多个约束写成元组 `T <: (Clone, Hash)`，函数 trait 需要加括号分组，写作 `F <: (Fn(x : i32) -> i32)`。一个 `where(...)` 只写一个约束，第二个约束写成第二个子句：`where(T <: Clone), where(U <: Hash)`。所有 `where(...)` 都使用同一写法：函数、类型构造器、trait、impl 和 derive 的 `where`。在 trait 中，`where(Self <: Shape)` 声明父 trait，`where(Self.Item <: Clone)` 约束关联类型；impl 的 `where(...)` 只约束该 impl 自己的 `generic(...)` 参数。

名字的 `:` 给它指定类型或种类，从不指定 trait。类型参数的种类是 `Type`、`?Sized`、`Type.Struct`、`Origin`、`Trait` 或类型构造器的种类，它的约束写在 `where(...)` 中：Rust 的 `T: Clone + Hash` 写作 `generic(T : Type), where(T <: (Clone, Hash))`。值的类型只指定一种类型，因此要在那里写 trait，必须通过 `Impl(...)` 或 `Dyn(...)`：

| 目的 | 写法 |
| --- | --- |
| 要求某类型实现某 trait | `where(T <: Trait)` |
| 询问它是否实现（编译期 `bool`） | `Type.impls(T, Trait)` |
| 调用某类型对某 trait 的 impl | `(T <: Trait).m(a)` |
| 接受某一种实现类型的值 | `x : Impl(Trait)` |
| 把值的类型擦除为该 trait | `dyn(&x)` 得到 `&Dyn(Trait)`；`dyn(Box.new(x))` 得到 `Box(Dyn(Trait))` |

Yo 没有子类型。约束从不让 `T` 出现在需要 `Dyn(Trait)` 的位置：转换由 `dyn(&x)` 写明。`<:` 从不关联两个类型或两个 trait。

错误的写法就在写下的地方报错。种类位置上的约束是 E0624：`where(T : Trait)`、`generic(T : Trait)`、`generic(T : (A, B))`、`generic(T <: Trait)`、`trait(Item : Trait, ...)`，以及右侧不是 trait 的约束（`T <: Circle`，其中 `Circle` 是结构体）。`yo fix` 会把 `where(T : Trait)` 改写为 `<:`，并分两遍把约束移出类型参数的种类位置：先把约束写成签名的一个 `where(...)`，再把种类改为 `Type`。把 trait 当作值的类型是 E0625：`a : Trait`、`a : &Trait`、`-> Trait`、`(x : Trait) = v`、`struct(v : Trait)`。trait 构造器要写出实参，即 `where(T <: Eq(T))`；`where(T <: Eq)` 是 E0603。从裸 trait 上读取成员是 E0628，无论是否调用：`View.view(c)`、`f := View.view`、`Default.default()`。trait 列出的是要求，并不指明任何实现；请写 `(C <: View).view(&c)`（在泛型函数体中，对 `t : &T` 写 `(T <: View).view(t)`），或在值上调用方法：`c.view()`。限定调用按 trait 的声明传递接收者：`self : &Self` 传 `&c`，`self : &mut Self` 传 `&mut c`，`self : Self` 传 `c`。help 会根据第一个参数的类型给出限定后的调用。`Self.X`、`T.X` 和 `(T <: Tr).X` 是从类型上读取，依然有效；`Drop.drop(x)` 是 E0915。

### 静态 trait 方法

没有 `self` 参数的 trait 方法就是静态方法。可以在实现了该 trait 的类型上调用（`Point.make(...)`），也可以在受该 trait 约束的类型参数上调用（`T.make(...)`）。构造器风格的 trait 就是这样写的，`FromJson` 的 `from_json(v)` 即是一例。

```yo
{ println } :: import("std/fmt");

// 没有 `self` 的 trait 方法是静态（构造器风格）方法。
Make :: trait(make : (fn(n : i32) -> Self));

Point :: struct(x : i32, y : i32);
impl(Point, Make(make : (n -> Point(x : n, y : n))));

Meters :: struct(v : i32);
impl(Meters, Make(make : (n -> Meters(v : (n * i32(1000))))));

// 在类型上调用，或在泛型函数体中通过类型参数调用。
build :: (fn(comptime(T) : Type, n : i32, where(T <: Make)) -> T)(T.make(n));

main :: (fn() -> unit)({
  p := Point.make(i32(3));
  m := build(Meters, i32(2));
  println(`${p.x} ${p.y} ${m.v}`); // 3 3 2000
});
export(main);
```

### 泛型函数体中的整数字面量：`FromIntLiteral`

字面量不会取类型参数的类型，因此泛型函数体通过 prelude trait `FromIntLiteral` 书写字面量：

```yo ignore
FromIntLiteral :: trait(
  from_int_literal : (fn(comptime(value) : comptime_int) -> Self)
);
```

十种整数类型、`f32` 与 `f64` 实现了它。在带 `where(T <: FromIntLiteral)` 约束的函数体中，`T.from_int_literal(0)` 就是作为 `T` 的 `0`。该值是编译期参数，按实例化类型的取值范围检查，因此 `T = u8` 时 `T.from_int_literal(300)` 是 E1102：错误报在函数体中，并在调用处附一条 `instantiated here` 说明。

```yo
{ println } :: import("std/fmt");

// `T.from_int_literal(0)` 就是作为 `T` 的字面量 `0`。
clamp_to_zero :: (fn(generic(T : Type), x : T, where(T <: (Ord(T), FromIntLiteral))) -> T)({
  zero := T.from_int_literal(0);
  cond((x < zero) => zero, true => x)
});

main :: (fn() -> unit)({
  println(`${clamp_to_zero(i32(-5))} ${clamp_to_zero(u8(7))} ${clamp_to_zero(f64(-2.5))}`); // 0 7 0
});
export(main);
```

### trait 的 `where` 子句与关联类型

trait 要先声明关联类型，再声明引用它的成员（先写 `Item : Type`，再写 `next : (fn(...) -> Option(Self.Item))`）。它的 `where` 子句可以借助自身的投影去约束**另一个**类型，`IntoIterator` 的 `where(Self.IntoIter <: Iterator(Item :: Self.Item))` 就是如此。但不能把 `Self` 本身的关联类型绑定到 `Self` 自己的投影上：

```yo
Source :: trait(Item : Type, pull : (fn(self : &mut Self) -> Option(Self.Item)));

// 错误：Expected type for associated type constraint "Item", got: (Self.Item)
Peekable :: trait(
  Item : Type,
  peek : (fn(self : Self) -> Option(Self.Item)),
  where(Self <: Source(Item :: Self.Item))
);
```

下面两种写法都可以：

```yo
Source :: trait(Item : Type, pull : (fn(self : &mut Self) -> Option(Self.Item)));

// 约束 `Self`，但不绑定它的关联类型……
Rewindable :: trait(
  rewind : (fn(self : &mut Self) -> unit),
  where(Self <: Source)
);

// ……或者借助 `Self.Item` 约束另一个关联类型。
Pullable :: trait(
  Item : Type,
  Iter : Type,
  source : (fn(self : Self) -> Self.Iter),
  where(Self.Iter <: Source(Item :: Self.Item))
);
```

### 一致性：每个类型对每个 trait 只有一个 impl

在整个程序中，一个类型最多实现某个 trait 一次。以下情况都是错误 E0612：

- 第二个 `impl(P, Summary(...))`，无论在同一模块还是其他模块；
- std 已经为该类型实现过的 trait，再写一个 impl，例如 `P` 有 `Debug` 时的 `impl(Box(P), Debug(...))`；
- 一个泛型 impl 与同一 trait 的另一个 impl 有共同的类型，无论顺序：`impl(generic(T : Type), G(T), Summary(...))` 与 `impl(G(i32), Summary(...))` 或 `impl(generic(T : Type), G(Option(T)), Summary(...))` 并存；`H(T, i32)` 与 `H(i32, T)` 并存，两者都包含 `H(i32, i32)`。为 `Either(X, Y)` 实现的 `From(X)` 与 `From(Y)` 也是如此：对 `Either(i32, i32)` 来说它们是同一个 impl 写了两次。

类型可以为泛型 trait 的每个实参各实现一次：`impl(P, Tag(i32)(...))` 与 `impl(P, Tag(bool)(...))` 可以并存。`Dyn(Tag(bool))`、约束 `S <: Tag(bool)` 和 `(P <: Tag(bool)).tag(&p)` 都调用第二个 impl 的成员。只在来源上不同的两个 impl 是同一个 impl 写了两次（E0612）。

trait 的 impl 写在声明该 trait 的模块、声明该类型的模块，或声明二者之一的类型实参的模块中。写在其他地方是错误 E0643：

```yo ignore
// money.yo
{ String } :: import("std/string");
Money :: struct(cents : i64);
impl(Money, Display(...));          // 可以：本模块声明了 Money
impl(i64, From(Money)(...));        // 可以：Money 是 From(Money) 的类型实参
impl(Box(Money), Summary(...));     // 可以：Money 是 Box(Money) 的类型实参
impl(String, Default(...));         // E0643：String 和 Default 都由 std 声明
```

询问某个类型是否实现某个 trait 的模块会写出这两者的名字，因此它导入了声明它们的模块。写在那里的 impl 对每个能提出这个问题的模块都可见，与导入的顺序无关，两个库也不可能把同一个 impl 带进同一个程序。不由任何模块声明的类型（`i32`、元组、单独的 `T`）不计入，`derive(P, ...)` 遵循同样的规则。要为别处的类型实现别处的 trait，请声明一个持有该值的你自己的类型（`Title :: newtype(text : String)`），并为它写 impl。不带 trait 的方法（`impl(P, m : ...)`）可以写在任意模块中。否定 impl 和 `Drop` 的 impl 只能写在类型所在的模块中（E0641）。

方法只属于 impl 的 `where(...)` 所允许的实例：对于 `impl(generic(T : Type), where(T <: Copy), G(T), show : ...)`，在 `G(String)` 上调用 `g.show()` 是 E0610，错误信息会指出该 impl 和约束。

Yo 没有特化，更具体的 impl 不会覆盖更一般的 impl。泛型 trait 的两个实例是不同的 trait（`Eq(String)` 与 `Eq(str)`），trait 或类型的值实参取两个不同的值时也是如此（`Grid(T, usize(3))` 与 `Grid(T, usize(4))`）。

只有当任何共同的类型都无法满足约束时，约束才能把两个 impl 分开：只要没有 impl 为任何 `G(T)` 提供 `Bound`，`impl(generic(T : Type), where(T <: Bound), T, Summary(...))` 就可以与 `impl(generic(T : Type), G(T), Summary(...))` 并存；提供它的 impl 无论写在哪里都是 E0612。接收者相同而约束不同的两个 impl（同一个 `G(T)` 上的 `where(T <: A)` 与 `where(T <: B)`）是 E0612，因为以后的某个类型可能同时满足两者。

两个固有 impl 定义不同的成员时可以覆盖同一个类型。两者都定义的成员同样是 E0612：`impl(generic(T : Type), G(T), m : ...)` 与 `impl(G(i32), m : ...)` 并存。

固有的 blanket impl，即接收者是裸类型变量的 impl（`impl(generic(T : Type), where(T <: Bound), T, m : ...)`），在每个满足 `Bound` 的类型上定义 `m`，约束蕴含 `Bound` 的泛型函数体会调用它。以下情况同样是 E0612，与先后顺序无关：

- 第二个定义 `m` 的固有 blanket impl，且两者之一的约束蕴含另一个的约束（较窄 impl 的每个接收者都满足较宽的那个）；
- 满足 `Bound` 的类型上的具体固有 `m`（`impl(P, m : ...)`）；
- impl 自己的某个 `where` trait（或其父 trait）声明的 `m`。

接收者相同、约束互不相关的两个固有 impl（无论是否为 blanket impl）可以都定义 `m`：`std` 的 `Iterator` 与 `Stream` 组合子都定义了 `map`。只有同时满足两者约束的接收者上的调用才有歧义，且歧义是该调用处的错误，绝不会由先注册的 impl 胜出：具体接收者的 `x.m()` 是 E0616，并指出两个 impl；约束同时蕴含两者的泛型函数体是 E0634。固有成员没有限定调用形式，因此解决办法是让接收者只满足一个约束，或在其中一个 impl 中给成员改名。

### Trait 方法消歧义

当一个类型实现了多个定义了同名方法的 trait 时，`where` 子句约束决定使用哪个 trait 的方法：

```yo
T1 :: trait(get_number : (fn(self : Self) -> i32));
T2 :: trait(get_number : (fn(self : Self) -> i32));

Point :: struct(x : i32, y : i32);
derive(Point, Copy, Clone);
impl(Point, T1(get_number : (self -> self.x)));
impl(Point, T2(get_number : (self -> self.y)));

// 隐式分派 — where(T <: T1) 约束 self.get_number() 只使用 T1 的方法
use_t1 :: (fn(generic(T : Type), self : T, where(T <: T1)) -> i32)({
  return(self.get_number()); // 返回 self.x (10)
});

// 显式分派 — 使用 (T <: T2).method(self) 语法
use_t2 :: (fn(generic(T : Type), self : T, where(T <: T2)) -> i32)({
  return((T <: T2).get_number(self)); // 返回 self.y (20)
});

point := Point(10, 20);
use_t1(point); // 10
use_t2(point); // 20
```

约束同时包含两个 trait 的函数体不会选中任何一个：在 `where(T <: (T1, T2))` 之下，
`x.get_number()` 是 E0616，与约束或 impl 的书写顺序无关，和在 `Point` 上调用时一样。静态成员
`T.make()` 也是如此。用限定形式指明 trait。两个类型参数各自的约束互不影响：在
`where(T <: T1), where(U <: T2)` 之下，`t.get_number()` 是 `T1` 的，`u.get_number()` 是 `T2`
的，即使 `T` 和 `U` 是同一个类型。

常量和关联类型遵循同样的规则：在 `where(T <: T1)` 之下，`T.K` 是 `T1` 的 `K`；在 `T1` 的默认实现里，
或在它的 `impl` 里，`Self.K` 也是如此。在类型上，`Point.K` 是该类型自己的常量，否则是它的各个 trait
一致给出的那个值；如果其中两个给出不同的值，就是 E0616，此时用 `(Point <: T1).K` 指明 trait。

类型自己的方法优先于 trait 的同名方法：在上面两个 impl 之外再写 `impl(Point, get_number : ...)`，
`p.get_number()`、`Point.get_number(p)` 与 `Self.get_number(self)` 调用的都是它，
`(Point <: T1).get_number(p)` 调用 trait 的那个。`impl` 内部的函数体看到的候选与外部代码相同，
与成员的书写位置无关：在 `T2` 为 `Point` 写的 impl 里，`self.get_number()` 是 E0616，
`(Self <: T2).get_number(self)` 是该 impl 的成员。

通过类型参数写出的名字指的是约束的成员，与具体类型自己声明了什么无关：在 `where(T <: T1)` 之下，
`T.get_number(x)` 与 `x.get_number()` 对 `Point` 调用的也是 `T1` 的那个；`T1` 的默认实现里的
`Self.get_number(self)` 与 `self.get_number()` 同样如此。约束的父 trait 的成员也以同样的方式取得。

## trait 作为接口：处理器与契约

函数要接收一种能力，却不知道它的具体类型时，用的也是 trait：trait 是接口，操作是方法，**处理器**是实现它的类型的值，
作为参数传入（[CAPABILITIES.md](./CAPABILITIES.md#处理器)）。接收者是接口的一部分：`self : &mut Self`
改变处理器的状态，调用期间独占借出；`self : &Self` 可以由多个持有者调用。操作以返回值作答；可能失败的
操作返回 `Result`。

成员的 `requires` 与 `ensures` 就是接口的契约。调用方依赖契约，而不是依赖某个实现，每个 `impl` 都为它
负责：其成员在运行时断言这些子句（[FORMAL_VERIFICATION.md](./FORMAL_VERIFICATION.md#trait-契约型变--继承)）。

```yo
{ assert } :: import("std/assert");

// 接口是一个 trait。它的契约是各成员的 `requires` 与 `ensures`；
// `count` 是观察者：契约会读取它。
Counter :: trait(
  count : (fn(self : &Self) -> i64),
  tick : (fn(self : &mut Self, requires(self.count() < i64(1000)), ensures(self.count() == (old(self.count()) + i64(1)))) -> unit)
);

// 不写任何子句的 impl 成员继承 trait 的子句。
impl(
  i64,
  Counter(
    count : (fn(self : &Self) -> i64)(self.*),
    tick : (fn(self : &mut Self) -> unit)({
      self.* = (self.* + i64(1));
    })
  )
);

// 处理器以有界类型变量、`Impl(Counter)` 或 `&mut Dyn(Counter)` 接收。
twice :: (fn(generic(C : Type), c : &mut C, where(C <: Counter), requires(c.count() < i64(10)), ensures(c.count() == (old(c.count()) + i64(2)))) -> unit)({
  c.tick();
  c.tick();
});

main :: (fn() -> unit)({
  mut(n) := i64(3);
  twice(&mut n);
  assert(n == i64(5), "3 + 2");
});
export(main);
```

- `impl` 以函数字面量写出、且不写任何子句的成员，会继承 trait 的子句，并在运行时断言它们，无论是直接调用、
  通过约束还是通过 `Dyn` 调用。绑定到成员上的具名函数要自己声明契约，不声明任何契约的是 E0633；
  写了 `requires` 却漏掉 trait 的 `ensures` 的成员也是。
- 带 `self : &Self` 接收者、有结果、不带子句，且被同一 trait 的某个子句读取的成员是**观察者**：它表示
  `self` 背后的状态。观察者的每个实现是一个在每条路径上都有值的单一表达式（否则是 E0637）。
- trait 对象（`&Dyn(Counter)`）与有界类型变量的调用方式相同：成员的契约对所有处理器都成立。

## Impl 类型

`Impl(Trait)` 代表某一种实现了该 trait 的类型，但不写出它的名字，与 Rust 的 `impl Trait` 类似。编译器知道它是哪种类型：每次调用都按自己的实参编译，没有任何擦除。

### 基本用法

```yo
Describe :: trait(
  describe : (fn(self : &Self) -> String)
);
impl(i32, Describe(describe : (self -> `i32: ${self}`)));
impl(bool, Describe(describe : (self -> `bool: ${self}`)));

// 参数的类型可以是任意一种实现了 `Describe` 的类型。
show :: (fn(value : &Impl(Describe)) -> unit)(println(&value.describe()));

// 同一个函数，但给类型起了名字：函数体需要这个名字时这样写。
show_named :: (fn(generic(T : Type), value : &T, where(T <: Describe)) -> unit)(println(&value.describe()));

show(&i32(42)); // i32: 42
show_named(&true); // bool: true
```

### Impl 作为返回类型

函数可以返回 `Impl(Trait)`。调用方只知道 trait，不知道类型：

```yo
RetI32 :: trait(
  return_i32 : (fn(self : &Self) -> i32)
);
impl(bool, RetI32(return_i32 : (self -> cond(self.* => i32(1), true => i32(0)))));
impl(i32, RetI32(return_i32 : (self -> self.*)));

// `Impl(Trait)` 是静态分派：每条路径必须返回同一个具体类型，由编译器推断。
// 一个分支返回 `bool`、另一个返回 `i32` 无法通过编译。
get_value :: (fn(use_bool : bool) -> Impl(RetI32))({
  cond(
    use_bool => return(i32(1)),
    true => return(i32(42))
  );
});

// 要从不同分支返回不同的具体类型，请擦除为 `Dyn`：
get_any :: (fn(use_bool : bool) -> Box(Dyn(RetI32)))({
  cond(
    use_bool => return(dyn(Box.new(true))),
    true => return(dyn(Box.new(i32(42))))
  );
});
```

最常见的情形是迭代器。返回 `Impl(Iterator(Item :: T))` 的函数把函数体写成一个 `gen` 块，
不需要结构体，也不需要 `Iterator` 的 impl（[GENERATORS.md](./GENERATORS.md)）；std 的
`HashMap.keys()`、`HashMap.values()`、`Regex.find_iter` 和 `error_chain` 都是这样写的。

`Impl(...)` 是整个结果，而不是结果的一部分：只有这样，调用方才知道它的类型。
`-> Option(Impl(Tr))`、`-> Result(Impl(Iterator(Item :: T)), E)` 和
`-> Tuple(Impl(Fn() -> i32), i32)` 是错误 E0644。在另一个类型内部，请写出有名字的类型：

```yo
{ println } :: import("std/fmt");
// 错误 E0644：-> Option(Impl(Fn() -> i64))
adder :: (fn(a : i64, b : i64) -> Option(Box(Dyn(Fn() -> i64))))(.Some(dyn(Box.new({ a, b }() => (a + b)))));
// 不捕获任何东西的函数就是函数指针。
seven :: (fn() -> Option(fn() -> i64))(.Some(() -> i64(7)));
// 类型变量可以是这样的类型：调用给出了它。
wrap :: (fn(generic(T : Type), v : T) -> Option(T))(.Some(v));
main :: (fn() -> unit)({
  match(adder(i64(1), i64(2)), .Some(f) => println(&f()), .None => ()); // 3
  match(seven(), .Some(f) => println(&f()), .None => ()); // 7
  (five : Impl(Fn() -> i64)) = (() => i64(5));
  match(wrap(five), .Some(f) => println(&f()), .None => ()); // 5
});
export(main);
```

迭代器写作 `Box(Dyn(Iterator(Item :: T)))`，future 写作 `BoxFuture(T)`。参数遵循同一规则：
`q : Option(Impl(Tr))` 是 E0644，而 `generic(T : Type), q : Option(T), where(T <: Tr)` 接收同样的值。
参数可以是对它的引用 `v : &Impl(Tr)`，结果则不可以，`-> &Impl(Tr)` 是 E0644：把收到的引用交还的函数要写出类型的名字，
`fn(generic(T : Type), v : &T, where(T <: Tr)) -> &T`。局部变量 `(o : Option(Impl(Tr))) = v` 和值 `ArrayList(Impl(Tr)).new()`
也是如此（E0644）：请写出放进去的那个值的类型，`ArrayList(type_of(v)).new()`。

### Impl 与多个 Trait

```yo
Speak :: trait(
  speak : (fn(self : &Self) -> unit)
);

Run :: trait(
  run : (fn(self : &Self) -> unit)
);

// 实参的类型同时实现 `Speak` 和 `Run`。
perform :: (fn(actor : &Impl(Speak, Run)) -> unit)({
  actor.speak();
  actor.run();
});
```

<a id="index-trait"></a>

## Index trait

`value(index)` 读取数组、切片或集合的一个元素。你自己的类型实现 `Index` 后可以使用同样的语法，再实现 `IndexMut` 就可以写 `value(index) = v`。

### 概述

```yo
// 内置数组和自定义类型使用相同的语法：
(arr : [i32 ; 3]) = [i32(10), i32(20), i32(30)];
v := arr(usize(1)); // 20
(mut(list) : ArrayList(i32)) = ArrayList(i32).new();
list.push(i32(42));
first := list(usize(0)); // 42
```

### Index trait 的定义

`Index` trait 及其负责写入的另一半 `IndexMut` 在 prelude 中定义，所有 Yo 程序都可以使用：

```yo
Index :: (fn(comptime(Idx) : Type) -> comptime(Trait))(
  trait(
    Output : ?Sized,
    (has_index : (fn(self : &Self, idx : &Idx) -> bool)) ?= ((self, idx) -> true),
    index : (fn(self : &Self, idx : Idx, requires(self.has_index(&idx), "index out of bounds")) -> &Self.Output)
  )
);
IndexMut :: (fn(comptime(Idx) : Type) -> comptime(Trait))(
  trait(
    Output : Type,
    index_mut : (
      fn(self : &mut Self, idx : Idx, requires(self.has_index(&idx), "index out of bounds")) -> &mut Self.Output
    ),
    where(Self <: Index(Idx))
  )
);
```

- **`Idx`**：索引类型（例如 `usize`，或自定义的键类型），按值传入。
- **`Output`**：关联类型，指定元素类型。同一索引类型的 `Index` 与 `IndexMut` 的 `Output` 一致。
- **`has_index`**：`idx` 是否指向一个元素。`index` 与 `index_mut` 以 `requires` 声明它，所以错误的索引会在函数体运行之前停止程序，并报告 `requires failed: self.has_index(&(idx)): index out of bounds`。进行索引的函数可以把这一义务交给它的调用方：`requires(c.has_index(&i))`。没有写它的 impl 保留默认值 `true`，即不声明任何边界；此时错误的索引由 `index` 自己的函数体处理。它的函数体只能是接收者与索引的函数，不能有副作用（E0637）。
- **`index`**：读投影：以共享方式借用容器，产出元素的位置。
- **`index_mut`**：可变投影：以独占方式借用容器，产出可写入的元素位置。

```yo
// 读取：调用 index，然后读取该位置
v := collection(idx);
// 写入：使用调用语法赋值，调用 index_mut 并写入该位置
collection(idx) = val;
// 取地址：调用 index_mut，返回该位置的地址
p := unsafe(addr_of(collection(idx)));
```

### 读与写：`Index` 与 `IndexMut`

元素访问像 Rust 一样一分为二。

- **下标调用哪个方法。** 作为值读取的 `x(i)` 调用 `index`。每一次写都调用 `index_mut`：`x(i) = v`、元素的字段（`x(i).f = v`）、嵌套元素（`grid(i)(j) = v`）、元素上的 `self : &mut Self` 方法（`x(i).push(v)`）、`&mut` 实参（`f(&mut x(i))`）、`addr_of(x(i))`，以及对它的 `&mut` 局部借用。`x(i) = (x(i) + 1)` 这样的读-改-写先读后写。Yo 没有复合赋值运算符。
- **只读元素。** 只实现 `Index` 而不实现 `IndexMut` 的类型，其元素是只读的；通过 `x(i)` 写入会得到一个指出缺少 `IndexMut` 的编译错误。
- **可写的接收者。** `index_mut` 接收 `self : &mut Self`，所以通过 `x` 的只读借用（一个 `x : &T` 参数）写 `x(i)` 是 E0908。
- **`IndexMut` 需要 `Index`。** 实现 `IndexMut(Idx)` 的类型也要实现 `Index(Idx)`，两者的边界都是后者的 `has_index`。
- **同一个 `Output`。** 同一索引类型的 `Index` 与 `IndexMut` 必须给出相同的 `Output`；不一致时，通过 `x(i)` 写入是编译错误。
- **`Deref` 与 `DerefMut` 以同样的方式选择。** 所有者（`Array(T, N)`、持有 `[T]` 的用户类型）上的 `w.*` 是其 `deref` 投影给出的位置，经由它的每一次写入改为调用 `deref_mut`；只有 `Deref` 而没有 `DerefMut` 的类型，其 `.*` 是只读的（[解引用](#解引用)）。

#### 投影

`index` 和 `index_mut` 是**投影**：结果为借用的函数，即 `-> &T` 或 `-> &mut T`。投影产出一个位置，其结果表达式就是这个位置，并带上与结果类型一致的借用符号：

```yo ignore
Trio :: struct(a : i32, b : i32, c : i32);
impl(
  Trio,
  Index(usize)(
    Output : i32,
    index : (fn(self : &Self, idx : usize) -> &Self.Output)(
      cond(
        (idx == usize(0)) => &self.a,
        (idx == usize(1)) => &self.b,
        true => &self.c
      )
    )
  )
);
impl(
  Trio,
  IndexMut(usize)(
    Output : i32,
    index_mut : (fn(self : &mut Self, idx : usize) -> &mut Self.Output)(
      cond(
        (idx == usize(0)) => &mut self.a,
        (idx == usize(1)) => &mut self.b,
        true => &mut self.c
      )
    )
  )
);
mut(t) := Trio(a : i32(1), b : i32(2), c : i32(3));
t(usize(1)) = i32(20); // index_mut
assert(t(usize(1)) == i32(20), "index");
```

投影遵循以下规则：

- **位置从借用参数出发。** 位置以投影自己的某个 `&`/`&mut` 参数为根，经由字段和元素访问到达。局部变量、临时值、按值参数和模块级绑定都会被拒绝，因为它们的存储随调用结束。`-> &mut T` 投影的位置必须以 `&mut` 参数为根。
- **借用符号与结果一致。** `-> &T` 投影写 `&place`，`-> &mut T` 投影写 `&mut place`。引用绑定同样可以作为结果：参数 `x : &T` 的 `x` 就是该引用本身（结果是引用槽位，直接读取得到的就是引用，与 `&x.*` 等价），根与来源的检查相同。对另一个投影的调用同样可以作为结果：`r.get()` 或 `bump(h)` 就是该调用返回的引用，与 `&r.get()` 完全一样地继续借出，因此它的实参必须以本投影的借用参数为根。`&mut` 绑定可以作为 `&T` 返回；`&` 绑定不能作为 `&mut T` 返回。
- **裸指针位置。** 在 `unsafe(...)` 里，位置可以是裸指针解引用（`unsafe(&p.add(i).*)`），结果也可以直接是裸指针 `*T`。std 的缓冲区使用的就是这种形式。
- **ABI。** 投影的 `&T` 参数按指针传递（在其他地方 `&T` 参数按值传递），所以它返回的位置属于调用方。
- **直接调用投影。** 投影也是普通的函数或方法，按名字调用：`t.index(i)`、`Trio.index(&t, i)`、`first(&t)`。投影类型的函数值也以同样方式调用：`fn(s : &T) -> &U` 类型的参数或字段，或持有具名投影或函数体产出 `&place` 的闭包的 `Impl(Fn(s : &T) -> &U)` 或 `Dyn(Fn(s : &T) -> &U)`。调用的结果就是那个位置本身，绝不是副本：
  - 作为操作数时透过它读取（`t.index(i) + 1`）；
  - 作为接收者时借出它（`n.name(0).len()`、`n.name_mut(0).push_str("!")`），对它下标就是对该位置下标（`g.index_mut(0)(2) = v`）；
  - 作为 `&T` 或 `&mut T` 参数的实参时按原样借出（`f(t.index(i))`）；
  - `r := t.index(i)` 绑定一个局部借用，与结果一样是 `&` 或 `&mut`，存活到最后一次使用。`(v : T) = t.index(i)` 则把值复制出来；
  - `&mut` 投影的调用可以作为 `=` 的左边（`t.index_mut(i) = v`，或 `t.index_mut(i).* = v`）。
- **结果的根。** 该位置位于调用的借用实参之中，包括接收者（`&mut` 投影的位置位于它的 `&mut` 实参之中）。结果的绑定存活期间，`&` 结果冻结这些实参（不能写入或移动），`&mut` 结果除通过该绑定外不允许访问它们（E0911）。该绑定永远不会离开函数（E0912），借用实参是临时值的投影调用不能被绑定。
- **只读投影是只读的。** 写入 `&` 投影的位置、对它调用 `self : &mut Self` 方法，或把它借给 `&mut` 参数，都是 E0908。`&mut` 投影的调用需要可写的接收者，与任何 `&mut self` 方法一样。
- **投影可以产出另一个投影的结果**（`&g.index(i).a`、`&mut g.index_mut(i).b`），前提是那次调用的借用实参以它自己的借用参数为根。`-> &mut T` 投影只能产出 `&mut` 投影的位置。

### 实现 Index

#### 基本实现

```yo
MyArray :: struct(data0 : i32, data1 : i32, data2 : i32);

impl(
  MyArray,
  Index(usize)(
    Output : i32,
    // 边界：`index` 与 `index_mut` 在函数体运行之前检查它。
    has_index : (fn(self : &Self, idx : &usize) -> bool)(idx.* < usize(3)),
    index : (fn(self : &Self, idx : usize) -> &Self.Output)(
      cond(
        (idx == usize(0)) => &self.data0,
        (idx == usize(1)) => &self.data1,
        true => &self.data2
      )
    )
  )
);
// 没有这个 impl 时，`arr(i)` 可以读取，但 `arr(i) = v` 是编译错误。
impl(
  MyArray,
  IndexMut(usize)(
    Output : i32,
    index_mut : (fn(self : &mut Self, idx : usize) -> &mut Self.Output)(
      cond(
        (idx == usize(0)) => &mut self.data0,
        (idx == usize(1)) => &mut self.data1,
        true => &mut self.data2
      )
    )
  )
);

// 使用：
(arr : MyArray) = MyArray(i32(10), i32(20), i32(30));
assert(arr(usize(0)) == i32(10), "should be 10");
assert(arr(usize(1)) == i32(20), "should be 20");
```

#### 泛型实现

对于泛型类型如 `ArrayList(T)`，在 impl 中使用 `generic`。std 的缓冲区产出指向缓冲区的裸指针，其 `IndexMut` impl 以 `self : &mut Self` 和 `-> &mut Self.Output` 重复同样的子句和函数体。边界写在 `has_index` 中，子句就是 trait 的子句，并带有自己的文本：

```yo
impl(
  generic(T : Type),
  ArrayList(T),
  Index(usize)(
    Output : T,
    has_index : (fn(self : &Self, idx : &usize) -> bool)(idx.* < self._length),
    index : (fn(self : &Self, idx : usize, requires(self.has_index(&idx), "ArrayList: index out of bounds")) -> &Self.Output)(
      match(
        self._ptr,
        .Some(_ptr) => unsafe(_ptr.add(idx)),
        .None => panic("ArrayList: index on empty list")
      )
    )
  )
);
```

### 元素的地址

`unsafe(addr_of(list(i)))` 是元素在列表自身存储中的地址，绝不是某个副本的地址。它是裸指针：在列表增长、缩小或结束之前有效。要修改元素，请通过下标写入：

```yo
(mut(list) : ArrayList(i32)) = ArrayList(i32).new();
list.push(i32(100));

// 通过调用语法赋值修改
list(usize(0)) = i32(999);
assert(list(usize(0)) == i32(999), "should be 999");
```

### 区间切片

数组可以用 `..`（不包含结尾）或 `..=`（包含结尾）的区间作为索引。区间是一个类型为 `[T]` 的位置，所以 `&arr(a .. b)` 是数组自身元素上的 `&[T]`，从数组借用。超出长度的终点截断到长度：

```yo
(arr : [i32 ; 5]) = [i32(10), i32(20), i32(30), i32(40), i32(50)];

// 不包含结尾的区间：索引 1、2、3 处的元素
s := &arr(usize(1) .. usize(4));
assert(s.len() == usize(3), "length is 3");
assert(s(usize(0)) == i32(20), "first element is 20");

// 包含结尾的区间：索引 1、2、3 处的元素
s2 := &arr(usize(1) ..= usize(3));
assert(s2.len() == usize(3), "length is 3");
assert(s2(usize(0)) == i32(20), "first element is 20");

// 对视图取区间，得到同一批元素上的视图；`to_owned` 把它们复制出来
sub := &s(usize(0) .. usize(2));
assert(sub.len() == usize(2), "two elements");
(owned : ArrayList(i32)) = sub.to_owned();
assert(owned(usize(1)) == i32(30), "a copy");
```

`..` 和 `..=` 构造 `Range(T)` 和 `RangeInclusive(T)`，它们是 prelude 中的两个结构体；数组接收 `usize` 上的区间：

```yo
Range :: (fn(comptime(T) : Type) -> comptime(Type))(
  struct(start : T, end : T)
);

RangeInclusive :: (fn(comptime(T) : Type) -> comptime(Type))(
  struct(start : T, end : T)
);
```

`unsize(&arr)` 是整个数组的视图，对它取区间的方式也一样：

```yo
(arr : [i32 ; 5]) = [i32(10), i32(20), i32(30), i32(40), i32(50)];
whole := unsize(&arr); // &[i32]
middle := &whole(usize(1) .. usize(4)); // &[i32]：`arr` 的元素 1、2、3
assert(middle.len() == usize(3), "three elements, no copy");
```

### 内置索引与 trait 索引

数组（`[T; N]`）的元素由编译器直接读写，带边界检查，没有调用。其余的都使用 `Index` trait：数组的区间、`[T]`，以及 `ArrayList` 这样的集合。因此 `value(arg)` 依次表示：

1. 数组的元素：`value` 是数组，且 `arg` 不是区间；
2. 对 `value` 类型的 `Index(type_of(arg))` impl 的调用；
3. 普通调用：`value` 是函数或闭包。

### 与运算符一起使用

元素是普通的操作数：

```yo
(arr : [i32 ; 3]) = [i32(10), i32(20), i32(30)];

// 比较
assert(arr(usize(0)) == i32(10), "works with ==");
assert(arr(usize(0)) < arr(usize(1)), "works with <");

// 算术运算
sum := (arr(usize(0)) + arr(usize(1)));
assert(sum == i32(30), "works with +");
```

### 标准库实现

以下标准库类型实现了 `Index` trait：

#### ArrayList(T) — `Index(usize)`

```yo
(mut(list) : ArrayList(i32)) = ArrayList(i32).new();
list.push(i32(42));
v := list(usize(0)); // 42
list(usize(0)) = i32(99); // 原地修改
```

#### HashMap(K, V) — `Index(K)`

```yo
(mut(map) : HashMap(i32, i32)) = HashMap(i32, i32).new();
map.insert(i32(1), i32(100));
v := map(i32(1)); // 100
map(i32(1)) = i32(999); // 原地修改
// map(i32(99))                 // panic：键不存在
```

要求 `K <: (Eq(K), Hash)`。

#### BTreeMap(K, V) — `Index(K)`

```yo
(mut(map) : BTreeMap(i32, i32)) = BTreeMap(i32, i32).new();
map.insert(i32(5), i32(500));
v := map(i32(5)); // 500
map(i32(5)) = i32(77); // 原地修改
// map(i32(99))                 // panic：键不存在
```

要求 `K <: Ord(K)`。

#### Deque(T) — `Index(usize)`

```yo
(mut(d) : Deque(i32)) = Deque(i32).new();
d.push_back(i32(10));
d.push_back(i32(20));
v := d(usize(0)); // 10
d(usize(0)) = i32(555); // 原地修改
```

O(1) 随机访问，正确处理环形缓冲区回绕。

#### String — 只读的 `Index(usize)`

`String` 实现 `Output : u8` 的 `Index(usize)`，且不实现 `IndexMut`：`s(i)` 读取偏移 `i` 处的字节，并要求 `i < s.len()`，与 `byte_at(i)` 相同。

```yo
(s : String) = `Hello`;
b := s(usize(0)); // u8(72) — 该字节（'H'）；越界时 panic
c := s.get_byte(usize(9)); // .None — 带检查的形式
```

`s(i) = b` 是编译错误，并指出缺少 `IndexMut`：写入单个字节可能留下非法的 UTF-8。Rust 的 `String` 同样没有可写的字节索引。如需字符级访问，请使用 `chars()` 迭代器。区间 `&s(a..b)` 是借用该字符串的 `&str`；它和其余所有字符串索引（`substring`、`find` 等）都是字节偏移 —— 完整契约见 [STRINGS.md](./STRINGS.md)。

### 错误处理

`[T]`、`ArrayList`、`Deque`、`String` 和 `JsonValue`（按位置）在 `has_index` 中声明边界，因此越界索引是一个失败的 `requires`，程序以退出码 134 停止。按键索引的映射保留默认值，键不存在时 panic。如需返回 `Option(&T)` 的安全访问，请使用 `ArrayList` 的 `get` 方法：

```yo
(mut(list) : ArrayList(i32)) = ArrayList(i32).new();
list.push(i32(42));

// 越界会 panic：
// v := list(usize(99));  // ← panic！
// 安全访问：
match(
  list.get(usize(99)),
  .Some(v) => println(`got: ${v}`),
  .None => println(`not found`)
);
```

## 解引用

prelude 中的 `Deref` trait 给出 `w.*` 所代表的位置，`DerefMut` 是它负责写入的另一半：

```yo ignore
Deref :: trait(Target : ?Sized, deref : (fn(self : &Self) -> &Self.Target));
DerefMut :: trait(Target : ?Sized, deref_mut : (fn(self : &mut Self) -> &mut Self.Target));
```

二者的选择方式与 `Index` 和 `IndexMut` 相同：读取 `w.*` 调用 `deref`；写入、
`&mut` 借出、`self : &mut Self` 接收者以及 `addr_of` 调用 `deref_mut`。只有
`Deref` 而没有 `DerefMut` 的类型，其 `.*` 是只读的；两个实现共用同一个 `Target`。

`x.*` 是唯一的解引用：引用的被引用值、裸指针的被指向值、句柄的载荷、所有者的
`deref` 视图。`Deref` 和 `DerefMut` 只定义 `.*`，不定义别的。仍然隐式进行的
步骤只有以下三条规则：

- **引用透明性。** `.` 访问接收者自身类型所命名的成员。`&T` 与 `&mut T` 对它是
  透明的——它们没有自己的成员，任何 impl 也无法为它们提供——因此字段读取、
  方法调用和下标调用都无需 `.*` 即可穿过任意多层引用，且适用于每一种接收者
  形式：绑定、字段、调用结果、临时值。所有用户定义的间接层——`Deref`/
  `DerefMut` 类型、裸指针、所有者——都要求写出 `.*`（下文的 E0623）。对具名
  绑定，把引用所指的值整个读取、借出或写入仍要写 `.*`（E0926），且没有任何转换会把
  `&&T` 变成 `&T`。
- **接收者自动借用。** 方法接收者遵循其槽位声明的模式：`x.m(...)` 按 impl
  声明的方式把 `x` 传给 `self`——按值接收者消耗（`Copy` 则复制），`&Self` 槽位
  在调用期间以只读方式借出 `x`，`&mut Self` 槽位独占地借出它直到调用返回。
  本身是引用值的接收者无需借用：引用就是槽位的值。写作 `(&x).m(...)` /
  `(&mut x).m(...)` 与之是同一个调用。声明的模式就是契约；
  `yo context <type> <method>` 会打印它。
- **按书写的上下文选择读或写的版本。** 处于读取位置的 `x.*` 和 `x(i)` 分派 `deref` /
  `index`；只有当书写的语法让一次写入或一次独占借出经过该位置时——赋值目标、
  `&mut` 实参或接收者、`addr_of`——才会选择可变版本，别无其他。两个版本共用
  一个 `Target` / `Output`，只有读取版本的类型是只读的（E0908）。

`Box`、`Rc` 和 `Arc` 是**句柄**：`w.*` 是其指针所指的载荷，由编译器直接读取，
它们的 `deref` 是 `&self.*.*`。`Rc` 和 `Arc` 没有 `DerefMut`，因为通过句柄
访问的载荷是只读的。载荷的成员每穿过一层写一个星号：

```yo
Point :: struct(x : i32, y : i32);
impl(Point, norm1 : (fn(self : &Self) -> i32)(self.x + self.y));
p := Rc.new(Point(x : 3, y : 4));
assert(p.*.x == 3);
assert(p.*.norm1() == 7);
pp := Rc.new(Rc.new(Point(x : 1, y : 2)));
assert(pp.*.*.y == 2); // 每个句柄一个星号
mut(b) := Box.new(Point(x : 3, y : 4));
b.*.x = 5; // 是一个位置：只有 Box 有 DerefMut
assert(b.*.norm1() == 9);
```

- **只用 `.` 读取载荷的成员是错误 E0623。** 其帮助信息写出完整的链
  （`pp.*.*.y`、`x.*.*.value`），`yo fix` 会插入这些星号：

  ```yo expect=E0623
  Point :: struct(x : i32, y : i32);
  impl(Point, norm1 : (fn(self : &Self) -> i32)(self.x + self.y));
  main :: (fn() -> unit)({
    p := Rc.new(Point(x : 3, y : 4));
    n := p.norm1();
  });
  export(main);
  ```

  ```text
  error[E0623]: `p` has type `Rc(Point)`, which has no member "norm1"; its payload `Point` has one. `.` does not read through a handle.
  help: write `p.*.norm1(...)`: `p.*` names the payload (`yo fix` applies this)
  ```

  当链上没有任何类型拥有这个名字时，错误信息会说明这一点：
  ``No field "z" on Rc(Point). `p` is a Rc(Point); its payload Point has no
  field "z" either.``（E0406；方法则为 E0610）。
- **`w.clone()` 是句柄自身的 `clone`**，在泛型函数体内外都一样：对 `Rc` 和
  `Arc` 得到第二个句柄，对 `Box` 得到一个新单元。`Rc.clone(&w)` 是同一个调用，
  `w.*.clone()` 调用载荷的 `clone`。
- **句柄本身就是一个值。** `.` 从不穿透句柄读取（E0623）；对于 `Box(T)`、`Rc(T)`
  和 `Arc(T)`，std 在 `T : ?Sized` 之上实现了含义取决于载荷值的那些 trait：
  `Display`、`Debug`、`Eq`、`Ord`、`Hash`。每一个都是以 `T` 为约束、显式声明的
  impl。载荷的其他成员一律通过 `.*` 访问。因此 `${err}` 和 `println(&err)` 打印
  `err : Box(Dyn(Error))` 的内容；两个 `Arc` 句柄在载荷相等时相等；句柄
  的排序、作为 map 的键以及 `cmp` 都取决于它的载荷；为句柄再写一个这些 trait 的
  impl 是 E0612：

  ```yo
  { assert } :: import("std/assert");
  { Display, Formatter, println } :: import("std/fmt");
  { Error } :: import("std/error");
  Point :: struct(x : i32, y : i32);
  impl(Point, Display(fmt : (fn(self : &Self, f : &mut Formatter) -> unit)(f.write(&`(${self.x}, ${self.y})`))));
  MathError :: enum(DivisionByZero);
  impl(MathError, Display(fmt : ((self, f) -> f.write(&`Division by zero`))), Error());
  main :: (fn() -> unit)({
    p := Rc.new(Point(x : 3, y : 4));
    println(`p = ${p}`); // p = (3, 4)：打印 Rc 就是打印它的载荷
    a := Arc.new(i32(2));
    assert((a == Arc.new(i32(2))) && (a < Arc.new(i32(3))), "by payload");
    (err : Box(Dyn(Error))) = dyn(Box.new(MathError.DivisionByZero));
    println(`Error: ${err}`); // Error: Division by zero
  });
  export(main);
  ```
- **被调用处。** `h.*.items(i)` 对载荷的 `items` 进行索引，`h.*.f(x)` 调用
  载荷中保存函数的字段。
- **指向句柄的引用要写两个星号。** `x : &Box(Node)`，例如 `for(&xs, x => …)`
  的元素或 `match(&self.next, .Some(b) => …)` 的绑定，以 `x.*.*.value` 访问
  载荷：第一个星号属于引用，第二个属于句柄。惯用写法是 `Box(n)` 模式
  （`.Some(Box(n)) => n.total()`）和 `x.as_ref().value`。
- **裸指针。** 在 `unsafe(...)` 里，`q.*.x` 读取 `q : *P` 所指值的字段；`q.add(1)`
  是指针自身的方法。
- **位置。** 在 `Box` 上，载荷的成员是一个位置：`b.*.x = v` 以及
  `&mut self` 调用（如 `b.*.items.push(v)`）都写入载荷。通过 `Rc` 的同样写法
  是 E0919（见下文）：`Rc` 没有 `DerefMut`，其载荷通过句柄只读。在
  `unsafe(...)` 之外，通过 `Arc` 写入同样是 E0919
  （`a.*.n = v`，或 `self : &mut Self` 的 `a.*.bump()`）：请通过 `Mutex` 或原子
  类型修改 `Arc` 的载荷。
- **在 prelude 之外，`Deref` 需要非定长的 `Target`。** prelude 之外的 `Deref`
  或 `DerefMut` 实现，只有当 `Target` 是 `[T]`、`str`、`Dyn(...)` 或尾部非定长的
  结构体时才被接受。定长的 `Target` 和开放的类型变量是错误 E0622：包装定长
  载荷的类型应通过自己的字段和方法暴露它。
- **把整个载荷当作引用：`as_ref`。** `Rc`、`Box` 和 `Arc` 都有
  `as_ref : (fn(self : &Self) -> &T)`（沿用 Rust 的名字）：在需要 `&T` 的地方
  （例如传给 `&T` 参数，`takes_point(p.as_ref())`），`h.as_ref()` 把载荷借出；
  `Rc.as_ref(&h)` 是通过类型写出的同一个调用。结果可以直接传给调用，或先绑定
  再使用（`q := p.as_ref(); q.clone()` 调用的是载荷的 `clone`）。

**所有者。** 其他所有 `Deref` 类型都是非定长内容的所有者，它们的 `.*` 是其
`deref` 投影给出的位置。prelude 中的 `Array(T, N)` 和 std 中的
`ArrayList(T)` 都是所有者（`Target : [T]`，并实现 `DerefMut`），因此
`&list.*` 把列表的元素借出为 `&[T]`。持有 `[T]` 的用户类型也是：

```yo
{ assert } :: import("std/assert");
Ring :: struct(items : Array(i32, 3));
impl(Ring, len : (fn(self : &Self) -> usize)(usize(30)));
impl(Ring, Deref(Target : [i32], deref : (fn(self : &Self) -> &Self.Target)(&self.items.*)));
impl(Ring, DerefMut(Target : [i32], deref_mut : (fn(self : &mut Self) -> &mut Self.Target)(&mut self.items.*)));
count :: (fn(xs : &[i32]) -> usize)(xs.len());
main :: (fn() -> unit)({
  mut(r) := Ring(items : Array(i32, 3)(1, 2, 3));
  v := &r.*; // r.deref()：以 r 为根的视图
  assert(count(v) == usize(3));
  assert(r.len() == usize(30)); // Ring 的 len
  assert(r.*.len() == usize(3)); // 视图的 len
  assert(!r.*.is_empty()); // 只有视图拥有的成员
  w := &mut r.*; // r.deref_mut()：w 存活期间独占
  assert(count(w) == usize(3));
});
export(main);
```

- `&w.*` 即 `w.deref()`，`&mut w.*` 即 `w.deref_mut()`，其他位置的 `w.*` 是该
  调用的位置。视图借用所有者，因此视图存活期间，所有者不能被写入、移动或以
  `&mut` 借出（E0911）。
- 上例中 `r.len()` 是 `Ring` 的，`r.*.len()` 是视图的。`r.is_empty()` 是
  E0623：只有视图有 `is_empty`，而 `r.*` 表示视图。
- **其他地方都不解引用。** `&Ring` 不能填入 `&[i32]` 参数：`count(&r)` 是
  E0601，其帮助信息给出 `count(&r.*)`。运算符的操作数也从不解引用（`h.* + 1`）。
  索引和迭代同样不解引用：`h : Rc(ArrayList(T))` 上的 `h(i)` 是 E0606，其帮助
  信息给出 `h.*(i)`；`for(&h, …)` 是 E0623，其帮助信息给出 `for(&h.*, …)`。
