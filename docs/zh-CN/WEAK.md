# `Weak(T)`：不拥有值的句柄

`Weak(T)` 指向某个 [`Rc(T)`](./SHARED_OWNERSHIP.md) 的单元，但不会让其中的值保持存活。数据结构用它指回自己的所有者：
父节点通过 `Rc` 持有子节点，每个子节点通过 `Weak` 指向父节点，两者就不会永远互相让对方存活。`ArcWeak(T)` 对
[`Arc(T)`](./ARC.md) 起同样的作用。两者都在 prelude 中。

## 使用方法

`Rc.downgrade(&h)` 创建一个 `Weak`。要读取值，就用 `upgrade` 要一个 `Rc`；值已经不在时得到 `.None`：

```yo
{ assert } :: import("std/assert");

main :: (fn() -> unit)({
  a := Rc.new(i32(7));
  w := Rc.downgrade(&a);
  match(
    w.upgrade(),
    .Some(b) => assert(b.* == i32(7), "b is a new Rc to the same cell"),
    .None => assert(false, "a is alive")
  );
  drop(a); // 最后一个 Rc：值被丢弃
  assert(w.upgrade().is_none(), "nothing to upgrade to");
});
export(main);
```

| 调用 | 结果 |
| --- | --- |
| `Rc.downgrade(&h)` | 指向 `h` 所在单元的 `Weak(T)` |
| `w.upgrade()` | `Option(Rc(T))`：值还活着时是一个新句柄，否则是 `.None` |
| `Weak(T).new()` | 不指向任何单元的 `Weak`；`upgrade` 总是 `.None` |
| `Weak.clone(&w)` | 指向同一单元的第二个 `Weak` |
| `w.strong_count()`、`w.weak_count()` | 单元的 `Rc` 句柄数和 `Weak` 句柄数；值消失后都是 0 |
| `w.ptr_eq(&v)` | 两个 `Weak` 是否指向同一个单元 |

值可能已经不在，所以每次读取都要经过 `upgrade`：没有 `w.*`，也没有 `Weak(p)` 模式。与 `Rc` 一样，`Weak` 只能移动，
也只属于自己的线程：它既不是 `Send` 也不是 `Sync`。

## 父指针

子节点的边是 `Rc`，父节点的边是 `Weak`。用到 `RefCell`，是因为节点在共享之后还要写入：

```yo
{ assert } :: import("std/assert");
{ ArrayList } :: import("std/collections/array-list");
{ RefCell } :: import("std/sync/refcell");

Node :: struct(
  value : i32,
  parent : Weak(RefCell(Self)),
  children : ArrayList(Rc(RefCell(Self)))
);
impl(
  Node,
  new : (fn(value : i32, parent : Weak(RefCell(Self))) -> Rc(RefCell(Self)))(
    Rc.new(RefCell(Self).new(Self(value : value, parent : parent, children : ArrayList(Rc(RefCell(Self))).new())))
  )
);

main :: (fn() -> unit)({
  root := Node.new(i32(1), Weak(RefCell(Node)).new()); // 没有父节点
  leaf := Node.new(i32(2), Rc.downgrade(&root));
  root.*.with_mut({ kid : Rc.clone(&leaf) }(n) => {
    n.children.push(kid);
  });
  up := leaf.*.with(n => match(n.parent.upgrade(), .Some(p) => p.*.with(pn => pn.value), .None => i32(0)));
  assert(up == i32(1), "the leaf reaches its parent");
  drop(root); // 指向根的唯一一个 Rc，所以根随之消失
  assert(leaf.*.with(n => n.parent.upgrade().is_none()), "and the leaf's parent is gone");
});
export(main);
```

如果 `parent` 是 `Rc`，两个节点就会互相持有，谁也不会被释放。

## 谁让谁保持存活

- **最后一个 `Rc` 消失时值被丢弃**，不论是否还有 `Weak`。值的 `Drop` 运行期间，`upgrade` 已经是 `.None`。
- **任一种类的最后一个句柄释放单元。** 比值活得更久的 `Weak` 使单元的字节保持分配，不论单元放在哪个分配器中。
- **`Rc.try_unwrap`** 在还有 `Weak` 时也会成功，之后这些 `Weak` 升级得到 `.None`。
- **`Rc.make_mut`** 会切断这些 `Weak`：值移到一个新单元（只有一个 `Rc` 时不需要克隆），它们之后升级得到 `.None`。
- **弱计数到 32767 为止。** `Weak` 超过这个数目的单元永远不会被释放，此时 `weak_count()` 是 `usize.MAX`。这是泄漏，
  绝不会产生悬垂句柄。

## `Acyclic` 标记

`T <: Acyclic` 表示类型 `T` 无法构成由拥有所有权的句柄组成的环，因此不会这样泄漏。编译器从类型的结构推导它。不允许
泄漏的 API 用 `where(T <: Acyclic)` 提出要求；std 没有任何地方要求它。

环上必须有 `Rc` 或 `Arc`。只通过 `Box`、集合或 `Option` 到达自身的类型构成的是树，而 `Weak` 根本不算边：

```yo
{ RefCell } :: import("std/sync/refcell");

Tree :: struct(value : i32, first_child : Option(Box(Self)), next_sibling : Option(Box(Self)));
Watcher :: struct(value : i32, subject : Weak(RefCell(Self)));
Graph :: struct(value : i32, peer : Option(Rc(RefCell(Self))));

comptime_assert(Type.impls(Tree, Acyclic), "a Box has one owner");
comptime_assert(Type.impls(Watcher, Acyclic), "the only edge is a Weak");
comptime_assert(!Type.impls(Graph, Acyclic), "an Rc edge can close a cycle");
```

这个标记说的是类型，不是某一个值。上面的 `Node` 不是 `Acyclic`：它的类型并不阻止子节点的边指向祖先。

`impl(T, Acyclic())` 是错误。要让类型成为 `Acyclic`，就让它的回边成为 `Weak`。`impl(T, !Acyclic)` 让类型退出这个标记。

## `ArcWeak(T)`：线程安全的形式

`Arc.downgrade(&h)` 创建 `ArcWeak(T)`。它的调用与 `Weak(T)` 相同，`upgrade` 得到的是 `Arc(T)`。它的计数是原子的：
`upgrade` 绝不会复活另一个线程正在丢弃的值。它是 `Send` 和 `Sync`，所以可以移入线程：

```yo
{ assert } :: import("std/assert");
{ Thread } :: import("std/thread");

main :: (fn() -> unit)({
  a := Arc.new(i32(7));
  w := Arc.downgrade(&a);
  t := Thread(i32).spawn({ w }(io : Io) => match(w.upgrade(), .Some(h) => h.*, .None => i32(0)));
  assert(t.join() == i32(7), "a is alive while the thread runs");
});
export(main);
```
