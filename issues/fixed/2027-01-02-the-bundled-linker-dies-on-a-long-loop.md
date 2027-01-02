# The bundled linker dies on a long loop under ThinLTO

**Severity:** S1

**Status:** fixed in `toolchain-22.1.8-4`. With v0.2.99 a build met it only when it asked for units (`--emit-chunks`), or for
`--backend llvm`; S1 is for the LLVM backend as the default, where every optimized program is linked this way.

On Linux, `yo` with the toolchain 22.1.8-3 could not link an optimized program with a loop whose body is a chain of 130 steps or more,
`x = x * c + q[...]`:

```text
clang: error: unable to execute command: Segmentation fault
clang: error: linker command failed due to signal (use -v to see invocation)
yo: error: compile: C compiler failed (exit 1) on p_chunk000.c
```

**Cause.** lld optimizes the units of a ThinLTO link in threads of its own, one of them even with `--thinlto-jobs=1`, and LLVM goes
down such a chain by recursion. LLVM asks for no stack size but on macOS. musl, the C library of `yo-cc` on Linux, then takes the size
in memory of the executable's program header `PT_GNU_STACK`, and 128 KiB when that is 0, as it was. In gdb the thread's stack pointer
was 16 bytes below its stack, in the guard page. The same toolchain with 8 MiB in those 8 bytes of `yo-cc` links the program.

**Who met it.**

| Build, Linux | Result with 22.1.8-3 |
| --- | --- |
| `--backend llvm` with any optimization: the IR and the C half are two files | dies |
| C with `--emit-chunks 2`, optimized | dies |
| C in one file, the default of v0.2.99; any build with `--optimize 0` | links: no ThinLTO, and clang optimizes in its main thread |
| Yo's own compiler, its C in 29 units | died, twice |
| Yo's own compiler, its IR in 29 files | links, with 76 KiB of stack in the deepest thread |

The loop of 200 steps takes 192 KiB. MD5 and SHA-256 unrolled, 2,000 nested `if` and 4,000 calls in a row link. macOS, where LLVM asks
for 8 MiB, and Windows, where `yo-cc.exe` reserves 16 MiB for a thread, link the loop.

**Way around in v0.2.99:** no `--emit-chunks` (`emit_chunks` in a build file), or `--no-chunk-lto`, or `--cc clang`.

**Fix.** `scripts/toolchain/thread-stacks.py` writes 8 MiB, the most that musl takes, into the header of the published executables and
packs them again; nothing else in the archives changed but the manifest's lines of their name and that file's hash. `build-yo-cc.sh`
passes `-z stack-size=8388608` for the next full build, which writes the same field.

**Test:** the CLI case `a-loop-of-200-steps-links-with-thinlto` links the loop from IR and from C on every host, and `gate.sh` does it in
the gate G-T and reads the header.
