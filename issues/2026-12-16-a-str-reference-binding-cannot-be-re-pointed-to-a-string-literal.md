# A `&str` binding cannot be re-pointed to a string literal

**Severity:** S3 — a valid program is rejected, and a one-line workaround exists: `s = "xy"`, with `s` a `&str` reference binding, is E0926 ("writing the value it refers to is spelled `s.* = …`"). A string literal is a `&(str, static)`, which outlives any origin, so the assignment is a re-point (P1b-1b: any expression of reference type re-points). Binding the literal first works: `u := "xy"; s = u;`.

- Filed: 2026-12-16, by the v0.2.91 `coro-s2` lane, while writing the test of `issues/fixed/2026-12-16-an-unsized-reference-binding-cannot-be-re-pointed.md`.
- Status: open. Reproduced with the v0.2.89 seed and with a stage 1 of `v0291/coro-s2` (`9420e708c`).

## Reproducer

`tmp/fixme.yo`:

```yo
id_str :: (fn(s : &str) -> &str)(s);
f :: (fn(t : &str) -> usize)({
  mut(a) := "abc";
  a = "xy";
  mut(s) := id_str(t);
  s = "xy";
  a.len() + s.len()
});
```

```text
error[E0926]: `s` is a reference (`&str`): writing the value it refers to is spelled `s.* = …`
  --> tmp/fixme.yo:6:3
  |
6 |   s = "xy";
  |   ^
```

`a = "xy"` is accepted. `a` is bound by value from a literal (a static view, decision 49 S2), so the assignment is an ordinary write.

## Root cause

The assignment to a reference binding (`src/evaluator/exprs/initialization-assignment.yo`) admits these as a re-point's source:

- a lend `&place`;
- a projection call;
- a binding or field that holds a reference value (`variable_holds_reference_value`, `note_repoint_value_source`).

A string literal is none of them, so the write is judged a write through `s`, which is E0926 (`reject_reference_without_deref`).

## Recommendation

Admit a static string literal as a reference-value source of a re-point. Codegen's fat re-point (`generate_local_borrow_repoint`, `borrow_capture_place_is_fat`) already stores its pair. The test is `s = "xy"` added to `tests/borrow-spelling.test.yo`'s "a `&[T]` or `&str` binding re-points to another slice (P1b-1b)".
