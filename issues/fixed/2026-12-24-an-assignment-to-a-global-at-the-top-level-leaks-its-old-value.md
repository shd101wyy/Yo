# An assignment to a module-level binding, written at the top level, leaks the old value

**Severity:** S3 — a leak of the value the assignment replaced, once a program.

**Fixed (2026-12-31):** no leak under `--sanitize address` (leak detection on); the repairing commit was not identified. Pinned in `tests/module-level-initializer-block.test.yo`.

**Found:** 2026-12-24, by lane `v0294/ir-roots` (develop `b8d6b1d679`, x86_64 Linux, LeakSanitizer).

## Reproducer

```yo
{ println } :: import("std/fmt");
{ String } :: import("std/string");
_name :: (fn() -> String)(String.from("name"));
(mut(s) : String) = _name();
s = String.from("second");
main :: (fn() -> unit)({
  println(&s.clone());
});
export(main);
```

`yo compile p.yo --sanitize address` and a run: `4 byte(s) leaked in 1 allocation(s)`. The same assignment in a
function body releases the old value.

## Root cause

`generate_main_wrapper` (`src/codegen/functions/generation.yo`) emits each recorded statement as
`global = rhs;`, also a second assignment to the same global. It never goes through the assignment emitter, so
nothing saves and drops the old value.

## Test

The program above, clean under LeakSanitizer.
