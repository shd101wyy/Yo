# `&self.xs(k)` as a variant payload is E0610 "No method `xs`"; as a function's tail it is accepted

**Severity:** S3 — a valid program is rejected, with a diagnostic that names a method the program never calls. The workaround is a helper method that returns the reference from its tail.

- Filed: 2026-11-29, found while writing a corpus twin for the coroutine design ([`plans/backlog/COROUTINES.md`](../plans/backlog/COROUTINES.md) §7; VERDICTS-98 probes `t9b`, `u1`–`u9`).
- Status: fixed in v0.2.99.
- Seen on: the v0.2.80 seed and a develop-built binary (`yo 0.2.80`), 2026-11-29, with the same text.
- No duplicate found under `issues/` for an indexed element borrowed inside a variant payload.

## Reproducer

`issues/repros/2026-11-29-a-reference-to-an-element-indexed-through-a-reference-field-is-e0610-as-a-variant-payload.yo`:

```yo ignore
Cursor :: struct(xs : &ArrayList(i64), i : usize);

impl(
  Cursor,
  at : (fn(self : &Self, k : usize) -> &i64)(&self.xs(k)),
  peek : (fn(self : &Self) -> Option(&i64))({
    k := self.i;
    .Some(&self.xs(k))
  })
);
```

Expected: accepted; the program prints `7 7`. `at` is the same expression as a tail and is accepted.

## Output

```text
error[E0610]: No method "xs" on Cursor: the type has no field or method with that name.
Receiver slot types probed: &Cursor, &&Cursor, &mut &Cursor, Cursor, &mut Cursor.
   --> 2026-11-29-a-reference-to-an-element-indexed-through-a-reference-field-is-e0610-as-a-variant-payload.yo:13:16
   |
13 |     .Some(&self.xs(k))
   |                ^
help: run `yo explain E0610` for more information
```

## The shapes

All on a struct with a field `xs : &ArrayList(i64)`; `k` is a `usize` local.

| Expression | Position | Result |
| --- | --- | --- |
| `self.xs(k)` | tail, result `i64` | accepted |
| `&self.xs(k)` | tail, result `&i64` | accepted |
| `.Some(self.xs(k))` | tail, result `Option(i64)` | accepted |
| `.Some(&self.xs(k))` | tail, result `Option(&i64)`; `self : &Self` or `&mut Self` | **E0610**, no method `xs` |
| `.Some(&self.xs(usize(0)))` | the same with a literal index | **E0610** |
| `r := &self.xs(k); .Some(r)` | a local borrow first | E0927: a local borrow needs a variable or a field path |
| `.Some(self.at(k))` with `at` returning `&self.xs(k)` | the workaround; `issues/repros/2026-11-29-a-reference-to-an-element-indexed-through-a-reference-field-is-e0610-as-a-variant-payload-control.yo` | accepted; prints `7 7` |
| `.Some(&xs(usize(0)))` with `xs` an owned local `ArrayList` | a field write `c.kept = .Some(…)` | accepted |

## Root cause (first pass)

`self.xs(k)` has two readings: a call of a method `xs`, and an index of the field `xs`. The evaluator tries the method first and falls back to the field, and the fallback works in a tail position and under `.Some(…)` for a value. Under a `&` inside a variant payload the borrow is evaluated on a path that asks for the method only, and the missing fallback is reported as the method not existing. The E0927 row is a second face: an indexed element behind a reference field is a place in a tail position and not in a local borrow.

## Test

The test lands with the fix: the reproducer as a case in `tests/` (expected `7 7`).

## Fix (v0.2.99)

On develop of 2026-12-31 the program passed `yo check` and the C called a function that nothing emits. The callee `self.xs` was
evaluated with the type that the payload expects, `&i64`, so the read rule took the field as the reference itself. The call was then
rewritten to `self.xs.*(k)`, and the second evaluation, which specializes the index method, read `.*` on the list. A field that is
called or indexed no longer sees a reference expected of the call (`expects_a_reference`, `src/evaluator/utils.yo`;
`src/evaluator/calls/function.yo`). Test: `tests/ref-field-borrow.test.yo`.
