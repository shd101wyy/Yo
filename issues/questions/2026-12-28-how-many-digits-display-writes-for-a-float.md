# How many digits `Display` writes for a float

**Kind:** design question. **Status:** OPEN.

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
