# An or-pattern whose alternatives each spell the cell is refused, with a help that is wrong

**Severity:** S3: a compile-time refusal; `Rc(.A | .B)` says the same and is accepted.

```yo
{ println } :: import("std/fmt");
T :: enum(A(n : i32), B, C);
one :: (fn(t : &Rc(T)) -> bool)(match(t, (Rc(.A(_)) | Rc(.B)) => true, _ => false));
main :: (fn(io : Io) -> unit)({
  println(`${one(&Rc.new(T.B))}`);
});
export(main);
```

```text
error[E0609]: Pattern Rc(.A(_)) | Rc(.B) cannot match a value of type Rc(T): a pattern does not look through a cell implicitly.
help: spell the wrapper the pattern crosses: Rc(Rc(.A(_)) | Rc(.B))
```

Every alternative does spell the wrapper, and the spelling that the help proposes is refused too. The release v0.2.95 and develop at 134cc8d470 say the same.

## Root cause

`compile_pattern` (`src/evaluator/exprs/pattern-compile.yo`) asks whether the position is a cell (`is_pattern_cell_type`) before it asks whether the pattern is an or-pattern. The call of `|` is no wrapper, so the whole or-pattern is reported as one that does not name the cell. An or-pattern stands at its position and not behind it: its alternatives should be compiled at the cell's type, where each names the wrapper or is reported by itself. The implicit look through a unique `Box` just above has the same order.

## What a repair needs

- The or-pattern before the two cell checks, and a test in `tests/` with `Rc`, `Arc` and `Box`, with alternatives that bind, and with one alternative that does not name the cell (E0609 at that alternative).
- A look at the usefulness walk (`src/pattern.yo`): a column of `ThroughBox` rows that come out of an or-pattern.
