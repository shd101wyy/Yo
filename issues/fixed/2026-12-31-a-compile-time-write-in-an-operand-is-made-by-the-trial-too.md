# A compile-time write in an operand is made by the trial too

**Severity:** S1 — A wrong value without a diagnostic.

**Status:** FIXED in v0.2.99. Found 2026-12-31 with a prefix operator. v0.2.97 has it too.

**Program:**

```yo
swapped :: (fn(comptime(n) : i32) -> comptime(i32))({
  mut(a) :: i32(1);
  mut(b) :: i32(2);
  x :: (
    n + {
      t :: a;
      a = b;
      b = t;
      1
    }
  );
  (a * i32(10)) + b
});
comptime_print(swapped(i32(3)));
```

**Output:** 12. It is 21: the block swaps `a` and `b` once.

With a prefix operator the same is refused, or gives C that does not compile: in code that runs, `mut(a) :: i32(1);` and
`y := -(n + { a = (a + i32(1)); a });` end in "use of undeclared identifier '__yo_v_a'".

**Cause:** an operator with several overloads evaluates an operand to choose one, and the call evaluates it again: the right
operand of an infix operator when its type is still open (the literal `1`), the operand of a prefix operator once for
each overload, the arguments of a method with several candidates. The moves of such an evaluation were put back
(`MoveLog`, `src/env.yo`), its writes to compile-time variables were not. The swap ran twice. In the
trial of an overload no operator is computed, so `a + i32(1)` left `a` without a value.

**Repair:** the move log keeps the compile-time writes too and puts them back (`compile_time_writes_begin`, the log that an
arm which does not run already had). A definition or a module that is evaluated in the middle is evaluated
once, so its writes stay (`compile_time_writes_pause`). Only what the program writes is undone
(`write_existing_variable`): the evaluator stores what it finds out about a type variable the same way, and the call that
follows the probe needs it (`std/collections/btree-set.yo`, `out.insert(other._map._entries(j).0.clone())`).

Test: `tests/operand-compile-time-writes.test.yo`.
