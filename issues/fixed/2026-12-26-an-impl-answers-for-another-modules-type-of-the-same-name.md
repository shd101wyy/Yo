# An impl answers for another module's type of the same name

**Severity:** S1: `Type.impls(b.P, Send)` is `false` for a struct of an `i32`, because an unrelated `P` has an `impl(P, !(Send))`. A program that computes with the answer changes silently.

**Status:** FIXED (v0.2.95). The wrong answer came with the fix of [a negative impl below its use](2026-12-26-a-negative-impl-below-its-use-is-not-seen.md) and was in no release. The lookup by name is older: v0.2.94 refused valid programs through it.

## Reproducer

`plain.yo` declares `P :: struct(v : i32);` with `derive(P, Copy, Clone);`. The main module:

```yo ignore
B :: import("./plain.yo");
P :: struct(x : if(Type.impls(B.P, Send), i32, u8));
impl(P, !(Send));
```

`Type.impls(B.P, Send)` was `false`, so `P` held a `u8`. With `impl(P, Drop(...))` in place of the negative impl, `plain.yo`'s `derive(P, Copy, Clone)` was refused, since "`P` implements Drop".

The same lookup reached `std/async/channel.yo` from `std/sync/channel.yo`: both declare a `_ChannelState`, and an impl of the one was evaluated for a question about the other, before the names it uses were imported (E0401, `Variable "Waker" not found`).

## Root cause

The pending impls that could answer a question about a type were found by the name its receivers start with. Two modules can each declare a `P`.

## Fix

The type is told by that name and the module that declares it (`TypeHead`, `src/evaluator/context.yo`). In a module that declares a type of its own by the name, an impl written for the plain name is about that type. `impl(B.P, ...)`, which is recorded under `P` too, and an alias (`P :: B.P`) are still looked at.

Test: `tests/cli-cases/check-two-types-of-one-name`.
