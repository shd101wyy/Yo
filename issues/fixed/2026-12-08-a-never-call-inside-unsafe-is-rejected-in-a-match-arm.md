# A `never` call inside `unsafe(...)` is rejected in a match arm

**Severity:** S2 — a valid program is rejected. `match(r, .Ok(v) => v, .Err(_) => unsafe(exit(int(1))))` fails `yo check` with E0601 "never" and "i32", although the arm never produces a value.

**Fixed (2026-12-31):** the arm is accepted with yo-b1c (961fe83f18); the repairing commit was not identified. Pinned in `tests/never-payload.test.yo`.

Filed 2026-12-08 by lane v86-e5 (ERRORS_AS_VALUES E-5). E-5a's conversion of `tests/internal/compile.test.yo` wrote this arm, where a `ctl` handler had called `exit` before. The seed v0.2.85 rejects it the same way.

## Reproducer

`issues/repros/2026-12-08-a-never-call-inside-unsafe-is-rejected-in-a-match-arm.yo`:

```yo
pragma(Pragma.AllowUnsafe);
{ exit } :: import("std/libc/stdlib");
{ String } :: import("std/string");
k :: (fn(r : Result(i32, String)) -> i32)(match(r, .Ok(v) => v, .Err(_) => unsafe(exit(int(1)))));
main :: (fn() -> unit)({
  assert(k(.Ok(i32(3))) == i32(3), "the Ok arm");
});
export(main);
```

```
error[E0601]: Cannot unify incompatible types: "never" and "i32"
  --> issues/repros/2026-12-08-a-never-call-inside-unsafe-is-rejected-in-a-match-arm.yo:8:83
  |
8 | k :: (fn(r : Result(i32, String)) -> i32)(match(r, .Ok(v) => v, .Err(_) => unsafe(exit(int(1)))));
  |                                                                                   ^^^^
```

These are accepted:

- The same arm calling std/process's safe `exit` (`exit :: (fn(code : usize) -> never)`), whose body is `unsafe(_exit(int(code)))`.
- A block arm `{ unsafe(exit(int(1))); i32(0) }`.

The block arm `{ unsafe(exit(int(1))) }` is rejected like the bare one.

## Root cause (to confirm)

`evaluate_unsafe` (`src/evaluator/builtins/unsafe.yo`) evaluates its operand with the caller's `ctx` and then copies the operand's `ExprInfo` to the `unsafe(...)` call. It does nothing about the expected type.

The arm's expected type (`i32`, from the first arm) therefore reaches the `exit(...)` call inside. The call checks its declared result `never` against `i32` and fails before the arm join can treat the arm as diverging.

When the `never` call is the arm itself, it is accepted. That is the result an `unsafe(...)` operand should get.

## Test

When this is fixed, a `tests/` case with the reproducer's `k` checks that the arm is accepted and that the `.Ok` path returns its value. Until then `tests/internal/compile.test.yo` uses std/process's `exit` in that arm.
