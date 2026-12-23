# Inline Assembly

`asm(...)` places machine instructions inside a function; `global_asm(...)` emits assembly at the top level of the generated C file. Both become GNU C `__asm__` statements, so the C compiler allocates the registers and an `asm` block costs no call.

Inline assembly is not available in safe code. The compiler checks the shape of the statement (template, operands, types), not what the instructions do: a wrong clobber list or a stray store is undefined behavior. Keep each block in a small function whose signature is safe to call, and gate it by architecture.

## 1. A first example

```yo
{ arch, Arch } :: import("std/process");

add3 :: (fn(x : i32) -> i32)(
  cond(
    (arch == Arch.X86_64) => asm("addl $3, {0}", inout(reg, x)),
    (arch == Arch.Aarch64) => asm("add {0:w}, {0:w}, #3", inout(reg, x)),
    true => (x + i32(3))
  )
);
```

`arch` is a compile-time constant, so only the branch of the target architecture reaches the C output.

An `asm` call has three parts, in this order:

1. **The template**: one or more compile-time strings. Several strings are joined with newlines.
2. **Operands**: `in`, `out`, `inout`, `lateout`, `inlateout`, `const_val`, `sym`.
3. **Options**: `clobber`, `clobber_abi`, `asm_options`. Operands and options may be mixed.

## 2. The template

| Syntax       | Meaning                                       |
| ------------ | --------------------------------------------- |
| `{name}`     | The operand with that name                    |
| `{0}`, `{1}` | An operand by position                        |
| `{name:mod}` | The same, with a register modifier            |
| `{{`, `}}`   | A literal `{` or `}`                          |

A placeholder that names no operand, a position past the last operand and two operands with one name are compile errors.

**Positions.** List outputs first, then inputs, and refer to a `const_val` by name. A position is passed to the C compiler as written, and the C compiler numbers the outputs before the inputs and does not count a `const_val`. Names have no such rule; prefer them as soon as a block has more than one operand.

**Modifiers** choose the width of the register name. On x86_64:

| Modifier | Width      | In `rax` |
| -------- | ---------- | -------- |
| (none)   | from the operand's type | `rax`, `eax`, … |
| `:e`     | 32-bit     | `eax`    |
| `:x`     | 16-bit     | `ax`     |
| `:l`     | 8-bit low  | `al`     |
| `:h`     | 8-bit high | `ah`     |

On aarch64, `:w` prints the 32-bit name (`w0`). Any other modifier is handed to the C compiler unchanged.

**Syntax.** x86 templates are read as AT&T syntax (`movl $7, %eax`). `asm_options(intel_syntax)` selects Intel syntax, and it does so for the whole program: if one block uses it, every x86 block in the program must be written in Intel syntax.

## 3. Operands

| Operand                         | Direction | The last argument is                     |
| ------------------------------- | --------- | ---------------------------------------- |
| `in(name?, place, value)`       | read      | the value                                |
| `out(name?, place, target)`     | write     | a type, a variable, or `_`               |
| `inout(name?, place, value)`    | both      | the initial value                        |
| `lateout(name?, place, target)` | write     | as `out`                                 |
| `inlateout(name?, place, value)` | both     | as `inout`                               |
| `const_val(name?, value)`       | constant  | a compile-time integer, written into the template |
| `sym(name?, symbol)`            | address   | a function; passed as an `"i"` input     |

The type of an operand is an integer, a float, a pointer or `bool`. Anything else (`String`, `ArrayList`, a struct, a handle) is a compile error.

### Outputs

What the last argument of an `out` is decides where the result goes:

```yo
// A type: the output is the value of the asm expression.
count := asm("popcntq {n}, {count}", out("count", reg, u64), in("n", reg, bits));

// Several types: a tuple, in the order written.
(lo, hi) := asm("rdtsc", out("eax", u32), out("edx", u32));

// A variable: the block writes to it. An uninitialized one is initialized by it.
total : i32;
asm("movl $7, {0}", out(reg, total));

// `_`: the register is overwritten and the value is dropped.
asm("cpuid", inout("eax", u32(0)), out("ebx", _), inout("ecx", u32(0)), out("edx", _));
```

An `inout` always contributes to the value of the expression; the variable that supplied its initial value is not changed. With no output in the value, the expression is `()`.

### An output that is written early

The C compiler may give an `out` operand the register of an input: it assumes that the block reads every input before it writes an output. A block that writes first must use `lateout`, which keeps the output in a register of its own:

