# `asm`: two operands in one register, any string as a place, a runtime `const_val` and a literal `%` reach the C compiler unchecked

**Severity:** S1 — silently wrong values: Clang accepts two operands in one explicit register and gives both the same value; `in("xmm0", x)` is any place, not `xmm0`

**Found**: 2026-12-23, fixing
`issues/fixed/2026-12-23-an-asm-out-may-share-an-input-register-and-positions-count-inputs-first.md`.
Checked on x86_64 Linux with gcc 14.3 and clang 21.1, at -O0 and -O2: §1 and §2
on the C that `asm` stands for, §3 and the `mem` row of §5 on Yo programs; the
rest was read in `src/codegen/exprs/asm.yo`.

**Fixed** with it (v0.2.93). Tests: `tests/asm-operands.test.yo`.

## 1. Two operands in one explicit register (S1)

```yo ignore
asm("addl {a:e}, {r}\n addl {b:e}, {r}", inout("r", reg, y), in("a", "eax", x), in("b", "eax", i32(7)))
```

GCC rejects the block ("‘asm’ operand has impossible constraints or there are not
enough registers"). Clang compiles it, and both inputs are read from one register.
The same holds for an `out` and an `in`, an `inout` and an `in`, and two outputs
in one register. The evaluator now reports every pair but an `in` with a
`lateout`.

## 2. A string that names no register (S1)

`in("xmm0", x)` was emitted as the constraint `"xmm0"`, which GNU C reads letter
by letter: an SSE register, or memory, or the place of operand 0. Both compilers
accept it. A place left out (`out("o", i32)`) passed the same way, as the
constraint `"o"`. A string that is not a register the target has a constraint for
is now an error; `raw("…")` is the way to write a constraint.

## 3. A runtime `const_val`

`const_val(y)` with a runtime `y` wrote the C name of the variable into the
template:

```
relocation R_X86_64_32 against undefined symbol `__yo_v_y' can not be used when making a PIE object
```

It is now an error, and the digits come from the compile-time value rather than
from a C expression.

## 4. The template

- A literal `%` was not escaped, so `movl $7, %eax`, as the manual writes it, was
  a GNU C operand reference.
- `{{` and `}}` became bare braces, which GNU C reads on x86 as a list of
  assembler dialects.
- `{{0}}` beside a `const_val` was read as a placeholder ("operand number out of
  range").
- `:x` on aarch64 was renamed to `w`, the modifier of the 32-bit name.
- `{}` passed the evaluator.

## 5. Values and `global_asm`

- `in(mem, value)` of anything but a variable failed ("memory input 1 is not
  directly addressable").
- The values of `in` operands were expressions inside the `__asm__`, and those of
  `inout` operands were computed before it, so `in(reg, f()), inout(reg, g())`
  called `g` first.
- Every string of `global_asm(a, b)` after the first was dropped.
- A `global_asm` in a generic function was emitted once per version of the
  function, which defines its symbols twice.
- Without a section directive a `global_asm` lands in whatever section GCC has
  open at -O0 (a data section: the call crashes). It now starts in the text
  section.
