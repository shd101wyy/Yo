# An enum with a `never` payload is invalid C, so the handle of a task that never returns cannot be awaited

**Severity:** S3: a right program passes `yo check` and fails in the C compiler.

Found 2026-12-31 with `h.await()` on a spawned task whose body only panics. It is not about tasks: any `Option(never)`
fails the same way.

## Reproducer

```yo
main :: (fn() -> unit)({
  _n := Option(never).None;
});
export(main);
```

```text
error: field has incomplete type 'void'
```

## Cause

The layout of an enum gave every payload that is not `unit` a field. A `never` payload has no value, so its C type is `void`.

## Fix

`src/layout/shape.yo` leaves out every erased payload. The variant is still declared and is never built. Test:
`tests/never-payload.test.yo`.
