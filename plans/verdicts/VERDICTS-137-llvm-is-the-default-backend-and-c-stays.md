# VERDICTS-137: LLVM is the default backend before v0.3.0, and the C backend stays

> **Amended 2026-12-25 by the maintainer**: "Lets bundle our own clang and linker like zig did". "No toolchain is
> bundled before v0.3.0" (point 7, and row 3 of what may be overturned) no longer holds:
> [`VERDICTS-138`](VERDICTS-138-the-bundled-toolchain.md).
>
> **Amended 2026-12-25 by the maintainer**: "lets not freeze the language. We should never freeze". Point 7 needs no
> admission by a freeze; the flags and the field stand (`AGENTS.never-freeze`).
>
> **Amended 2026-12-29 by the maintainer**: "Lets make sure the roadmap has Windows using llvm backend by default as well
> before v0.3.0". Point 1's "which may be after v0.3.0" and row 2 of what may be overturned no longer hold: Windows flips in
> v0.2.101 at the latest, and v0.3.0 waits for it (LLVM_BACKEND §3.10, §8).

**Status: decided by the design adviser, 2026-12-25, on three points the maintainer had already decided; the
maintainer may overturn any row ("What the maintainer may overturn" lists them).** The plan is
[`LLVM_BACKEND`](../backlog/LLVM_BACKEND.md). This file holds the ruling and its reasons.

The maintainer wrote on 2026-12-25: "Please take over the PR 2738 and do a thorough audit on LLVM backend again. I
would like to make it the default backend while still maintaining the C backend, like Zig. And I also would like to
have it shipped before v0.3.0 so please also plan it and update the ROADMAP.md."

So "whether" was not asked. The questions were how, in what order, and what it costs and moves.

