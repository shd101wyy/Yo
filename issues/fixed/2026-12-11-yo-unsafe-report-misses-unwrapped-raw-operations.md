# `yo unsafe-report` misses unwrapped raw operations

**Severity:** S3 — in a file with `pragma(Pragma.AllowUnsafe);`, a bare pointer read (`p.*`) and bare pointer arithmetic (`p.add(usize(1))`) compile without an `unsafe(...)` wrap, and `yo unsafe-report` then shows "unsafe(...) sites: 0" for the file. The report that is meant to list the unsafe surface misses exactly the code that skipped the convention. Memory safety is unchanged: the file is already privileged, and the report still lists it.

- Filed: 2026-12-11, from the probes of [`VERDICTS-111`](../plans/verdicts/VERDICTS-111-proved-by-default.md) ("The unsafe surface").
- Status: fixed in v0.2.93 by PROVED_BY_DEFAULT UA-A (VERDICTS-112). A raw operation outside `unsafe(...)` is E1001 in every file, so the reproducer's bare `p.*`, `p.add(usize(1))` and `addr_of(x)` no longer compile, and `yo unsafe-report` lists every site and each unsafe function. Tests: `tests/safe-code-structural-gates.test.yo` ("a raw operation outside unsafe(...) is E1001"), `tests/cli-cases/unsafe-report-lists-unsafe-functions`. It reproduced with `yo 0.2.86` on `origin/develop` `10b987a4d`.

## Reproducer

`issues/repros/2026-12-11-yo-unsafe-report-misses-unwrapped-raw-operations.yo`:

```yo
pragma(Pragma.AllowUnsafe);
{ println } :: import("std/fmt");

read :: (fn(p : *i32) -> i32)(p.*);

step :: (fn(p : *i32) -> *i32)(p.add(usize(1)));

main :: (fn() -> unit)({
  x := i32(42);
  println(read(addr_of(x)));
});
export(main);
```

`yo check <repro>` gives `evaluator OK` (rc 0). `yo compile <repro> -o /tmp/v111x && /tmp/v111x` prints `42` (rc 0). `yo unsafe-report <repro>` (rc 0) gives:

```text
Unsafe surface report
=====================

Scanned 1 .yo file(s); 1 declare pragma(Pragma.AllowUnsafe);.
  unsafe(...) sites: 0
    extern-call: 0
    deref:       0
    arith:       0
    addr-of:     0
    other:       0
  asm(...) sites:    0
  extern(...) sites: 0

Privileged files (declare pragma):
  raw.yo
```

(The last line names the probe's original file name.)

## Root cause

There are two parts. Neither is a slip in the scanner. Both are the current rule.

- **The compiler enforces the wrap only around a call to an `extern "c"` function.** In a privileged file, a pointer read, pointer arithmetic, `addr_of(...)` and `asm(...)` need no wrap. `docs/en-US/FFI.md` (the raw-pointer bullet) says so: the wrap is "the per-operation AUDIT MARKER … not a second compiler gate: a bare `p.*` in a pragma'd file compiles".
- **`yo unsafe-report` keys on the token.** `src/unsafe-report.yo` scans each line for `unsafe(` (around line 392) and classifies what is inside the wrap (`_classify_unsafe_body`, around line 281). A raw operation outside a wrap is never seen. The command's help says it lists "unsafe(...) sites". It reports sites, not functions.

## Fix

Fixed by PROVED_BY_DEFAULT step UW, which lands as UA-A of [`VERDICTS-112`](../plans/verdicts/VERDICTS-112-delete-allow-unsafe.md) (v0.2.93, before the 0.3 freeze; [`PROVED_BY_DEFAULT`](../plans/backlog/PROVED_BY_DEFAULT.md)), with these changes:

- every raw operation (`p.*`, pointer arithmetic, `addr_of(...)`, `asm(...)`, an integer cast to a pointer, a union member read) is an error outside `unsafe(...)`;
- a call whose declared signature takes a type that exposes `*(T)` goes inside `unsafe(...)` too (rule P);
- an `unsafe(...)` with none of them inside is an error;
- `yo unsafe-report` lists functions, each with its contract and its `assumed()` clauses.

Gate PD9 then compares the functions that `yo unsafe-report --json` lists with the functions the verifier skipped, in CI.

Regression test: UA-A adds this reproducer as an expected-error case. It passes when `yo check` rejects the bare `p.*` and `p.add(...)`. It fails on today's tree, which accepts them.
