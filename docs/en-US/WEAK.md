# `Weak(T)`: A Handle That Does Not Own

A `Weak(T)` names the cell of an [`Rc(T)`](./SHARED_OWNERSHIP.md) without keeping its value
alive. It is how a structure points back at what owns it: a parent holds its children
through `Rc`, and each child names its parent through `Weak`, so the two do not keep each
other alive for ever. `ArcWeak(T)` is the same for an [`Arc(T)`](./ARC.md). Both are in the
prelude.

## Using one

`Rc.downgrade(&h)` makes a `Weak`. To read the value, ask for an `Rc` with `upgrade`, which is
`.None` once the value is gone:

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
  drop(a); // the last Rc: the value is dropped
  assert(w.upgrade().is_none(), "nothing to upgrade to");
});
export(main);
```

| Call | Result |
| --- | --- |
| `Rc.downgrade(&h)` | a `Weak(T)` to the cell of `h` |
| `w.upgrade()` | `Option(Rc(T))`: a new handle while the value is alive, else `.None` |
| `Weak(T).new()` | a `Weak` that names no cell; `upgrade` is always `.None` |
| `Weak.clone(&w)` | a second `Weak` to the same cell |
| `w.strong_count()`, `w.weak_count()` | the cell's `Rc` handles and its `Weak` handles; both 0 once the value is gone |
| `w.ptr_eq(&v)` | whether two `Weak`s name one cell |

Every read goes through `upgrade`, since the value may be gone: there is no `w.*` and no `Weak(p)`
pattern. A `Weak` is move-only, as an `Rc` is, and like an `Rc` it stays on its thread: it is
neither `Send` nor `Sync`.

## A parent pointer

The child edges are `Rc` and the parent edge is `Weak`. The `RefCell` is there because a node is
written after it is shared:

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
  root := Node.new(i32(1), Weak(RefCell(Node)).new()); // no parent
  leaf := Node.new(i32(2), Rc.downgrade(&root));
  root.*.with_mut({ kid : Rc.clone(&leaf) }(n) => {
    n.children.push(kid);
  });
  up := leaf.*.with(n => match(n.parent.upgrade(), .Some(p) => p.*.with(pn => pn.value), .None => i32(0)));
  assert(up == i32(1), "the leaf reaches its parent");
  drop(root); // the only Rc to the root, so the root goes
  assert(leaf.*.with(n => n.parent.upgrade().is_none()), "and the leaf's parent is gone");
});
export(main);
```

Had `parent` been an `Rc`, the two nodes would hold each other and neither would ever be freed.

## What keeps what

- **The last `Rc` drops the value**, whether or not a `Weak` remains. While the value's `Drop` runs,
  `upgrade` is already `.None`.
- **The last handle of either kind frees the cell.** A `Weak` that outlives the value keeps the
  cell's bytes allocated, in whichever allocator the cell was placed.
- **`Rc.try_unwrap`** succeeds while `Weak`s remain, and they then upgrade to `.None`.
- **`Rc.make_mut`** cuts the `Weak`s off: the value moves to a fresh cell, without a clone when
  there is one `Rc`, and they upgrade to `.None`.
- **The weak count stops at 32767.** A cell with more `Weak`s than that is never freed, and
  `weak_count()` is then `usize.MAX`. That is a leak, never a dangling handle.

## The `Acyclic` marker

`T <: Acyclic` holds when the type `T` cannot form a cycle of owning handles, and so cannot leak
that way. The compiler derives it from the type's structure. An API that must not leak asks for it
with `where(T <: Acyclic)`; std asks for it nowhere.

A cycle needs an `Rc` or an `Arc` on it. A type that reaches itself only through a `Box`, a
collection or an `Option` builds a tree, and a `Weak` is no edge at all:

```yo
{ RefCell } :: import("std/sync/refcell");

Tree :: struct(value : i32, first_child : Option(Box(Self)), next_sibling : Option(Box(Self)));
Watcher :: struct(value : i32, subject : Weak(RefCell(Self)));
Graph :: struct(value : i32, peer : Option(Rc(RefCell(Self))));

comptime_assert(Type.impls(Tree, Acyclic), "a Box has one owner");
comptime_assert(Type.impls(Watcher, Acyclic), "the only edge is a Weak");
comptime_assert(!Type.impls(Graph, Acyclic), "an Rc edge can close a cycle");
```

The marker is about the type, not about one value. `Node` above is not `Acyclic`: nothing in its
type stops a child edge from pointing at an ancestor.

`impl(T, Acyclic())` is an error. To make a type `Acyclic`, make its back edge a `Weak`.
`impl(T, !Acyclic)` opts a type out.

## `ArcWeak(T)`: the thread-safe form

`Arc.downgrade(&h)` makes an `ArcWeak(T)`, and it has the calls of `Weak(T)`, with `upgrade` giving
an `Arc(T)`. Its counts are atomic: an `upgrade` never revives a value that another thread is
dropping. It is `Send` and `Sync`, so it can move into a thread:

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
