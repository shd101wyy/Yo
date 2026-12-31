# On the MSVC targets the tree emitter's C evaluates two checked operands right to left, so another check fails first

**Severity:** S3

**Found:** 2026-12-31, by a generated program on Windows x64 (run 52963258646, `scripts/backend-programs.py`, seed 3020).

## Reproducer

Both operands of the subtraction overflow. In Yo the left one is evaluated first.

```yo ignore
((a.m6 + a.m6) - (a.m6 * b.m6))
```

On `x86_64-pc-windows-msvc`, `yo compile a.yo --cc clang`:

| Printer | The report |
| --- | --- |
| C from the lowered body (the default since v0.2.98) | `integer addition overflow (at a.yo:266:418)` |
| C from the tree (`YO_EMIT_VIA=tree`) | another text at the same line of output; the exit code is the same |

On Linux both of them and LLVM say the same. The run stopped at this difference, so LLVM was not compared on Windows for this seed.

## Root cause

C leaves the order of a call's arguments open. clang takes them left to right, but right to left for a target with Microsoft's C++ ABI,
in C too:

```c
int f(void) { return s(a(), b()); }   /* x86_64-pc-windows-msvc, aarch64-pc-windows-msvc: b, a, s; windows-gnu, Linux: a, b, s */
```

The tree emitter writes checked operands as nested arguments. A lowered body has one operation in a statement, so the order is Yo's.

## Repair

None of its own: v0.2.99 deletes the tree emitter. The C that Yo prints elsewhere (the run time, the functions of the C unit of an LLVM
build) must not have two calls with an effect as arguments of one call.
