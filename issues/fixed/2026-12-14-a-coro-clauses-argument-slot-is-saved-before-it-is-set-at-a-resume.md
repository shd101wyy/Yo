# A `coro` clause's argument slot is read uninitialized where a later resume enters

**Severity:** S3 (fixed 2026-12-15). The emitted C copies the bytes of an uninitialized local, and clang warns: `variable '__yo_cv_oarg' is uninitialized when passed as a const pointer argument here [-Wuninitialized-const-pointer]`. The program behaves as designed: the copy is the old value an assignment saves, and a reference has nothing to drop.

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

`tests/cli-cases/contracts-runtime-coro-accepts-fails-at-a-resume`: its four programs compiled with the warning before and without it after (read from the kept sandbox; the golden keeps only the run lines).

## Fix (2026-12-15)

Fixed with its S1 twin, `issues/fixed/2026-12-15-a-coro-clauses-non-copy-old-snapshot-is-dropped-uninitialized-at-a-resume.md`: an assignment to a coroutine entry slot (`__yo_cv_oarg`, `__yo_cv_o<k>`, the `CORO_ARG_SNAPSHOT_PREFIX` names) has no old value, so `evaluate_assignment` attaches no old-value temp and codegen saves nothing. The accepts cli case's programs compile with no `-Wuninitialized-const-pointer` warning.
