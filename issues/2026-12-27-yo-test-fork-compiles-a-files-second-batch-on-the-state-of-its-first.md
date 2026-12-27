# `YO_TEST_FORK` compiles a file's second batch on the state of its first

**Severity:** S3 (a knob that nothing turns on by default; the runner without it is right)

`YO_TEST_FORK=N` runs each test file in a worker that is forked from the warm runner. A file of more than one batch
compiles all of its batches in that one worker, and the second batch then sees what the first one left behind.

## Reproducer

```bash
YO_TEST_FORK=2 yo test tests/println.test.yo tests/async-await.test.yo --std-path ./std --verbose
```

Any file with more tests than one batch holds shows it, when another file ran before it. On develop cb9e4146fb with one
commit that does not touch the evaluator's state (macOS arm64), the language suite in six shards:

- `tests/async-await.test.yo`: 95 tests did not run. The file's own trait was declared twice, once per batch.

  ```text
  error[E0616]: The call to "bump" is ambiguous: impl(_A2DynByValue, trait_tests__async_await_test__A2Bump_r0c11_n0) (bump : fn(self : &mut Self)) and impl(_A2DynByValue, trait_tests__async_await_test__A2Bump_r0c11_n1) (bump : fn(self : &mut Self)) and impl(_A2DynByValue, _A2Bump) (bump : fn(self : &mut Self)) all take the receiver as &mut _A2DynByValue, and nothing says which one is meant.
  ```

- `tests/collections/array-list.test.yo`: 69 tests, the same error for `view_first`.
- `tests/collections/hash-map.test.yo`: the C of the second batch does not compile.

  ```text
  error: use of undeclared identifier '_file____User_temp_23025265529631388431'
  ```

Without the knob the same shards pass.

## Cause

Read, not traced: the worker keeps the evaluated universe between two batches of one file, as the warm runner does
between two files, but the file's own module is not among the modules that are dropped before the second evaluation.
The impls and traits of the first evaluation stay registered beside those of the second.

## Fix

Drop the test file's module (its impls, traits and instances) before the worker compiles the next batch, or fork one
worker for each batch.
