# The caret of a diagnostic misses its column after wide text

**Severity:** S3 — after Chinese, Japanese or Korean text or an emoji on a line, the `^` stands to the left of what it names, one cell for each wide character.

**Found:** 2027-01-01, for the ruling on issue #3137.

## Reproducer

```yo ignore
main :: (fn() -> unit)({
  s := "你好世界"; t := (s + undefined_name);
  ();
});
export(main);
```

```text
2 |   s := "你好世界"; t := (s + undefined_name);
  |                        ^
```

The caret is at column 24 and the `+` is in cell 28 of a terminal.

## Cause

The line under the source is padded by the count of code points, and a terminal gives each of these characters two cells. std has no function that gives the width.

## Fix

`display_width` of `std/string/width` (VERDICTS-142, B2), used where the snippet is padded.
