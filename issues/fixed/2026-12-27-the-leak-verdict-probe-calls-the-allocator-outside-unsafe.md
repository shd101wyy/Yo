# The leak verdict's probe calls the allocator outside `unsafe(...)`, so the weekly run judges nothing

**Severity:** S3

**Status:** fixed. The weekly `leak-verdict.yml` run of 2026-12-27 (52064534959,
on `2f39f27dbc`) was red in its first step.

The job first runs a test that leaks 64 KiB on purpose and requires a leak
verdict. Its program, embedded in the workflow file, called `__yo_malloc`
directly:

```yo ignore
p := __yo_malloc(usize(65536));
```

```
error[E1001]: Calling the runtime extern '__yo_malloc' is a raw operation: it must be written inside `unsafe(...)`.
```

The probe failed to compile, the job said so ("failed for a reason OTHER than
the leak verdict") and stopped, so none of the allowlisted tests ran.

**Root cause:** the raw-operation rule was applied to every `.yo` file, and
nothing checks this program: `scripts/check-embedded-yo.sh` did not list it, and
the workflow runs once a week.

**Fix:** the call is inside `unsafe(...)`, and `scripts/check-embedded-yo.sh`
extracts the probe and runs it in every battery with the leak verdict off, where
it must pass. `yo check` would not do: it accepts the old form, because it does
not judge the body of a test.
