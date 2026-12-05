# `yo compile` into a missing output directory fails with a bare "file or directory not found"

**Severity:** S3 — the compile fails correctly (rc=1), but the message names neither the file nor the step, so the user cannot tell which path is missing; a large compile reports it only after all of its codegen.

Filed 2026-12-05 by lane v85-e4c (ERRORS_AS_VALUES E-4c), whose A/B
script deleted the `-o` directory of a running `compile src/main.yo`: both
binaries ran the whole evaluation and codegen (14.8 T instructions, about
an hour each) and then printed only the line below.

## Reproducer

`tmp/fixme.yo`:

```yo
{ println } :: import("std/fmt");
main :: (fn() -> unit)({
  println("hi");
});
export(main);
```

```bash
yo compile tmp/fixme.yo --skip-c-compiler -o tmp/no-such-dir/fixme
yo compile tmp/fixme.yo -o tmp/no-such-dir/fixme
```

Both print, with rc=1:

```
yo: error: file or directory not found
```

Seen with a stage 1 of develop `60ffee196` plus E-4c (`yo-e4c-5431df991`) and
with a stage 1 of develop `d4141d336`.

## Cause

`run_compile` (`src/main.yo`) writes the C sidecar with
`File.open(Path.new(c_path.clone()), .Write, io)`, and its `Err` arm throws
the bare `IoError` (`exn.throw(dyn(Box.new(err)))`). `IoError.NotFound`
renders as "file or directory not found" (`std/sys/errors.yo`), with no
path. The chunked branch's `write_string` calls for the shared header and
the chunk files do the same. The directory is checked nowhere before the
evaluation starts, so the failure surfaces only after codegen.

## Expected

The error names the path and the step, for example
`yo: error: cannot write the C output tmp/no-such-dir/fixme.c: file or directory not found`,
and a missing parent directory of `-o` is reported before evaluation
starts (or created, as `--emit-c-to` already creates its parent).
