# A `match` on a compile-time tuple or struct that holds an enum is refused in a compile-time function

**Severity:** S2 — a right program does not compile: an internal compiler error, or a message that names no cause.

**Status:** fixed (v0.2.99). Found 2026-12-31 with the released v0.2.97, beside
`issues/fixed/2026-12-31-a-match-on-a-known-value-runs-the-compile-time-writes-of-the-arms-it-does-not-take.md`.

**Program:**

```yo
{ println } :: import("std/fmt");
Kind :: enum(Num(x : i32), Empty);
f :: (fn(comptime(k) : Kind, comptime(n) : i32) -> comptime(i32))(
  match((k, n), (.Num(x), i32(1)) => x, (.Empty, _) => i32(2), _ => i32(3))
);
main :: (fn() -> unit)({
  println(f(.Num(x : i32(7)), i32(1)));
});
export(main);
```

**Output:**

```text
error[E1301]: internal compiler error: Failed to transpile part of main's body — the emitted C for "__yo_user_main" contains an untranspiled expression, so the program would run without it
```

When the arms are statements that assign a `mut(c) ::` and the function returns `c`, the output is
`error: Function body is not evaluated correctly. Expected to return(a compile-time known value.)`.

**Expected:** `7`. With `(n, n)` in the place of `(k, n)`, or with a `match` on `k` alone, the same function works.

**Cause:** `evaluate_match` takes a scrutinee as known when `_is_literal_val` says so (`src/evaluator/exprs/match.yo`):
a number, a text, a `bool`, and a tuple or struct of those. An enum value counts at the top only, so a tuple that holds
one is "not known" and the `match` has no value.

## Fix (v0.2.99)

**Root cause.** As above. An array was missing in the list as well, and there the failure was silent: `X :: match(&_ROWS, all => all.*(1))` passed `yo check`, and the C named an undeclared `X`.

**Change.** In compile-time code `_is_literal_val` takes an array of known values, and an enum value inside another value, as known: nothing but the value can pick the arm there. Code that runs is as before, since the program builds such a value and picks the arm itself. A name that a compile-time `match(&x, ...)` binds reads with `.*`, as at run time; it was refused as "a value" (E0621).

**Test.** `tests/match-known-scrutinee.test.yo`, "a compile-time match on an array, a borrow and a tuple with an enum".
