# After E-4d a `comptime_expect_error` trial no longer observes an error raised in a function body's definition-time evaluation

**Severity:** S2 — two language test files that pass on the base fail to compile as a test batch with
the stage 1 built from E-4d's tree: in one a valid test is rejected, in the other an expression that
rule 1 of `ctl` rejects is reported "evaluated successfully". Both are errors raised inside the
definition-time trial of a function body that the `comptime_expect_error` trial used to observe and
no longer does.

- Filed: 2026-12-07 by lane v85-e4d (ERRORS_AS_VALUES E-4d), while running the language files with the
  stage 1 of `5fe902812` (`~/Workspace/Yo-wt/v85-e4d-bin/yo-e4d-5fe902812`). The stage 1 of the base
  `b2210dac9` passes both files (85 and 89 tests). Status: open; E-4d is not ready with it.

## Reproducers (the two commands, each with `--std-path ./std`)

1. `yo test tests/index.test.yo --parallel 1 --test-name-pattern "V2b: a projection yields another projection's result"`
   — rc 1 with E-4d's stage 1, rc 0 with the base's. The site is `tests/index.test.yo:1131`:

   ```yo ignore
   comptime_expect_error(
     _v2b_write_through_read_binding :: (fn() -> unit)({
       t := Trio(a : i32(5), b : i32(6), c : i32(7));
       r := t.index(usize(0));
       r.* = i32(1);
     }),
     "is a `&` borrow, which is read-only"
   );
   ```

   The batch does not compile:

   ```text
   error: "is a `&` borrow, which is read-only"
      --> tests/.yo_selftest_batch_2303487_1_0.yo:76:1
   yo: error: test: tests/index.test.yo — 0 of 1 tests in this batch ran: the batch failed to compile (exit != 0).
   ```

   That text is the builtin's second argument, which it reports when its trial saw NO error
   (`src/evaluator/builtins/comptime-expect-error.yo`, the arm after "No error was thrown"): the
   error the body raises was lost between the body's evaluation and the trial.

2. `yo test tests/algebraic-effects.test.yo --parallel 1 --test-name-pattern "ctl rule 4: closure cannot capture a ctl-typed value"`
   — rc 1 with E-4d's stage 1, rc 0 with the base's. The site is `tests/algebraic-effects.test.yo:2140`:

   ```yo ignore
   Raise :: (ctl(msg : &String) -> i32);
   apply :: (fn(generic(T : Type), f : &Impl(Fn() -> T)) -> T)(f());
   comptime_expect_error(
     (fn() -> i32)({
       (raise : Raise) = (
         msg -> {
           unwind(i32(0));
         }
       );
       return(apply(() => raise(`captured`)));
     })()
   );
   ```

   The batch does not compile:

   ```text
   error: Expected compile error, but the expression was evaluated successfully:
   (fn() -> i32)(begin((raise : Raise) = (msg -> begin(unwind(i32(0)), ())), return(apply(() => raise(("captured".to_string)()))), ()))()
   ```

   A `->` handler body with `unwind` and a captured `raise` is accepted where the base rejects it.
   With every `ctl rule` test in one batch (11) all 11 are reported failed for the same compile error;
   the whole file: 89 failed against 89 passed.

## What is known

- The trial helper `_comptime_expect_error_arg_threw` (`comptime-expect-error.yo:44`) now counts an
  error when `evaluate_expression_raw` returns `.Err` or when the observation channel
  (`cee_observed_error`) was set; the base's helper had a handler that a throw reached from anywhere.
- An error raised in a function body's definition-time evaluation leaves
  `evaluate_anonymous_function_implementation` through "Channel 2"
  (`src/evaluator/values/anonymous-function.yo:2712`): the base re-threw it there, so it unwound to
  the trial whatever the callers between them did; the head returns it as that function's `.Err`, and
  it reaches the trial only if every caller between them passes it on. The dispatcher does
  (`src/evaluator/exprs/dispatch.yo:714`, `726`: `try(…)`); a caller further out, on the path of a `::`
  binding's definition-time evaluation and of a `->` handler body with `unwind`, does not — not yet
  located. In the second reproducer the expression is called at once (`(…)()`), so the lost error is
  raised while the called body is evaluated, under a handler binding in scope.
- Ten other language files pass with the same binary (`error`, `comptime`, `derive`,
  `errors-as-values-styles`, `try`, `contracts-every-return`, …), so the common paths observe their
  errors.

## Fix

Not fixed. The two files above are the regression tests.
