# A field read of a struct literal known at compile time skips its drop

**Severity:** S2 — a `Drop` that a program relies on never runs, with no diagnostic.

- Filed 2026-12-24 by the `control` lane of the lowered form, met while testing the step of an unrolled loop.
- Status: fixed (v0.2.96). Seen with a develop stage 1 of 2026-12-23.

## Reproducer

```yo
{ println } :: import("std/fmt");
D :: struct(n : i32);
impl(
  D,
  Drop(
    drop : (fn(self : &mut Self) -> unit)({
      println(`drop ${self.*.n}`);
    })
  )
);
note :: (fn(k : i32) -> unit)({
  println(`note ${k}`);
});
main :: (fn() -> unit)({
  note(D(n : i32(5)).n);
  k := i32(6);
  note(D(n : k).n);
  println("end");
});
export(main);
```

```text
note 5
note 6
end
drop 6
```

`drop 5` is missing. With a field that is not known at compile time (`k`) the value is built and dropped.

## Cause

Not traced. The literal `D(n : i32(5))` is known at compile time, so its field read is folded to `5` and the value is
never built. That is right for a type with nothing to drop only. The fold that
[lost a literal's calls](./2026-11-05-a-folded-field-read-of-a-struct-literal-drops-its-calls.md) is the same one,
by the symptom.

## Fix (2026-12-28)

Fixed with
[the lost calls](./2026-11-05-a-folded-field-read-of-a-struct-literal-drops-its-calls.md): a read of a value that
owns something a drop releases (a cell, a `Drop`), built where it is read, is no compile-time value in a run-time
body, so the value is built and dropped
(`_read_must_build_its_object`, `src/evaluator/exprs/property-access.yo`).

Test: `tests/temporary-field-read.test.yo`, "a value read where it is built is dropped".
