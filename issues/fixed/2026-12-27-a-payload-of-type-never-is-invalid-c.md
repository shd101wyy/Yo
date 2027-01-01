# A payload of type `never` is invalid C

**Severity:** S2: a right program passes `yo check` and its C does not compile.

**Fixed (2026-12-31):** e1fdcf505d: an enum variant with a `never` payload has no field. Pinned in `tests/never-payload.test.yo`.

Found 2026-12-27, beside
[`a-future-whose-body-never-returns-is-invalid-c`](../2026-12-27-a-future-whose-body-never-returns-is-invalid-c.md).

## Reproducer

```yo
{ panic } :: import("std/assert");
main :: (fn(io : Io) -> unit)({
  h := io.spawn(io.async((_io : Io) => panic("x")));
  _v := h.await();
});
export(main);
```

```text
error: field has incomplete type 'void'
    void __yo_v_value;
```

## Cause

`h.await()` gives an `Option(never)`, which has a variant whose payload is a `void` field. The emitter and
`src/layout/shape.yo` leave a payload of type `unit` out and ask only for `unit`.

## What to write until then

End the body with a value after the call, or with a `;`.
