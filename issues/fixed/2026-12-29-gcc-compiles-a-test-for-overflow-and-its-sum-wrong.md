# gcc 14 compiles a test for overflow and its sum wrong in a coroutine's loop

**Severity:** S2: a wrong program, under `YO_EMIT_VIA=auto|yir` and gcc only.

`scripts/bench/coroutines.yo`, workload P (the frame decoder as a `coro`), printed from its lowered body and built with gcc 14.3 at `-O2`, never ends:

```sh
YO_EMIT_VIA=auto yo compile scripts/bench/coroutines.yo --std-path ./std --optimize 2 --cc gcc -o bench
BENCH_W=1 BENCH_CORO=1 BENCH_COUNT=5000 BENCH_CHUNK=16 ./bench
```

The C from the old emitter ends, and so does the printed C with clang, with gcc at `-O1`, and with gcc and the address sanitizer.

## Cause

The printer wrote the test and the operation as the body has them, two computations of one difference:

```c
__yo_l28 = (!__builtin_sub_overflow(__yo_l3.__yo_v_end, __yo_l4, &((size_t){0})));
if (!__yo_l28) __yo_ir_check_failed(…);
__yo_l29 = ((size_t)(__yo_l3.__yo_v_end - __yo_l4));
```

In the step of the coroutine, `take`, the smaller of `__yo_l29` and what the frame still needs, is 0 in the machine code whatever the operands are, so the loop makes no progress. gcc's last tree dump (`optimized`) still has the right `MIN_EXPR`; `-fno-gcse`, `-fno-cse-follow-jumps` and `-fno-rerun-cse-after-loop` each make the program right. No reading of the C as undefined was found: clang's undefined-behaviour and memory sanitizers are silent on it.

## Fix

The printer keeps the value that the test has made and uses it after the check (`CSum`, `src/codegen/yir/core.yo`), so the difference is computed once. The program ends with gcc, and both compilers have less to do.