```yo
sum := asm(
  "movl {a}, {sum}",
  "addl {b}, {sum}", // `b` is read after `sum` is written
  lateout("sum", reg, i32),
  in("a", reg, a),
  in("b", reg, b)
);
```

The generated constraints are `=` for `out`, `=&` for `lateout`, `+` for `inout` and `+&` for `inlateout`. This is the reverse of Rust's names, where `out` has a register of its own and `lateout` may share one.

## 4. Where an operand lives

| Place      | x86_64            | aarch64 | Meaning                      |
| ---------- | ----------------- | ------- | ---------------------------- |
| `reg`      | `"r"`             | `"r"`   | Any general-purpose register |
| `reg_byte` | `"q"`             |         | A register with an 8-bit name |
| `reg_abcd` | `"Q"`             |         | `a`, `b`, `c` or `d`         |
| `xmm_reg`  | `"x"`             | `"w"`   | A SIMD or float register     |
| `ymm_reg`  | `"x"`             |         | A 256-bit SIMD register      |
| `imm`      | `"i"`             | `"i"`   | An immediate constant        |
| `mem`      | `"m"`             | `"m"`   | A memory operand             |

An x86 register can be named by a string: `"rax"`, `"rbx"`, `"rcx"`, `"rdx"`, `"rsi"`, `"rdi"` and their narrower names (`"eax"`, `"ax"`, `"al"`, …). With no name argument, the register's name is also the operand's name, so a register that is both read and written by separate operands needs two names:

```yo
// write(1, buf, len) on x86_64 Linux
written := asm(
  "syscall",
  out("ret", "rax", i64),
  in("nr", "rax", i64(1)),
  in("rdi", i64(1)),
  in("rsi", buf),
  in("rdx", len),
  clobber("rcx", "r11", "memory")
);
```

Other registers (`r8` to `r15`, `xmm0`, and every aarch64 register) cannot be named as a place. Use a register class, and move the value in the template if the instruction needs a fixed register. Any register may appear in `clobber`.

## 5. Clobbers

`clobber(...)` lists what the block changes besides its outputs:

- `"memory"`: it reads or writes memory that is not an operand;
- `"cc"`: it changes the status flags;
- a register name, for example `"rcx"`.

`clobber_abi("C")` lists every register that a C function may change, with the flags and memory: `rax`, `rcx`, `rdx`, `rsi`, `rdi`, `r8` to `r11` and `xmm0` to `xmm15` on x86_64; `x0` to `x18`, `x30` and `v0` to `v31` on aarch64. A register cannot be both a clobber and an operand, so a block with an operand in `"rax"` lists its clobbers one by one.

`asm("", clobber("memory"))` is a compiler barrier.

## 6. Options

| Option                                    | Effect                                                                                            |
| ----------------------------------------- | ------------------------------------------------------------------------------------------------- |
| `volatile`                                | The default: the block is always emitted, even if its outputs are unused                           |
| `pure`                                    | Removes `volatile`: the C compiler may drop or merge the block                                     |
| `intel_syntax`                            | The program's x86 blocks are in Intel syntax                                                       |
| `noreturn`                                | Control does not leave the block: what follows is unreachable                                      |
| `att_syntax`                              | Documents the default syntax; changes nothing                                                      |
| `nomem`, `readonly`, `nostack`, `preserves_flags` | Document the block for a reader; the generated code is the same                            |

A block with `noreturn` has the result type of the enclosing function, so it can be the function's tail:

```yo
trap :: (fn() -> i32)(asm("ud2", asm_options(noreturn)));
```

## 7. `global_asm`

`global_asm(template)` takes one compile-time string, has no operands, and is emitted once at the top level of the C file. The string goes to the assembler unchanged: `{` and `%` have no special meaning in it.

Call it inside a function that the program uses; a `global_asm` written at the top level of a module is not emitted.

```yo
extern("Yo", my_answer : (fn() -> i32));

main :: (fn() -> unit)({
  global_asm(".globl my_answer\nmy_answer:\n  movl $42, %eax\n  ret");
  println(&unsafe(my_answer()));
});
```

## 8. Targets and compile-time evaluation

- **C compilers.** GCC, Clang and `zig cc` accept the generated `__asm__`. A register or an instruction that the target does not have is reported by the C compiler, against the generated C file.
- **WebAssembly** has no inline assembly. The program compiles, and a block that is reached aborts the process, so gate every block by `arch`.
- **`sym`** needs a non-position-independent build on x86_64 Linux: the address of a function is not an immediate in a position-independent executable. Calling the symbol by its name in the template (`call my_answer`) works in both.
- **`asm` runs at run time only.** A function that contains it cannot be evaluated at compile time.
