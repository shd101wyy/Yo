# Memory Safety

A program is memory-safe when it never reads, writes or frees memory that is not its to touch.
In Yo that is the rule for all code outside `unsafe(...)`. This page says which mistakes the
compiler refuses, which ones stop the program while it runs, how to write the unsafe code that a C
library or an allocator needs, and what is not promised.

If you write no `unsafe(...)`, you need [the first section](#what-holds-outside-unsafe),
[Reference Cycles Leak](#reference-cycles-leak) and [What This Doesn't Guarantee](#what-this-doesnt-guarantee).

## What Holds Outside `unsafe(...)`

Each mistake below is undefined behaviour in C. In Yo it is a compile error, or the program stops
with a message that names the line:

| Mistake | What happens in Yo |
| --- | --- |
| A reference that outlives its value | compile error: E0911, E0912, E0923 |
| Using a value after it was moved, or freeing it twice | compile error: E0901. A value has one owner, and its drop runs once |
| Growing a list while an element of it is borrowed | compile error: E0911 |
| A null pointer | a reference is never null; a value that may be absent is an `Option` |
| Reading a variable before it has a value | compile error: E0404 |
| An index out of bounds | the program stops; `xs.get(i)` returns an `Option` instead |
| Integer overflow, division by zero, a shift by too many bits | the program stops ([below](#checks-that-stop-the-program)) |
| Two conflicting accesses to a shared value | compile error through an `Rc` or an `Arc` (E0919); a panic in a `RefCell`; a wait in a `Mutex` |
| A data race between threads | compile error: E0602, from `Send` and `Sync` ([THREAD_SAFETY.md](./THREAD_SAFETY.md)) |
| Reading or writing through a raw pointer, calling C | compile error outside `unsafe(...)`: E1001 |

The rules for owners and references are in [OWNERSHIP_AND_BORROWING.md](./OWNERSHIP_AND_BORROWING.md).
std's collections use raw pointers inside, each in an `unsafe(...)` of its own, and none of their
methods hands one out without the type saying so.

This is the design, and the compiler's tests hold it to it. It is not a proved theorem: a safe
program that breaks memory is a bug in the compiler, and worth a report.

## Checks That Stop the Program

A check that fails at run time ends the process with a message and the place in your source. It does
so at every optimization level, and no other code can catch it.

**Arithmetic.** `+`, `-`, `*` and negation on integers stop on overflow, division and remainder stop
on zero and on `MIN / -1`, and a shift stops when its count reaches the width of the type:

```yo
x := i32.MAX;
y := (x + i32(1)); // stops: "integer addition overflow (at file:line:col)"
```

Say what you want when overflow is not a mistake:

| You want | Write |
| --- | --- |
| wrap around (a hash, a counter) | `a.wrapping_add(b)`, `wrapping_sub`, `wrapping_mul` |
| an `Option`, `.None` on overflow | `a.checked_add(b)` |
| the nearest value of the type | `a.saturating_add(b)` |

A cast from a float to an integer does not stop the program: a value out of range becomes the type's
smallest or largest value, and `NaN` becomes `0`. (A constant out of range is a compile error.)

**`unwrap` and `expect`.** On a `.None` or an `.Err` they stop the program at the caller's line, and
`expect` adds your text: `requires failed: self.is_some(): no scores (at app.yo:7:22)`. The type
already says that the value may be missing, so handle it where you cannot show that it is there:

```yo
best := scores.max().unwrap(); // stops when `scores` is empty

(safe : i32) = match(scores.max(), .Some(s) => s, .None => i32(0));
or_zero := scores.max().unwrap_or(i32(0));
or_call := scores.max().unwrap_or_else(() => recompute());
```

[ERROR_HANDLING.md](./ERROR_HANDLING.md) shows how to pass the failure on to your caller.

## Reference Cycles Leak

An `Rc` or `Arc` cell is freed with its last handle. In a cycle each cell keeps the next one alive,
so none is ever freed and their `Drop` never runs. Yo has no cycle collector. A leak is not unsafe:
nothing points at freed memory.

```yo
{ RefCell } :: import("std/sync/refcell");

Node :: struct(value : i32, next : Option(Rc(RefCell(Self))));

main :: (fn() -> unit)({
  a := Rc.new(RefCell(Node).new(Node(value : i32(1), next : .None)));
  b := Rc.new(RefCell(Node).new(Node(value : i32(2), next : .Some(Rc.clone(&a)))));
  a.*.with_mut(n => {
    n.next = .Some(Rc.clone(&b)); // a -> b -> a: neither count reaches zero
  });
});
export(main);
```

Give the back edge a handle that does not own, a `Weak` or an `ArcWeak` ([WEAK.md](./WEAK.md)).
Three things help you find a cycle you did not mean to build:

- `yo test` fails a test that leaks ([below](#yo-test---allocator-debug-leaks-and-heap-misuse-at-run-time)).
- A program whose root declares a `Tlsf` or `Debug` heap with `report_at_exit : true`
  ([EXPLICIT_ALLOCATORS.md](./EXPLICIT_ALLOCATORS.md#the-process-heap-global_allocator)) prints what is
  left. For the program above:

  ```text
  heap: peak 96.0 B of 1024.0 KiB, 2 allocations, live at exit: 2 blocks / 96 bytes
  ```

- The bound `where(T <: Acyclic)` admits only types that cannot form such a cycle
  ([WEAK.md](./WEAK.md#the-acyclic-marker)).

## Raw Operations

A raw pointer (`*T`) is a plain value. Any code may name the type, hold a pointer, store it, return
it, compare it and cast it to another pointer type. What the compiler cannot check is **looking
through** one, and that needs `unsafe(...)`.

### `unsafe(...)`: What Goes Inside

Each of these is E1001 outside `unsafe(...)`:

| Operation | Example | In safe code, use |
| --- | --- | --- |
| Reading or writing through a pointer | `unsafe(p.*)`, `unsafe(p.* = v)`, `unsafe(consume(p.* = v))` ([fresh memory](./FFI.md#writing-to-fresh-memory-consume)) | an index, `for(&xs, x => …)`, a `&mut T` parameter |
| A reference made from a pointer | `r := unsafe(&p.*)` | `&x`, `&mut x` |
| Taking an address | `unsafe(addr_of(x))` | `&x`, `&mut x` |
| Pointer arithmetic | `unsafe(p.add(n))`, `unsafe(p.sub(n))`, `unsafe(p.offset_from(q))` | an index, a range |
| Calling a function whose signature takes a raw pointer | `unsafe(read_at(p, n))`, `unsafe(drop_in_place(p))` | an API over collections and references |
| Calling a C function | `unsafe(abs(int(-2)))` | std's wrapper (`std/fs`, `std/net`, `std/sys`) |
| A C function as a value | `f := unsafe(C.toupper)` | a Yo function that makes the call |
| Inline assembly | `unsafe(asm("nop"))` | none |
| Reading a member of a union | `unsafe(u.x)` | an `enum` and `match` |
| Claiming `Send` or `Sync` by hand | `unsafe(impl(T, Send()))` | let the compiler derive it |
| An `impl` of `CloneInto`: it is given uninitialized memory, and `Box.clone` uses it as a value | `unsafe(impl(T, CloneInto(...)))` | an `impl` of `Clone`, which gives `CloneInto` |

`unsafe(...)` costs nothing at run time. It marks the line, so that a reviewer finds each place that
can go wrong.

**What it covers is what stands between the parentheses**, and not the body of a function called
there. So the work inside a function is marked in that function, and a function that takes a raw
pointer is marked at each call too, by its signature:

```yo
{ memcpy } :: import("std/libc/string");

copy_bytes :: (fn(dst : *u8, src : *u8, n : usize) -> unit)({
  // SAFETY: the caller passes two live blocks of `n` bytes that do not overlap.
  unsafe(memcpy((*void)(dst), (*void)(src), n));
});
// a caller writes: unsafe(copy_bytes(d, s, n))
```

Give the raw work a safe signature (references, collections, a struct with private pointer fields),
and its callers write no `unsafe`.

Three rules keep the marks honest:

- An `unsafe(...)` around nothing raw is an error (E1002). One in a generic body is not judged,
  because one instance may need it and another not.
- A trait `impl` for a type that exposes a raw pointer contains no `unsafe(...)` (E1003). A generic
  caller reaches the method through the trait, where nothing could warn it. Make the pointer field
  private, or write an inherent method.
- The rules hold in a dependency too. A package with an unmarked raw operation is E1001 in your build,
  and the message names the package. Take a version that is repaired, or work on a local copy
  (`{ path = "..." }` in `yo.toml`).

`yo fix <path> --unsafe-wraps` adds the missing marks and removes the empty ones. It sees the code of one
target; give it `--target <triple>` for the others.

### Which signatures expose a pointer

A type exposes a raw pointer when a caller can get at one: `*T` itself, an `Option`, tuple, array or
enum payload with one in it, and a struct with such a field whose name does not start with `_`. A
struct whose pointer fields are all private exposes nothing, because only its own module can put a
pointer there. That is how `ArrayList(T)` and `Allocator` pass through any signature. A
parameter of a type parameter `T` exposes nothing, whatever `T` becomes.

### Destroying a value in place: `drop_in_place`

`drop_in_place(p)` drops the value at `p` without moving it out: its `Drop` runs, and all it owns is
freed. Then the slot holds dead bytes. Write a new value there or free it, and neither read it nor
drop it again:

```yo
{ free } :: import("std/libc/stdlib");

destroy_one :: (fn(slot : *String) -> unit)({
  // SAFETY: `slot` holds a live String that this function owns.
  unsafe(drop_in_place(slot));
  unsafe(free(.Some((*void)(slot))));
});
```

### Writing through a shared borrow: `UnsafeCell`

What a `&` reaches is read-only, and the compiler relies on it. The one exception is the inside of an
`UnsafeCell(T)`, which is in the prelude. Every type with `self : &Self` methods that change it holds
one: `Cell`, `RefCell`, `Mutex`, `RwLock`, `OnceLock`.

`c.get()` is a `*T` to the payload, for unsafe code. `c.get_mut()` and `c.into_inner()` need no
`unsafe`, since they have the cell to themselves.

```yo
{ assert } :: import("std/assert");

Counter :: struct(_n : UnsafeCell(i32));
impl(
  Counter,
  bump : (fn(self : &Self) -> unit)({
    p := self._n.get();
    // SAFETY: a `Counter` is not `Sync` (its `UnsafeCell` is not), and no
    // reference to the count is handed out.
    unsafe(p.* = (p.* + i32(1)));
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

An `UnsafeCell` is not `Sync`. A type that holds one and does its own locking says so with
`unsafe(impl(T, Sync()))`, and answers for it.

## What Unsafe Code Must Hold

Inside `unsafe(...)` the compiler believes you. These are the promises it builds on. Break one, and safe
code elsewhere in the program can read freed memory, get a wrong value or crash:

- **A pointer you look through points at a live, initialized value of its type**, aligned for that type,
  and the value there is a valid one: a `bool` is 0 or 1, an enum has one of its variants, a reference
  is not null.
- **No safe function of your module can be made to break that.** No sequence of calls without `unsafe`
  may read, write or free through a pointer whose target is gone. A public pointer field, or a global that
  anyone may write, is state that code without `unsafe` can change.
- **Nobody writes a place that a `&T` names** while that reference is in use, except inside an
  `UnsafeCell`. A `&mut T` is the only way to its place while it is in use.
- **Each value is dropped once.** A bitwise copy through a pointer makes a second owner unless the first
  one is forgotten.
- **What you tell a C function is true**: its parameter types, its lengths, who frees what, and that it
  keeps no pointer to a value that Yo then moves or drops ([FFI.md](./FFI.md)).

The compiler uses the third promise. It passes a small `&T` as a copy of the value, so here the result
depends on the size of `P`. It is a bug of the program, and a contract that `yo check --report`
calls `proved` may fail in it:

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

### The borrow checker does not follow a pointer

`unsafe(...)` does not turn the borrow checker off: every `&` of a named place is checked there as it is
anywhere. But a raw pointer carries no origin. A reference made from one (`x := unsafe(&mut p.*)`) is not
tied to an owner, and two `&mut` bindings made from one pointer are both accepted. To use only one of them at a
time is your promise.

The same holds for your own types. A type with a private raw pointer and no origin is outside the
borrow check, and nothing warns its user. Inside the check is a type with an origin parameter that
holds a reference to its owner:

```yo
Num :: struct(_v : Box(i32));

// Outside the check. A `View` stored or returned past its `Num` compiles and
// reads freed memory.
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

A type that must hold a pointer into storage it does not own, and cannot name its owner, has two other ways:
check a generation number on every use, or be built only by a function that takes the raw
pointer, so that the caller's `unsafe(...)` makes the promise.

### Explicit Allocators

[EXPLICIT_ALLOCATORS.md](./EXPLICIT_ALLOCATORS.md) is the guide. Naming an allocator and passing one on are
safe. Two things are yours to hold:

- **The allocator outlives its blocks and every `Allocator` value made from it**, and its state does not move
  while one is in use. `Allocator.from(&STATE)` takes only a module-level state, so it cannot go wrong. For
  `unsafe(Allocator.from_raw(p))` nothing checks it. std's own allocators over a buffer panic when they are
  dropped while a block is live.
- **A block from `Allocator.alloc` is a raw pointer.** `Allocator.free(ptr, size, align)` needs the size and
  the alignment that it was allocated with.

`Io.from_raw(ctx, vtable)`, an `Io` over an executor of your own, asks the same of `ctx`.

### `// SAFETY:` comments

Write above each `unsafe(...)` why its promise holds. `yo unsafe-report` prints a comment that begins
with `SAFETY:` and stands within eight lines above the site:

```yo
match(
  self._ptr,
  // SAFETY: the clause `requires(self.has_index(&idx))` is idx < self._length;
  // _ptr points at the buffer that self owns, alive while self is.
  .Some(_ptr) => unsafe(_ptr.add(idx)),
  .None => panic("ArrayList: index on empty list")
)
```

## The Audit Tools

### `yo unsafe-report [path]`

Lists every unsafe construct under a path, and every **unsafe function**, a function with `unsafe(...)` in
its body. For a package with this one module:

```yo
// src/ascii.yo
{ toupper } :: c_include("<ctype.h>", toupper : (fn(c : i32) -> i32));

upper :: (fn(b : u8) -> u8)(
  // SAFETY: toupper is defined for 0..=255, every value of a u8.
  u8(unsafe(toupper(i32(b))))
);
export(upper);
```

```text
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

`--json` prints the same for a program to read.

### `unsafe-baseline.tsv`: a module is safe until a line says otherwise

`yo build` holds each module of your package to its line in `unsafe-baseline.tsv`, beside `yo.toml`: the
module, a tab, and the number of unsafe functions it may have. A module without a line may have none, and
so may every module when there is no file. So the first `unsafe(...)` in a module fails the build until
somebody adds a line, and a reviewer sees that line in the diff:

```text
error: the unsafe functions of 1 module(s) rose above the unsafe baseline:
  src/main.yo: 2 unsafe function(s), /home/me/app/unsafe-baseline.tsv allows 0
```

`yo unsafe-report . --write-baseline` writes the file. A dependency's modules are held by that package's
own build.

### `yo public-safe-report [path]`

Lists the public functions whose signature exposes a raw pointer. A library uses it to keep its safe
surface clean.

### `yo test --allocator debug`: leaks and heap misuse at run time

`yo test` runs each test under AddressSanitizer where the platform has it, and fails a test that leaks.
`yo test --allocator debug` works on every platform. It runs each test binary on a tracking allocator over
its heap, and finds:

- **A double free, or a free of a pointer it never handed out.** The program aborts with
  `debug allocator: double free: free of block #N (S bytes), already freed`, or with the pointer.
- **A write through a dangling pointer.** A freed block is filled with a pattern and held back for a while
  (up to 64 MiB of them). A change in it is reported when it is let go or at exit:
  `block #N (S bytes) was written after it was freed (first changed byte at offset K)`.
- **A read of memory nobody wrote.** New blocks are filled with `0xAA`, so the value is easy to recognize.
- **A leak.** A test whose body returns while a block is live fails with `Memory leak detected`, and up to 32
  leaked blocks are listed. A block that a module-level value still reaches is counted apart and is not a
  leak.

A block is named by the number of its allocation. Set `YO_DEBUG_ALLOC_TRAP=<n>`, and the program aborts at
allocation `n`, so that a debugger shows where it came from.

Two cases are listed and not judged: a program that calls `exit()`, which runs no drop, and one whose threads
still run a second after `main` returned. `YO_TEST_LEAK_VERDICT=0` turns the verdict off for `yo test`, and
`YO_DEBUG_ALLOC_VERDICT=0` for a test binary you start yourself. The allocator does not check the size
that a free names.

A program checks its own heap by declaring `Debug` as its global allocator
([EXPLICIT_ALLOCATORS.md](./EXPLICIT_ALLOCATORS.md#the-process-heap-global_allocator)). That is a lighter
allocator with no table and no quarantine. It finds most double frees and foreign pointers by a check word
beside each block, and its report at exit never changes the exit status.

## What This Doesn't Guarantee

- **That the program is right.** Logic errors, panics, endless loops and running out of memory are possible in
  safe code. Contracts are the tool for the first of these
  ([FORMAL_VERIFICATION.md](./FORMAL_VERIFICATION.md)).
- **That nothing leaks.** A reference cycle leaks ([above](#reference-cycles-leak)).
- **An orderly end when the stack is exhausted.** Recursion that is too deep makes the operating system end the
  process, and nothing in the program runs after it. [FUNCTIONS.md](./FUNCTIONS.md#how-deep-a-call-can-go) says how
  deep a call can go.
- **Anything about unsafe code and C.** One wrong `unsafe(...)`, or one wrong C declaration, can break safe code
  far away from it. That includes the code in std and in your dependencies.
- **Two things that ask for no `unsafe(...)` and need the same care.**
  - A signal handler, `on_signal` of `std/signal`. It interrupts the program at any point, in the middle of an
    allocation or of a write to a variable, and nothing checks what it does. It may set an atomic flag that the
    program reads, and nothing else: one that builds a `String`, or writes a module-level `String`, can free
    memory twice.
  - An `impl` of `AllocOps` or `GlobalAlloc`, a memory allocator of your own. The program trusts the addresses that
    it returns. Write it as `unsafe(impl(T, AllocOps(...)))`, which marks it for a reader.
- **That the checks have no bug.** The borrow checker is tested, not proved. Programs that lean on it are best
  tested with `yo test`, whose AddressSanitizer run sees a use after free that a compiler bug let through.

## Further Reading

- [OWNERSHIP_AND_BORROWING.md](./OWNERSHIP_AND_BORROWING.md): owners, moves, references and origins.
- [THREAD_SAFETY.md](./THREAD_SAFETY.md): what may cross to another thread.
- [FFI.md](./FFI.md): raw pointers, and calling C.
- [EXPLICIT_ALLOCATORS.md](./EXPLICIT_ALLOCATORS.md): where memory comes from.
