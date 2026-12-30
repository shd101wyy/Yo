# A `match` on a value known at compile time runs the compile-time writes of the arms it does not take

**Severity:** S1 — silently wrong results: an accepted program computes a wrong value. No memory is unsafe.

**Status:** FIXED in v0.2.98. Found 2026-12-31 while the binding operators were tested (VERDICTS-139); the released v0.2.97 has it.

## What happens

All outputs are those of the released v0.2.97.

**The writes of the other arms stay.** This prints `9`, and `1` is right:

```yo
{ println } :: import("std/fmt");
main :: (fn() -> unit)({
  mut(c) :: i32(1);
  match(
    i32(3),
    i32(3) => (),
    _ => {
      c = i32(9);
    }
  );
  println(c);
});
export(main);
```

**A panic or an assertion of the other arms stops the compilation**, with `error: compile-time panic: no such k`:

```yo
{ println } :: import("std/fmt");
f :: (fn(comptime(k) : i32) -> comptime(i32))(
  match(
    k,
    i32(3) => i32(1),
    _ => __yo_panic("no such k")
  )
);
main :: (fn() -> unit)({
  println(f(i32(3)));
});
export(main);
```

**A `return` of the arm that is taken is lost when the function runs at compile time** and another arm does not return. This prints `1` and `1`; `1` and `9` is right:

```yo
{ println } :: import("std/fmt");
nine_unless_three :: (fn(comptime(k) : i32) -> comptime(i32))({
  match(
    k,
    i32(3) => (),
    _ => {
      return(i32(9));
    }
  );
  i32(1)
});
main :: (fn() -> unit)({
  println(nine_unless_three(i32(3)));
  println(nine_unless_three(i32(4)));
});
export(main);
```

In a function that runs with the program (`fn(n : i32) -> i32`) the `return` is not lost: the C has the arms, and the arm returns.

**A `break` or `continue` of the arm that is taken is lost for a loop that is unrolled at compile time**, in both kinds of function. This prints `2 5`; `2 2` is right:

```yo
{ println } :: import("std/fmt");
main :: (fn() -> unit)({
  mut(i) :: i32(0);
  mut(sum) := i32(0);
  while(comptime(i < i32(5)), i = (i + i32(1)), {
    match(
      i,
      i32(2) => {
        break;
      },
      _ => {
        sum = (sum + i32(1));
      }
    );
  });
  println(`${sum} ${i}`);
});
export(main);
```

An `if`, a `cond`, `&&` and `||` on known values are right: they evaluate only what they take.

## Cause

`evaluate_match` evaluates every arm, also of a scrutinee it knows, because the arms are checked for their types. Two things went wrong with what that evaluation does:

- A compile-time assignment changes the variable in place, so the value that the last arm wrote stayed.
- An arm whose pattern matched counted as the one that runs, also when an earlier arm had matched, so a catch-all after the arm that is taken ran its panics and assertions. And the control flow of the `match` was the one its arms agree on, not that of the arm that is taken.

## Repair

An arm that the known scrutinee does not take is evaluated for its types alone: what it writes at compile time is undone at its end, it does not execute, an assertion in it does not fail, a compile-time function that it calls in compile-time code is not run (the value is unknown, and so is what is computed from it, but it stays a compile-time value, which a `comptime` parameter and a `::` take), and a `break` or `continue` in it is no way out of the loop. When the arm that is taken leaves with a `break` or a `continue`, or with a `return` in code that runs while compiling, so does the `match`.

Test: `tests/known-match-arms.test.yo`.
