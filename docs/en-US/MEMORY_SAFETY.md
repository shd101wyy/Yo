# Memory Safety

Yo is **memory-safe by default**. The code you write as a regular user cannot dereference a dangling pointer, walk off the end of an array, double-free, or otherwise trigger undefined behavior. The guarantee has two halves. References are checked at compile time, as in Rust, but their origins are elided in most code, so you rarely write one ([OWNERSHIP_AND_BORROWING.md](./OWNERSHIP_AND_BORROWING.md)). The rest is structural: the constructs that cause memory unsafety in C (raw pointers, address-of, pointer arithmetic, FFI, inline assembly) are simply unavailable in safe code. Where static analysis reaches its limit, the checked cells (`RefCell(T)`, `Mutex(T)`) turn a conflicting access into a deterministic panic or a wait instead of silent corruption.

Stdlib internals use raw pointers to build the safe abstractions you call. That code opts into a per-file unsafe-capable mode via `pragma(Pragma.AllowUnsafe);` and is audited as the trusted base. Your code stays clean.

This page describes the safety model from a user's perspective: what you can write, what you cannot, how the stdlib gives you in-place mutation without raw pointers, and how to opt into unsafe-capable mode for the cases where you genuinely need to (binding a C library, writing your own allocator).

## The Contract

```
Safe Yo code cannot express undefined behavior.
```

That is the rule. It is enforced by removing UB-capable constructs from the user's vocabulary rather than by proving their absence. The model parallels Swift, Go, and Java: a safe surface for users, a small trusted base in the stdlib that's allowed to use raw memory.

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

This is the default user experience. No pragma needed, no `addr_of(...)` calls, no `*(T)` types, no `unsafe(...)` wraps:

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

Each of the following is a compile error in a file without `pragma(Pragma.AllowUnsafe);`. Each error includes a "use this instead" hint.

| Construct                                                    | Diagnostic (short)                                                               | Safe alternative                                                                                   |
| ------------------------------------------------------------ | -------------------------------------------------------------------------------- | -------------------------------------------------------------------------------------------------- |
| `*(T)` type expression in a parameter, field, or return      | "raw pointer types are not available in safe code"                               | owned collections (`ArrayList`/`String`), `name : &mut T`, `Rc(T)`/`Arc(T)`, or a stdlib wrapper |
| `addr_of(expr)` address-of                                    | "this expression has type `*(T)`, which is not available in safe code"           | `name : &mut T` parameter, or pass the owned collection                                          |
| Holding a raw pointer VALUE (`it.next()` on a pointer iterator yields `Option(*(T))`) | "Raw pointer values are not available in safe code"                       | `for(&coll, x => …)` (read) or `for(&mut coll, x => …)` (in place) borrows an element for the loop; iterator combinators (`count`, `map`) stay available |
| An API that hands out storage hands it out as a raw pointer (`s.ptr()`, `xs.ptr()`) | "Raw pointer values are not available in safe code"            | Read or copy the bytes through the safe API (`len()`, indexing, `s(a..b)`), or borrow a slice (`&mut [u8]`, `unsize(&mut buf)`); raw views are stdlib-internal plumbing |
| `unsafe(...)` call                                           | "`unsafe(...)` is not available in safe code"                                    | Use the stdlib's safe API, or add `pragma(Pragma.AllowUnsafe);` if you genuinely need raw ops      |
| `asm(...)` block                                             | "inline assembly is not available in safe code"                                  | Same                                                                                               |
| `extern(...)` / `c_include(...)` declaration                 | "extern FFI declarations are not available in safe code"                         | Call a stdlib wrapper (e.g., `std/sys`, `std/fs`)                                                  |
| Pointer arithmetic (`.add(n)`, `.sub(n)`, `.offset_from(q)`) | "pointer arithmetic requires raw pointers, which are not available in safe code" | Indexing on `ArrayList(T)` / `Array(T, N)`                                                         |
| `consume(p.* = v)` on a pointer                              | "`consume` on a pointer deref requires raw pointers"                             | Use `:=` for ownership transfer of safe types                                                      |
| `__yo_drop_in_place(p)`, the in-place destructor intrinsic   | "`__yo_drop_in_place(...)` is not available in safe code"                        | `drop(x)` ends a value early: it moves `x` in, so a later use is an error. Destroying a slot owned through a raw pointer is `drop_in_place(p)`, under the pragma |
| Reading a `union(...)` member (`u.x`, `{ x } := u`)           | "Reading union member `x` of `U` requires `pragma(Pragma.AllowUnsafe);` in this file" | an `enum` with `match`: a union does not record which member was written, and reading another member's bytes as a `bool`, enum or reference is UB. Constructing a union and writing a member stay legal |

