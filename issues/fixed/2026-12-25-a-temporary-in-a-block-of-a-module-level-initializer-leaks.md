# A temporary in a block of a module-level initializer leaks

**Severity:** S3 (one leak per program run: the initializer runs once; a thread-local's once per thread)

**Status: FIXED 2026-12-25** (v0.2.94).

## Reproducer

```yo
{ String } :: import("std/string");
get :: (fn(n : i32) -> Option(String))(if(n > i32(0), .Some(`n${n}`), .None));
size :: (fn(s : &String) -> usize)(s.len());
M := {
  ();
  size(&get(i32(2)).unwrap_or(String.new()))
};
main :: (fn() -> unit)({
  ();
});
export(main);
```

`yo compile --sanitize address`, run with `ASAN_OPTIONS=detect_leaks=1`:

```text
SUMMARY: AddressSanitizer: 2 byte(s) leaked in 1 allocation(s).
```

`M := size(&get(i32(2)).unwrap_or(String.new()))`, with no block, does not leak, nor does the block in a function.

## Cause

The evaluator schedules the drop at the block's end. Codegen's block epilogue (`_emit_one_deferred_drop`,
`src/codegen/exprs/begin.yo`) leaves out a drop whose temp is declared in no open C block, and reads that from the
scopes the emitter records (`declared_scopes`). They are set up for the C function of each Yo function, and
`__yo_main_module_init` and a thread-local's `__tl_init_fn` are written by hand
(`src/codegen/functions/generation.yo`), with no recording: every temp of a block in an initializer looked closed.

## Fix

The two helpers record their names and blocks as every other C function does (`_open_c_helper`, `_close_c_helper`).
Test: `tests/module-level-initializer-block.test.yo`, "a temporary in a block of a module-level initializer".
