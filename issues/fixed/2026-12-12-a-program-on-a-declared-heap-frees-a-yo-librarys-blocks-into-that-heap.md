# A program on a declared heap frees a Yo library's blocks into that heap

**Severity:** S2. Heap corruption with no diagnostic. A program whose root declares a `global_allocator` other than
`SystemAlloc` (or, before `--allocator` is deleted, one built with `--allocator mimalloc` or `fixed`) and that links a
Yo static or shared library can receive a block the library allocated and free it into its own heap. The library's
blocks come from the C library's heap (`plans/verdicts/VERDICTS-113-c0-genb-roots.md` Q3, option (b)), so the
program's `free` is handed a pointer its heap never made. The `extern("Yo", …)` declaration of the library's function is
the only trusted step, and nothing checks it.

Found 2026-12-12 by the v0.2.88 lane `zsa` (ZIG_STYLE_ALLOCATORS C0 Generation B), filed at VERDICTS-113's request.
It reproduces with `yo 0.2.87` over the tree's std (`std/heap/mimalloc.yo` is C0 Generation B part 1).

## Reproducer

`issues/repros/2026-12-12-a-program-on-a-declared-heap-frees-a-yo-librarys-blocks-into-that-heap/`: `blocks.yo` is a
static library whose `make_block` returns `GlobalAllocator.malloc(64)`; `main.yo` declares
`global_allocator :: Mimalloc;`, calls it and frees the block with `GlobalAllocator.free`.

```yo ignore
// main.yo
{ Mimalloc } :: import("std/heap/mimalloc");
global_allocator :: Mimalloc;
extern("Yo", make_block : (fn() -> ?*void));
main :: (fn() -> unit)({
  p := make_block();
  unsafe(GlobalAllocator.free(p));
});
```

```text
$ yo build run
Building blocks … → yo-out/x86_64-unknown-linux-gnu/lib/libblocks.a
Using system allocator
Building app … → yo-out/x86_64-unknown-linux-gnu/bin/app
Using the root module's global_allocator (bundled mimalloc linked)
Error: Executable exited with code -1
$ ./yo-out/x86_64-unknown-linux-gnu/bin/app; echo rc=$?
rc=139
```

`mi_free` is given a block `malloc` made.

## Root cause

A library keeps its own six `__yo_*` entry points (a library build ignores the root declaration, E0960, and its runtime
helpers are `static` copies), and they are libc's. A program on any other heap that frees a block the library made
mixes two heaps. Nothing in `yo build` relates the executable's heap to the libraries it links.

## Fix

VERDICTS-113 Q3: `yo build` fails, naming the library, when an executable whose root declares a type other than
`SystemAlloc` links a Yo library (`exe.link(lib)`, the only way the build system links one). The test is a cli-case
whose program declares `LiveCount` and links a static library, and which fails `yo build` with that message; a second
case with a `System` root receives a `String` from the library and frees it. Due no later than C0 Generation B part 3
(`plans/backlog/ZIG_STYLE_ALLOCATORS.md` §7.1).

## Fixed

Fixed on branch `v0289/c0end` (ZIG_STYLE_ALLOCATORS C0 Generation B part 3). `yo build` passes each Yo library an
artifact links, transitively, to the child compile as `--linked-yo-library <name>`. A root whose `global_allocator`
is not std's `SystemAlloc` is then E0966, naming the first library:

```text
error[E0966]: this root declares `global_allocator` as a `LiveCount` and links the Yo library `blocks`, whose blocks
come from the C library's heap: a block the library returns would be freed into another heap
```

With `--allocator` gone from `yo compile` and `yo build`, a declaration is the only way a program leaves the C
library's heap, so the check covers every program that could mix the two heaps. Tests: the cli-cases
`build-declared-heap-links-a-yo-library` (a `LiveCount` root that links a static library fails the build) and
`build-system-root-frees-a-yo-librarys-string` (a `System` root receives a `String` from a static library and frees
it).
