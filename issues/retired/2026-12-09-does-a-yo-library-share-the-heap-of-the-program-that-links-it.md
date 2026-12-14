# Does a Yo library share the heap of the program that links it?

**Kind:** design question — an open decision, not a defect. Filed 2026-12-09
by ZIG_STYLE_ALLOCATORS C0 Generation A (lane v87-c0), from the coordinator's
verdict on its fork Q1. **It must be decided before C0's Generation B**
(`plans/backlog/ZIG_STYLE_ALLOCATORS.md` §7.1), which deletes `--allocator`
and so leaves the root declaration as the only way to choose a heap.

## The question

`plans/backlog/ZIG_STYLE_ALLOCATORS.md` §7.1 says: "In a library build the six
entry points are `extern` declarations and the final program defines them, so
a block made in the library and freed in the program goes through one
allocator." §7.2 tests it: a static library returns a `String` to a program
whose root declares a counting allocator, and the count rises and falls by one.

Generation A did not build that rule. It builds the other half: a library
that declares `global_allocator` is E0960, and a library's entry points stay
what they were (the `--allocator` arm the library is compiled with, libc by
default; its runtime helpers are `static` duplicates). The reason is that the
rule as written breaks every host of a Yo library that is not a Yo program.

## What each option does

**(a) As written: libraries `extern`, every Yo executable defines the six.**
A Yo program linking a Yo library shares one heap, which is the point. But a
C program linking a Yo static library, a `dlopen` of a
`build.shared_library` from C or Python, or any foreign host, has no
`__yo_malloc` and fails to link or to load. On ELF, a shared library sees the
executable's definitions only if the executable exports them (`-rdynamic`),
so even a Yo program needs a link-line change. The C hosts would have to link
a shim that defines the six over libc, which the toolchain would have to ship.

**(b) What Generation A ships: a library keeps its own entry points.** No
host breaks. A block made by the library is released by the library's own
`__yo_free` when the library frees it, so the program's heap and the
library's never mix as long as neither frees the other's blocks. They do mix
in exactly the §7.2 case: a `String` (or any untagged block) returned across
the boundary and dropped by the program. Today both sides are libc, so it
cannot show. With a program that declares `heap.Tlsf` or a counting
allocator, the program would free a libc block into its own heap.

**(c) Weak definitions.** The library defines the six as weak symbols over
libc and calls them by name; a Yo program that declares an allocator defines
them strongly and wins at link time. Static libraries on ELF and Mach-O work
and C hosts keep working. COFF/MSVC has no portable weak definition (MinGW's
weak externals are partial), and for shared libraries the result depends on
symbol interposition and export flags.

## Recommendation

**(b) now, and make the cross-boundary case an error rather than a heap
mix-up before Generation B.** Concretely: a program whose root declares
`global_allocator` and that links a Yo library (`exe.link(lib)` in
`build.yo`, the only way the build system links one) fails at `yo build` with
a message that names the library, unless the declared allocator's type is
`SystemAlloc`, whose blocks are libc's on both sides. That keeps every C host
working, keeps Generation B small, and turns the one unsound combination into
a diagnostic. (a) can follow later as an opt-in (`build.static_library(.{
shared_heap : true })`) if a user needs a library and a program on one custom
heap; (c) is not portable enough to be the default.

## Decision

**Option (b), decided 2026-12-12 (`plans/verdicts/VERDICTS-113-c0-genb-roots.md` Q3, adopted by the coordinator).** A
library keeps its own entry points, and its blocks come from the C library's heap, always: a library has no `allocator`
field in `std/build.yo`, cannot declare `global_allocator` (E0960, whose message now says this), and after C0 Generation
B part 3 has no flag. The one unsound combination, a program on another heap freeing a library's block, is filed as
`issues/fixed/2026-12-12-a-program-on-a-declared-heap-frees-a-yo-librarys-blocks-into-that-heap.md`; its `yo build` error
lands no later than C0 Generation B part 3. No opt-in shared heap is planned until a user needs one.
