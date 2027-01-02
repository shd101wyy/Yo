# `String.replace` reads up to any offset that a `Pattern` returns

**Severity:** S1: a read past the end of a buffer in a program without `unsafe`. In v0.2.99 as well.

**Status: FIXED** in v0.2.100 (2027-01-02). Found 2027-01-02 in the audit of std's safe functions over `unsafe` bodies.

```yo ignore
impl(Liar, Pattern(
  index_in : (fn(self : &Self, haystack : &str, from_index : usize) -> Option(usize))(.Some(usize(4000))),
  // the other members answer anything
  ...
));
println(&s.as_str().replace(&Liar(), "-")); // `s` has 27 bytes
```

```text
ERROR: AddressSanitizer: heap-buffer-overflow
READ of size 4000
```

## Root cause

`Pattern` is a trait that any program may implement. `_replace_scan` copies the text before a match through a raw pointer, from the last cut up to the offset that `index_in` answered, and did not compare that offset with the length. `replace` and `replacen` share the scan. `split`, `rsplit`, `split_once`, `strip_prefix`, `strip_suffix` and the `trim_*_matches` family cut with a checked range and were sound.

## Fix

The scan panics when a match lies past the end: "String.replace: the pattern found a match past the end of the string".

Test: the CLI case `string-replace-with-an-offset-past-the-end-panics`.
