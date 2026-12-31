# A fill character outside ASCII is refused in a format spec

**Severity:** S3: refused, and the message speaks of operators; `std/fmt/spec.yo` says that the fill is any rune.

```yo
{ println } :: import("std/fmt");
main :: (fn() -> unit)({
  x := i32(5);
  println(`${x:é>6}`);
});
export(main);
```

```text
error[E0003]: Adjacent different operators need parentheses to clarify grouping (near :). Wrap the right-hand side in parentheses: name : (é>6).
```

Seen with v0.2.97.

## Root cause

The parser takes the text after `:` for a spec when its bytes are characters of a spec (`_is_spec_char`, `src/parser.yo`), and that is a
list of ASCII characters.
