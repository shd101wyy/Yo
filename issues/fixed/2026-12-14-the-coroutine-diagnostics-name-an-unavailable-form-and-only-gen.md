# C13's help suggests a form that is E0943, and E0941's title names only `gen`

**Severity:** S3 — a diagnostic misleads: the help for `io.await` in a `coro` body suggests `gen({ ... }(io : Io) => ...)`, which is itself an error today (E0943, a `gen` body takes no parameter), and `yo explain --list` titles E0941 "`yield` outside a `gen` body" though it also covers `coro`.

**Status: FIXED** on `v0289/coro` (the review fixes of 2026-12-14), before C-1 merged.

Found by the second reader's review of `v0289/coro` at `824cfc4e3` (questions Q4, Q5).

## Symptom

```yo ignore
{ sleep } :: import("std/sys/timer");
reads :: (fn(io : Io) -> Impl(Coroutine(unit)(Yield := i64, Return := unit)))(
  coro({ io }() => {
    io.await(sleep(u64(1), io));
    yield(i64(1));
  })
);
```

```text
error[E0945]: `io.await` in a `coro` body: a coroutine is stepped by `resume`, a plain call, which cannot wait.
help: keep the body free of I/O and let the driver await between resumes; a sequence that awaits is `gen({ ... }(io : Io) => ...)`
```

```text
$ yo explain --list | grep E0941
E0941  `yield` outside a `gen` body
```

## Root cause

VERDICTS-101 wrote C13's help for the async generators of ASYNC_GENERATORS AG-1 (v0.3.1), which have not landed; `reject_await_in_gen_body` (`src/evaluator/builtins/gen.yo`) printed it as if they had. E0941's registry title (`src/diagnostics-registry.yo`) predates `coro`.

## Fix

C13's help keeps only the repair available now ("keep the body free of I/O and let the driver await between resumes, passing what it awaited as the resume argument"); the async-generator sentence returns with AG-1 (COROUTINES C13's row says so). E0941's title, in both languages, reads "`yield` outside a `gen` or `coro` body".

## Tests

`tests/coroutines.test.yo`, "io.await in a coro body (C13, E0945)" matches the new help; the `explain-list` cli case's golden.
