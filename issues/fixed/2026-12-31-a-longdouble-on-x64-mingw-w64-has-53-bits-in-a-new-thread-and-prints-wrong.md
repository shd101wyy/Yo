# On x86_64 mingw-w64 a `longdouble` is computed to 53 bits and printed wrong

**Severity:** S2: wrong numbers with no error, on `x86_64-pc-windows-gnullvm` and `x86_64-pc-windows-gnu`

`long double` there is x87's, 80 bits wide with 64 of precision. Two things of Windows do not know it:

- **Arithmetic.** Windows starts a thread with the x87 unit set to 53 bits. mingw-w64 sets 64 for the first thread of a program, and
  Yo runs `main` on a thread of its own. The extreme values of `i64` and `u64` did not come back from a `longdouble`.
- **Printing.** The `snprintf` of Windows' C library reads 64 bits for `%Lg`, as MSVC's `long double` has.

`-msvc` and arm64 are not concerned: `long double` is a `double` there.

**Found by** the gate G-T of the bundled toolchain on Windows x64 (run 52880942337): five tests of `tests/longdouble-cast.test.yo` and
"C-interop integers, longdouble, and unit stringify".

> **Fixed 2026-12-31:** each entry of a thread that Yo starts resets the unit (`__YO_THREAD_FPU_INIT`, `src/codegen/types/generation.yo`),
> as mingw-w64's own thread library does. The emitted C asks for mingw-w64's `printf` (`src/codegen/c/collection.yo`). Those tests
> run on Windows x64 in the gate.
