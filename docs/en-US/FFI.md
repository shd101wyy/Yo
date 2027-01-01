# FFI: Calling C

FFI is the foreign function interface: how a Yo program uses a library written in C. You write down
the names you need from a C header, call them inside `unsafe(...)`, and give the rest of your program
safe functions over them. This page shows that from declaration to linking, says what the compiler
checks and what it takes on trust, and ends with raw pointers.

For the C standard library and the operating system you seldom need any of it. `std/fs`, `std/net`,
`std/process` and the other modules are the safe functions, and `std/libc/*` declares the common headers,
one module for each:

```yo
{ strlen, memcpy } :: import("std/libc/string");
fcntl :: import("std/libc/fcntl"); // fcntl.open, fcntl.O_RDONLY
```

## A first binding

A small C library, `vec.h` and `vec.c`:

```c
/* vec.h */
typedef struct vec2 { double x; double y; } vec2;
#define VEC_DIM 2
double vec2_dot(vec2 a, vec2 b);
void vec2_scale(vec2 *v, double k);
```

The Yo program beside it:

```yo
{ println } :: import("std/fmt");

vec2 :: struct(x : f64, y : f64);
c_include(
  "\"vec.h\"",
  vec2 : Type, // the Yo struct above is C's vec2
  VEC_DIM : i32,
  vec2_dot : (fn(a : vec2, b : vec2) -> f64),
  vec2_scale : (fn(v : *vec2, k : f64) -> unit)
);

dot :: (fn(a : vec2, b : vec2) -> f64)(
  // SAFETY: vec2_dot reads its two arguments and nothing else.
  unsafe(vec2_dot(a, b))
);
scale :: (fn(v : &mut vec2, k : f64) -> unit)(
  // SAFETY: the address is the caller's vec2, and C keeps no copy of it.
  unsafe(vec2_scale(addr_of(v.*), k))
);

main :: (fn() -> unit)({
  mut(a) := vec2(x : 1.0, y : 2.0);
  scale(&mut a, 10.0);
  println(`${dot(a, vec2(x : 3.0, y : 4.0))} in ${VEC_DIM} dimensions`);
});
export(main);
```

```bash
$ yo compile main.yo --cflags vec.c -o app && ./app
110 in 2 dimensions
```

Any file may write a declaration. Each **call** of a C function goes inside `unsafe(...)`, because the
compiler cannot see what C does ([MEMORY_SAFETY.md](./MEMORY_SAFETY.md)). `dot` and `scale` have safe
signatures, so their callers write no `unsafe`.

## Compiling and linking

Yo puts an `#include` of the header into the C that it emits. Where the header and the library are, you
say as for any C program:

