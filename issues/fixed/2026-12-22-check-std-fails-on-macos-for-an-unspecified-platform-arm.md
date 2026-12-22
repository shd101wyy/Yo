# `yo check ./std` fails on macOS: `own_stream_socket` has no written spec there

**Severity:** S2 — `check ./std` ends rc=1 on macOS (211 of 212 files), and no CI job runs it there.

Filed 2026-12-22, seen on develop.

## Reproducer

On macOS, or from another host with the macOS target:

```bash
yo check ./std --std-path ./std
yo compile std/sys/sockinfo.yo --std-path ./std --target aarch64-apple-darwin --skip-c-compiler
```

```
    error: own_stream_socket has no written spec: it returns a value or takes a `&mut` parameter, states no ensures that counts, is not read as its definition, and no trait specifies it; write an ensures, or add the line `sys/sockinfo.yo	own_stream_socket` to <std>/spec-baseline.tsv
```

With `--target x86_64-unknown-linux-gnu` or `--target x86_64-pc-windows-msvc`: rc=0. A solver is needed: without
one nothing is proved and the spec baseline is not judged.

## Root cause

`own_stream_socket` (`std/sys/sockinfo.yo`) is a `cond` on `platform`. On every platform but macOS the chosen
arm is the literal `i32(0)`, so the function is read as its definition and owes nothing; on macOS the arm is a
`setsockopt` call and the function owes a written spec. CI ran `check ./std` on Linux only.

## Fix

The function states `ensures(r <= i32(0))`, which holds on every platform (0, or the negative errno). The macOS
legs of `.github/workflows/native.yml` run `check ./std --require-solver`.
