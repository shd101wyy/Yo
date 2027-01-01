# A `match` of a lent clone freezes the place that was cloned

**Severity:** S2 — a valid program is refused. Bind the clone to a name first and it is accepted.

**Found:** 2026-12-28, by lane KR, in `tests/internal/yir-validator.test.yo`. Seen with the compiler of `try/batch8` at b2036c15b1.

## Reproducer

```yo
{ ArrayList } :: import("std/collections/array-list");
E :: enum(A(n : i32), B);
derive(E, Copy, Clone);
main :: (fn() -> unit)({
  mut(xs) := ArrayList(E).new();
  xs.push(E.A(n : i32(1)));
  match(
    &xs(usize(0)).clone(),
    .A(n) => {
      xs(usize(0)) = E.A(n : n.*);
    },
    .B => ()
  );
});
export(main);
```

`yo check`:

```text
error[E0911]: Cannot write `xs` here: `n` borrows `xs(usize(0)).clone()` with `&` and is still live, and a `&` borrow freezes its place: while it is live, `xs(usize(0)).clone()`, the places inside it and the places containing it are not written or moved.
```

With `was := xs(usize(0)).clone();` and `match(&was, …)` the program is accepted.

## Root cause

Not traced. `xs(usize(0)).clone()` is a call, so `&` of it lends a temporary that owns its value and holds no borrow of `xs`. The message names the call itself as the borrowed place, and the write is refused as if that place lay inside `xs`.

## Fix

Fixed in v0.2.100. The refusal was the tree borrow checker's, which is deleted; the loan-facts pass accepts the program, and it runs clean under the address sanitizer.

Test: `tests/origins/accepted/a-match-of-a-lent-clone-freezes-what-was-cloned.yo` (`scripts/origins-unsound.sh`).
