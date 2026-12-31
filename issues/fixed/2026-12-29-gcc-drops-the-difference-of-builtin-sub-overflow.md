# gcc drops the difference that `__builtin_sub_overflow` made while a later one still reads it

**Severity:** S1: a silently wrong value, in C printed from the lowered body (`YO_EMIT_VIA=auto|yir`, which is not the default) and built with gcc at `-O2` or `-O3`.

This Yo function returned 0 for `take(10, 4, 5)` where 5 is right, when gcc did not inline it:

```yo
take :: (fn(end : usize, i : usize, need : usize) -> usize)({
  if(end == i, {
    return(usize(100));
  });
  left := (end - i);
  cond((left < need) => left, true => need)
});
```

It was found as a program that never ends: workload P of `scripts/bench/coroutines.yo` with `YO_EMIT_VIA=auto` and gcc 14.3 at `-O2`, where the bytes to take from a chunk were the constant 0.

## The C, reduced

```c
#include <stdio.h>
#include <stdlib.h>
__attribute__((noinline)) unsigned long take(unsigned long end, unsigned long i, unsigned long need) {
  if (end == i) return 100;
  unsigned long t;
  if (__builtin_sub_overflow(end, i, &t)) abort();
  unsigned long left = end - i;
  return left < need ? left : need;
}
int main(void) { printf("%lu\n", take(10, 4, 5)); return 0; }
```

`-O0` and `-O1` print 5. `-O2` prints 0 with gcc 14.3.0, 15.2.0, 15.3.0 and 16.2.0 on x86-64. clang prints 5 at every level. The machine code has no subtraction left:

```asm
cmpq %rsi, %rdi
je   .L6
jb   .L4
xorl %eax, %eax
ret
```

## Cause: gcc, not our C

The function above has no undefined behaviour: every operand is an unsigned parameter, `t` is written by the builtin, nothing is read through a pointer. On the whole program, the undefined-behaviour and address sanitizers of both compilers and clang's memory sanitizer report nothing, and `-fwrapv`, `-fno-strict-aliasing`, both together, `-ftrivial-auto-var-init=zero` and `-fno-delete-null-pointer-checks` change nothing. (`-fno-gcse`, `-fno-tree-vrp` and `-O1` hide it, because the code that reaches the pass below is another.)

The RTL dumps show the step that goes wrong. Before the second CSE pass (`-fdump-rtl-cse2`) the function has:

1. `flags = compare(end, i)` for `end == i`;
2. one instruction that sets both `flags = compare(end, i)` and `r169 = end - i`, from the builtin, with the note `REG_UNUSED r169`, right at that point;
3. `r170 = end - i`, from the operator.

The pass finds that `r170` equals `r169`, makes the later code read `r169` and deletes 3. It then finds that the flags of 2 are those of 1, and deletes 2 as an instruction that sets nothing but the flags: the note of `r169`, which the pass itself has made false, still says that nobody reads it. After the pass `r169` is read and never set. gcc's bug tracker has several wrong programs of this kind, a stale `REG_UNUSED` note believed in a CSE pass (PR 40209 and the ones that depend on it); this one was not found there.

So the pattern is: a comparison of `a` with `b`, `__builtin_sub_overflow(a, b, &t)` with `t` unused, and another `a - b`. To see what else has it, 1440 small functions were generated: five integer types, `+ - *`, twelve preceding comparisons, eight uses, each with a check. Compared with `-O0`, at `-O2`:

| Check | gcc 14.3 | gcc 15.3 | gcc 16.2 | clang 21 |
| --- | --- | --- | --- | --- |
| the builtin, its result thrown away | 8 wrong | 8 wrong | 12 wrong | 0 |
| the builtin, its result used as the operator's value | 4 wrong | 4 wrong | 6 wrong | 0 |
| `a >= b` for an unsigned difference, the builtin for the rest | 0 | 0 | 0 | 0 |

With gcc 14 and 15 the wrong ones are all unsigned 32-bit and 64-bit subtractions after `a == b`.

## Fix

The printer tests an unsigned subtraction with a macro, `__yo_ir_unsigned_difference(a, b, &t)` (`_unsigned_difference`, `src/codegen/yir/context.yo`). Except under clang it is `(t = a - b, a >= b)`, the form of the last row. Under clang it stays the builtin, whose code is better there: a coroutine resumed once for each byte costs 47.9 instructions a byte with it and 49.9 without.

Using the value that the builtin made instead of a second subtraction, which the printer does for all three operators, is not enough by itself: the second row fails where that value is not read and the program has another `a - b`.

The tree emitter's `__yo_sub_chk_u64` has always compared, so no program built with the default setting had this. The golden `tests/yir/print/values.c` has the macro.
