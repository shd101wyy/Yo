# `--report`: no index into `s.as_bytes()` is proved

**Severity:** S3 (the check stays and runs; but the pack's own way to read a string's bytes is out of the prover's reach).

**Found:** 2026-12-30, while writing the tasks of the proved-arm pilot (`scripts/eval/proved`), with the released v0.2.97.

## Reproducer

```yo
first_byte :: (fn(s : &str, requires(s.len() > usize(0))) -> u8)(s.as_bytes()(usize(0)));
export(first_byte);
```

`yo check first.yo --report`:

```text
first.yo:1:67: first_byte: requires of index: runs (not tried: the prover does not know what a call does with a raw pointer)
```

A loop over `bytes := s.as_bytes()` with `i < bytes.len()` gives the same line. The same loop over an `&ArrayList(u8)` is proved, and so is `byte_at` of a `String`
(`tests/spec/fixtures/valid/verify-strings.yo#last_byte`); a `str` has no `byte_at` (E0610).

## Why it matters

`s.as_bytes()(i)` is how the language pack reads a byte (`first_digit` in "Strings, Option, Result, errors"). So a parser written as the pack shows has none of its
indexes proved.

## Cause

Not looked into beyond the message: `as_bytes` makes the slice from the string's raw pointer. The likely fix is an `ensures` on it that says that the slice is as long as the
string, with the call taken by that contract and not entered.
