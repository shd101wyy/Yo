# A `break` in the body of an unrolled loop is invalid C

**Severity:** S2 — a valid program does not compile: the C compiler refuses the file.

- Filed 2026-12-23 by the `control` lane of the lowered form.
- Status: open. Seen with a develop stage 1 of 2026-12-23.

## Reproducer

```yo
{ println } :: import("std/fmt");
f :: (fn(c : bool) -> unit)({
  mut(i) :: i32(0);
  while(comptime(i < i32(3)), i = (i + i32(1)), {
    if(c, {
      break;
    });
    println("body");
  });
  println("end");
});
main :: (fn() -> unit)(f(true));
export(main);
```

```text
error: 'break' statement not in loop or switch statement
```

Expected: `end`.

## Cause

`generate_while_loop` (`src/codegen/exprs/while-loop.yo`) prints the copies of an unrolled body one after another with
no C loop around them and sets neither `current_loop_label` nor `current_continue_label`. A `break` or a `continue` in
a copy is therefore printed as the C keyword of whatever encloses it. By reading only: inside another loop it would
leave, or continue, that one.

The lowered form gives the copies their own targets: `break` goes after the last copy, `continue` to the end of its own
copy (`_lower_unrolled`, `src/evaluator/yir-build/control.yo`).
