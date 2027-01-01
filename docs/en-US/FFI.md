# FFI: `c_include` and `extern`

Yo reaches C through two declaration forms. Any file may write one, and every
call of an `extern "c"` or `c_include` function is wrapped in `unsafe(...)` at
the call site (see [MEMORY_SAFETY.md](MEMORY_SAFETY.md)), and so is such a
function used as a value (below).

- `c_include("<header.h>", name : Type, ...)` declares symbols that a C header
  provides. Codegen `#include`s the header wherever one of them is used.
- `extern("c", name : Type, ...)` declares C symbols with no header (you link
  them yourself). `extern("Yo", ...)` declares symbols of Yo's own C runtime.

## Both forms evaluate to a module value

A `c_include(...)` or `extern(...)` call is an expression whose value is a
**module** — the same kind of value `import("...")` produces. Its members do
not enter scope by themselves; you bind the module, or destructure it, exactly
as you would an import:

```yo
// Bind the module and qualify each use.
c :: c_include(
  "<stdio.h>",
  FILE : Type,
  stdout : *FILE,
  fputs : (fn(s : *char, stream : *FILE) -> int)
);
unsafe(c.fputs((*char)("hello\n"), c.stdout));

// Select the members you want — and rename any of them.
{ strlen : c_strlen } :: c_include("<string.h>", strlen : (fn(s : *char) -> usize));
n := unsafe(c_strlen((*char)("hello")));

// Take everything under its own name (the glob).
{ ... } :: c_include("<stdlib.h>", abs : (fn(x : int) -> int));
```

Renaming is the ordinary destructuring rename `{ c_name : yo_name }`. It works
for functions, for globals (`{ M_PI : pi }`) and for opaque types
(`{ FILE : CFile }`): the emitted C always uses the C symbol.

A field's type may name an earlier field of the same declaration
(`FILE : Type, stdout : *FILE`).

## A bare statement is the glob

Written as a statement — at the top level of a file, or as a line of a block —
a `c_include(...)` or `extern(...)` is sugar for its glob destructure:

```yo
c_include("<stdlib.h>", abs : (fn(x : int) -> int));
// means exactly
{ ... } :: c_include("<stdlib.h>", abs : (fn(x : int) -> int));
```

So the familiar form still declares every listed name into the current scope,
and a declaration inside a function body is scoped to that body.

## No shadowing

Because the names arrive through a binding, the no-shadowing rule applies to
them like to any other binding: a declared name that is already visible in
scope is an error, whichever came first.

```yo
abs :: (fn(x : i32) -> i32)(x);
c_include("<stdlib.h>", abs : (fn(x : int) -> int));
// error: Variable "abs" is already defined here (variable shadowing is not allowed)
```

Resolve it by qualifying (`libc :: c_include(...)`, then `libc.abs`) or by
renaming (`{ abs : c_abs } :: c_include(...)`).

## A C function as a value

A call through a function value (a parameter, a field, an element, a variable)
needs no `unsafe(...)`, whichever function the value holds. So making the value
from a C function is the raw operation, and it is error E1001 outside
`unsafe(...)`:

```yo
C :: c_include("<ctype.h>", toupper : (fn(c : i32) -> i32));
apply :: (fn(f : (fn(c : i32) -> i32), n : i32) -> i32)(f(n));

// SAFETY: toupper is defined for EOF and 0..=255, and 97 is one of them.
upper := apply(unsafe(C.toupper), i32(97));
```

The code that writes `unsafe(C.toupper)` answers for every argument the function
is called with. Where it cannot, pass a Yo function that checks its argument and
makes the call. A function value whose signature takes a raw pointer needs
`unsafe(...)` at the call too, like any function that takes one.

`upper :: C.toupper` makes no value: it is another name of the C function, so a
call `upper(c)` is a C call, and `type_of(C.toupper)` only reads the type.

## Definition order

