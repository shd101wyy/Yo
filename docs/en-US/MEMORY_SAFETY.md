# Memory Safety

Yo is **designed to be memory-safe by default**: the code you write as a regular user should not be able to dereference a dangling pointer, walk off the end of an array, double-free, or otherwise trigger undefined behavior. The compiler still has holes in this, which are known and are treated as its bugs ([below](#what-this-doesnt-guarantee)). The design has two halves. References are checked at compile time, as in Rust, but their origins are elided in most code, so you rarely write one ([OWNERSHIP_AND_BORROWING.md](./OWNERSHIP_AND_BORROWING.md)). The rest is structural: the operations that cause memory unsafety in C (reading through a raw pointer, address-of, pointer arithmetic, FFI, inline assembly) are compile errors outside `unsafe(...)`. Where static analysis reaches its limit, the checked cells (`RefCell(T)`, `Mutex(T)`) turn a conflicting access into a deterministic panic or a wait instead of silent corruption.

Stdlib internals use raw pointers to build the safe abstractions you call. Each of those operations is written inside `unsafe(...)`, and that marked code is audited as the trusted base. Your code stays clean.

This page describes the safety model from a user's perspective: what you can write, what you cannot, how the stdlib gives you in-place mutation without raw pointers, and how to write `unsafe(...)` for the cases where you genuinely need to (binding a C library, writing your own allocator).

## The Contract

```
Code outside `unsafe(...)` cannot express undefined behavior.
```

That is the design. No proof of it exists, and the cases where the compiler falls short of it are known and listed ([below](#what-this-doesnt-guarantee)). It is enforced by rejecting every raw operation written outside `unsafe(...)` rather than by proving its absence. The model parallels Swift, Go, and Java: a safe surface for users, and a trusted base, mostly in the stdlib, that uses raw memory in marked places only.

## What Safe Code Can Do

Everything you'd expect from a modern general-purpose language:

- **Value types.** `i32`, `bool`, structs, enums, tuples, `Array(T, N)`. A string literal is `&(str, static)`, a view of STATIC string bytes (immortal backing).
- **Heap-managed collections.** `ArrayList(T)`, `HashMap(K, V)`, `HashSet(T)`, `Deque(T)`, `String`. `ArrayList(T)` and `String` are uniquely owned values: a copy is a move or an explicit `.clone()`.
- **Shared ownership.** `Rc(T)` (non-atomic reference counting, single-threaded) and `Arc(T)` (atomic reference counting for cross-thread sharing). A shared payload is read-only through the handle; shared mutation goes through a door such as `RefCell`, `Mutex` or an atomic.
- **Sum / option / result types.** `Option(T)`, `Result(T, E)`, your own `enum`s.
- **Closures and higher-order functions** over safe types.
- **Generics, traits, GADTs.** All of Yo's type-system features.
- **Explicit capabilities and handlers, async/await, comptime.** Full access.
- **In-place mutation.** Via `name : &mut T` parameters — covered below.

This is the default user experience. No `addr_of(...)` calls, no `*(T)` types, no `unsafe(...)` wraps:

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

`for` iterates by value (`(item) => …` calls `.into_iter()` under the hood, which consumes the collection; read one in place with `for(&coll, item => …)`). To change the elements, borrow each one with `for(&mut coll, item => …)`, where an assignment to `item` writes the element in place, or write back with index assignment (`coll(i) = v`).

## What Safe Code Cannot Do

A raw pointer (`*(T)`) is a value like any other: any file may name the type, hold one, store it, return it, compare it and cast it to another pointer type. What needs `unsafe(...)` is **acting on** one, and the other operations the compiler cannot check. Each of the following is error **E1001** outside `unsafe(...)`:

| Raw operation | Example | Safe alternative |
| --- | --- | --- |
| Reading or writing through a pointer | `p.*`, `p.* = v`, `consume(p.* = v)` | indexing, `for(&coll, x => …)`, a `name : &mut T` parameter |
| Taking an address | `addr_of(x)` | a `&x` or `&mut x` reference |
| Pointer arithmetic | `p.add(n)`, `p.sub(n)`, `p.offset_from(q)` | indexing on `ArrayList(T)` / `Array(T, N)` |
| A call that passes a raw pointer: the callee's declared signature takes a type that exposes `*(T)` | `read_at(p, n)`, `drop_in_place(p)` | an API over collections and references |
| A C call | `abs(int(-2))` declared by `extern "c"` or `c_include` | a stdlib wrapper (`std/sys`, `std/fs`) |
| Making a function value of a C function | `f := C.toupper`, `apply(C.toupper, n)` | a Yo function that checks its arguments and makes the call |
| Inline assembly | `asm("nop")` | none |
| Reading a union member | `u.x`, `{ x } := u` | an `enum` with `match`: a union does not record which member was written, and reading another member's bytes as a `bool`, enum or reference is undefined. Constructing a union and writing a member stay legal |
| Claiming `Send` or `Sync` by hand | `unsafe(impl(T, Send()))` | the compiler derives both from the type's structure |
| An impl of `CloneInto`: it is given uninitialized memory, and `Box.clone` uses it as a value | `unsafe(impl(T, CloneInto(...)))` | an impl of `Clone`, which gives `CloneInto` |

The principle: **code outside `unsafe(...)` can hold a pointer but never look through it.** So every path from a pointer's origin to a read crosses a marked place, in a function that can vouch for the pointer.

**A type exposes `*(T)` by what a caller can name, never by its layout.** A pointer exposes one, and so does an `Option`, tuple, array or enum payload of one, and a struct with such a field whose name does not start with `_`. A struct whose pointer fields are all private exposes nothing, because only its own module can put a pointer in it: `ArrayList(T)`, `JoinHandle(T)`, the prelude's `Io` and `Allocator`, and your own handle types pass through any signature with no wrap. A parameter typed by a type parameter exposes nothing, whatever it is instantiated with.

**The compiler does not follow a raw pointer, private or not.** A module that writes `unsafe(...)` promises that no sequence of calls from code without `unsafe(...)` makes its public API read, write or free through a pointer whose target is gone. A value that points into storage it does not own therefore does one of three things:

- It holds a reference to its owner, `_owner : &(Owner, p)` with `p` an origin parameter of the type (or `_owner : &Owner`), and the borrow checker judges every place it goes.
- It checks a generation on every use.
- It is built by a function that takes the raw pointer, so that the caller's `unsafe(...)` makes the promise.

**Writing a type with a private raw pointer and no origin puts it outside the borrow check.** Nothing warns its user. To keep the type inside, give it an origin parameter and a reference to its owner:

```yo
Num :: struct(_v : Box(i32));

// Outside the check. `View` has a private raw pointer and no origin, so a
// `View` stored or returned past its `Num` compiles and reads freed memory.
View :: struct(_p : *i32);
impl(View, get : (fn(self : &Self) -> i32)(unsafe(self._p.*)));

// Inside the check. `p` is the origin of the `Num` it reads, so storing a
// `NumRef` past that `Num` is E0911 or E0923, and returning one is E0912.
NumRef :: (fn(comptime(p) : Origin) -> comptime(Type))(struct(_num : &(Num, p)));
impl(generic(p : Origin), NumRef(p), get : (fn(self : &Self) -> i32)(self._num._v.*));

impl(
  Num,
  view : (fn(self : &Self) -> View)(unsafe(View(_p : addr_of(self._v.*)))),
  lend : (fn(self : &Self) -> NumRef(self))(NumRef(self)(_num : self))
);
```

## `unwrap` and `expect` State What They Need

`.unwrap()` and `.expect(...)` on an `Option` or `Result` carry the precondition `requires(self.is_some())` (or `is_ok()`), and `.unwrap_err()` and `.expect_err(...)` carry `requires(self.is_err())`. A call whose receiver fails it panics at the caller's line, in every build. The report names the failed precondition, and `expect` and `expect_err` print their message after it: `requires failed: self.is_some(): no scores (at app.yo:7:22)`. The receiver's type already says "this might fail", so handle the failure where you cannot show that it did not happen:

```yo
// Panics when `scores` is empty:
best := scores.max().unwrap();

// Handle it — match:
best := match(scores.max(), .Some(s) => s, .None => i32(0));
// ...or a default / computed fallback:
best := scores.max().unwrap_or(i32(0));
best := scores.max().unwrap_or_else(() => recompute());
// ...or propagate the Option/Result to your caller.
```

## In-Place Mutation: `name : &mut T`

The pattern C/Rust solve with a pointer or `&mut T` is solved in safe Yo with a `&mut T` parameter:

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
  swap(&mut x, &mut y); // the call site lends each place; no raw pointer
  assert(x == i32(2), "swapped");
});
```

A reference (`&T`, `&mut T`) is a value whose type carries its **origin**, the set of places it may point into. It can be a parameter, a local binding, a function result, a struct field, a tuple or `Option` component and a closure capture, and the compiler checks every use, as Rust's borrow checker does: while a reference is live, its place is not written or moved (under `&`) or not accessed except through the reference (under `&mut`), E0911; and a reference never outlives what it points into (E0912, E0923). A collection element, a heap-cell payload, a module-level binding and a value sent to another thread accept no reference. [OWNERSHIP_AND_BORROWING.md](./OWNERSHIP_AND_BORROWING.md) explains moves, copies, references and origins with examples; the built checker's known gaps are under [What This Doesn't Guarantee](#what-this-doesnt-guarantee).

Use cases:

- Stdlib trait methods that mutate (`Hasher.write`, `Iterator.next`) take `self : &mut Self`; the ones that only read (`Clone.clone`, `Display.fmt`, `Hash.hash`, `Debug.debug_fmt`, `ToJson.to_json`, `Error.source`) take `self : &Self`, as in Rust. You write `hasher.write_u64(v)`, `it.next()` — a receiver is written bare; an argument to a `&mut T` parameter is lent with `&mut`, as in `value.hash(&mut hasher)`.
- Your own mutation helpers (`swap`, `increment`, `clear`, ...) take `name : &mut T`.
- Callback APIs that lend a value for a scope: `Mutex.with_lock(body : Impl(Fn(v : &mut T) -> R))`.

## Stdlib Collections Stay Safe

`ArrayList(T)`, `HashMap(K, V)`, `String`, and friends all carry raw pointers in their internal representation. They are safe to use because the implementation hides the pointer:

1. **No public method has `*(T)` in its signature.** Methods take and return safe types only.
2. **All indexing is bounds-checked.** `s.as_bytes()(i)` on a `str`, `list(usize(0))` stop the program on an index out of bounds, and `list.get(i)` returns an `Option(&T)` that is `.None`. The pointer arithmetic that backs them lives inside `unsafe(...)` blocks with verified bounds invariants.
3. **No raw construction.** You can't build an `ArrayList(T)` with an arbitrary pointer; the constructors are safe.

The language also closes the **dangling-view hole** that other languages with raw-pointer abstractions have to manage by hand, by construction:

- **A string view is a reference.** A literal is `&(str, static)`, a view of **static** bytes that no heap buffer backs, and a range `&s(a..b)` of a string view `s` is a `&str` with the origin of `s`, so it cannot outlive what `s` borrows (a range of a literal stays static).
- **A range of a collection is a borrow of it.** `&list(usize(1)..usize(3))` is a `&[T]` over the list's own elements with the origin of `list`: while it is live a `push` is E0911, and it cannot outlive the list. A range of a `String` is a `str` place in the same way. `.to_owned()` makes an independent copy.
- **Element access lends, never hands out raw pointers.** `xs.get(i)` returns `Option(&T)`, a reference whose origin is `xs`: while it is live the list is frozen, so no `push` can reallocate under it. `xs.get(i).copied()` copies a `Copy` element out, `xs.get(i).cloned()` clones any other (an `Rc` clone is a second handle to the same cell, which survives the container's growth/realloc), and `xs(i) = v` or `xs.get_mut(i)` writes in place. No safe expression yields a raw pointer into a container's buffer, and a reference into it freezes the container, so growth invalidation is inexpressible.

The walkthrough of these rules is in [OWNERSHIP_AND_BORROWING.md](./OWNERSHIP_AND_BORROWING.md#element-access-and-iteration); you don't need to know them to write safe code — the compiler rejects the dangerous shapes.

## Explicit Allocators

An explicit allocator decides **where** a block lives. Ownership still decides **when** it dies. An object placed by an explicit allocator is released the moment its owner drops it (an `Rc` or `Arc` cell with its last handle), exactly like any other object, and the release is routed back to the allocator that made it: every block carries its owner in a 16-byte prefix, so there is no way to free it into the wrong allocator.

```yo
{ ArrayList } :: import("std/collections/array-list");

Point :: struct(x : i32, y : i32);

a := Allocator.global(); // or any other `Allocator` value, such as your own
p := Rc.new(Point(x : i32(3), y : i32(4)), alloc : .Some(a)); // placed in `a`
xs := ArrayList(i32).new(alloc : .Some(a)); // the buffer lives in `a`
ys := ArrayList(i32).new(); // no argument: the global allocator
```

- **Global by default, placement by argument.** A creation with no allocator argument goes to the global allocator, so what a call does never depends on its caller. `Box.new`, `Rc.new` and `Arc.new` take `alloc : .Some(a)`, and so do the containers' `new` / `with_capacity`; `clone_in(a)` places a copy. Every growth of a buffer stays with the allocator it was created in. Interpolated strings, closure environments and the runtime's own bookkeeping are global, and so is a task's state machine unless `io.spawn(f, alloc : .Some(a))` places it.
- **Passing placement on is safe code.** `Allocator`, `Option(Allocator)` and a struct holding one are opaque handles: any code may declare `(alloc : Option(Allocator)) ?= .None` and pass it on. Freeing a block (`a.free(p, align)`) passes a raw pointer, so it goes inside `unsafe(...)`.
- **Sharing across threads goes through the `Allocator` value.** `Allocator` is two words and `Send`, so one allocator may serve several threads as long as its own callbacks are thread-safe.
- **The allocator must outlive its blocks and its `Allocator` values.** A user-written allocator's state stays valid until every block it handed out is released. `Allocator.from(&STATE)` takes only a module-level state, so the compiler checks that; for `Allocator.from_raw(p)` it does not check that promise (a `Drop` that panics while blocks are live is the backstop). The state must also outlive every `Allocator` value built from it, and stay where it is while one is used. An `Allocator` is stored, pushed and returned like any other value, so the compiler does not check that either: a type that hands out an `Allocator` over its own storage does it in a function that takes the raw pointer (`allocator : (fn(state : *Self) -> Allocator)(unsafe(Allocator.from_raw(state)))`), and the caller's `unsafe(...)` makes the promise. `Io` follows the same rule: `Io.from_raw(ctx, vtable)` is the one way to build an `Io` over a hand-made executor.

std's `FixedBufferAllocator` (`std/heap/fixed-buffer`) places blocks in a buffer you lend it; it panics when it is dropped or reset while a block is live, and when an `Allocator` value outlives it. `StackFallbackAllocator` (`std/heap/stack-fallback`) does the same over a buffer plus a fallback allocator, and counts every block it placed, whichever of the two served it. `FailingAllocator` and `LoggingAllocator` (`std/heap/failing`, `std/heap/logging`) wrap another allocator and have the same two panics. `CAllocator` and `PageAllocator` (`std/heap/system`, `std/heap/page`) have no state, so nothing can outlive them; importing `std/heap/page` on a wasm target is a compile error. `std/heap/pool`'s `MemoryPool(T)` hands out equal slots for one type as raw pointers, so using an item goes inside `unsafe(...)`; dropping the pool while an item is live panics. Other allocators are written against the `Allocator` interface ([EXPLICIT_ALLOCATORS.md](./EXPLICIT_ALLOCATORS.md)).

Calling `Allocator.alloc` / `free` directly works with raw pointers: holding the block is legal anywhere, and reading, writing or freeing it goes inside `unsafe(...)`. The `alloc` argument and `clone_in(a)` need no wrap. The full guide (writing your own allocator, threads, debugging) is [EXPLICIT_ALLOCATORS.md](./EXPLICIT_ALLOCATORS.md).

## Reference Cycles Leak

Reference counting frees a cell when its last strong handle goes, so it cannot
free a cycle: each cell of the cycle keeps the next one's count above zero.
Yo has no cycle collector. As with Rust's `Rc`, a cycle of
strong handles leaks: its cells are never freed and their `Drop` never runs.
`Drop` therefore runs at one deterministic point, the last handle's drop. A leak
is not unsafe: no pointer dangles.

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

The remedy is the one Rust uses. Name the back edge with a `Weak` (or an
`ArcWeak`), a non-owning handle ([WEAK.md](./WEAK.md)). A parent owns its
children through `Rc`, and each child names its parent through a `Weak`.
Dropping the root then frees the whole structure.

Two tools find a cycle you did not mean to build:

- **At run time**, the leak oracles. `yo test --allocator debug` ([below](#yo-test---allocator-debug-leaks-and-heap-misuse-at-run-time))
  lists a test's leaked blocks and fails the test. A program whose root declares
  `Debug` or `Tlsf` with `report_at_exit : true`
  ([Explicit Allocators](EXPLICIT_ALLOCATORS.md#the-process-heap-global_allocator))
  prints the count at exit:

  ```text
  heap: peak 448.0 B of 1.0 MiB, 16 allocations, live at exit: 2 blocks / 96 bytes
  ```

- **At compile time**, the `Acyclic` marker. `T <: Acyclic` holds when no cycle
  of strong edges is reachable from a value of `T`, and a `Weak` edge does not
  count. A `where(T <: Acyclic)` bound is how an API promises that its values
  cannot hold a leaking cycle. The marker is derived from the type's
  structure and cannot be declared ([WEAK.md](./WEAK.md#the-acyclic-marker)).

## Escape Hatch: `unsafe(...)`

When you genuinely need raw pointers — binding a C library, writing a custom allocator, implementing a new collection — write the raw operation inside `unsafe(...)`. Any file may:

```yo
{ memcpy } :: import("std/libc/string");

copy_bytes :: (fn(dst : *u8, src : *u8, n : usize) -> unit)({
  // SAFETY: the caller passes two live, non-overlapping blocks of `n` bytes.
  unsafe(memcpy((*void)(dst), (*void)(src), n));
});
```

Its callers wrap the call too, because its signature takes raw pointers: `unsafe(copy_bytes(d, s, n))`. The signature is the mark, so there is no `unsafe fn` to forget. Give the raw work a safe signature (references, collections, a struct with private pointer fields) and its callers write no wrap.

**The region is what is written between the parentheses.** A caller's `unsafe(...)` never admits a raw operation in the body of the function it calls, a generic one included. A function whose body contains `unsafe(...)` is an *unsafe function*: `yo unsafe-report` lists it, and its contract is checked at run time.

`unsafe(...)` does not turn the borrow checker off. A reference made through a raw pointer (`x := unsafe(&mut p.*)`) is not tracked, since the pointer has no owner the checker could hold. Two `&mut` references to one place made from one pointer, `f(unsafe(&mut p.*.b), unsafe(&mut p.*.b))`, are accepted too: that they are never used as if each were the only one is part of what `unsafe(...)` promises. So is this: **while a function that was given a `&T` runs, nobody writes that place by another way**, except what lies in an `UnsafeCell` (`Cell`, `RefCell`, `Mutex`, the atomics of `std/sync/atomic`). Without `unsafe(...)` the compiler refuses each such write (E0910, E0911, E0916). Every other reference is checked as in any code: a reborrow through a reference (`r := &a.*`, `r := &mut a.*`, `r := &a.*.field`) borrows `a`, and a write through `a` while `r` is live is E0911.

The compiler uses that promise: it passes a small `&T` as a copy of the value. In this program the callee writes the place through a raw pointer while it holds the `&`, so what `read_after` sees depends on the size and the shape of `P`. It is a bug of the program, and a check that `yo check --report` calls `proved` may fail in it:

```yo
P :: struct(a : usize);
read_after :: (fn(r : &P, p : *P) -> usize)({
  unsafe((p.*).a = usize(9)); // wrong: `r` names the same place
  r.a
});
main :: (fn() -> unit)({
  mut(x) := P(a : usize(5));
  p := unsafe(addr_of(x));
  _out := unsafe(read_after(&x, p)); // 5 or 9
});
export(main);
```

## `unsafe(...)`: What Goes Inside

| Operation                   | Example                                                            |
| --------------------------- | ------------------------------------------------------------------ |
| Pointer dereference (read)  | `unsafe(p.*)`                                                      |
| Pointer dereference (write) | `unsafe(p.* = v)`                                                  |
| A borrow through a pointer  | `r := unsafe(&p.*)`                                                |
| `consume(p.* = v)`          | `unsafe(consume(p.* = v))`                                         |
| Destroying a value in place | `unsafe(drop_in_place(p))`                                         |
| Pointer arithmetic          | `unsafe(p.add(n))`, `unsafe(p.sub(n))`, `unsafe(p.offset_from(q))` |
| Extern "c" function call    | `unsafe(strlen(cstr))`, `unsafe(memcpy(dst, src, n))`              |
| A C function as a value     | `f := unsafe(C.toupper)`                                           |
| Taking an address           | `unsafe(addr_of(x))`                                               |
| Passing a pointer on        | `unsafe(read_at(p, n))`                                            |
| A `Send` or `Sync` claim    | `unsafe(impl(T, Send()))`                                          |
| An impl of `CloneInto`      | `unsafe(impl(T, CloneInto(...)))`                                  |

The wrap is a **compile-time marker only** — it lowers to its inner expression at codegen time, so there's no runtime cost. `yo unsafe-report` points at the exact line where unsafety happens, and reviewers grep for `unsafe(` and see every site that can cause undefined behavior.

Two more rules keep the mark honest:

- **An `unsafe(...)` that wraps no raw operation is an error (E1002).** Otherwise the mark would name functions that hold nothing unsafe. A wrap in a generic body or in a trait's default body is not judged, because one instance may need it and another not.
- **A trait `impl` for a type that exposes `*(T)` contains no `unsafe(...)` (E1003).** A generic caller reaches the member through the trait and cannot be marked, so the member may not read through the pointer. Make the pointer field private, or put the work in an inherent method.

`yo fix <path> --unsafe-wraps` wraps every raw operation written outside `unsafe(...)` and removes every empty wrap. Run it until it reports nothing. It sees the platform arms of one target, so run it with `--target <triple>` for each other target your code has arms for.

**The rule holds in every module, a dependency's too.** A fetched dependency with an unwrapped raw operation is E1001 in your build, and the diagnostic names the package and its version. The repair is a release of that package: update to one that has it, or depend on a local copy (`{ path = "..." }` in `yo.toml`) and wrap the operations there. `yo fix` never writes into the package store.

Operations that need no wrap (a pointer is just data until something reads through it):

- Naming `*(T)` in a parameter, a field or a return type
- Holding a raw pointer, storing it in a struct field, returning it (`xs.ptr()`)
- Pointer comparison: `p == q`, `p < q`, etc. (Eq/Ord impls on `*(T)`, address identity)
- Pointer type casts: `(*u8)(p)`
- `extern(...)` / `c_include(...)` _declarations_ (a _call_ needs wrapping, and so does a C function used as a value)
- A call through a function value, whichever function it holds, unless its signature takes a raw pointer

A raw-pointer value (`*T`, `?*T`) carries no origin: it is the unsafe
boundary, not a loan. Binding, passing, storing or returning one freezes
nothing, and a struct that holds one is not a holder — an `Rc` around it
is fine. What a nominal still carries is the origins of its **type
arguments**: `HashMap(K, &T)` and `Deque(&T)` are rejected (E0909) because
the origin sits in the type argument, not in a pointee; `ArrayList(&T)` —
whose `_ptr : ?*T` is a raw pointer — and `Box(&T)` — whose `_cell : *T` is
one too — carry `T`'s origins through their type argument, as a field would,
and an origin under an `UnsafeCell` is invariant (below). Dereferencing a raw pointer is unsafe code's
promise, never the checker's.

### Destroying a value in place: `drop_in_place`

`drop_in_place(p : *(T))` is the prelude's in-place destructor, Rust's `ptr::drop_in_place`: it runs the `Drop` impl of the value `p` points at and releases everything that value owns, without moving it out. Afterwards the slot holds dead bytes: do not read it or drop it again; initialize it with `unsafe(consume(p.* = v))` or free it. A collection uses it on the elements it owns through a raw buffer:

```yo
{ free } :: import("std/libc/stdlib.yo");

destroy_one :: (fn(slot : *String) -> unit)({
  // SAFETY: `slot` holds a live String this function owns.
  unsafe(drop_in_place(slot));
  unsafe(free(.Some((*void)(slot))));
});
```

Its body is the intrinsic `__yo_drop_in_place(p)`, which std keeps internal. Like a dereference, it is a raw operation: on a field (`__yo_drop_in_place(addr_of(h.xs))`) it would leave the field readable after its buffer is freed. The drop the compiler inserts where an owner's life ends has no source spelling at all.

### Writing through a shared borrow: `UnsafeCell`

A value reached through a `&` is read-only. The one exception is the payload of the prelude's `UnsafeCell(T)`, Rust's `UnsafeCell<T>`. Every type whose `self : &Self` methods change its own state (`Cell`, `RefCell`, `Mutex`, `RwLock`, `OnceLock`) holds one. A write through a `&` path that does not pass through an `UnsafeCell` is undefined behavior. `c.get()` hands out a `*T` to the payload, `UnsafeCell(T).raw_get(p)` does the same from a `*UnsafeCell(T)`, and `get_mut()` and `into_inner()` need no unsafe code:

```yo
{ assert } :: import("std/assert");

Counter :: struct(_n : UnsafeCell(i32));
impl(
  Counter,
  bump : (fn(self : &Self) -> unit)({
    p := self._n.get();
    // SAFETY: a `Counter` is not `Sync` (its `UnsafeCell` is not), and no
    // reference to the count is handed out.
    unsafe(consume(p.* = (p.* + i32(1))));
  }),
  count : (fn(self : &Self) -> i32)(unsafe(self._n.get().*))
);

main :: (fn() -> unit)({
  c := Counter(_n : UnsafeCell.new(i32(0)));
  c.bump();
  c.bump();
  assert(c.count() == i32(2), "both writes reached `c`");
});
export(main);
```

The compiler knows interior mutability by this type alone, wherever it stands: in a field, a variant payload, an array element or a `Box`. A `&T` of a type that holds an `UnsafeCell` in its own storage is passed as the caller's address, so `get` reaches the caller's cell. An `UnsafeCell` is not `Sync`, so a type holding one is shared across threads only by declaring `impl(T, Sync())` for its own synchronization. A reference in its payload is checked, not walled: the origin it carries is invariant, as one under a `&mut` pointee is. A `&` lend of a value holding the cell fixes the origin its type spells, so storing a reference from outside that origin is E0923, and when the origin is elided (`Cell(Option(&i32))`) the places a store joins are held by the cell's owner, so a use after one of them died is E0911. A returned cell must spell the origin it holds (E0923), and the positions that take no origin (a module-level binding, a thread, `extern`) still reject it (E0909). `Cell(T)` (`std/sync/cell`) is a newtype over an inline `UnsafeCell(T)`, and `Mutex(T)`, `RwLock(T)` and `OnceLock(T)` (`std/sync`) keep their payload in an `UnsafeCell` too, so a reference in any of them is invariant in the same way.

## `// SAFETY:` Comments

When you write `unsafe(...)`, you're claiming a specific contract holds. Document it:

```yo
match(
  self._ptr,
  // SAFETY: the clause `requires(self.has_index(&idx))` is idx < self._length;
  // _ptr points at the buffer that self owns, alive while self is.
  .Some(_ptr) => unsafe(_ptr.add(idx)),
  .None => panic("ArrayList: index on empty list")
)
```

`yo unsafe-report` picks up `// SAFETY:` comments within ~8 lines preceding an `unsafe(...)` site and shows them in the report. The convention is the stdlib's: every non-obvious unsafe site has a comment explaining why the contract holds.

## The Audit Tools

### `yo unsafe-report [path]`

Lists every unsafe-related construct under a path. For a package with this one module:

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

The classification (extern-call / deref / arith / addr-of / other) and top-callees summary turn the report into an audit inventory: an auditor scanning a release can see which C functions are the highest-volume callees, which `unsafe(...)` sites are pointer ops vs FFI, and which sites have explicit SAFETY: justifications.

The report also lists the **unsafe functions**: each function whose body contains `unsafe(...)`, with its contract and its number of sites, and the count per module.

Useful flags:

- `--json` — machine-readable output (for CI scripts or dashboards).
- `--write-baseline` — write the counts to `unsafe-baseline.tsv`.

### `unsafe-baseline.tsv`: a module is safe until a line says otherwise

`yo build` holds each module of your package to its line in `unsafe-baseline.tsv`, beside `yo.toml`: `<module>`, a tab, and the number of unsafe functions it may have. A module that the file does not list has 0, also when there is no file. So the first `unsafe(...)` in a module fails the build until a line is added, and a reviewer sees that line in the diff:

```text
error: the unsafe functions of 1 module(s) rose above the unsafe baseline (RV-1, VERDICTS-112):
  src/main.yo: 2 unsafe function(s), /home/me/app/unsafe-baseline.tsv allows 0
```

`yo unsafe-report . --write-baseline` writes the file. A dependency's modules are held by that package's own build.

### Other lints

- `yo public-safe-report [path]` — flags public stdlib APIs that leak `*(T)` in their signatures. Used to keep the safe surface clean as the stdlib evolves.

### `yo test --allocator debug`: leaks and heap misuse at run time

The unsafe surface can still free a block twice, free a pointer it never allocated, write through a dangling pointer or forget a block. `yo test --allocator debug` runs each test binary on a tracking allocator over its heap (the C library's, or the one the test file declares) that catches these on every platform, including the ones where AddressSanitizer is unavailable:

- **A double free, or a free of a pointer it never handed out, aborts** with `debug allocator: double free: free of block #N (S bytes), already freed`, or with the pointer named. The allocator looks a pointer up in its own table before it reads anything around it, so a bad pointer never crashes the check itself.
- **A freed block is poisoned and quarantined** instead of reused (up to 64 MiB of freed payload; the most recently freed block always stays, whatever its size). A write through a dangling pointer is reported when the block leaves the quarantine or at exit: `block #N (S bytes) was written after it was freed (first changed byte at offset K)`. Once a block has left the quarantine its memory is back with the system, so a second free of it is reported as a pointer the allocator `did not hand out (or whose block already left the quarantine)` rather than as a double free.
- **Fresh blocks are filled with `0xAA`**, so a read of memory nobody initialized shows a recognizable pattern rather than a lucky zero.
- **The exit report lists every leaked block.** It always prints `debug allocator: peak …, N allocations, live at exit: B blocks / S bytes`. Module globals are never dropped, so a block still reachable from one (a conservative scan whose roots are the module globals the program's start-up registers, and of what they reach) is counted as `still reachable from module globals or runtime state`, not leaked. Up to 32 leaked blocks follow, by allocation number. When `main` returned normally and a block leaked, the process exits with status 23 and `leak check failed`.
- **Some exits list the live blocks without judging them.** An `exit()` from inside the program skips every drop. A thread the program started (`Thread.spawn` or a pool worker) that is still running owns blocks only its stack reaches, which the scan cannot see: the report first waits up to one second for the program's threads to finish (by then the pool has told its idle workers to stop), and if one is still running it says so and does not judge. `YO_DEBUG_ALLOC_VERDICT=0` turns the verdict off.
- **`yo test --allocator debug` fails a test that leaks.** Each test runs in its own process, so a test whose body returns with a block still live fails as `Memory leak detected`. `YO_TEST_LEAK_VERDICT=0` stages this verdict off too (the runner passes it to the test binary as `YO_DEBUG_ALLOC_VERDICT=0`), and a `pragma(Pragma.NeedsLeakVerdict)` file runs under `--allocator debug` even where no AddressSanitizer binary is built.

A block is named by its allocation number; set `YO_DEBUG_ALLOC_TRAP=<n>` and the program aborts at allocation `n`, so a debugger shows where it came from (single-threaded programs number their allocations deterministically). The allocator does not check that a free names the block's size, and it records neither allocation sites nor type names.

Outside `yo test`, a program checks its own heap by declaring `Debug` (`std/heap/debug`, [Explicit Allocators](EXPLICIT_ALLOCATORS.md)) in its root. It is a different allocator from the tracker above: it keeps no table and no quarantine, and finds a double free or a foreign pointer from a check word in each block's header (`heap.Debug: a block was freed twice`, `heap.Debug: free of a pointer it never handed out`), so a pointer into unmapped memory, or a block whose memory the backing heap has reused, can fault before the message. It counts blocks and can print a report line at exit, but it never calls a block a leak and never changes the exit status.

## FFI

Any file may declare `extern(...)` or `c_include(...)`; the call is what goes inside `unsafe(...)`. To call a C function:

1. **Preferred:** call an existing stdlib wrapper (`std/sys/*`, `std/fs`, `std/libc/*`, `std/net`, etc.).
2. **If no wrapper exists:** create a new file, declare the extern there, wrap each call site in `unsafe(...)`, and give your project safe functions over it.

Both declaration forms evaluate to a module value — bind it, select or rename members, or take the glob; a bare declaration statement is the glob. See [FFI.md](FFI.md).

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

The consuming file writes no wrap. It imports the `my_ffi.yo` above, so it needs it beside it (a block that reads a companion file is not checked on its own):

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

Same workflow as writing FFI bindings in Swift or Go.

## Integer Overflow

**Integer overflow in `+`, `-`, `*`, and unary negation ABORTS with a diagnostic** — it never wraps silently and it is never undefined behavior. The same holds for division/remainder by zero (including `MIN / -1`) and for shift counts at or beyond the operand's width. Every message carries the source location; the abort is deterministic at every optimization level.

```yo
x := i32(2147483647); // i32 max
y := (x + i32(1)); // aborts: "integer addition overflow (at file:line:col)"
```

This is the runtime match of comptime's behavior, which already rejects overflowing constant expressions at compile time.

**Arithmetic that wraps BY DESIGN** — hash mixing, sequence counters, checksums — uses the explicit wrapping methods:

```yo
h := state.wrapping_add(v); // two's-complement wrap, never traps
h := state.wrapping_mul(prime);
d := state.wrapping_sub(inc);
```

For the *failure-is-a-result* style there are the checked methods: `i32(1).checked_add(i32(2))` is `.Some(3)`, `i32.MAX.checked_add(i32(1))` is `.None`. Saturating variants clamp (`saturating_add`), and **float→integer casts saturate** — out-of-range values become the target's MIN/MAX and `NaN` becomes `0` — instead of being undefined.

## What This Doesn't Guarantee

The safety model is honest about its scope:

- **It prevents UB.** It does not prevent logic errors, panics, infinite loops, or resource exhaustion. `panic("...")` still terminates the program; an unbounded `while(true, ...)` still hangs.
- **It applies to your code.** Stdlib bugs can still cause UB, since the stdlib uses raw pointers internally. The mitigation is audit, fuzz testing, and the `yo unsafe-report` inventory — the same approach Swift, Go, and Java take for their unsafe internals.
- **FFI is the caller's problem.** Calling a C function with the wrong argument types or violating its precondition contract is UB at the C level. The `unsafe(...)` wrap around extern calls is the per-site review marker; it doesn't validate the contract.
- **Data races across threads** are handled by `Send` / `Sync` / `Arc(T)`, not by this model. They're orthogonal.
- **Leaks are not prevented.** A reference cycle leaks ([above](#reference-cycles-leak)); the `yo test --allocator debug` oracle finds it.
- **The borrow checker has known holes.** The rules on this page are the design. Safe programs are known that the built checker accepts and that read freed memory, free twice or race; each is an open issue of the highest severity. Such a program is a compiler bug, not a caveat of the model: do not rely on its being accepted, and run tests under `--sanitize address` when a change leans on the borrow rules.
- **Inside `unsafe(...)`**, all bets are off — that's the point of the marker. You accept audit responsibility for what you wrap, and for the state it relies on: a public pointer field or a writable global can be changed by code with no `unsafe(...)`.

The framing: **the rules are designed so that code outside `unsafe(...)` cannot violate memory safety. Known holes are listed as S1 issues in the repository's `issues/`, and no proof exists. The unsafe surface is the marked functions — primarily the stdlib's — which `yo unsafe-report` lists and each package's baseline counts.**

## Further Reading

- [OWNERSHIP_AND_BORROWING.md](./OWNERSHIP_AND_BORROWING.md) — ownership, moves, copies, `&`/`&mut` references and their origins.
- `docs/en-US/FFI.md` — raw pointers and C interop; its pointer / unsafe sections cross-reference this page.
