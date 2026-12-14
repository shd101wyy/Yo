# A `coro` clause's argument slot is read uninitialized where a later resume enters

**Severity:** S3. The emitted C copies the bytes of an uninitialized local, and clang warns: `variable '__yo_cv_oarg' is uninitialized when passed as a const pointer argument here [-Wuninitialized-const-pointer]`. The program behaves as designed: the copy is the old value an assignment saves, and a reference has nothing to drop.

Found 2026-12-14 on `v0289/coro3` at `7f219c11b` (stage 1 sha256 `758a6a1b…`), in the compile output of `tests/cli-cases/contracts-runtime-coro-accepts-fails-at-a-resume` (`first.yo`, `later.yo`, `generic.yo`, `cond.yo`).

## Reproducer

`tests/cli-cases/contracts-runtime-coro-accepts-fails-at-a-resume/fixture/later.yo`, `yo compile later.yo -o later`:

```text
later.c:3970:117: warning: variable '__yo_cv_oarg' is uninitialized when passed as a const pointer argument here [-Wuninitialized-const-pointer]
 3970 |       int64_t const * _file____tmp__temp_156971983426653916012; memcpy(&_file____tmp__temp_156971983426653916012, &(__yo_cv_oarg), sizeof(_file____tmp__temp_156971983426653916012)); // Save old value by bytes
```

## Root cause

CV-1a binds the resume's argument with `__yo_cv_oarg := __yo_coro_arg()` at the body's start and sets it again with `__yo_cv_oarg = __yo_coro_arg()` in the work a `yield` carries to where the next resume enters (`_splice_coro_checks`, `src/evaluator/builtins/gen.yo`). The slot is a C local of the step function, not a frame field, so a step that enters at a resume label jumps over the declaration's initializer. The assignment's lowering saves the old value by bytes before it writes the new one, and on that path the old value was never written.

## Tests

None yet: the fix declares the slot where each resume enters (a binding, not an assignment), and the accepts cli case's compile output then carries no such warning.
