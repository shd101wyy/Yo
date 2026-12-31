# A file whose name ends in `prelude.yo` is not checked

**Severity:** S1: `yo check` says "evaluator OK" of a file with errors.
**Status:** fixed in v0.2.99. The released v0.2.97 has it.

```yo
// my-prelude.yo
main :: (fn() -> unit)({
  (x : i32) = `not a number`;
});
export(main);
```

```text
$ yo check my-prelude.yo
check: my-prelude.yo — evaluator OK
```

`yo compile my-prelude.yo` gives the error (E0601), and so does `yo check` under any other name. Two more faults of the same kind:

- `import("./lib/prelude.yo")` from a module of the program is refused: "Failed to import module "./lib/prelude.yo": module not preloaded".
- A file `prelude.yo` beside the entry, or in a directory above it, makes that directory the std of the run: "Module not found: tried
  …/fmt.yo", for every `import("std/…")`.

And a struct named `Io` or `Allocator`, or a method named `await`, `async` or `spawn`, declared in such a file was taken for the prelude's.

## Root cause

Six places told the prelude by `ends_with("prelude.yo")`: the two caches of `mm_load_file` and the loader (`src/module-manager.yo`),
three of `src/types/guards.yo`, `src/utils.yo` and `src/evaluator/calls/function.yo`. `_dir_holds_prelude` took any file of that name for
the sign of a std.

## Fix

`is_prelude_module` (`src/utils.yo`) compares the module's key with the prelude's. A directory is a std when its `prelude.yo` has
`pragma(Pragma.SkipPrelude);`, which a std's must have: it cannot start from itself.

## Test

CLI case `check-a-file-named-prelude`.
