# 内存安全

Yo 的**设计是默认内存安全**：作为普通用户编写的代码不应能够解引用悬空指针、越界访问数组、双重释放或以其他方式触发未定义行为。编译器在这方面仍有漏洞，它们是已知的，并作为编译器的 bug 处理（[见下文](#这个模型不保证什么)）。这个设计分两部分。引用在编译期检查，与 Rust 相同，但大多数代码省略了它们的来源，因此你很少需要写出来（[OWNERSHIP_AND_BORROWING.md](./OWNERSHIP_AND_BORROWING.md)）。其余部分是结构性的：导致 C 语言出现内存不安全的操作（经原始指针读取、取地址、指针算术、FFI、内联汇编）写在 `unsafe(...)` 之外就是编译错误。在静态分析到达极限的地方，受检单元（`RefCell(T)`、`Mutex(T)`）会把冲突访问转为确定性 panic 或等待，而非静默内存破坏。

标准库内部使用原始指针来构建你调用的安全抽象。其中每一个这样的操作都写在 `unsafe(...)` 里，这些被标记的代码作为可信基础进行审计。你的代码保持干净。

本页从用户视角描述安全模型：你可以写什么、不可以写什么、标准库如何在不暴露原始指针的情况下提供原地修改、以及在确实需要的情况下（绑定 C 库、编写你自己的分配器）如何书写 `unsafe(...)`。

## 契约

```
`unsafe(...)` 之外的代码无法表达未定义行为。
```

这是设计目标。目前没有对它的证明；编译器尚未做到的情形是已知的，并有清单（[见下文](#这个模型不保证什么)）。它通过拒绝每一个写在 `unsafe(...)` 之外的原始操作来强制，而不是通过证明这些操作无害。这个模型与 Swift、Go、Java 一致：面向用户的安全表面，加上一个可信基础（主要是标准库），它只在被标记的位置使用原始内存。

## 安全代码能做什么

任何你期望一个现代通用语言提供的能力：

- **值类型。** `i32`、`bool`、struct、enum、tuple、`Array(T, N)`。字符串字面量是 `&(str, static)`，指向**静态**字符串字节的视图（背后存储永生）。
- **堆管理的集合。** `ArrayList(T)`、`HashMap(K, V)`、`HashSet(T)`、`Deque(T)`、`String`。`ArrayList(T)` 与 `String` 是唯一所有的值：复制就是移动，或显式的 `.clone()`。
- **共享所有权。** `Rc(T)`（非原子引用计数，单线程）与 `Arc(T)`（原子引用计数，跨线程共享）。共享的载荷通过句柄只读；共享的可变状态要经过 `RefCell`、`Mutex` 或原子类型这类“门”。
- **和类型 / Option / Result 类型。** `Option(T)`、`Result(T, E)`，以及你自定义的 `enum`。
- **闭包和高阶函数** —— 在安全类型上。
- **泛型、trait、GADT。** Yo 的全部类型系统特性。
- **显式能力与处理器、async/await、comptime。** 完全可用。
- **原地修改。** 通过 `name : &mut T` 参数 —— 下面会讲。

这是默认的用户体验。不需要 `addr_of(...)` 调用、不需要 `*(T)` 类型、不需要 `unsafe(...)` 包装：

```yo
{ ArrayList } :: import("std/collections/array-list");
{ println } :: import("std/fmt");

main :: (fn() -> unit)({
  mut(list) := ArrayList(i32).new();
  list.push(i32(1));
  list.push(i32(2));
  list.push(i32(3));

  mut(total) := i32(0);
  for(list, item => {
    total = (total + item);
  });
  println(`total = ${total}`);
});
```

`for` 按值迭代（`(item) => …` 底层调用 `.into_iter()`，它会消耗集合；就地读取用 `for(&coll, item => …)`）。要修改元素，可以用 `for(&mut coll, item => …)` 逐个借用，对 `item` 赋值即原地写入元素；也可以用索引赋值写回（`coll(i) = v`）。

## 安全代码不能做什么

原始指针（`*(T)`）和其他值一样是一个值：任何文件都可以写出这个类型，持有、存储、返回、比较原始指针，或把它转换成另一种指针类型。需要 `unsafe(...)` 的是**使用**指针，以及编译器无法检查的其他操作。下列每一项写在 `unsafe(...)` 之外都是错误 **E1001**：

| 原始操作 | 示例 | 安全替代方案 |
| --- | --- | --- |
| 经指针读取或写入 | `p.*`、`p.* = v`、`consume(p.* = v)` | 索引、`for(&coll, x => …)`、`name : &mut T` 参数 |
| 取地址 | `addr_of(x)` | `&x` 或 `&mut x` 引用 |
| 指针算术 | `p.add(n)`、`p.sub(n)`、`p.offset_from(q)` | 在 `ArrayList(T)` / `Array(T, N)` 上使用索引 |
| 传递原始指针的调用：被调用者声明的签名接收一个暴露 `*(T)` 的类型 | `read_at(p, n)`、`drop_in_place(p)` | 以集合和引用为参数的 API |
| C 调用 | 由 `extern "c"` 或 `c_include` 声明的 `abs(int(-2))` | 标准库包装（`std/sys`、`std/fs`） |
| 把 C 函数变成函数值 | `f := C.toupper`、`apply(C.toupper, n)` | 一个检查参数后再进行调用的 Yo 函数 |
| 内联汇编 | `asm("nop")` | 无 |
| 读取 union 成员 | `u.x`、`{ x } := u` | 使用 `enum` 加 `match`：union 不记录最后写入的是哪个成员，把其他成员的字节当作 `bool`、枚举或引用读取是未定义行为。构造 union 和写入成员仍然合法 |
| 手工声明 `Send` 或 `Sync` | `unsafe(impl(T, Send()))` | 编译器根据类型的结构推导两者 |
| `CloneInto` 的实现：它得到未初始化的内存，而 `Box.clone` 随后把它当作值使用 | `unsafe(impl(T, CloneInto(...)))` | `Clone` 的实现，它会带来 `CloneInto` |

原则：**`unsafe(...)` 之外的代码可以持有指针，但不能透过它去看。** 因此从指针的产生到一次读取，每条路径都要经过一个被标记的位置，而它所在的函数能够为这个指针担保。

**一个类型是否暴露 `*(T)`，取决于调用者能写出什么，而不是它的内存布局。** 指针暴露它自己；载荷是指针的 `Option`、元组、数组或枚举也暴露，字段名不以 `_` 开头且字段类型如此的 struct 也暴露。指针字段全部私有的 struct 什么也不暴露，因为只有它自己的模块能把指针放进去：`ArrayList(T)`、`JoinHandle(T)`、prelude 的 `Io` 和 `Allocator`，以及你自己的句柄类型，都可以不加包装地出现在任何签名中。以类型参数为类型的参数什么也不暴露，无论它被实例化成什么。

**编译器不跟踪原始指针，无论它是否私有。** 写下 `unsafe(...)` 的模块承诺：不含 `unsafe(...)` 的代码无论以什么顺序调用它的公开 API，都不会让它透过一个目标已经消失的指针去读、写或释放。因此，指向不属于自己的存储的值要做到以下三点之一：

- 持有对所有者的引用：`_owner : &(Owner, p)`，其中 `p` 是该类型的 origin 参数（或写 `_owner : &Owner`），由借用检查器判断它去的每一个位置。
- 每次使用时检查代号（generation）。
- 由接收原始指针的函数构造，这样由调用者的 `unsafe(...)` 作出承诺。

**写一个带私有原始指针而没有 origin 的类型，就把它放在了借用检查之外。** 没有任何东西会警告它的使用者。要让类型留在检查之内，给它一个 origin 参数和一个对所有者的引用：

```yo
Num :: struct(_v : Box(i32));

// 在检查之外。`View` 有一个私有原始指针而没有 origin，所以把 `View` 存储或返回到
// 比它的 `Num` 活得更久的位置可以编译，并会读取已释放的内存。
View :: struct(_p : *i32);
impl(View, get : (fn(self : &Self) -> i32)(unsafe(self._p.*)));

// 在检查之内。`p` 是它读取的 `Num` 的 origin，所以把 `NumRef` 存到比该 `Num`
// 活得更久的位置是 E0911 或 E0923，返回它是 E0912。
NumRef :: (fn(comptime(p) : Origin) -> comptime(Type))(struct(_num : &(Num, p)));
impl(generic(p : Origin), NumRef(p), get : (fn(self : &Self) -> i32)(self._num._v.*));

impl(
  Num,
  view : (fn(self : &Self) -> View)(unsafe(View(_p : addr_of(self._v.*)))),
  lend : (fn(self : &Self) -> NumRef(self))(NumRef(self)(_num : self))
);
```

## `unwrap` 和 `expect` 写明了它们的前提

`Option` 或 `Result` 上的 `.unwrap()` 和 `.expect(...)` 带有前置条件 `requires(self.is_some())`（或 `is_ok()`），`.unwrap_err()` 和 `.expect_err(...)` 带有 `requires(self.is_err())`。接收者不满足前置条件的调用会在调用者所在的行 panic，在每种构建中都是如此。报告给出失败的前置条件，`expect` 和 `expect_err` 会在它后面打印自己的消息：`requires failed: self.is_some(): no scores (at app.yo:7:22)`。接收者的类型已经说明"这可能失败"，所以在你无法说明失败不会发生的地方，请处理失败情形：

```yo
// `scores` 为空时 panic：
best := scores.max().unwrap();

// 处理它 —— match：
best := match(scores.max(), .Some(s) => s, .None => i32(0));
// ……或默认值 / 计算出的回退：
best := scores.max().unwrap_or(i32(0));
best := scores.max().unwrap_or_else(() => recompute());
// ……或把 Option/Result 传播给你的调用方。
```

## 原地修改：`name : &mut T`

C / Rust 用指针或 `&mut T` 解决的模式，在安全 Yo 中由 `&mut T` 参数解决：

```yo
{ assert } :: import("std/assert");

swap :: (fn(a : &mut i32, b : &mut i32) -> unit)({
  tmp := a.*;
  a.* = b.*;
  b.* = tmp;
});

main :: (fn() -> unit)({
  mut(x) := i32(1);
  mut(y) := i32(2);
  swap(&mut x, &mut y); // 调用处借出每个位置；没有裸指针
  assert(x == i32(2), "swapped");
});
```

引用（`&T`、`&mut T`）是一个值，其类型带有它的**来源（origin）**，即它可能指向的位置集合。它可以是参数、局部绑定、函数结果、struct 字段、元组或 `Option` 的分量，以及闭包捕获；编译器像 Rust 的借用检查器一样检查它的每次使用：引用存活期间，`&` 借用下它的位置不能被写入或移动，`&mut` 借用下除通过该引用外完全不能访问（E0911）；引用永远不会比它指向的位置活得更久（E0912、E0923）。集合元素、堆单元的载荷、模块级绑定和发送到另一个线程的值都不接受引用。[OWNERSHIP_AND_BORROWING.md](./OWNERSHIP_AND_BORROWING.md) 用示例讲解移动、拷贝、引用与来源；现有检查器的已知缺口见[这个模型不保证什么](#这个模型不保证什么)。

使用场景：

- 标准库中带变异的 trait 方法（`Hasher.write`、`Iterator.next`）接收 `self : &mut Self`；只读的方法（`Clone.clone`、`Display.fmt`、`Hash.hash`、`Debug.debug_fmt`、`ToJson.to_json`、`Error.source`）与 Rust 一样接收 `self : &Self`。你写 `hasher.write_u64(v)`、`it.next()` —— 接收者直接写；传给 `&mut T` 参数的实参用 `&mut` 借出，例如 `value.hash(&mut hasher)`。
- 你自己的变异辅助函数（`swap`、`increment`、`clear` 等）使用 `name : &mut T`。
- 在一个作用域内出借值的回调 API：`Mutex.with_lock(body : Impl(Fn(v : &mut T) -> R))`。

## 标准库集合保持安全

`ArrayList(T)`、`HashMap(K, V)`、`String` 等在它们的内部表示中都携带了原始指针。它们能安全使用是因为实现把指针藏起来了：

1. **没有公共方法的签名中包含 `*(T)`。** 方法的入参和返回值都是安全类型。
2. **所有索引都经过边界检查。** `str` 上的 `s.as_bytes()(i)` 和 `list(usize(0))` 在索引越界时终止程序，`list.get(i)` 则返回值为 `.None` 的 `Option(&T)`。背后的指针算术位于 `unsafe(...)` 块中，并伴随已验证的边界不变式。
3. **没有原始构造。** 你无法用任意指针构造 `ArrayList(T)`；构造器是安全的。

语言层面还从构造上关闭了**悬空视图漏洞** —— 即其他使用原始指针抽象的语言需要手动管理的那种：

- **字符串视图是引用。** 字面量是 `&(str, static)`，指向**静态**字节、背后没有任何堆缓冲区；字符串视图 `s` 的区间 `&s(a..b)` 是带有 `s` 的来源的 `&str`，因此不能比 `s` 所借用的东西活得更久（字面量的区间仍是静态的）。
- **集合的区间是对它的借用。** `&list(usize(1)..usize(3))` 是列表自身元素上的 `&[T]`，来源是 `list`：它存活期间 `push` 是 E0911，它也不能比列表活得更久。`String` 的区间同样是 `str` 位置。`.to_owned()` 产生独立的拷贝。
- **元素访问借出引用，从不交出裸指针。** `xs.get(i)` 返回 `Option(&T)`，其来源是 `xs`：引用存活期间列表被冻结，任何 `push` 都无法在它之下重新分配。`xs.get(i).copied()` 拷出 `Copy` 元素，`xs.get(i).cloned()` 克隆其余元素（`Rc` 的克隆是指向同一单元的第二个句柄，在容器增长/realloc 之后依然有效），`xs(i) = v` 或 `xs.get_mut(i)` 就地写入。安全表达式无法产生指向容器缓冲区内部的裸指针，而指向其内部的引用会冻结容器，因此增长失效根本无法表达。

这些规则的讲解见 [OWNERSHIP_AND_BORROWING.md](./OWNERSHIP_AND_BORROWING.md#元素访问与迭代)；编写安全代码不需要了解它们 —— 危险的形态会被编译器直接拒绝。

## 显式分配器

显式分配器决定一块内存**放在哪里**，所有权仍然决定它**何时释放**。由显式分配器放置的对象和其他对象一样，所有者丢弃它时立即释放（`Rc` 或 `Arc` 单元则在最后一个句柄消失时），释放会被路由回分配它的那个分配器：每个块在 16 字节前缀中记录自己的所有者，所以不可能被释放到错误的分配器。

```yo
{ ArrayList } :: import("std/collections/array-list");

Point :: struct(x : i32, y : i32);

a := Allocator.global(); // 或任何其他 `Allocator` 值，比如你自己的分配器
p := Rc.new(Point(x : i32(3), y : i32(4)), alloc : .Some(a)); // 放在 `a` 里
xs := ArrayList(i32).new(alloc : .Some(a)); // 缓冲区在 `a` 里
ys := ArrayList(i32).new(); // 没有参数：全局分配器
```

- **默认全局，放置靠参数。** 不带分配器参数的创建使用全局分配器，所以一个调用做什么从不取决于它的调用者。`Box.new`、`Rc.new` 和 `Arc.new` 接受 `alloc : .Some(a)`，容器的 `new` / `with_capacity` 也一样；`clone_in(a)` 放置一个副本。缓冲区之后的每次增长都留在创建它的分配器里。插值字符串、闭包环境以及运行时自己的簿记都使用全局分配器；任务的状态机也是，除非 `io.spawn(f, alloc : .Some(a))` 放置它。
- **传递放置是安全代码。** `Allocator`、`Option(Allocator)` 以及持有它的结构体都是不透明句柄：任何代码都可以声明 `(alloc : Option(Allocator)) ?= .None` 并把它传下去。释放一个块（`a.free(p, align)`）会传递原始指针，因此写在 `unsafe(...)` 里。
- **跨线程共享通过 `Allocator` 值。** `Allocator` 是两个字、实现 `Send`，所以只要它自己的回调是线程安全的，一个分配器就可以服务多个线程。
- **分配器必须比它的块和它的 `Allocator` 值活得更久。** 用户编写的分配器的状态一直有效，直到它分配出去的每个块都被释放。`Allocator.from(&STATE)` 只接受模块级状态，因此编译器会检查这一点；对 `Allocator.from_raw(p)`，编译器不检查这项承诺（块仍存活时会 panic 的 `Drop` 是兜底）。这个状态还必须比由它构造的每个 `Allocator` 值活得更久，并且在其中任何一个仍被使用时不移动。`Allocator` 和其他值一样可以存储、放进列表和返回，因此编译器也不检查这一点：在自身存储之上给出 `Allocator` 的类型，用一个接受原始指针的函数来给出它（`allocator : (fn(state : *Self) -> Allocator)(unsafe(Allocator.from_raw(state)))`），由调用者的 `unsafe(...)` 作出承诺。`Io` 遵循同样的规则：在手写的执行器之上构造 `Io` 的唯一方式是 `Io.from_raw(ctx, vtable)`。

std 的 `FixedBufferAllocator`（`std/heap/fixed-buffer`）把块放在你借给它的缓冲区里；在仍有块存活时被 drop 或 reset，或者某个 `Allocator` 值比它活得更久时，它会 panic。`StackFallbackAllocator`（`std/heap/stack-fallback`）在一个缓冲区加一个后备分配器之上做同样的事，并统计它放置的每一个块，无论由两者中的哪一个提供。`FailingAllocator` 和 `LoggingAllocator`（`std/heap/failing`、`std/heap/logging`）包在另一个分配器外层，有同样的两种 panic。`CAllocator` 和 `PageAllocator`（`std/heap/system`、`std/heap/page`）没有状态，所以没有什么能比它们活得更久；在 wasm 目标上导入 `std/heap/page` 是编译错误。`std/heap/pool` 的 `MemoryPool(T)` 以裸指针形式为同一类型分发等大的槽位，因此对元素的使用要写在 `unsafe(...)` 里；在仍有元素存活时析构池会 panic。其他分配器可以基于 `Allocator` 接口自行编写（[EXPLICIT_ALLOCATORS.md](./EXPLICIT_ALLOCATORS.md)）。

直接调用 `Allocator.alloc` / `free` 就是在操作裸指针：在任何地方都可以持有这个块，而读取、写入或释放它要写在 `unsafe(...)` 里。`alloc` 参数和 `clone_in(a)` 不需要包装。完整指南（编写自己的分配器、线程、调试）见 [EXPLICIT_ALLOCATORS.md](./EXPLICIT_ALLOCATORS.md)。

## 引用环会泄漏

引用计数在单元的最后一个强句柄消失时释放它，因此无法释放环：环中的每个单元都让下一个单元的计数保持在零以上。
Yo 没有环回收器。与 Rust 的 `Rc`
一样，强句柄组成的环会泄漏：它的单元永远不会被释放，其 `Drop` 也永远不会运行。因此 `Drop` 只在一个确定的时刻运行，
即最后一个句柄被释放时。泄漏并不是不安全：没有指针会悬垂。

```yo
{ RefCell } :: import("std/sync/refcell");

Node :: struct(value : i32, next : Option(Rc(RefCell(Self))));
test("a cycle of strong handles is never freed", {
  a := Rc.new(RefCell(Node).new(Node(value : i32(1), next : .None)));
  b := Rc.new(RefCell(Node).new(Node(value : i32(2), next : .Some(Rc.clone(a)))));
  a.*.with_mut((n : &mut Node) => {
    n.next = .Some(Rc.clone(b)); // a -> b -> a: both counts stay above zero
  });
});
```

解决办法与 Rust 相同：用 `Weak`（或 `ArcWeak`）这种不拥有的句柄来命名回边（[WEAK.md](./WEAK.md)）。父节点通过 `Rc`
拥有子节点，每个子节点通过 `Weak` 指向父节点。这样释放根节点就会释放整个结构。

有两个工具可以找出你无意中构造的环：

- **运行时**：泄漏检测。`yo test --allocator debug`（[下文](#yo-test---allocator-debug运行时的泄漏与堆误用)）列出测试泄漏的块并让该测试失败。
  根模块声明了带 `report_at_exit : true` 的 `Debug` 或 `Tlsf` 的程序
  （[显式分配器](EXPLICIT_ALLOCATORS.md#进程堆global_allocator)）在退出时打印计数：

  ```text
  heap: peak 448.0 B of 1.0 MiB, 16 allocations, live at exit: 2 blocks / 96 bytes
  ```

- **编译时**：`Acyclic` 标记。当从 `T` 的值出发不可达任何强边组成的环时，`T <: Acyclic` 成立，`Weak` 边不计入。
  `where(T <: Acyclic)` 约束是 API 承诺其值不会持有泄漏环的方式。该标记由类型的结构推导，不能声明
  （[WEAK.md](./WEAK.md#acyclic-标记)）。

## 逃逸口：`unsafe(...)`

当你确实需要原始指针时 —— 绑定 C 库、编写自定义分配器、实现新集合 —— 把原始操作写在 `unsafe(...)` 里。任何文件都可以这样做：

```yo
{ memcpy } :: import("std/libc/string");

copy_bytes :: (fn(dst : *u8, src : *u8, n : usize) -> unit)({
  // SAFETY: 调用者传入两块存活、互不重叠、各 `n` 字节的内存。
  unsafe(memcpy((*void)(dst), (*void)(src), n));
});
```

它的调用者也要包装这次调用，因为它的签名接收原始指针：`unsafe(copy_bytes(d, s, n))`。签名本身就是标记，所以没有会被忘记的 `unsafe fn`。给原始操作一个安全的签名（引用、集合、指针字段私有的 struct），调用者就不需要任何包装。

**区域就是括号之间写下的代码。** 调用者的 `unsafe(...)` 从不放行被调用函数体内的原始操作，泛型函数也不例外。函数体包含 `unsafe(...)` 的函数是*不安全函数*：`yo unsafe-report` 会列出它，它的契约在运行时检查。

`unsafe(...)` 不会关闭借用检查。经由原始指针得到的引用（`x := unsafe(&mut p.*)`）不被跟踪，因为指针没有可供检查器持有的所有者。由同一个指针得到、指向同一位置的两个 `&mut` 引用，即 `f(unsafe(&mut p.*.b), unsafe(&mut p.*.b))`，同样被接受：不把其中任何一个当作唯一的引用来使用，是 `unsafe(...)` 所作承诺的一部分。下面这一条也是：**在一个得到 `&T` 的函数运行期间，没有人会通过其他途径写入那处内存**，`UnsafeCell`（`Cell`、`RefCell`、`Mutex`、`std/sync/atomic` 的原子类型）中的内容除外。没有 `unsafe(...)` 时，编译器会拒绝每一次这样的写入（E0910、E0911、E0916）。其他所有引用都按同样的规则检查：经由引用的重新借用（`r := &a.*`、`r := &mut a.*`、`r := &a.*.field`）借用 `a`，在 `r` 存活期间经由 `a` 写入是 E0911。

编译器会利用这条承诺：它把较小的 `&T` 作为值的副本传递。在下面的程序中，被调用的函数持有 `&` 时通过原始指针写入了同一处内存，因此 `read_after` 看到的内容取决于 `P` 的大小和形状。这是程序的错误，`yo check --report` 标为 `proved` 的检查在其中也可能失败：

```yo
P :: struct(a : usize);
read_after :: (fn(r : &P, p : *P) -> usize)({
  unsafe((p.*).a = usize(9)); // 错误：`r` 指向同一处内存
  r.a
});
main :: (fn() -> unit)({
  mut(x) := P(a : usize(5));
  p := unsafe(addr_of(x));
  _out := unsafe(read_after(&x, p)); // 5 或 9
});
export(main);
```

## `unsafe(...)`：哪些操作写在里面

| 操作                | 示例                                                               |
| ------------------- | ------------------------------------------------------------------ |
| 指针解引用（读）    | `unsafe(p.*)`                                                      |
| 指针解引用（写）    | `unsafe(p.* = v)`                                                  |
| 经指针借用          | `r := unsafe(&p.*)`                                                |
| `consume(p.* = v)`  | `unsafe(consume(p.* = v))`                                         |
| 原地销毁一个值      | `unsafe(drop_in_place(p))`                                         |
| 指针算术            | `unsafe(p.add(n))`、`unsafe(p.sub(n))`、`unsafe(p.offset_from(q))` |
| extern "c" 函数调用 | `unsafe(strlen(cstr))`、`unsafe(memcpy(dst, src, n))`              |
| C 函数作为值 | `f := unsafe(C.toupper)`                                           |
| 取地址              | `unsafe(addr_of(x))`                                               |
| 把指针传下去        | `unsafe(read_at(p, n))`                                            |
| 声明 `Send`/`Sync`  | `unsafe(impl(T, Send()))`                                          |
| 实现 `CloneInto`    | `unsafe(impl(T, CloneInto(...)))`                                  |

这个包装是**纯编译时标记** —— 代码生成时会还原为内部表达式，所以没有运行时开销。`yo unsafe-report` 可以精确地指出 unsafe 操作发生在哪一行，审计者 grep `unsafe(` 就能看到每一个可能触发未定义行为的位置。

还有两条规则保证这个标记名副其实：

- **没有包住任何原始操作的 `unsafe(...)` 是错误（E1002）。** 否则标记会落在没有任何不安全操作的函数上。泛型函数体或 trait 默认实现中的包装不作判断，因为可能一个实例需要它而另一个不需要。
- **为暴露 `*(T)` 的类型实现 trait 时，`impl` 中不能有 `unsafe(...)`（E1003）。** 泛型调用者通过 trait 到达这个成员，无法被标记，所以该成员不能经指针读取。请把指针字段设为私有，或把这项工作放进固有方法。

`yo fix <path> --unsafe-wraps` 会包装每个写在 `unsafe(...)` 之外的原始操作，并去掉每个空包装。请重复运行，直到它不再报告任何内容。它只看到一个目标平台的分支，所以如果代码为其他目标写了分支，请对每个目标用 `--target <triple>` 再运行。

**这条规则在每个模块中都成立，包括依赖的模块。** 获取到的依赖中若有未包装的原始操作，在你的构建中就是 E1001，诊断会给出该包的名字和版本。修复方式是该包发布新版本：更新到已修复的版本，或者改用本地副本（`yo.toml` 中的 `{ path = "..." }`）并在那里包装这些操作。`yo fix` 从不写入包存储。

不需要包装的操作（在有代码透过它读取之前，指针只是数据）：

- 在参数、字段或返回类型中写 `*(T)`
- 持有原始指针、把它存进 struct 字段、返回它（`xs.ptr()`）
- 指针比较：`p == q`、`p < q` 等
- 指针类型转换：`(*u8)(p)`
- `extern(...)` / `c_include(...)` _声明_（*调用*需要包装，把 C 函数当作值使用也需要）
- 通过函数值进行的调用，无论它持有哪个函数，除非其签名接收原始指针

原始指针值（`*T`、`?*T`）不携带来源：它是 unsafe 边界，而不是借用。绑定、传递、存储或返回它都不会冻结任何位置，持有它的 struct 也不是持有者——把它放进 `Rc` 是允许的。名义类型仍然携带其**类型实参**的来源：`HashMap(K, &T)` 和 `Deque(&T)` 会被拒绝（E0909），因为来源在类型实参里，而不在被指向者里；`ArrayList(&T)` 的 `_ptr : ?*T` 与 `Box(&T)` 的 `_cell : *T` 同样是原始指针，它们像字段一样通过类型实参携带 `T` 的来源，`UnsafeCell` 之下的来源则是不变的（见下文）。解引用原始指针是 unsafe 代码的承诺，检查器从不替它担保。

### 原地销毁一个值：`drop_in_place`

`drop_in_place(p : *(T))` 是 prelude 提供的原地析构函数，对应 Rust 的 `ptr::drop_in_place`：它运行 `p` 所指向的值的 `Drop` 实现，并释放该值拥有的一切，但不把值移出。之后这个槽位里是已失效的字节：不要再读它，也不要再次销毁它；用 `unsafe(consume(p.* = v))` 重新初始化，或者释放它。集合可以用它销毁自己通过裸缓冲区拥有的元素：

```yo
{ free } :: import("std/libc/stdlib.yo");

destroy_one :: (fn(slot : *String) -> unit)({
  // SAFETY: `slot` holds a live String this function owns.
  unsafe(drop_in_place(slot));
  unsafe(free(.Some((*void)(slot))));
});
```

它的函数体就是内建函数 `__yo_drop_in_place(p)`，std 把它保留为内部原语。和解引用一样，它是原始操作：作用在字段上（`__yo_drop_in_place(addr_of(h.xs))`）时，字段的缓冲区被释放后它仍然可读。编译器在所有者生命结束处插入的 drop 在源码中没有任何写法。

### 经共享借用写入：`UnsafeCell`

经 `&` 到达的值是只读的。唯一的例外是 prelude 的 `UnsafeCell(T)`（即 Rust 的 `UnsafeCell<T>`）的载荷。凡是 `self : &Self` 方法会改动自身状态的类型（`Cell`、`RefCell`、`Mutex`、`RwLock`、`OnceLock`）都持有一个 `UnsafeCell`。不经过 `UnsafeCell` 而经 `&` 路径写入是未定义行为。`c.get()` 给出指向载荷的 `*T`，`UnsafeCell(T).raw_get(p)` 从 `*UnsafeCell(T)` 给出同样的指针，`get_mut()` 和 `into_inner()` 不需要不安全代码：

```yo
{ assert } :: import("std/assert");

Counter :: struct(_n : UnsafeCell(i32));
impl(
  Counter,
  bump : (fn(self : &Self) -> unit)({
    p := self._n.get();
    // SAFETY: `Counter` 不是 `Sync`（它的 `UnsafeCell` 不是），且计数的
    // 引用从不外借。
    unsafe(consume(p.* = (p.* + i32(1))));
  }),
  count : (fn(self : &Self) -> i32)(unsafe(self._n.get().*))
);

main :: (fn() -> unit)({
  c := Counter(_n : UnsafeCell.new(i32(0)));
  c.bump();
  c.bump();
  assert(c.count() == i32(2), "两次写入都到达了 `c`");
});
export(main);
```

编译器只凭这一个类型识别内部可变性，无论它位于字段、变体载荷、数组元素还是 `Box` 中。若某类型在自身存储中持有 `UnsafeCell`，它的 `&T` 以调用方的地址传递，因此 `get` 到达的是调用方的单元。`UnsafeCell` 不是 `Sync`，所以持有它的类型只有在为自身的同步声明 `impl(T, Sync())` 后才能跨线程共享。载荷中的引用受检查而不被拦下：它携带的来源是不变的，和 `&mut` 被指向者之下的来源一样。对持有该单元的值做 `&` 出借时，会固定其类型写出的来源，因此存入该来源之外的引用是 E0923；来源省略时（`Cell(Option(&i32))`），一次存储所并入的位置由单元的所有者持有，其中某个位置死亡之后再使用该单元是 E0911。返回的单元必须写出它持有的来源（E0923），不接受来源的位置（模块级绑定、线程、`extern`）仍然拒绝它（E0909）。`Cell(T)`（`std/sync/cell`）是内联 `UnsafeCell(T)` 上的 newtype，`std/sync` 的 `Mutex(T)`、`RwLock(T)` 与 `OnceLock(T)` 也把载荷放在 `UnsafeCell` 中，因此其中任何一个里的引用都同样是不变的。

## `// SAFETY:` 注释

当你写 `unsafe(...)` 时，你是在声明某个具体契约成立。把它写下来：

```yo
match(
  self._ptr,
  // SAFETY: the clause `requires(self.has_index(&idx))` is idx < self._length;
  // _ptr points at the buffer that self owns, alive while self is.
  .Some(_ptr) => unsafe(_ptr.add(idx)),
  .None => panic("ArrayList: index on empty list")
)
```

`yo unsafe-report` 会捕获 `unsafe(...)` 站点前约 8 行内的 `// SAFETY:` 注释并在报告中显示。这是标准库的约定：每一个不显然的 unsafe 站点都有注释解释契约为什么成立。

## 审计工具

### `yo unsafe-report [path]`

列出某路径下所有 unsafe 相关的构造。对于只有下面这一个模块的包：

```yo
// src/ascii.yo
{ toupper } :: c_include("<ctype.h>", toupper : (fn(c : i32) -> i32));

upper :: (fn(b : u8) -> u8)(
  // SAFETY: toupper is defined for 0..=255, every value of a u8.
  u8(unsafe(toupper(i32(b))))
);
export(upper);
```

```
$ yo unsafe-report ./src
Unsafe surface report
=====================

Scanned 1 .yo file(s).
  unsafe(...) sites: 1
    extern-call: 1
    deref:       0
    arith:       0
    addr-of:     0
    other:       0
  asm(...) sites:    0
  extern(...) sites: 0
  unsafe functions:  1 in 1 module(s)

Top extern callees (by unsafe-wrapped call-site count):
     1  toupper

Findings (file:line:col):
  src/ascii.yo:6:6: unsafe(extern-call:toupper) — u8(unsafe(toupper(i32(b))))
    SAFETY: toupper is defined for 0..=255, every value of a u8.

Unsafe functions (file:line:col):
  src/ascii.yo:4:1: upper — 1 unsafe(...) site(s)

Unsafe functions per module:
  1  src/ascii.yo
```

分类（extern-call / deref / arith / addr-of / other）和 top-callees 摘要让报告变成审计清单：一名审计者扫描一个发布版本时，能看到调用量最高的 C 函数有哪些、哪些 `unsafe(...)` 是指针操作而哪些是 FFI、以及哪些站点有明确的 SAFETY: 说明。

报告还会列出**不安全函数**：每个函数体包含 `unsafe(...)` 的函数，连同它的契约、站点数量，以及每个模块的计数。

有用的选项：

- `--json` —— 机器可读的输出（适合 CI 脚本或仪表盘）。
- `--write-baseline` —— 把这些计数写入 `unsafe-baseline.tsv`。

### `unsafe-baseline.tsv`：没有写明之前，模块就是安全的

`yo build` 用 `yo.toml` 旁边的 `unsafe-baseline.tsv` 约束你的包中的每个模块：每行是 `<module>`、一个制表符，以及它允许拥有的不安全函数数量。文件中没有列出的模块数量为 0，没有这个文件时也是如此。因此模块中的第一个 `unsafe(...)` 会让构建失败，直到添加一行，而审阅者会在 diff 中看到这一行：

```text
error: the unsafe functions of 1 module(s) rose above the unsafe baseline (RV-1, VERDICTS-112):
  src/main.yo: 2 unsafe function(s), /home/me/app/unsafe-baseline.tsv allows 0
```

`yo unsafe-report . --write-baseline` 会写出这个文件。依赖的模块由依赖自己的包在构建时约束。

### 其他 lint

- `yo public-safe-report [path]` —— 标记签名中泄漏 `*(T)` 的公共标准库 API。在标准库演化时用来保持安全表面的清洁。

### `yo test --allocator debug`：运行时的泄漏与堆误用

unsafe 表面仍可能把一个块释放两次、释放一个从未分配过的指针、通过悬垂指针写入，或者忘记释放一个块。`yo test --allocator debug` 让每个测试二进制运行在一个建立于其堆（C 库的堆，或测试文件声明的堆）之上的跟踪分配器上，在所有平台上都能发现这些问题，包括 AddressSanitizer 不可用的平台：

- **重复释放，或释放一个它从未分配出去的指针，会中止程序**，报告 `debug allocator: double free: free of block #N (S bytes), already freed`，或者指出那个指针。分配器先在自己的表中查找指针，再读取它周围的任何内存，因此错误的指针不会让检查本身崩溃。
- **被释放的块会被投毒并隔离**，而不是被重用（最多保留 64 MiB 已释放的负载；最近释放的那个块无论多大都会保留）。通过悬垂指针的写入会在该块离开隔离区时或在退出时被报告：`block #N (S bytes) was written after it was freed (first changed byte at offset K)`。块一旦离开隔离区，其内存就已归还系统，因此再次释放它会被报告为分配器 `did not hand out (or whose block already left the quarantine)` 的指针，而不是重复释放。
- **新分配的块填充为 `0xAA`**，因此读取没人初始化过的内存会看到一个可辨认的模式，而不是碰巧为零。
- **退出报告列出每个泄漏的块。** 它总会打印 `debug allocator: peak …, N allocations, live at exit: B blocks / S bytes`。模块全局变量永远不会被 drop，因此仍能从某个模块全局变量到达的块（一次保守扫描，其根是程序启动时登记的模块全局变量，并扫描它们所到达的内容）被计为 `still reachable from module globals or runtime state`，而不是泄漏。随后按分配编号列出最多 32 个泄漏的块。当 `main` 正常返回而有块泄漏时，进程以状态码 23 退出并打印 `leak check failed`。
- **某些退出只列出存活块而不作判定。** 程序内部调用 `exit()` 会跳过所有 drop。程序启动的线程（`Thread.spawn` 或线程池工作线程）若仍在运行，它拥有的块只有它自己的栈能到达，而扫描看不到栈：报告会先最多等待一秒让程序的线程结束（此时线程池已通知空闲的工作线程停止），如果仍有线程在运行，报告会说明这一点且不作判定。`YO_DEBUG_ALLOC_VERDICT=0` 关闭该判定。
- **`yo test --allocator debug` 让泄漏的测试失败。** 每个测试运行在独立的进程中，因此测试体返回时仍有块存活的测试会以 `Memory leak detected` 失败。`YO_TEST_LEAK_VERDICT=0` 同样会关闭这一判定（运行器以 `YO_DEBUG_ALLOC_VERDICT=0` 传给测试二进制），而带 `pragma(Pragma.NeedsLeakVerdict)` 的文件在 `--allocator debug` 下即使没有构建 AddressSanitizer 二进制也会运行。

块以分配编号命名；设置 `YO_DEBUG_ALLOC_TRAP=<n>` 后，程序会在第 `n` 次分配时中止，调试器即可显示它来自哪里（单线程程序的分配编号是确定的）。该分配器不检查释放时给出的大小是否与块一致，既不记录分配位置，也不记录类型名。

在 `yo test` 之外，程序通过在根模块中声明 `Debug`（`std/heap/debug`，见[显式分配器](EXPLICIT_ALLOCATORS.md)）来检查自己的堆。它与上面的跟踪分配器是不同的分配器：它没有表，也没有隔离区，而是靠每个块块头中的校验字发现重复释放或外来指针（`heap.Debug: a block was freed twice`、`heap.Debug: free of a pointer it never handed out`），因此指向未映射内存的指针，或内存已被后备堆重用的块，可能在消息打印之前就引发故障。它统计块数，并可在退出时打印一行报告，但从不把任何块称为泄漏，也从不改变退出状态。

## FFI

任何文件都可以声明 `extern(...)` 或 `c_include(...)`；要写在 `unsafe(...)` 里的是调用。要调用 C 函数：

1. **首选：** 调用已有的标准库包装（`std/sys/*`、`std/fs`、`std/libc/*`、`std/net` 等）。
2. **如果没有包装：** 新建一个文件，在其中声明 extern，在每个调用处包 `unsafe(...)`，并在它之上为你的项目提供安全函数。

两种声明形式都求值为模块值——绑定它、挑选或重命名成员、或整体 glob 引入；裸声明语句就是 glob。见 [FFI.md](FFI.md)。

```yo
// my_ffi.yo

c_include(
  "<mylib.h>",
  mylib_init : (fn() -> int),
  mylib_compute : (fn(input : i32) -> i32)
);

init :: (fn() -> Result(unit, int))({
  // SAFETY: mylib_init has no preconditions; non-zero return signals
  // initialization failure.
  status := unsafe(mylib_init());
  cond(
    (status == int(0)) => .Ok(()),
    true => .Err(status)
  )
});

compute :: (fn(input : i32) -> i32)(unsafe(mylib_compute(input)));
```

调用方文件不需要任何包装。它导入上面的 `my_ffi.yo`，因此需要该文件与它放在一起（读取配套文件的代码块不会被单独检查）：

```yo ignore
// main.yo
{ init, compute } :: import("./my_ffi");

main :: (fn() -> unit)({
  match(
    init(),
    .Ok(_) => println(`result: ${compute(i32(42))}`),
    .Err(e) => println(`init failed: ${e}`)
  );
});
```

工作流程与 Swift 或 Go 中编写 FFI 绑定相同。

## 整数溢出

**`+`、`-`、`*` 以及一元取负的整数溢出会直接中止并给出诊断信息** —— 既不会静默回卷，也不是未定义行为。除以零（包括 `MIN / -1`）和移位位数达到或超过操作数宽度的移位同样如此。每条消息都带有源码位置；中止行为在所有优化级别上都是确定的。

```yo
x := i32(2147483647); // i32 最大值
y := (x + i32(1)); // 中止："integer addition overflow (at file:line:col)"
```

这与编译期行为在运行时保持一致 —— 编译期本就会拒绝溢出的常量表达式。

**按设计就要回卷的算术** —— 哈希混合、序列计数器、校验和 —— 使用显式的 wrapping 方法：

```yo
h := state.wrapping_add(v); // 二补码回卷，绝不中止
h := state.wrapping_mul(prime);
d := state.wrapping_sub(inc);
```

对于"失败即结果"的风格，有 checked 方法：`i32(1).checked_add(i32(2))` 是 `.Some(3)`，`i32.MAX.checked_add(i32(1))` 是 `.None`。饱和变体直接钳制（`saturating_add`），而且**浮点→整数的转换会饱和** —— 超出范围的值变成目标类型的 MIN/MAX，`NaN` 变成 `0` —— 而不是未定义行为。

## 这个模型不保证什么

安全模型对它的范围保持诚实：

- **它防止 UB。** 它不防止逻辑错误、panic、死循环或资源耗尽。`panic("...")` 仍然会终止程序；无界的 `while(true, ...)` 仍然会挂起。
- **它作用于你的代码。** 标准库的 bug 仍然可能导致 UB，因为标准库内部使用原始指针。缓解措施是审计、模糊测试和 `yo unsafe-report` 清单 —— 与 Swift、Go、Java 处理它们 unsafe 内部的方法相同。
- **FFI 是调用方的问题。** 用错误的参数类型调用 C 函数或违反它的前置契约是 C 层面的 UB。包在 extern 调用外的 `unsafe(...)` 是逐站点的审查标记；它并不验证契约。
- **跨线程的数据竞争**由 `Send` / `Sync` / `Arc(T)` 处理，不在这个模型中。它们是正交的。
- **它不防止泄漏。** 引用环会泄漏（[上文](#引用环会泄漏)）；`yo test --allocator debug` 的检测能找到它。
- **借用检查器存在已知漏洞。** 本页的规则是设计。已知有一些安全程序被现有检查器接受，却会读取已释放的内存、重复释放或产生数据竞争；每一个都是最高严重级别的未关闭 issue。这样的程序是编译器的 bug，而不是模型的附带说明：不要依赖它被接受，在改动依赖借用规则时请用 `--sanitize address` 运行测试。
- **在 `unsafe(...)` 内部**，所有保证都失效 —— 这正是这个标记的意义。你为自己包装的内容以及它所依赖的状态承担审计责任：公开的指针字段或可写的全局变量可以被没有 `unsafe(...)` 的代码改动。

定调：**这些规则的设计目标是让 `unsafe(...)` 之外的代码无法违反内存安全。已知漏洞作为 S1 issue 列在仓库的 `issues/` 中，目前没有证明。Unsafe 表面就是那些被标记的函数 —— 主要是标准库的函数 —— `yo unsafe-report` 会列出它们，每个包的基线会对它们计数。**

## 延伸阅读

- [OWNERSHIP_AND_BORROWING.md](./OWNERSHIP_AND_BORROWING.md) —— 所有权、移动、拷贝、`&`/`&mut` 引用及其来源。
- `docs/zh-CN/FFI.md` —— 裸指针与 C 互操作；其指针 / unsafe 部分与本页交叉引用。
