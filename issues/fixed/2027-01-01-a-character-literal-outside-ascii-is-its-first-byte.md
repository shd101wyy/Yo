# A character literal outside ASCII is its first UTF-8 byte

**Severity:** S1 — `'é'` is 195 and `'中'` is 228, without a diagnostic, so a comparison or a `match` with such a literal is silently wrong.

**Fixed:** v0.2.100. Tests: `tests/character-literals.test.yo`, and the lexer's refusals in `tests/internal/lexer.test.yo`.

Found 2027-01-01 by the docs sweep for v0.3.0, with the v0.2.100 batch (92686da685). Linux x86_64, C backend; the value is wrong in the evaluator, so the backend does not matter.

## Reproducer

```yo
{ println } :: import("std/fmt");
{ String } :: import("std/string");

is_wide :: (fn(c : u32) -> bool)(match(c, '中' => true, _ => false));

main :: (fn() -> unit)({
  c := String.from("中").chars().next().unwrap().char;
  println(c == '中'); // prints false, should print true
  println(is_wide(c)); // prints false, should print true
  (x : u32) = '中';
  println(&x); // prints 228, should print 20013
});
export(main);
```

`(z : u8) = 'é'` is accepted and holds 195; the code point 233 fits a `u8` too. `(z : u8) = '中'` is accepted and holds 228; it should be E1102, since 20013 does not fit.

## Cause

`parse_char_literal` in `src/evaluator/values/char.yo` gives `u32(tok_value.byte_at(usize(1)))` for a literal without an escape, which is the first byte of the character and not its code point. The head of that file says that the value is the code point. The pattern compiler (`src/evaluator/exprs/pattern-compile.yo`) takes the same value.

## The same rule in the lexer

`'😀'` is refused: ``invalid char literal: expected char to have length 1``. The lexer (`src/lexer.yo`, "Char literal") counts UTF-16 code units, so a character above U+FFFF has the length 2. By the grammar (`docs/en-US/GRAMMAR.md`, "the content must be exactly ONE character") it is one character, and its value is 128512.

## Two more in the same place

- At the end of a file, `'a` without its closing quote was the literal `'a'` and then the name `a`.
- `'\u{4E2D}'` was refused, as was every escape longer than one letter, so a character that an editor does not show could not be written.

## Fix

`char_literal_at` (`src/utils.yo`) scans a literal: one code point, or one escape. The lexer takes its verdict and the evaluator its value, so the two cannot differ. A literal that holds more names its code points, because two of them can look like one.
