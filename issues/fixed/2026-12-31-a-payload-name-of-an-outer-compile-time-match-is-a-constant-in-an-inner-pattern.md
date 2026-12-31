# In compile-time code a payload name is taken for a constant by the pattern of an inner `match`

**Severity:** S1 — The program compiles and computes a wrong value, without a diagnostic.

**Status:** FIXED in v0.2.99. Found 2026-12-31 by a generated program. v0.2.97 has it too.

**Program:**

```yo
{ println } :: import("std/fmt");
O :: enum(A, B(n : i32));
derive(O, Copy, Clone);
KO :: O.B(i32(4));
KP :: O.B(i32(9));
g :: match(KO, .A => i32(0), .B(q) => match(KP, .B(q) => q, _ => i32(-1)));
f :: (fn(comptime(k) : O, comptime(o) : O) -> comptime(i32))(
  match(k, .A => i32(0), .B(q) => match(o, .B(q) => q, _ => i32(-1)))
);
u :: f(KO, KP);
main :: (fn() -> unit)({
  println(`${g} ${u}`);
});
export(main);
```

**Output:** `-1 -1`. The answer is `9 9`: the inner `.B(q)` binds a new `q`. In a function that runs with the program it
does, and the result is 9. Without the `_` arm the inner `match` is refused as not exhaustive (E0607).

**Cause:** a bare name in a pattern binds, unless it names a constant in scope. `_constant_in_scope`
(`src/evaluator/exprs/pattern-compile.yo`) takes every compile-time variable for a constant. In compile-time code the
payload `q` of the outer pattern is one, with the value 4, so the inner `.B(q)` tests for 4.

The same with a `comptime` parameter, also in a function that runs: `(fn(comptime(q) : i32, o : O) -> i32)(match(o, .B(q) => q, _ => i32(-1)))`
called with 4 and `O.B(i32(9))` gave -1. And with a compile-time variable, `mut(q) :: i32(4)`.

**Repair:** only a name that a `::` definition gives is a constant in a pattern. A name that a pattern binds, a parameter
and a compile-time variable are not: the pattern binds the name again.

Test: `tests/compile-time-pattern-names.test.yo`.
