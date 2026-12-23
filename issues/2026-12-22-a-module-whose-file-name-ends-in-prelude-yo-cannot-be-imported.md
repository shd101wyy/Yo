# A module whose file name ends in `prelude.yo` cannot be imported

**Severity:** S3

A project file `src/kernel/prelude.yo` (or `my-prelude.yo`) passes `yo check` when it is
the file being checked, and cannot be imported by any other file.

## Reproducer

`tmp/prelude.yo`:

```yo
f :: (fn() -> u32)(u32(1));
export(f);
```

`tmp/fixme.yo`:

```yo
{ f } :: import("./prelude.yo");
main :: (fn() -> unit)({
  _ := f();
});
export(main);
```

`yo check tmp/fixme.yo`, v0.2.91:

```text
error: Failed to import module "./prelude.yo":
module not preloaded: file:///…/tmp/prelude.yo
```

## Root cause

`src/module-manager.yo` recognises std's prelude by the end of a path:
`abs.ends_with(String.from("prelude.yo"))` (line 2372, and the same test on `input_path` at
3064 and 3121). A user's module with such a name is taken for std's prelude and is not
loaded. The test should compare the canonical path with that of `<std>/prelude.yo`.

Found while writing `src/kernel/`; the file is called `native.yo` there.
