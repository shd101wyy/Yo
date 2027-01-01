# On Windows the program of `llvm-body-clang.test.yo` ends abnormally

**Severity:** S2 (until the cause is known: a fault of the LLVM printer on Windows, or of the test's own C half; to be explained before LLVM is the default there)

## Reproducer

`yo test tests/internal/llvm-body-clang.test.yo --parallel 1 -v --std-path ./std` on Windows x64 and arm64. The test stops at `-lm`
first, which Windows does not have; with that taken out (run 53034711945, d7bc696e1e, compilers built through C and through LLVM):

```text
  ✗ llvm body: clang compiles the bodies and each operator gives the answer written for it
    clang (LLVM 20) -O0: exit -1

     (at tests/internal/llvm-body-clang.test.yo:45:7)
```

## What is known

- The printed IR (`tests/llvm/bodies.yo`) compiles and links with its C half (`tests/llvm/bodies.c`). The program then ends without an
  exit code and without a line of output, at `-O0`, on both chips. On Linux it gives 0 wrong of 1,904 answers at each level.
- No other check on Windows shows a fault of this kind: the language suite, std, 240 generated programs for each chip and the
  compiler's own build through LLVM agree with C.
- The C half leaves a panic with `longjmp`, which on Windows unwinds the stack through the printed functions. A program of Yo does not
  do that. This is a guess at the place and is not checked.

## To do

Run it with the C half that names the section and the exception (branch `v0299/windows-llvm-tests`).