**M** marks a figure measured on 2026-12-25 for this verdict (the plan's §11 has the commands), **R** a fact read from
the tree or a named source, *Judgment* an assessment. Nothing was built.

## The ruling

1. **The default follows gates, per target.** v0.2.100 makes LLVM the default on Linux and macOS when the gate G-L
   holds there. Windows flips when G-L holds on Windows, which may be after v0.3.0. The two wasm targets stay on C.
   v0.3.0 is cut on a compiler whose default is LLVM. (*Until 2026-12-30: "for at least 4 days and 15 batteries"; the
   maintainer dropped every waiting time.*)
2. **`yo` writes IR text and a clang process compiles it.** LLVM is never linked into `yo`. A bitcode writer is the
   fallback behind the same writer interface.
3. **The two backends are link-compatible function by function.** The same symbol, the same signature after the C
   ABI, the same layouts. The backend is then the chunked-emission layout with bodies printed as IR, and the shared
   header and chunk 0 stay C.
4. **Yo computes layouts and lowers the C ABI itself, and clang checks both**: a `_Static_assert` per type on every C
   compile, and clang's lowered signature for every prototype of the corpus on every triple Yo ships or tests.
5. **What only C can say stays C**: the runtime, mimalloc, every name of a `c_include`, a varargs body, `main`.
6. **The printer writes no undefined behaviour it has not established**, and none of the facts that make programs
   faster (`noalias` and the rest) before v0.3.0.
7. **No silent switch of backend.** The default is a function of the target. A machine whose compiler cannot read IR
   gets an error with the two remedies. No toolchain is bundled before v0.3.0.
8. **The printer starts now, beside the YIR campaign, as a reader of the form**, on the terms KY has. YIR gains A1 to
   A4 and the printer lanes follow R1 to R4 (LOWERED_IR §16).
9. **The C backend keeps seven jobs** (the plan's §7.3), and a new form of YIR lands with both printers.
10. **v0.3.0 moves by about two weeks**, to between about 2027-02-01 and 2027-03-11.

## The reasons

**Why link compatibility is the centre (3).** The proposal let the printer pick a convention of its own and kept the
C ABI "at the boundary only". That is less code, and it makes the two backends two worlds: a function is in one or
the other, the glue and the tables must be printed twice before anything runs, and a miscompile cannot be narrowed to
a function. With one ABI the printer can print bodies only and leave the rest as the C it is today; a body it cannot
print yet falls back to C and is counted; the compiler builds through the backend from the first week; and bisection
is the same switch. The campaign converged its own printer exactly this way. The price is the C ABI for four
families of triples. Two measurements make it affordable. clang prints the lowered signature of any prototype for
every triple from one machine with no sysroot (M), so each rule is checked against clang on about 44,000 prototypes of
the compiler alone. And the layout rules are checked by the C compiler on every type in every C compile.

**Why text and not bitcode (2).** LLVM promises compatibility for bitcode and none for text (R). Zig writes bitcode
for that reason. But the promise does not cover debug metadata, which "is currently dropped during upgrades" (R), a
bitcode writer is several times the code, and nobody can read its output. The printer of this plan writes a small
plain subset, which clang 18 to 22, Apple clang 21, `zig cc` and `emcc` all read (M). The writer is an interface, so
the serializer can be changed without touching the printer, and the plan names the triggers.

**Why not libLLVM (2).** `yo.c` would stop building with any C compiler, each release would be tied to one LLVM, and
the seed chain would carry it. Zig, the model named, is removing it: "make the main zig executable no longer depend
on LLVM, LLD, and Clang libraries" (R).

**Why it can start now (8).** LOWERED_IR §8.2 forbids "another emitter feature" beside L4 to L7 because a fix to the
tree emitter then needs a twin. A reader of finished bodies needs none. KY was admitted on 2026-12-24 for that reason.
The printer's core imports `src/yir/` and `src/types/` only, so its tests run on the seed against bodies built by the
constructors, and it takes no build slot from the campaign's serial link. The proposal's "after L7" would have put
the whole backend after v0.2.99 and v0.3.0 a month further out.

**Why YIR must change (8).** Four places where a body says "the C compiler will know": a C name that may be a macro
(A1), an `asm` whose operands stay in the tree (A2), a frame whose slots are C macros over `sizeof` (A3), and
operators whose meaning is C's (A4). They cost little while the lanes are writing those files and a census later.

**Why the facts wait (6).** `noalias` gave 3.1x on one kernel and nothing on three (M). It turns every alias the
borrow checker misses into a miscompile, and the checker is being replaced in v0.2.96 with S1s open. rustc kept the
same attribute off for years because of miscompiles in LLVM itself (R). The backend can ship without it and gain it
later behind a gate; it cannot take it back from a release that has miscompiled.

**Why no bundle (7).** The premise that the backend needs a toolchain in the download was wrong for two of three
host families: macOS builds with Apple clang and Windows with clang or zig today (R). Only a Linux machine with gcc
and no clang changes, and the installer already installs clang there. A bundle is a good thing with its own cost, and
`zig cc` reading IR (M) makes a cheap one possible. It is not a condition of the flip.

**Why Windows may be late (1).** Nothing was run on Windows for this verdict. It has the largest runtime template, a
second ABI family and a different `long`. A gate per platform lets Linux and macOS flip without it.

**Why the C backend will not rot (9).** It is on the path of every build (the header and chunk 0), of every battery
(the cross-emit, the twin compilers) and of every release (`yo.c`). That is how Zig keeps its own: every build from
source goes through it.

## What the audit found wrong in the proposal

The plan's §10 has the table. The five that changed the design: it could start before L7; `zig cc` reads IR by
extension; the sanitizers need function attributes and UBSan has no pass over IR; clang replaces a wrong data layout
silently; and only gcc-only Linux machines lose their compiler.

## What is not verified

The plan's §9. The four that could change a ruling: compile time at the compiler's size (not measured; ruling 2's
fallback trigger depends on it), Windows (ruling 1), clang older than 18 (ruling 7's floor), and every date (ruling
10).

## What the maintainer may overturn

1. v0.3.0 moves by about two weeks and carries a default that is one to two weeks old.
2. Windows may flip after v0.3.0.
3. No bundled toolchain before v0.3.0; gcc alone is an error under the default.
4. The C ABI for Yo's own calls, about 1,500 lines, in exchange for mixing by function.
5. No `noalias` and no other fact before v0.3.0.
6. Text, not bitcode.
7. The 0.3 freeze admits `--backend`, `--emit-llvm` and one field of a build step.

## Registry

`LLVM_BACKEND.LB-D1` to `LB-D10` in [`DECISIONS.tsv`](../DECISIONS.tsv), one row per decision of the plan's §1.
`LOWERED_IR.L-D1`'s rule gains a reader.
