# Shared Ownership

Most values have one owner, and other code borrows them
([OWNERSHIP_AND_BORROWING.md](./OWNERSHIP_AND_BORROWING.md)). This page is about the
rest: a value that several owners keep alive, and how they write it. On one thread
that is `Rc(T)`, with a `RefCell(T)` or a `Cell(T)` inside when the value changes.
[ARC.md](./ARC.md) is the same between threads, and [WEAK.md](./WEAK.md) is the
handle that does not own.

## Choosing a value, a borrow or a shared cell

Two questions pick the shape of a type that holds state:

1. Is it written after construction?
2. Do two owners need it, neither of which outlives the other for certain?

| Written? | Two owners? | Shape |
| --- | --- | --- |
| no | no | a plain `struct`, passed by `&` and returned by value |
| yes | no | an owned value, lent `&mut` where it is written and `&` where it is read |
| no | yes | `Rc(S)` |
| yes | yes | `Rc(RefCell(S))` |

A tree whose nodes have one parent needs no sharing: its nodes are `Box`es
([`Box`](./OWNERSHIP_AND_BORROWING.md#box)). Nor does a large value: lend it.

std's own types follow the table, and each of their methods has one shape:

- A builder consumes and returns: `Command.new(p).arg(a).arg(b)`, or
  `cmd = cmd.arg(a);` on a `mut(cmd)` binding.
- A mutator lends: `mut(u) := Url.parse(&s).unwrap(); u.set_path(&p);`.
- A finaliser consumes: a hasher's `update` feeds it and `finish(self)` ends it, so a
  second `finish` is E0901.

## `Rc(T)`: several owners on one thread

`Rc.new(v)` moves `v` into a heap cell that counts its handles. `Rc.clone(&h)` makes a
second handle to the same cell. The value is dropped, and the cell freed, when the last
handle goes away.

```yo
{ println } :: import("std/fmt");

Fd :: struct(n : i32);
impl(Fd, Drop(drop : (fn(self : &mut Self) -> unit)(println(`close ${self.n}`))));

main :: (fn() -> unit)({
  a := Rc.new(Fd(n : i32(3))); // one handle
  b := Rc.clone(&a); // two handles, one Fd
  drop(a); // one handle: nothing is closed
  println(`still open: ${b.*.n}`);
}); // prints "close 3": the last handle is gone
export(main);
```

- **A second handle is spelled.** A handle is a new owner, so sharing is visible where
  it is made. `b := a` moves the handle, and a later use of `a` is E0901. `h.clone()` is
  the same call as `Rc.clone(&h)`. A copy of the value is `Rc.new(h.*.clone())`.
- **A function that only reads** takes `&T` (pass `&h.*`) or `&Rc(T)`; neither touches the
  count. One that keeps the value takes an `Rc(T)` by value.
- **A value that holds a handle** (a struct field, an `Option(Rc(T))`) is copied with
  `.clone()`, which clones the handles in it.
- **A closure** takes a handle of its own in its capture list,
  `{ h : Rc.clone(&h) }() => …`.
- **A list of handles** is read in place, `xs(i).*`, or cloned,
  `xs.get(i).cloned()`. `h := xs(i)` would copy a handle without saying so, and is E0901.
- **The payload owns what it holds.** A type that holds a reference is not accepted
  (E0909).
- **One thread.** An `Rc` is never `Send`, so its count needs no atomic operation. Moving
  one into a thread is E0602: use an [`Arc`](./ARC.md).

`h.*` is the payload: `h.*.n` reads a field and `h.*.m()` calls a method. `.` alone reads
only the handle's own members, and `h.n` is E0623, whose help spells `h.*.n`.
`h.as_ref()` lends the payload as a `&T`, and a pattern looks through the handle with
`Rc(p)`.

A handle compares, orders, hashes and prints as its payload does
([TRAITS.md](./TRAITS.md#dereference)). `a == b` asks whether the values are equal, and
`Rc.ptr_eq(&a, &b)` whether the two handles name one cell.

`Rc.new(v)` takes the type from `v`. Write it, `Rc(T).new(...)`, when `v` does not say it,
as `.None` does not. A closure is first bound to a name with its function type:
`(f : Impl(Fn() -> i32)) = (() => 3); h := Rc.new(f);`. `Rc.new(v, alloc : .Some(a))` places the cell in the
allocator `a` ([EXPLICIT_ALLOCATORS.md](./EXPLICIT_ALLOCATORS.md)). `dyn(Rc.new(v))` is an
`Rc(Dyn(Trait))`, one trait object with several owners
([TRAIT_OBJECTS.md](./TRAIT_OBJECTS.md)).

### Reading the count

`Rc.strong_count(&h)` is the number of `Rc` handles to the cell, and `Rc.weak_count(&h)`
the number of `Weak` ones. Use them in tests, not in a program's logic: a local borrow
behind a handle (`r := &h.*.x`) keeps the cell alive while it lives, and counts as one.

```yo
{ assert } :: import("std/assert");

main :: (fn() -> unit)({
  a := Rc.new(i32(42));
  b := Rc.clone(&a);
  assert(Rc.strong_count(&b) == usize(2), "two handles, one cell");
  assert((a == b) && Rc.ptr_eq(&a, &b), "equal, and the same cell");
});
export(main);
```

These functions are called through the type, so that a payload method of the same name
stays reachable as `h.*.strong_count()`.

## Writing a shared value

The other handles may be reading the payload, so it is read-only through each of them. A
write, `h.*.n = v`, `h.*.items.push(v)` or `bump(&mut h.*.n)`, is E0919. Put the value in
one of these, and the write is checked:

| Inside the `Rc` | Access | When two accesses conflict |
| --- | --- | --- |
| `RefCell(T)` | lends the value to a closure, `&T` or `&mut T` | panics |
| `Cell(T)`, for a `Copy` type | copies the value in and out | cannot happen |

Neither allocates, and neither needs an `Rc`: both work in a plain struct too, where they
make a write through a `&` borrow possible. Both are `Send` when `T` is and never `Sync`, so
an `Arc` takes neither: between threads, use a `Mutex(T)` or an atomic
([THREAD_SAFETY.md](./THREAD_SAFETY.md)).

### `RefCell(T)`

```yo
{ assert } :: import("std/assert");
{ ArrayList } :: import("std/collections/array-list");
{ RefCell } :: import("std/sync/refcell");

main :: (fn() -> unit)({
  log := Rc.new(RefCell(ArrayList(i32)).new(ArrayList(i32).new()));
  other := Rc.clone(&log); // a second handle to the same list
  other.*.with_mut(xs => {
    xs.push(i32(7)); // xs : &mut ArrayList(i32)
  });
  assert(log.*.with(xs => xs.len()) == usize(1), "seen through the first handle");
});
export(main);
```

| Method | What it does |
| --- | --- |
| `with(v => …)` | lends `v : &T` and returns the closure's result; several may run at once |
| `with_mut(v => …)` | lends `v : &mut T`; runs alone |
| `replace(v)`, `take()` | store `v`, or `T`'s default, and return the old value |
| `replace_with(v => …)` | stores what the closure makes of `v : &T` and returns the old value; runs alone |
| `into_inner()` | consumes the cell and returns the value |

A `with_mut` while another access runs, and any access while a `with_mut` runs, stops the
program: `RefCell.with_mut: the value is already borrowed`. So keep the closure short, and do
not call from it into code that may reach the same cell.

### `Cell(T)`

The lighter choice for a counter or a flag. It never lends its value, so nothing can
conflict.

```yo
{ assert } :: import("std/assert");
{ Cell } :: import("std/sync/cell");

main :: (fn() -> unit)({
  hits := Rc.new(Cell(i32).new(i32(0)));
  other := Rc.clone(&hits);
  other.*.set(other.*.get() + i32(1));
  assert(hits.*.get() == i32(1), "seen through the first handle");
});
export(main);
```

`get()` and `set(v)` copy the value out and in. `replace(v)` and `take()` return the old one.

### When there is one handle: `get_mut`, `make_mut`, `try_unwrap`

With one handle there is nobody to disturb, and the payload can be written or taken out
without a cell:

- **`Rc.get_mut(&mut h)`** is `.Some(&mut T)` when no other `Rc` or `Weak` names the cell,
  and `.None` otherwise.
- **`Rc.make_mut(&mut h)`** is always a `&mut T` (`T <: Clone`). When the cell is shared, `h`
  first moves to a fresh cell with a clone of the payload, in the same allocator, so the
  other handles never see the write: copy on write.
- **`Rc.try_unwrap(h)`** consumes the handle. It is `.Ok(value)` when `h` was the only `Rc`,
  and `.Err(h)`, the handle back, otherwise.

```yo
{ assert } :: import("std/assert");

Point :: struct(x : i32, y : i32);
derive(Point, Copy, Clone);

main :: (fn() -> unit)({
  a := Rc.new(Point(x : i32(1), y : i32(2)));
  mut(b) := Rc.clone(&a);
  Rc.make_mut(&mut b).x = i32(10); // b gets a cell of its own
  assert((a.*.x == i32(1)) && (b.*.x == i32(10)), "a is unchanged");
  match(
    Rc.get_mut(&mut b), // b is the only handle now
    .Some(p) => {
      p.y = i32(20); // written in place
    },
    .None => ()
  );
  assert(b.*.y == i32(20), "no clone was needed");
  match(Rc.try_unwrap(b), .Ok(p) => assert(p.x == i32(10), "the value itself"), .Err(_) => ());
});
export(main);
```

## Sharing a file, a socket or another resource

std's resources are move-only values ([OWNERSHIP_AND_BORROWING.md](./OWNERSHIP_AND_BORROWING.md#move-only-values-and-resources)),
and their methods take `self : &Self`, so a shared one needs no `RefCell`:

- On one thread, `Rc.new(f)` is an `Rc(File)`, and each handle reaches the one file:
  `h.*.read_to_string(&mut s, io)`. The file is closed with the last handle.
- Between threads it is `Arc(Mutex(TcpStream))`. `Watcher`, `TlsStream` and `HttpClient`
  are not `Send` and stay on their thread.
- A type whose clones all reach one resource holds it in an `Rc` field. `HttpServer` does:
  its `serve` future owns one clone of the server, and another clone calls `stop`.

## Cycles

A cycle of `Rc` handles is never freed, because each cell keeps the next one alive, through a
`Box` or a `RefCell` on the way too. Name the back edge with a `Weak` handle:
[WEAK.md](./WEAK.md).

## From a raw pointer

Unsafe code that holds one count of a cell through a raw pointer turns it back into a handle
with `unsafe(Rc.from_raw(p))`, and `Arc.from_raw(p)` for an `Arc`. `p : *T` is the payload's
address, and the handle takes over the count.
