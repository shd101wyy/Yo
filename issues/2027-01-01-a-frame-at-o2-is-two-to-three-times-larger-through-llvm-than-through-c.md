# A frame at `-O2` is two to three times larger through `--backend llvm` than through C

**Severity:** S3 — a recursion reaches a third to a half of the depth that the same program has through C, which matters once `main` has 8 MiB and a thread 2 MiB (VERDICTS-142 A2).

**Found:** 2027-01-01, by the trial of those sizes.

Linux x86_64, the toolchain's clang 22.1.8, v0.2.99 tree (`1f7c4027f3`). Bytes of stack per level, 8 MiB divided by the deepest level reached:

| Recursion | C `-O2` | LLVM `-O2` |
| --- | --- | --- |
| `r := f(n - 1); (r ^ n) + 1` | 16 | 48 |
| `clone()` of a linked list of boxes | 48 | 48 |
| `json.parse` of nested arrays | 434 | 936 |
| `toml.parse` of nested arrays | 741 | 2,114 |

At `-O0` the two are equal or LLVM's is smaller.

## Cause

Two parts:

1. The report of a failed check, `__yo_ll_check_failed`, takes nine arguments. Three of them go on the stack, and the caller's frame holds
   room for them (`sub $0x20,%rsp` in the first row) although the call is never reached. Through C it is
   `__yo_ir_check_failed_at(report, site)` with two. Seen in the disassembly.
2. The printed IR has no `llvm.lifetime` marker (`plans/backlog/LLVM_BACKEND.md`), so two slots whose addresses are taken never share a
   place in the frame, while clang marks the locals of a C block. Not proved for the last two rows: it is the difference that is left.

## Fix

1: give the function the message, the file and the site as one constant, as C does. 2: print the markers outside ASan too; the plan says what a local of a loop needs first.

Part 1 is written on `v02100/ll-check-report`, for v0.3.1: a check whose report is known at compile time takes two arguments there, or four with the numbers
it shows. In a small program with eleven reports, 25 functions lower the stack pointer instead of 44. It does not help `json.parse`: 1,060 bytes a level with it
and 931 without, against 432 through C (Linux x86_64, clang 22.1.8, by the depth reached on 8 MiB). So part 2 is what matters there; that too is known by
elimination, not by printing the markers.
