# Inline Assembly

`asm(...)` places machine instructions inside a function; `global_asm(...)` places assembly at the top level of the program. An `asm` block is inline assembly as GNU C's `__asm__` has it: the compiler allocates the registers, and the block costs no call.

Inline assembly is an unsafe operation: write each `asm(...)` inside `unsafe(...)` (E1001 without it). `global_asm(...)` needs none, and a call of the function it defines does. The compiler checks the shape of the statement (template, operands, types), not what the instructions do: a wrong clobber list or a stray store is undefined behavior. Keep each block in a small function whose signature is safe to call, and gate it by architecture.

## A first example

```yo
{ arch, Arch } :: import("std/process");

add3 :: (fn(x : i32) -> i32)(
  cond(
    (arch == Arch.X86_64) => unsafe(asm("addl $3, {0}", inout(reg, x))),
    (arch == Arch.Aarch64) => unsafe(asm("add {0:w}, {0:w}, #3", inout(reg, x))),
    true => (x + i32(3))
  )
);
```

`arch` is a compile-time constant, so only the branch of the target architecture reaches the output.

An `asm` call has three parts, in this order:

1. **The template**: one or more compile-time strings. Several strings are joined with newlines.
2. **Operands**: `in`, `out`, `inout`, `lateout`, `inlateout`, `const_val`, `sym`.
3. **Options**: `clobber`, `clobber_abi`, `asm_options`. Operands and options may be mixed.

Every argument before the first operand or option is part of the template, a computed string (`"mov {0}, " + SOURCE`) included.

## The template

| Syntax       | Meaning                                       |
| ------------ | --------------------------------------------- |
| `{name}`     | The operand with that name                    |
| `{0}`, `{1}` | The operand at that position, counted from 0  |
| `{name:mod}` | The same, with a register modifier            |
| `{{`, `}}`   | A literal `{` or `}`                          |

Every other character is literal, `%` included. A template is an ordinary string, so its escapes are decoded once, by the string literal: `"\n"` is a newline, and `"\\n"` reaches the assembler as a backslash and an `n`. A placeholder that names no operand, a position past the last operand and two operands with one name are compile errors.

**Positions** count all operands in the order written, whatever their kind: in `asm("movl {0}, {1}", in(reg, x), out(reg, i32))`, `{0}` is the input. An operand with a name has a position too. Prefer names as soon as a block has more than two operands.

**Modifiers** choose the width of the register name. On x86_64:

| Modifier | Width      | In `rax` |
| -------- | ---------- | -------- |
| (none)   | from the operand's type | `rax`, `eax`, … |
| `:e`     | 32-bit     | `eax`    |
| `:x`     | 16-bit     | `ax`     |
| `:l`     | 8-bit low  | `al`     |
| `:h`     | 8-bit high | `ah`     |

On aarch64, `:w` prints the 32-bit name (`w0`) and `:x` the 64-bit name (`x0`). Any other modifier is handed to the compiler unchanged.

**Syntax.** x86 templates are read as AT&T syntax (`movl $7, %eax`). `asm_options(intel_syntax)` selects Intel syntax for the block. Through C the program has one syntax: if a function it uses has a block in Intel syntax, a block in AT&T syntax or a `global_asm` is an error (E1516), and with `--backend llvm` each block is read in its own syntax. A block without an instruction, `asm("")`, fits both.

## Operands

| Operand                         | Direction | The last argument is                     |
| ------------------------------- | --------- | ---------------------------------------- |
| `in(name?, place, value)`       | read      | the value                                |
| `out(name?, place, target)`     | write     | a type, a variable, or `_`               |
| `inout(name?, place, value)`    | both      | the initial value                        |
| `lateout(name?, place, target)` | write     | as `out`                                 |
| `inlateout(name?, place, value)` | both     | as `inout`                               |
| `const_val(name?, value)`       | constant  | a compile-time integer, written into the template |
| `sym(name?, function)`          | symbol    | a function; its symbol is written into the template |

The value or target is the last argument of an operand: an argument after it is a compile error (E0967).

In AT&T syntax a constant carries a `$`, so a `const_val` used as an immediate is written `${c}`; a bare `{c}` is the memory at that address:

```yo
four := unsafe(asm("movl ${c}, {r}", out("r", reg, i32), const_val("c", 4)));
```

The type of an operand is an integer, a float, a pointer or `bool`. Anything else (`String`, `ArrayList`, a struct, a handle) is a compile error.

### Outputs

What the last argument of an `out` is decides where the result goes:

```yo
// A type: the output is the value of the asm expression.
count := unsafe(asm("popcntq {n}, {count}", out("count", reg, u64), in("n", reg, bits)));

// Several types: a tuple, in the order written.
(lo, hi) := unsafe(asm("rdtsc", out("eax", u32), out("edx", u32)));

// A variable: the block writes to it. An uninitialized one is initialized by it.
total : i32;
unsafe(asm("movl $7, {0}", out(reg, total)));

// `_`: the register is overwritten and the value is dropped.
unsafe(asm("cpuid", inout("eax", u32(0)), out("ebx", _), inout("ecx", u32(0)), out("edx", _)));
```

The values of the operands are computed in the order written, before the block runs.

An `inout` always contributes to the value of the expression; the variable that supplied its initial value is not changed. With no output in the value, the expression is `()`.

### `out` and `lateout`

An `out` has a register of its own, so the block may write it before it has read every input:

```yo
sum := unsafe(
  asm(
    "movl {a}, {sum}",
    "addl {b}, {sum}", // `b` is read after `sum` is written
    out("sum", reg, i32),
    in("a", reg, a),
    in("b", reg, b)
  )
);
```

A `lateout` may be given the register of an input. It saves a register, and it is correct only if the block reads every input before it writes the output:

