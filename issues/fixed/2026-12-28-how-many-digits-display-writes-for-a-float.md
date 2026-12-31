# How many digits `Display` writes for a float

**Kind:** design question, decided 2026-12-31: option 2, in v0.2.99 (`FLOATS.fewest-digits` in `plans/DECISIONS.tsv`).

`Display` and `Debug` of `f64` and `f32`, `json.stringify` and `toml.stringify` write one text (`float_text`, `std/fmt/float.yo`): the
value rounded to the fewest digits that read back at its own width. NaN and the infinities are as before. Test:
`tests/float-text.test.yo`.

## The question

`${x}`, `println(&x)` and `x.to_string()` write an `f64` or `f32` with C's
`%g`, which keeps 6 significant digits (`std/fmt/display.yo`):
`f64(123456789)` prints as `1.23457e+08` and pi as `3.14159`. `json.stringify`
had the same loss and was fixed
(`issues/fixed/json-stringify-renders-numbers-with-percent-g-and-loses-them.md`);
a serializer has one right answer, a user-facing rendering has a choice.

Options:

1. Keep `%g`; `${x:.15}` asks for more.
2. Write the shortest digits that read back as the value (Rust, Go, Python,
   JavaScript). Every program that prints a float prints more digits, and every
   recorded output with one changes.

## Recommendation

Option 2, for `f64` and `f32` each at its own width, as its own breaking change:
`to_string()` that loses the value is a surprise, and `${x:.N}` already covers
a caller who wants a fixed precision.