| You have | `yo compile` | `build.yo` |
| --- | --- | --- |
| headers in `c/` | `-I c` | `exe.add_c_flags("-Ic")` |
| a C source file | `--cflags c/vec.c` | `build.c_library` and `exe.link` ([BUILD_SYSTEM.md](./BUILD_SYSTEM.md#c-and-objective-c-sources)) |
| a library `libvec.a` or `.so` in `lib/` | `-L lib -l vec` | `exe.add_c_flags("-Llib -lvec")` |
| a library that `pkg-config` knows | `--cflags "$(pkg-config --cflags --libs openssl)"` | `build.system_library` and `exe.link` ([BUILD_SYSTEM.md](./BUILD_SYSTEM.md#system-libraries-pkg-config)) |

`yo build` also counts the functions that contain `unsafe(...)`, and stops until you accept them with
`yo unsafe-report . --write-baseline`
([MEMORY_SAFETY.md](./MEMORY_SAFETY.md#unsafe-baselinetsv-a-module-is-safe-until-a-line-says-otherwise)).

## Declaring C names

There are two forms:

- **`c_include("<header.h>", name : Type, …)`** declares names that a header provides. Write
  `"<header.h>"` for a header of the system and `"\"header.h\""` for one of your own. The C compiler
  checks each declaration against the header ([below](#the-header-checks-the-declaration)).
- **`extern("c", name : Type, …)`** declares functions that no header declares. Nothing checks it: the types
  are yours to get right, and a name that the program is not linked with is an error of the linker.

Use `c_include` whenever there is a header. The same function in an `extern` and in an included header
gives C two prototypes, and it refuses them when they differ. (`extern("Yo", …)` names functions of Yo's own
runtime and is for std.)

Both forms are expressions, and the value is a module, as it is for `import("…")`. Bind it, pick names out of
it, or take all of them:

```yo
// Bind the module, and write its name at each use.
c :: c_include(
  "<stdio.h>",
  FILE : Type,
  stdout : *FILE,
  fputs : (fn(s : *char, stream : *FILE) -> int)
);
unsafe(c.fputs("hello\n", c.stdout));

// Pick names, and rename any of them.
{ strlen : c_strlen } :: c_include("<string.h>", strlen : (fn(s : *char) -> usize));
n := unsafe(c_strlen("hello"));

// Take every name.
{ ... } :: c_include("<stdlib.h>", abs : (fn(x : int) -> int));
```

- A declaration written as a statement, `c_include("<stdlib.h>", abs : …);`, takes every name too.
- A renamed item keeps its C name in the compiled program.
- A type may use an item declared before it in the same call, as `*FILE` does.
- A declared name that is already visible is an error, like any other shadowing. Bind the module or rename the
  item. A declaration inside a function is visible in that function.
- Top-level declarations may stand below the functions that use them
  ([MODULES.md](./MODULES.md#definition-order)). The exception is a struct whose size is needed
  ([below](#a-yo-struct-for-a-c-struct)).

## Writing the types

| C | Yo |
| --- | --- |
| `int`, `unsigned`, `long`, `long long`, `char` | `int`, `uint`, `long`, `longlong`, `char` |
| `int32_t`, `uint8_t`, `double`, `float` | `i32`, `u8`, `f64`, `f32` |
| `size_t`, `ssize_t` | `usize`, `isize` |
| `bool`, and an `int` that is a flag | `bool` |
| `T *`, `const T *` | `*T` |
| `void *` | `*void` |
| `const char *` | `*char` |
| a pointer that may be `NULL` | `Option(*T)`, or `?*T` for short |
| `int (*)(int)` | `(fn(x : int) -> int)` |
| a function without a result | `-> unit` |
| `...` after the fixed parameters | `...` |
| `FILE`, a type you only point to | `FILE : Type` |
| `struct stat` | `stat_buf : c_type("struct stat")` |
| `#define LIMIT 64`, an enum constant, a global | `LIMIT : i32` |

`int` and `i32` are two types in Yo, and `i32(n)` and `int(n)` convert between them. In a declaration you
may write `i32` for a C `int`, which saves the conversion.

**Write `*T` for a C pointer, never `&T`.** In a C signature, a `&T` parameter passes a copy of the value.
A function that takes a pointer is called with `addr_of(x)`:

```yo
{ frexp } :: c_include("<math.h>", frexp : (fn(x : f64, exponent : *i32) -> f64));

mut(e) := i32(0);
// SAFETY: frexp writes one int at the address, and `e` is one.
m := unsafe(frexp(f64(8.0), addr_of(e))); // m == 0.5, e == 4
```

**A constant of a header is a value at run time.** It works in expressions and as a `match` pattern. It cannot be
the length of an array type or any other compile-time value. A macro is one value, whatever operators its text
has: with `#define TOTAL 200 - 1`, `TOTAL % i32(10)` is 9. Through a bound module, give it a name before you lend
or print it (`n := C.LIMIT;`), since `&C.LIMIT` and `${C.LIMIT}` do not compile.

**A global of a header can be read, but not assigned (E0917), and it has no `addr_of`.** When you need either, add a
C function that sets it or returns its address.

### Strings

A string literal is static and ends in a NUL byte, so where C wants a `*char` or a `*u8` you pass it as it is.
A `&str` or a `String` is a pointer and a length, without the NUL, and is refused there. Make a C string with
`String`'s `to_cstr` (`s.to_owned().to_cstr()` for a `&str`), and keep it until C is done with it:

```yo
{ printf } :: import("std/libc/stdio");
{ String } :: import("std/string");

greet :: (fn(name : &String) -> unit)({
  c := name.to_cstr(); // a copy that ends in a NUL byte
  // SAFETY: `c` lives until the call returns.
  _n := unsafe(printf("hello %s, %zu bytes\n", c.ptr().unwrap(), name.len()));
});
```

An integer after the fixed parameters of `printf` is passed as its Yo type's C type: `%d` for an `i32` or an `int`,
`%zu` for a `usize`, `%zd` for an `isize`, `%lld` for a `longlong`.

### Opaque types

`Name : Type`, where Yo has no `Name`, is a type about which Yo knows only the name. You can hold a `*Name`, and
pass a `Name` from one C function to another. It has no fields and no operators. When C's name is not a Yo name, spell
it with `c_type`:

```yo
{ stat_buf, stat } :: c_include(
  "<sys/stat.h>",
  stat_buf : c_type("struct stat"),
  stat : (fn(pathname : *char, statbuf : *stat_buf) -> int)
);
```

For a C integer type such as `off_t`, write the Yo integer type instead (`i64`), so that you can compute with it.

To hand C a buffer of your own, declare the parameter `*void` and pass `(*void)(ptr)`. A pointer to another type
than the header's is refused.

### A Yo struct for a C struct

When `Name` is a Yo struct, as `vec2` was above, `Name : Type` says that it is C's struct of that name. Use
`Point : c_type("struct point")` when C has no `typedef`. The layout is C's:

- List the fields you need, under C's names. In a value that Yo builds, the others are zero.
- `size_of(Point)` and `align_of(Point)` are C's numbers, which only the C compiler knows. An array length
  cannot be made from one.
- The `c_include` may stand above or below the struct, its derives and its uses. Write it in the module that defines
  the struct: an adoption in another module is E0638 when the size was used before it.
- A derived `Clone` copies C's whole value, with the fields that you did not list. `Eq`, `Ord`, `Hash` and `Debug` read
  the listed fields alone, and `Default` makes the others zero.

Some fields need care:

- **A bit-field** is read and written by name, `f.high` and `f.high = v`. It has no address, so `&mut f.high` is
  E0968: change a variable of your own and write it back.
- **An array field**, `T a[N]` in C, is an `Array(T, N)`. Its element type and its size must be C's.
- **A `bool` field over a C `int`** reads as the truth of the integer. It has no address as a `bool`.
- **An integer field over a C `_Bool`** is not noticed by the check, and a number other than 0 and 1 changes on its way.
  Declare a `bool`.

An enum works in the same way, `Heat :: enum(Cold = 1, Warm = 7)`. Give each variant the number that the header
gives its constant, since nothing compares them.

A **union** cannot take a C name. Leave it opaque, and read it in C, or through a pointer to a Yo union with the same
members:

```yo
Num :: union(i : i32, f : f32);
{ CNum, num_make } :: c_include("\"num.h\"", CNum : c_type("union num"), num_make : (fn() -> CNum));

u := unsafe(num_make());
// SAFETY: `Num` has the members of `union num`, and num_make wrote `i`.
n := unsafe((*Num)(addr_of(u)).*.i);
```

### A parameter that must be a constant

Some functions of a header need a constant, for example the shuffle mask of an x86 intrinsic. Write
`comptime(name) : T`, and pass a literal or a `::` constant:

```yo
{ _mm_shuffle_epi32 } :: c_include(
  "<emmintrin.h>",
  __m128i : Type,
  _mm_shuffle_epi32 : (fn(a : __m128i, comptime(imm) : i32) -> __m128i)
);
```

## The header checks the declaration

The C compiler compares each `c_include` item that your program uses with the header. One that does not
agree is E0638, at the line of the declaration:

```yo ignore
{ abs : c_abs } :: c_include("<stdlib.h>", abs : (fn(x : f64) -> f64));
//                                         ^^^ error[E0638]: the function `abs` is not declared as <stdlib.h> declares it
//                                             note: the C compiler says: implicit conversion turns floating-point number into integer: 'double' to 'int'
```

The rule is that **a value must survive the way between Yo and C**. The types need not be the same:

- For a function, the number of parameters is checked, each argument on its way in, and the result on its way out.
  For a global or a constant, its value on the way out. For a struct, each listed field, both ways.
- A wider type for a result is fine: `i64` or `f64` for an `int`. So is `-> unit` for any result.
- A narrower result (`i32` for `size_t`), a changed sign (`usize` for `ssize_t`) and a float for an integer are
  refused.
- A pointer must point to the same type. `const` and the other qualifiers do not count, except in the type of a
  callback ([below](#callbacks-and-c-functions-as-values)).
- A value has the type you declared. With `flags : u64` over an `unsigned`, `flags << u64(32)` shifts 64 bits.

The check runs when C is compiled: in `yo compile`, `yo build` and `yo test`, not in `yo check`. An item that is never
used is not checked.

## Callbacks and C functions as values

A Yo function may be passed where C takes a function pointer. It cannot be a closure with captures, and its
type must match C's exactly, `const` included. Name a `const` type with `c_type`:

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

main :: (fn() -> unit)({
  mut(xs) := [i32(3), i32(1), i32(2)];
  // SAFETY: the address, the count and the element size describe `xs`.
  unsafe(qsort((*void)(addr_of(xs(usize(0)))), usize(3), size_of(i32), ascending));
});
export(main);
```

The other way round, a C function used as a Yo function value is a raw operation (E1001 outside
`unsafe(...)`). A call through a function value needs no `unsafe`, so the code that makes the value
answers for every later call:

```yo
C :: c_include("<ctype.h>", toupper : (fn(c : i32) -> i32));
apply :: (fn(f : (fn(c : i32) -> i32), n : i32) -> i32)(f(n));

// SAFETY: toupper is defined for EOF and 0..=255, and 97 is one of them.
upper := apply(unsafe(C.toupper), i32(97));
```

Where you cannot answer for them, pass a Yo function that checks its argument and makes the call. `upper :: C.toupper`
makes no value. It is a second name of the C function, and a call of it is a C call.

## What the two backends do not share

Yo compiles through LLVM IR or through C ([INSTALL.md](./INSTALL.md#c-or-llvm-ir---backend)), and a binding can work
in one and not in the other. Where the LLVM backend cannot compile something, the build stops with E1510 and names it, and
`--backend c` (`backend : .C` in `build.yo`) builds the program:

| In your binding | LLVM backend | C backend |
| --- | --- | --- |
| a struct with a bit-field, by value | E1510 | works with clang; gcc may refuse it (E0638) |
| a packed struct, by value | E1510 | works |
| a vector type such as `__m128i`, by value | E1510 | works |
| a write to a `bool` field over a C `int` | E1510; build a new struct value instead | works |

## Raw pointers

`*T` is a raw pointer. Holding, storing, comparing and casting one is safe; looking through it is not. The full
list of what needs `unsafe(...)` is in [MEMORY_SAFETY.md](./MEMORY_SAFETY.md#unsafe-what-goes-inside). In Yo code,
prefer `&T`, `&mut T` and the collections; raw pointers are for C and for the inside of a data structure.

```yo
mut(x) := i32(42);
p := unsafe(addr_of(x)); // p : *i32
v := unsafe(p.*); // read: 42
unsafe(p.* = i32(100)); // write: x is 100

arr := [i32(1), i32(2), i32(3)];
first := unsafe(addr_of(arr(usize(0))));
third := unsafe(first.add(usize(2))); // two elements on
three := unsafe(third.*); // 3

bytes := (*u8)(first); // a cast changes the type only
```

### Taking an address

`addr_of(x)` is the address of a binding, a field or an element. It is valid while that place exists and is not
moved.

**`addr_of` of a `&T` parameter is E0921**, and so is that of a field of one or of a capture of one. A small `&T` is
passed as a copy, and the address would be the copy's. Take `x : *T` or `x : &mut T` when you need the caller's
address. Two kinds of `&T` parameter are always passed by address and may be used with `addr_of`: one of a function whose
result can hold the reference, and one whose type holds an `UnsafeCell`.

### Arithmetic and comparison

| Call | Result |
| --- | --- |
| `p.add(n)`, `p.sub(n)` | the pointer `n` elements on, or back; `n : usize` |
| `p.offset_from(q)` | the distance in elements, an `isize`; both must point into one allocation |
| `p == q`, `p < q`, … | compares the addresses; safe |
| `p.clone()` | the pointer again, not what it points to. A member of the pointee is `p.*.name` |

An element is `size_of(T)` bytes. A `*void`, a pointer to an opaque type and a `*[T]` have no element size, and
arithmetic on them is E0639: cast to `*u8` first, and count in bytes. On a type of size 0, `add` and `sub` return
the same pointer, and `offset_from` panics.

### Writing to fresh memory: `consume`

`p.* = v` drops the old value at `p` and then writes the new one. Fresh memory has no old value, so there you write
`consume(p.* = v)`, which drops nothing:

```yo
{ malloc, free } :: import("std/libc/stdlib");

match(
  unsafe(malloc(size_of(String))), // Option(*void): malloc may fail
  .Some(raw) => {
    p := (*String)(raw);
    // SAFETY: the block is fresh and has the size of a String.
    unsafe(consume(p.* = String.from("made by hand")));
    unsafe(drop_in_place(p)); // free what the String owns
    unsafe(free(.Some(raw))); // and then the block
  },
  .None => ()
);
```

On any other argument, `consume(x)` moves `x` and drops it, as `drop(x)` does.

### Pointers that may be null

A `*T` is not null. Write `Option(*T)`, or `?*T`, for a C pointer that may be, and `match` on it. It is one machine word with
`NULL` as `.None`, so it has C's layout in a parameter, a result and a field. `Option` of an `Rc`, an `Arc` or a `Box`
is one word in the same way, and so is an enum with one such payload and one variant without any:

```yo
sz_opt :: size_of(Option(*i32)); // == size_of(*i32)
Tree :: enum(Empty, Node(child : Rc(Self)));
sz_tree :: size_of(Tree); // == size_of(*u8): NULL is Empty
```
