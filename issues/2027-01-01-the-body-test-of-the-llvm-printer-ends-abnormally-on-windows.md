# On Windows the three tests of the LLVM printer compile for another target than they print for

**Severity:** S3 (three compiler-internal tests on Windows; the printer is right, and a build of a program names its compiler)

## Reproducer

`yo test tests/internal/llvm-body-clang.test.yo --parallel 1 -v --std-path ./std` on Windows x64, with `-lm` taken out and a C half that
names its sections (run 53067777374, e06348f982, compilers built through C and through LLVM):

```text
  ✗ llvm body: clang compiles the bodies and each operator gives the answer written for it
    clang (LLVM 20) -O0: exit 8
    wrong: long_doubles:259: cast_long_i64(&v) == 1 && cast_long_f64(&v) == 1.9
    wrong: long_doubles:267: v == (long double)0.1
    long_doubles: exception c0000005
```

No section before `long_doubles` has a wrong answer. On Windows arm64 the program gives 0 wrong of 1,898 at each level, and the test
fails after it, when it removes the program: `requires failed: self.is_ok() (at tests/internal/llvm-body-clang.test.yo:53:35)`. The
two other tests, `llvm-text-clang` and `llvm-values-clang`, pass on x64 and fail at the same place on arm64.

## Root cause

- On Windows a command that names no C compiler builds for `-pc-windows-gnullvm`, the target of the bundled toolchain, where
  `long double` is x87's. The test printed its IR for that and compiled its C half with the system's clang, for
  `-pc-windows-msvc`, where `long double` has 8 bytes. So a function wrote 16 bytes into a variable of 8. `yo --cc clang` says which
  compiler it has before anything is printed (`name_host_compiler`); the test did not.
- On arm64 the clang of the runner is an x64 program and makes x64 programs unless it is told, so the tests did not try arm64 at
  all. An x64 program under emulation is still held when it has ended; a program for arm64 is removed without an error.
- With the right target one answer was left: an array of no element takes 4 bytes on the MSVC ABI, in C as in Yo, and the test
  expected none.
- The handwritten program of `llvm-text-clang` said `signext` of a small integer on every system. On arm64 C widens one on macOS alone,
  and a real program is printed so (`src/codegen/llvm/abi-aarch64.yo`).

## Repair

The tests say that clang compiles (`for_clang` in `tests/llvm/clangs.yo`), and give it the target they print for (`compile_with`).