The principle: **anything that could let a user write UB is gated.** If the user can't construct a raw pointer, they can't dereference one — full stop.

The prelude's `Io`, `Allocator`, `JoinHandle(T)` and `ScopedJoinHandle(T)` are opaque handles: a safe file may name them as parameter types, so `fn(h : JoinHandle(i32), io : Io)` and `fn(hs : &ArrayList(JoinHandle(i32)))` compile without the pragma. A type that holds any other raw pointer is rejected as a parameter, and so is a handle whose task returns one.

## The Optimistic Panic Vocabulary: `unwrap` Is Banned in Safe Code

`.unwrap()`, `.expect(...)`, `.unwrap_err()`, and `.expect_err(...)` on an `Option`/`Result` are **compile errors in safe files**. The receiver's type already says "this might fail"; the call throws that information away and aborts the program on the failure case. Handle the failure instead:

```yo
// COMPILE ERROR — the None case is unhandled:
best := scores.max().unwrap();

// Handle it — match:
best := match(scores.max(), .Some(s) => s, .None => i32(0));
// ...or a default / computed fallback:
best := scores.max().unwrap_or(i32(0));
best := scores.max().unwrap_or_else(() => recompute());
// ...or propagate the Option/Result to your caller.
```

This is safe-mode rule D7: a call may not erase a failure the type carries. It is not a ban on aborting — `panic(...)` and `assert(...)` stay legal (deliberate aborts are the author's loud statement, and `assert` is the test infrastructure) — and value-level traps such as bounds-checked indexing stay legal (their failure is a *value* precondition the type never carried; they are the subject of the arithmetic-semantics work, not of this rule).

Exempt: `tests/*.test.yo` (a failed unwrap fails the test loudly — the test doing its job), `pragma(Pragma.AllowUnsafe)` files, and compiler-synthesized code. The standard library follows the same rule as your code: its safe files contain no `unwrap`, and only its `AllowUnsafe` files use one. Comptime contexts are NOT exempt yet: a comptime-known `.None` still emits a runtime unwrap today (there is no CTFE fold), so it would remain a reachable trap.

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
2. **All indexing is bounds-checked.** `s.as_bytes()(i)` on a `str`, `arr.get(i)`, `list(usize(0))` either trap or return `Option(T)` on out-of-bounds. The pointer arithmetic that backs them lives inside `unsafe(...)` blocks with verified bounds invariants.
3. **No raw construction.** You can't build an `ArrayList(T)` with an arbitrary pointer; the constructors are safe.

The language also closes the **dangling-view hole** that other languages with raw-pointer abstractions have to manage by hand, by construction:

- **A string view is a reference.** A literal is `&(str, static)`, a view of **static** bytes that no heap buffer backs, and a range `&s(a..b)` of a string view `s` is a `&str` with the origin of `s`, so it cannot outlive what `s` borrows (a range of a literal stays static).
- **Range operations on collections copy.** `list(usize(1)..usize(3))` and `String` ranges produce an owned value, not a window into the source buffer — there is no heap-backed slice type to dangle.
- **Element access lends, never hands out raw pointers.** `xs.get(i)` returns `Option(&T)`, a reference whose origin is `xs`: while it is live the list is frozen, so no `push` can reallocate under it. `xs.get(i).copied()` copies a `Copy` element out, `xs.get(i).cloned()` clones any other (an `Rc` clone is a second handle to the same cell, which survives the container's growth/realloc), and `xs(i) = v` or `xs.get_mut(i)` writes in place. No safe expression yields a raw pointer into a container's buffer, and a reference into it freezes the container, so growth invalidation is inexpressible.

The walkthrough of these rules is in [OWNERSHIP_AND_BORROWING.md](./OWNERSHIP_AND_BORROWING.md#element-access-and-iteration); you don't need to know them to write safe code — the compiler rejects the dangerous shapes.

## Explicit Allocators

An explicit allocator decides **where** a block lives. Reference counting still decides **when** it dies. An object placed by an explicit allocator is released the moment its last reference goes away, exactly like any other object, and the release is routed back to the allocator that made it: every block carries its owner in a 16-byte prefix, so there is no way to free it into the wrong allocator.

```yo
{ ArrayList } :: import("std/collections/array-list");

Point :: struct(x : i32, y : i32);

a := Allocator.global(); // or any other `Allocator` value, such as your own
p := Rc.new(Point(x : i32(3), y : i32(4)), alloc : .Some(a)); // placed in `a`
xs := ArrayList(i32).new(alloc : .Some(a)); // the buffer lives in `a`
ys := ArrayList(i32).new(); // no argument: the global allocator
```

- **Global by default, placement by argument.** A creation with no allocator argument goes to the global allocator, so what a call does never depends on its caller. `Box.new`, `Rc.new` and `Arc.new` take `alloc : .Some(a)`, and so do the containers' `new` / `with_capacity`; `clone_in(a)` places a copy. Every growth of a buffer stays with the allocator it was created in. Interpolated strings, closure environments and the runtime's own bookkeeping are global, and so is a task's state machine unless `io.spawn(f, alloc : .Some(a))` places it.
- **Passing placement on is safe code.** `Allocator`, `Option(Allocator)` and a struct holding one are opaque handles: a safe file may declare `(alloc : Option(Allocator)) ?= .None` and pass it on. Using the handle's raw words (`a.alloc(n, align)`) still needs the pragma.
- **Sharing across threads goes through the `Allocator` value.** `Allocator` is two words and `Send`, so one allocator may serve several threads as long as its own callbacks are thread-safe.
- **The allocator must outlive its blocks and its `Allocator` values.** A user-written allocator's state stays valid until every block it handed out is released. `Allocator.from(&STATE)` takes only a module-level state, so the compiler checks that; for `Allocator.from_raw(p)` it does not check that promise (a `Drop` that panics while blocks are live is the backstop). An `AllowUnsafe` allocator module whose `ctx` points at its own state also promises that the state outlives every `Allocator` value built from it. In a safe file the compiler keeps such a value inside the scope of the binding it was built from: it is not accepted into any place that outlives that binding, whether by assignment, a store through a reference, a call that can store it through a `&mut` argument (`xs.push(a)`, `set(&mut dst, a)`) or a return. Placing a block with it (`Box.new(v, alloc : .Some(c.allocator()))`) writes no place and is accepted. A state that moves while an `Allocator` built from it is still used is not checked.

std's `FixedBufferAllocator` (`std/heap/fixed-buffer`) places blocks in a buffer you lend it; it panics when it is dropped or reset while a block is live, and when an `Allocator` value outlives it. `StackFallbackAllocator` (`std/heap/stack-fallback`) does the same over a buffer plus a fallback allocator, and counts every block it placed, whichever of the two served it. `FailingAllocator` and `LoggingAllocator` (`std/heap/failing`, `std/heap/logging`) wrap another allocator and have the same two panics. `CAllocator` and `PageAllocator` (`std/heap/system`, `std/heap/page`) have no state, so nothing can outlive them; importing `std/heap/page` on a wasm target is a compile error. `std/heap/pool`'s `MemoryPool(T)` hands out equal slots for one type as raw pointers, so it is used under the pragma; dropping the pool while an item is live panics. Other allocators are written against the `Allocator` interface ([EXPLICIT_ALLOCATORS.md](./EXPLICIT_ALLOCATORS.md)).

Calling `Allocator.alloc` / `free` directly hands out raw pointers, so it needs `pragma(Pragma.AllowUnsafe);`. The `alloc` argument and `clone_in(a)` do not. The full guide (writing your own allocator, threads, debugging) is [EXPLICIT_ALLOCATORS.md](./EXPLICIT_ALLOCATORS.md).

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

## Escape Hatch: `pragma(Pragma.AllowUnsafe);`

When you genuinely need raw pointers — binding a C library, writing a custom allocator, implementing a new collection — opt into unsafe-capable mode with a one-line declaration at the top of the file:

```yo
pragma(Pragma.AllowUnsafe);

// In this file you can now use *(T), &(x), unsafe(...), asm(...),
// extern(...), c_include(...), and pointer arithmetic.
```

Opt-in is **per file**, not per function or per block. The granularity is deliberate: a file with `pragma(...)` accepts audit responsibility for everything in it; you don't sprinkle unsafe through otherwise-safe code. If you find yourself wanting only a small unsafe region, that region usually belongs in its own file (often a thin stdlib-style wrapper).

The pragma adds the raw operations; it does not turn the borrow checker off. A reference made through a raw pointer (`x := &mut p.*`) is not tracked, since the pointer has no owner the checker could hold. Every other reference is checked as in safe code: a reborrow through a reference (`r := &a.*`, `r := &mut a.*`, `r := &a.*.field`) borrows `a`, and a write through `a` while `r` is live is E0911.

Within a privileged file you still write the operations explicitly:

```yo
pragma(Pragma.AllowUnsafe);
{ memcpy } :: import("std/libc/string");

copy_bytes :: (fn(dst : *u8, src : *u8, n : usize) -> unit)({
  // The extern call MUST be wrapped in unsafe(...) — see "Per-Call
  // Audit Marker" below.
  unsafe(memcpy((*void)(dst), (*void)(src), n));
});
```

## `unsafe(...)`: the Per-Op Audit Marker

Inside a privileged file the compiler ENFORCES the `unsafe(...)` wrap on `extern "c"` call sites. Wrapping pointer deref/write/arithmetic is a stdlib CONVENTION that `yo unsafe-report` keys off — not a compile error — so the wrap is how the unsafe surface stays greppable rather than a second gate:

| Operation                   | Example                                                            |
| --------------------------- | ------------------------------------------------------------------ |
| Pointer dereference (read)  | `unsafe(p.*)`                                                      |
| Pointer dereference (write) | `unsafe(p.* = v)`                                                  |
| `consume(p.* = v)`          | `unsafe(consume(p.* = v))`                                         |
| Destroying a value in place | `unsafe(drop_in_place(p))`                                         |
| Pointer arithmetic          | `unsafe(p.add(n))`, `unsafe(p.sub(n))`, `unsafe(p.offset_from(q))` |
| Extern "c" function call    | `unsafe(strlen(cstr))`, `unsafe(memcpy(dst, src, n))`              |

The wrap is a **compile-time marker only** — it lowers to its inner expression at codegen time, so there's no runtime cost. The purpose is audit precision: `yo unsafe-report` can point at the exact line where unsafety happens, instead of just listing the file. Reviewers grep for `unsafe(` and see every UB-capable site.

Operations that are NOT gated (addresses are just data; moving them around doesn't risk UB):

- `addr_of(x)` — taking an address
- Passing `*(T)` to a function
- Storing `*(T)` in a struct field
- Returning `*(T)`
- Pointer comparison: `p == q`, `p < q`, etc. (Eq/Ord impls on `*(T)`, address identity)
- Pointer type casts: `(*u8)(p)`
- `asm(...)` blocks (the `asm` keyword is itself the marker)
- `extern(...)` / `c_include(...)` _declarations_ (only the _call sites_ need wrapping)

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
pragma(Pragma.AllowUnsafe);
{ free } :: import("std/libc/stdlib.yo");

destroy_one :: (fn(slot : *String) -> unit)({
  // SAFETY: `slot` holds a live String this function owns.
  unsafe(drop_in_place(slot));
  unsafe(free(.Some((*void)(slot))));
});
```

Its body is the intrinsic `__yo_drop_in_place(p)`, which std keeps internal. Like a dereference, it is a compile error in a file without the pragma: on a field (`__yo_drop_in_place(addr_of(h.xs))`) it would leave the field readable after its buffer is freed. The drop the compiler inserts where an owner's life ends has no source spelling at all.

### Writing through a shared borrow: `UnsafeCell`

A value reached through a `&` is read-only. The one exception is the payload of the prelude's `UnsafeCell(T)`, Rust's `UnsafeCell<T>`. Every type whose `self : &Self` methods change its own state (`Cell`, `RefCell`, `Mutex`, `RwLock`, `OnceLock`) holds one. A write through a `&` path that does not pass through an `UnsafeCell` is undefined behavior. `c.get()` hands out a `*T` to the payload, `UnsafeCell(T).raw_get(p)` does the same from a `*UnsafeCell(T)`, and `get_mut()` and `into_inner()` need no unsafe code:

```yo
pragma(Pragma.AllowUnsafe);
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

The compiler knows interior mutability by this type alone, wherever it stands: in a field, a variant payload, an array element or a `Box`. A `&T` of a type that holds an `UnsafeCell` in its own storage is passed as the caller's address, so `get` reaches the caller's cell. An `UnsafeCell` is not `Sync`, so a type holding one is shared across threads only by declaring `impl(T, Sync())` for its own synchronization. A reference in its payload is checked, not walled: the origin it carries is invariant, as one under a `&mut` pointee is. A `&` lend of a value holding the cell fixes the origin its type spells, so storing a reference from outside that origin is E0923, and when the origin is elided (`Cell(Option(&i32))`) the places a store joins are held by the cell's owner, so a use after one of them died is E0911. A returned cell must spell the origin it holds (E0923), a `&mut` in a cell's payload is rejected (E0909), and the positions that take no origin (a module-level binding, a thread, `extern`) still reject it (E0909). `Cell(T)` (`std/sync/cell`) is a newtype over an inline `UnsafeCell(T)`, and `Mutex(T)`, `RwLock(T)` and `OnceLock(T)` (`std/sync`) keep their payload in an `UnsafeCell` too, so a reference in any of them is invariant in the same way.

## `// SAFETY:` Comments

When you write `unsafe(...)`, you're claiming a specific contract holds. Document it:

```yo
match(
  self._ptr,
  // SAFETY: idx has been bounds-checked above (idx < self._length);
  // _ptr points at the Rc-managed heap buffer, alive while self
  // holds the Rc.
  .Some(_ptr) => _ptr.add(idx),
  .None => panic("ArrayList: index on empty list")
)
```

`yo unsafe-report` picks up `// SAFETY:` comments within ~8 lines preceding an `unsafe(...)` site and shows them in the report. The convention is the stdlib's: every non-obvious unsafe site has a comment explaining why the contract holds.

## The Audit Tools

### `yo unsafe-report [path]`

Lists every unsafe-related construct under a path:

```
$ yo unsafe-report ./std
Unsafe surface report
=====================

Scanned 148 .yo file(s); 99 declare pragma(Pragma.AllowUnsafe);.
  unsafe(...) sites: 78
    extern-call: 64
    deref:       4
    arith:       2
    addr-of:     7
    other:       1
  asm(...) sites:    0
  extern(...) sites: 20

Top extern callees (by unsafe-wrapped call-site count):
    26  snprintf
    12  memcpy
     8  fwrite
     7  memcmp
     2  memset
     ...

Findings (file:line:col):
  std/collections/array-list.yo:521:24: unsafe(arith) — .Some(_ptr) => unsafe(_ptr.add(pos)),
    SAFETY: assert above bounds `pos < self._length` and the
  ...
```

The classification (extern-call / deref / arith / addr-of / other) and top-callees summary turn the report into an audit inventory: an auditor scanning a release can see which C functions are the highest-volume callees, which `unsafe(...)` sites are pointer ops vs FFI, and which sites have explicit SAFETY: justifications.

Useful flags:

- `--json` — machine-readable output (for CI scripts or dashboards).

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

A block is named by its allocation number; set `YO_DEBUG_ALLOC_TRAP=<n>` and the program aborts at allocation `n`, so a debugger shows where it came from (single-threaded programs number their allocations deterministically). The allocator does not yet check that a free names the block's size (that needs the sized `free` of the allocator interface's next version), and it records neither allocation sites nor type names.

Outside `yo test`, a program checks its own heap by declaring `Debug` (`std/heap/debug`, [Explicit Allocators](EXPLICIT_ALLOCATORS.md)) in its root. It is a different allocator from the tracker above: it keeps no table and no quarantine, and finds a double free or a foreign pointer from a check word in each block's header (`heap.Debug: a block was freed twice`, `heap.Debug: free of a pointer it never handed out`), so a pointer into unmapped memory, or a block whose memory the backing heap has reused, can fault before the message. It counts blocks and can print a report line at exit, but it never calls a block a leak and never changes the exit status.

## FFI

User code cannot declare `extern(...)` or `c_include(...)`. To call a C function:

1. **Preferred:** call an existing stdlib wrapper (`std/sys/*`, `std/fs`, `std/libc/*`, `std/net`, etc.).
2. **If no wrapper exists:** create a new file with `pragma(Pragma.AllowUnsafe);`, declare the extern there, wrap each call site in `unsafe(...)`, and treat the file as part of your project's trusted base.

Both declaration forms evaluate to a module value — bind it, select or rename members, or take the glob; a bare declaration statement is the glob. See [FFI.md](FFI.md).

```yo
// my_ffi.yo
pragma(Pragma.AllowUnsafe);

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

Then in the consuming safe file, which imports the `my_ffi.yo` above and so needs it beside it (a block that reads a companion file is not checked on its own):

```yo ignore
// main.yo  (no pragma)
{ init, compute } :: import("./my_ffi");

main :: (fn() -> unit)({
  match(
    init(),
    .Ok(_) => println("result: ${compute(i32(42))}"),
    .Err(e) => println("init failed: ${e}")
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
- **The borrow checker has known holes.** The rules on this page are the design. The 2026-11-11 audit of the built checker found safe programs that it accepts and that read freed memory, free twice or race; each is an open issue of the highest severity. Such a program is a compiler bug, not a caveat of the model: do not rely on its being accepted, and run tests under `--sanitize address` when a change leans on the borrow rules.
- **Inside `pragma(Pragma.AllowUnsafe);` files**, all bets are off — that's the point of the opt-in. You accept audit responsibility for what's in the file.

The framing: **safe Yo code cannot violate memory safety. The unsafe surface is confined to files that explicitly opt in via pragma — primarily stdlib — which is small, audited per release, and fuzz-tested.**

## Further Reading

- [OWNERSHIP_AND_BORROWING.md](./OWNERSHIP_AND_BORROWING.md) — ownership, moves, copies, `&`/`&mut` references and their origins.
- `docs/en-US/FFI.md` — raw pointers and C interop; its pointer / unsafe sections cross-reference this page.