A declaration statement is a lazy top-level definition like any `::` binding
(see [MODULES.md](./MODULES.md#definition-order)): a function defined above it
may call one of the names it binds, including a renamed one.

## The `std/libc` modules

`std/libc/*` wraps the common headers, one module per header, so most programs
never write `c_include` themselves:

```yo
{ strlen, memcpy } :: import("std/libc/string");
fcntl :: import("std/libc/fcntl"); // fcntl.open, fcntl.O_RDONLY
```

## C types whose name is not a Yo identifier

An opaque `Name : Type` field lowers to the C type spelled `Name`. When the
C spelling is not a Yo identifier (`struct stat`, `struct timespec`), give
it explicitly with `c_type`:

```yo
{ stat_buf, stat } :: c_include(
  "<sys/stat.h>",
  stat_buf : c_type("struct stat"),
  stat : (fn(pathname : *char, statbuf : *stat_buf) -> int)
);
```

`stat_buf` is an opaque type in Yo and `struct stat` in the emitted C, so a
`*stat_buf` parameter is `struct stat*`. Adopting a Yo struct under a
`c_type` spelling (`Point : c_type("struct point")` where `Point` is a Yo
`struct`) lowers the Yo type to that spelling.

When you only need to hand the C function a buffer you allocated yourself
(an `ArrayList(u64)` sized to the struct, say), spell the parameter `*void`
and cast the buffer pointer with `(*void)(ptr)`: C converts `void *` to any
object pointer implicitly. Do not spell it as a pointer to the buffer's
element type: a pointer to another type than the header's is refused (next
section).

## The header checks the declaration

Yo emits no prototype for a `c_include` member: the header's is the only one.
The C compiler checks every declaration a program uses against it, and a
declaration that does not agree is error E0638 at its own line:

```yo ignore
{ abs : c_abs } :: c_include("<stdlib.h>", abs : (fn(x : f64) -> f64));
//                                         ^^^ error[E0638]: the function `abs` is not declared as <stdlib.h> declares it
//                                             note: the C compiler says: implicit conversion turns floating-point number into integer: 'double' to 'int'
```

The rule is that **a value keeps its value** where it moves, not that the types
are the same:

| Declared member | What is checked |
| --- | --- |
| A function | Its number of parameters (the fixed ones of a variadic), each argument on its way into C, the result on its way out |
| A global or a constant (`EOF : int`) | Its value on the way out of C |
| A Yo struct adopted by `Name : Type` | Each field, both ways; an array field (`T a[N]`, a Yo `Array(T, N)`) by its element type and its size |

- A wider result passes: `i64` or `f64` for a C `int`. So does `-> unit` for any
  result, and `bool` for an `int`, which reads C's truth value.
- A narrower result (`i32` for `size_t`), a changed signedness (`usize` for
  `ssize_t`) and a floating type for an integer parameter are refused.
- Pointers must point to compatible types; `const` and the other qualifiers of
  the pointee are ignored, so `*char` passes for `const char *`. A function
  pointer must match in full: a C callback that takes a `const` pointer is
  written with a `c_type` that says so ([below](#a-callback-with-const-parameters)).
- A bit-field of an adopted struct is read (`f.high`), written (`f.high = v`),
  and lent with `&f.high` to a call that keeps no reference, which gets a copy.
  It has no address, so `&mut f.high` and a `&f.high` that is kept are error
  E0968: change a variable of your own and write it back. gcc refuses to compile
  a struct with a bit-field that is narrower than its Yo type (E0638); clang
  accepts it. A `bool` field over an `int` has the same rules: it reads as the
  truth of the integer, and it has no address as a `bool`.
- A value has the declared type wherever it stands. With `flags : u64` over a C
  `unsigned`, `flags << u64(32)` shifts 64 bits; with `mode : bool` over an `int`
  that holds 2, `mode == true` holds. A macro is one value, whatever operators
  its text has: `TOTAL % i32(10)` is 9 for `#define TOTAL 200 - 1`.
- A parameter that the header needs as a constant, such as the immediate operand
  of an intrinsic, is written `comptime(name) : T`:

  ```yo
  { _mm_shuffle_epi32 } :: c_include(
    "<emmintrin.h>",
    __m128i : Type,
    _mm_shuffle_epi32 : (fn(a : __m128i, comptime(imm) : i32) -> __m128i)
  );
  ```

### A callback with `const` parameters

C takes `int (*)(const void *, const void *)` and `int (*)(void *, void *)` for two types. Name the
`const` type with `c_type`, and point to that:

```yo
{ const_void, qsort } :: c_include(
  "<stdlib.h>",
  const_void : c_type("const void"),
  qsort : (fn(base : *void, n : usize, size : usize, compare : (fn(a : *const_void, b : *const_void) -> i32)) -> unit)
);

ascending :: (fn(a : *const_void, b : *const_void) -> i32)({
  // SAFETY: `qsort` passes the addresses of two elements of an array of `i32`.
  x := unsafe((*i32)(a).*);
  y := unsafe((*i32)(b).*);
  cond((x < y) => i32(-1), (x > y) => i32(1), true => i32(0))
});
```

`c_type("const uint8_t")` is the element of a `const uint8_t *` in the same way.

The check runs where the C compiler does, in `yo compile`, `yo build` and
`yo test`; `yo check` never opens the header. An unused declaration is not
checked. An opaque `Name : Type` and a `c_type` spelling hold no value to check.
`extern("c", ...)` has no header, so nothing checks it: its types are its
author's responsibility.

## String literals and C strings

A string literal is static and NUL-terminated, so wherever a `*char` or `*u8` is expected it is the C string
itself: at an extern's parameter, at a Yo function's parameter (`f("abc")` with `f :: (fn(s : *char) -> …)`), and in
a C variadic slot (`printf("%s %zu\n", "abc", n)`). A `&str` value is something else, a (pointer, length) pair whose
bytes need not end in a NUL: it is not accepted at a `*char` parameter, and in a C variadic slot it is an error
(C's `...` would read the pair as two arguments). Pass a C string instead, `s.to_cstr().ptr().unwrap()` for a
`String` or `&str`, or the length and the pointer for `%.*s`.

An integer in a C variadic slot is passed as its Yo type's C type: a `usize` is a `size_t` (`%zu`), an `isize` an
`intptr_t` (`%zd`), an `i64` an `int64_t`, on every target, 32-bit ones included.

## Limits

- Adopting a Yo struct as a C struct (`Point : Type` where `Point` is already a
  Yo `struct`) lowers the Yo type to the C name and emits no definition of its
  own; the header's definition is the layout. Such a field is the existing
  type itself, so the glob leaves the existing `Point` binding in place rather
  than re-binding it (which the no-shadowing rule would reject).
- The Yo struct may name a part of C's fields. One that it does not name is zero
  in a value that Yo builds. `size_of(Point)` and `align_of(Point)` are C's own,
  so a collection or a `Box` of them has the room that C needs. They are known to
  the C compiler alone, as `size_of(int)` is: the length of an array type, or
  another compile-time value, cannot be made from one.
- The `c_include` may stand above or below the struct, its derives and its uses.
  Write it in the module that defines the struct: when another module adopts the
  type after this one has used its size, the adoption is error E0638.
- A derived `Clone` copies C's whole value, with the fields that the Yo struct does
  not name. `Eq`, `Ord`, `Hash` and `Debug` read the named fields alone, and
  `Default` makes the others zero.
- An enum is adopted in the same way, `Heat :: enum(Cold = 1, Warm = 7)`. The
  variants may have other names than C's constants, so give each one the number
  that the header gives its constant: nothing compares them.

## Pointers

Yo uses pointers (`*(T)`) for direct memory access, similar to C. Operations that dereference or do arithmetic on raw pointers require an explicit `unsafe(...)` wrap — see [Memory Safety](#memory-safety) below.

```yo
// Pointer type: *(T)
mut(x) := i32(1);
mut(y) := i32(2);

swap :: (fn(a : *i32, b : *i32) -> unit)(
  unsafe({
    tmp := a.*; // Dereference pointer
    a.* = b.*;
    b.* = tmp;
  })
);

unsafe(swap(addr_of(x), addr_of(y))); // Pass pointers to x and y
// Now x == 2, y == 1
```

For day-to-day in-place mutation, prefer the `name : &mut T` parameter form (see [Type Methods](./FUNCTIONS.md#type-methods)) — it lowers to the same `T*` ABI but stays safe and the caller lends the places with `&mut` (`swap(&mut x, &mut y)`) instead of taking raw addresses. Raw `*(T)` is reserved for FFI and the low-level cases this section covers.

`addr_of(x)` where `x` is a `&T` parameter, or a place inside one (`addr_of(x.field)`), is error E0921: a `&T` parameter is passed as a copy of the caller's value, so its address is the callee's copy and dangles when the call returns. Code that needs the caller's address takes `x : *T` and the caller passes `addr_of(place)`, or takes `x : &mut T`, which is passed as a pointer. A capture of the parameter refers to the same copy, so `addr_of` of it in a closure, an `io.async` body or a generator (`x`, `{ y : x }`, `{ y : &x.f }`) is E0921 too. A function whose result may hold the reference (`&T`, `&mut T`, `Option(&T)`, or an `Impl(...)`: a closure, a future, an iterator) receives its `&T` parameters as pointers and keeps `addr_of`, in the bodies it returns as well; that is how the prelude's `Array` `Index` impl reaches the element. So is a `&T` whose `T` holds an `UnsafeCell` in its own storage (a `Cell`, a user cell): its address is the caller's, which is how `UnsafeCell.get` and `Cell.set` reach the caller's cell.

### Pointer Operations

```yo
// Create a pointer with addr_of
mut(x) := i32(42);
ptr := unsafe(addr_of(x)); // ptr: *(i32)
// Dereference with .* (requires unsafe — may read invalid memory)
value := unsafe(ptr.*); // value == 42
// Modify through pointer (requires unsafe — could write to invalid memory)
unsafe(ptr.* = i32(100)); // x is now 100
// Pointer arithmetic (requires unsafe — could produce OOB address)
arr := [i32(1), i32(2), i32(3), i32(4), i32(5)];
first := unsafe(addr_of(arr(usize(0)))); // Pointer to first element
third := unsafe(first.add(usize(2))); // Point to third element
three := unsafe(third.*); // three == 3
// Pointer casting (safe — just changes type label on the address)
float_ptr := (*f32)(first); // Cast pointer to *(f32)
```

### Pointer Arithmetic and Comparison

Pointer arithmetic uses methods — `p.add(n)`, `p.sub(n)`, `p.offset_from(q)` — which require `unsafe(...)`. Pointer comparison uses the ordinary operators (`==`, `!=`, `<`, `<=`, `>`, `>=`) via the `Eq`/`Ord` impls on `*(T)` and stays safe — comparing addresses can't violate memory safety. Note that `*(T) ==` compares ADDRESSES (identity), while a handle such as `Rc(T)` compares VALUES via its own `Eq` impl.

```yo
{ assert } :: import("std/assert");

test("Pointer arithmetic", {
  x := 12;
  p := unsafe(addr_of(x));

  // Addition and subtraction (require unsafe — could produce
  // out-of-bounds addresses):
  q := unsafe(p.add(2)); // Advance pointer by 2 elements
  z := unsafe(q.sub(2)); // Go back 2 elements
  // Comparison operators (safe — addresses are just data):
  assert(q > p); // q is after p
  assert(p < q); // p is before q
  assert(q >= p); // Greater or equal
  assert(p <= q); // Less or equal
  assert(z == p); // Equal (same address)
  assert(p != q); // Not equal
  // Pointer difference also requires unsafe (assumes both point
  // into the same object):
  diff := unsafe(q.offset_from(p)); // Distance: 2 elements
  assert(diff == 2);
});
```

### Pointer Operations Reference

Arithmetic (methods, require `unsafe(...)`):

- `p.add(n)` : Advance by `n` elements
- `p.sub(n)` : Go back by `n` elements
- `p.offset_from(q)` : Signed element distance (`isize`)

An element is `size_of(T)` bytes, on every target:

- On a pointee whose size is 0, `*unit` for one, `add` and `sub` give the pointer back (the count is still evaluated), and `offset_from` panics, because no count of elements separates two addresses.
- `*void`, a pointer to an opaque extern type (`FILE : Type` in a `c_include`) and a pointer to an unsized type (`*[T]`, `*str`) have no size to count in: all three methods are a compile-time error (E0639). Cast first: `(*u8)(p).add(n)` counts in bytes.

Comparison (ordinary operators via `Eq`/`Ord` on `*(T)`, safe):

- `==` / `!=` : Address equality / inequality
- `<` / `<=` / `>` / `>=` : Address ordering

### The consume Function

`consume` tells the compiler that you're initializing memory, not overwriting an existing value. This prevents attempting to drop uninitialized memory:

```yo
// Without consume - Error: tries to drop uninitialized value
ptr.* = some_value; // Danger!
// With consume - OK: initialization, no drop
consume(ptr.* = some_value);
```

On any other argument, `consume(x)` moves `x` (a later use is "use of moved value") and, since it returns `unit`, it is the value's last owner: an owned value is released at the consume, exactly as `drop(x)` releases it. A binding that does not own its value (a `&T` borrow) is only marked moved.

For more pointer examples, see `tests/ptr.test.yo`.

### Nullable Pointers

Yo uses `Option(*(T))` for nullable pointers:

```yo
// malloc returns Option(*(void)) — it is NOT generic, so cast before use.
some_ptr := unsafe(malloc(size_of(i32)));
match(
  some_ptr,
  .Some(vp) => {
    ptr := (*i32)(vp);
    unsafe(consume(ptr.* = i32(42)));
    unsafe(printf("value: %d\n", ptr.*));
    unsafe(free(some_ptr));
  },
  .None => {
    unsafe(printf("Allocation failed\n"));
  }
);
```

**Note**: Raw pointers are unsafe. Use `Rc`, `Arc`, `Box` and the owned collections for safe memory management whenever possible.

### `Option` of a handle is one pointer

`Option(T)` where `T` is a raw pointer OR a counted or boxed handle (`Rc`, `Arc`, `Box`) lowers to the bare pointer, with `NULL` as `.None`. The same niche applies to any two-variant enum with one fieldless variant and one single-field handle payload. There is no tag word and no extra padding: `size_of` is the pointer's own, and a `match` on such a value compiles to a NULL test.

```yo
sz_opt :: size_of(Option(*i32)); // == size_of(*i32) — the pointer itself
sz_box :: size_of(Box(i32)); // == size_of(*u8)   — the handle itself
Tree :: enum(Empty, Node(child : Rc(Self)));
sz_tree :: size_of(Tree); // == size_of(*u8)   — NULL is Empty
```

### Memory Safety

For the user-facing guide, see [MEMORY_SAFETY.md](MEMORY_SAFETY.md) — covers the safe-by-default contract, `&mut T` parameters, `unsafe(...)` around every raw operation, `// SAFETY:` comment convention, `yo unsafe-report`, the preconditions of `unwrap` and `expect`, and the integer arithmetic rules (overflow, division by zero and out-of-range shifts abort).

Ownership, moves and copies, `&T`/`&mut T` references and their origins, and the borrow rules the compiler checks are explained in [OWNERSHIP_AND_BORROWING.md](OWNERSHIP_AND_BORROWING.md).

Yo's safety model is layered ([MEMORY_SAFETY.md](./MEMORY_SAFETY.md)):

- **`Rc(T)`** is a reference-counted cell, automatically freed at its last handle (a cycle leaks unless a `Weak` breaks it). Memory-safe by construction.
- **`Arc(T)`** provides atomic-RC ownership for thread-shared cases; a `Send` value is transferred to another thread by moving it.
- **`*(T)` raw pointers** may be named and held in any file. Every operation that acts on one goes inside `unsafe(...)`; outside it the operation is E1001.

`unsafe(...)` is a regular builtin call that takes exactly one expression. It is purely a compile-time marker — at codegen time it lowers to its inner expression, no runtime cost.

```yo
// Pointer deref requires unsafe:
read :: (fn(p : *i32) -> i32)(unsafe(p.*));

// Pointer arithmetic likewise:
advance :: (fn(p : *i32, n : usize) -> *i32)(unsafe(p.add(n)));

// Multi-statement unsafe with a block:
write_and_read :: (fn(p : *i32, v : i32) -> i32)(
  unsafe({
    p.* = v;
    p.*
  })
);

// Pointer comparison (==, <, etc.) and *(T) casts (e.g., (*u8)(p))
// stay safe — they don't dereference, so they're not gated.
```

**What requires `unsafe(...)`**: pointer dereference (`.*`), `consume(p.* = v)`, pointer arithmetic (`.add(n)`, `.sub(n)`, `.offset_from(q)`), `addr_of(x)`, a C call, a C function made a function value, `asm(...)`, a union member read, and a call that passes a raw pointer to a function whose signature takes one.

**What needs no wrap**: naming a pointer type, storing and returning pointers, pointer comparison (`<`, `==`, etc.), and pointer-type casts (`(*u8)(p)`).

The unsafe surface is greppable: every `unsafe(` token marks a place where raw memory ops happen, and an `unsafe(...)` that wraps no raw operation is an error (E1002).

For an at-a-glance audit, run `yo unsafe-report` (or `yo unsafe-report ./std` for stdlib alone). It lists every `unsafe(...)` site, `asm(...)` block and `extern(...)` declaration, with `file:line:col` jumps for editors. The `--json` flag emits machine-readable output for CI integrations. A path with no `.yo` file is an error (exit 1), not a clean "0 sites" report; `yo public-safe-report` does the same.

```yo ignore
main :: (fn() -> unit)({
  x := i32(42);
  p := addr_of(x); // error[E1001]: taking an address is a raw operation
  v := unsafe(x); // error[E1002]: this `unsafe(...)` wraps no raw operation
});
```

```yo
main :: (fn() -> unit)({
  x := i32(42);
  p := unsafe(addr_of(x));
  v := unsafe(p.*); // OK
});
```

### `&mut` Parameters

For in-place mutation without raw pointers, use a `name : &mut T` parameter. The `&mut` prefixes the parameter's type, and the parameter behaves like a binding to the caller's variable — reads access the current value, writes update the caller's storage. At codegen time `name : &mut T` lowers to `T*` in C; the caller lends the place with `&mut x` and the compiler passes its address.

```yo
{ assert } :: import("std/assert");

swap :: (fn(a : &mut i32, b : &mut i32) -> unit)({
  tmp := a.*;
  a.* = b.*;
  b.* = tmp;
});

increment :: (fn(n : &mut i32) -> unit)({
  n.* = (n.* + i32(1));
});

main :: (fn() -> unit)({
  mut(x) := i32(1);
  mut(y) := i32(2);
  swap(&mut x, &mut y); // the call site lends each place with `&mut`
  assert(x == i32(2), "swapped");
  assert(y == i32(1), "swapped");

  mut(counter) := i32(0);
  increment(&mut counter);
  increment(&mut counter);
  assert(counter == i32(2), "incremented");
});
```

A compile-time parameter carries the mode on its type (`comptime(x) : &mut T`). For chained calls, passing a `&mut T` parameter through to another function's `&mut T` parameter works as expected (the parameter already holds a borrow, so it is passed bare):

```yo
double :: (fn(n : &mut i32) -> unit)({
  n.* = (n.* + n.*);
});

double_both :: (fn(x : &mut i32, y : &mut i32) -> unit)({
  double(x); // passes the borrow through to double's `&mut` parameter
  double(y);
});
```

### RAII (Resource Acquisition Is Initialization)

Yo manages memory automatically: an owned value is dropped at its owner's scope end, and a counted cell (`Rc`, `Arc`) is freed when its reference count reaches zero.

```yo
demo :: (fn() -> unit)({
  x := String.from("World!"); // x owns the buffer
  // ... use x ...
  // At the end of the scope x is dropped and its buffer is freed
});
```
