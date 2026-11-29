# `String.from_cstr` returns a `Result` that is never `Err`: it copies the bytes without checking UTF-8

**Severity:** S3 — `String.from_cstr(ptr)` is typed `-> Result(Self, StringError)` and never returns `Err`: it copies the bytes `strlen` counts, unchecked. A caller that matches `.Err(_)` to reject a value that is not UTF-8 has a dead arm, and `env.get` used to hand out a `String` that holds invalid bytes.

- Filed: 2026-11-29. Found by the STD_RUST_ALIGNMENT S-4b test `env.var returns Err(VarError.NotUnicode) for a value that is not UTF-8` (`tests/env.test.yo`): the first `env.var` matched on `String.from_cstr(..)`'s `.Err`, and the test failed on an `Ok`.
- Status: open.
- Reproduces on the stage 1 built from `2a598f97a` (develop `b8e01c5d9` plus S-4b) and on the one built from `18250b084`. The v0.2.80 seed was not tried.
- No duplicate: no doc under `issues/` names `from_cstr`.

## Reproducer

`issues/repros/2026-11-29-string-from-cstr-returns-a-result-that-is-never-err-and-does-not-check-utf-8.yo`: a three-byte C string `\xff\xfe\0`, given to `String.from_cstr`, then the same two bytes given to `String.from_utf8`.

Expected: `.Err(StringError.InvalidUtf8(..))` from `from_cstr`, or a signature that does not promise one (`-> Self`, as `String.from_bytes`).

## Output

```text
from_cstr: Ok, 2 bytes
from_utf8: Err
```

## Root cause

`std/string/string.yo`, `from_cstr`: it runs `strlen`, copies with `extend_from_ptr` and returns `.Ok(..)` on both paths. `String.from_bytes` documents itself as the unchecked constructor and `String.from_utf8` as the checked one; `from_cstr` has neither the check nor the documentation, and keeps a `Result` type. yo-design's rule: a constructor that cannot fail is not fallible.

## Fix (not done in S-4b: it changes a `String` signature, which is PR P-2's sweep)

Either direction is small; the second is the one the rule points at.

- `from_cstr` validates (`String.from_utf8(bytes)`) and keeps its `Result`; or
- `from_cstr` is `-> Self` and documented as unchecked, as `from_bytes` is.

`std/env.yo`'s `env.var` no longer depends on it: it copies the value itself and calls `String.from_utf8` (S-4b).

## Test

A case in `tests/string/string.test.yo`, beside the two `String.from_cstr` tests it already has: a non-UTF-8 C string is `Err(.InvalidUtf8(..))`, or the doc says unchecked and a `from_utf8` case covers the rejection.
