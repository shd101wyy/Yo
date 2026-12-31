# E0403 on a module lists the compiler's temporaries as its members

**Severity:** S3: the message is right about the name, and the list meant to help holds nothing the program wrote.

- **Status:** open. Reproduced with the published v0.2.91.
- **Found:** 2026-12-23, by the `yo fix --unsafe-wraps` sweep of `tests/` (PROVED_BY_DEFAULT UA-A), which prints why a file does not evaluate.

## Reproducer

`yo check tests/circular-deps/circular-error-a.yo`, a fixture whose import cycle asks for a name that is not bound yet:

```text
error[E0403]: No member "EarlyField" in the module. Its members: __home_me_proj_temp_89642372988436075590, __home_me_proj_temp_134953159689133185810, …
```

## Root cause

The member list of E0403 (`src/types/utils.yo`, `Its members: …`) takes the module's fields as they are. A module that is
still being evaluated, as in a cycle, holds the temporaries of its first statements, which are named after its file and
`_temp_`. Not looked into further.

## Fix direction

Leave a compiler-made name out of the list, and when nothing is left say that the module is still being evaluated.

## Test

Lands with the fix: a `tests/cli-cases/` case over the two files of `tests/circular-deps/circular-error-*.yo`.