```yo
triple := unsafe(asm("imull $3, {n}, {triple}", lateout("triple", reg, i32), in("n", reg, n)));
```

`inout` and `inlateout` differ in the same way: an `inlateout` may share its register with an input that has the same value. The names and their meaning are Rust's; the generated constraints are `=&` for `out`, `=` for `lateout`, `+&` for `inout` and `+` for `inlateout`. A `mem` output has no register, so it takes no `&`. When in doubt, write `out` and `inout`.

## Where an operand lives

| Place      | x86_64            | aarch64 | Meaning                      |
| ---------- | ----------------- | ------- | ---------------------------- |
| `reg`      | `"r"`             | `"r"`   | Any general-purpose register |
| `reg_byte` | `"q"`             |         | A register with an 8-bit name |
| `reg_abcd` | `"Q"`             |         | `a`, `b`, `c` or `d`         |
| `xmm_reg`  | `"x"`             | `"w"`   | A SIMD or float register     |
| `ymm_reg`  | `"x"`             |         | A 256-bit SIMD register      |
| `imm`      | `"i"`             | `"i"`   | An immediate constant        |
| `mem`      | `"m"`             | `"m"`   | A memory operand             |
| `raw("…")` | as written        | as written | A GCC-style constraint, for example `raw("rm")`; the operand kind adds the `=`, `+` and `&` |

An x86 register can be named by a string: `"rax"`, `"rbx"`, `"rcx"`, `"rdx"`, `"rsi"`, `"rdi"` and their narrower names (`"eax"`, `"ax"`, `"al"`, …). With no name argument, the register's name is also the operand's name, so a register that is both read and written by separate operands needs two names:

```yo
// write(1, buf, len) on x86_64 Linux
written := unsafe(
  asm(
    "syscall",
    lateout("ret", "rax", i64),
    in("nr", "rax", i64(1)),
    in("rdi", i64(1)),
    in("rsi", buf),
    in("rdx", len),
    clobber("rcx", "r11", "memory")
  )
);
```

Two operands cannot hold one register at the same time: an `in` and a `lateout` can share it, as above, and any other pair is a compile error.

Other registers (`r8` to `r15`, `xmm0`, and every aarch64 register) cannot be named as a place; that is a compile error. Use a register class, and move the value in the template if the instruction needs a fixed register. Any register may appear in `clobber`.

## Clobbers

`clobber(...)` lists what the block changes besides its outputs:

- `"memory"`: it reads or writes memory that is not an operand;
- `"cc"`: it changes the status flags;
- a register name, for example `"rcx"`.

Several `clobber(...)` parts add up.

`clobber_abi("C")` lists every register that a C function may change, with the flags and memory: `rax`, `rcx`, `rdx`, `rsi`, `rdi`, `r8` to `r11` and `xmm0` to `xmm15` on x86_64; `x0` to `x18`, `x30` and `v0` to `v31` on aarch64. A register cannot be both a clobber and an operand, so a block with an operand in `"rax"` lists its clobbers one by one. `"C"` is the only argument it takes, and it has no register list on 32-bit x86 and arm, where it is a compile error (E0967): list the registers with `clobber(...)`.

`asm("", clobber("memory"))` is a compiler barrier.

## Options

A block has at most one `asm_options(...)`, which lists all its flags: a second one is a compile error, and so are `pure` with `volatile` and `att_syntax` with `intel_syntax` (E0967).

| Option                                    | Effect                                                                                            |
| ----------------------------------------- | ------------------------------------------------------------------------------------------------- |
| `volatile`                                | The default: the block is always emitted, even if its outputs are unused                           |
| `pure`                                    | Removes `volatile`: the compiler may drop or merge the block                                     |
| `intel_syntax`                            | The x86 block is in Intel syntax (one syntax for the program through C, E1516)                     |
| `noreturn`                                | Control does not leave the block: what follows is unreachable                                      |
| `att_syntax`                              | Documents the default syntax; changes nothing                                                      |
| `nomem`, `readonly`, `nostack`, `preserves_flags` | Document the block for a reader; the generated code is the same                            |

A block with `noreturn` has the result type of the enclosing function, so it can be the function's tail:

```yo
trap :: (fn() -> i32)(unsafe(asm("ud2", asm_options(noreturn))));
```

## `global_asm`

`global_asm(...)` takes one or more compile-time strings, which are joined with newlines. It has no operands, and is emitted once at the top level of the program, in the text section. The text goes to the assembler unchanged: `{` and `%` have no special meaning in it.

Write it at the top level of a module. Every module that the program imports emits its own.

```yo
{ arch, Arch } :: import("std/process");

cond(
  (arch == Arch.X86_64) => global_asm(
    ".globl my_answer",
    "my_answer:",
    "  movl $42, %eax",
    "  ret"
  ),
  true => ()
);

extern("Yo", my_answer : (fn() -> i32));
answer :: (fn() -> i32)(unsafe(my_answer()));
```

A `global_asm` inside a function is emitted if the program uses the function. On macOS the assembler's name of a C symbol starts with an underscore (`_my_answer`).

## Targets and compile-time evaluation

- **Compilers.** Clang, `zig cc` and, with `--backend c`, GCC accept the assembly. A register or an instruction that the target does not have is reported by the compiler, against the generated file.
- **WebAssembly** has no inline assembly. The program compiles, and a block that is reached aborts the process, so gate every block by `arch`.
- **`sym`** takes a function that is known at compile time and works in position-independent executables. `call {f}` (x86_64) and `bl {f}` (aarch64) call it; the block follows the calling convention and lists the clobbered registers itself.
- **`asm` runs at run time only.** A function that contains it cannot be evaluated at compile time.
