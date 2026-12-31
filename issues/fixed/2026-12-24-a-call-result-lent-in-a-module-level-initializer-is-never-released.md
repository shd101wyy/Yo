# A call's result lent to another call in a module-level initializer is never released

**Severity:** S3 — a leak of one value an initializer, for the program's lifetime.

**Fixed (2026-12-31):** no leak under `--sanitize address` (leak detection on); the repairing commit was not identified. Pinned in `tests/module-level-initializer-block.test.yo`.

**Found:** 2026-12-24, by lane `v0294/ir-roots` (develop `b8d6b1d679`, x86_64 Linux, LeakSanitizer).

## Reproducer

```yo
{ println } :: import("std/fmt");
{ String } :: import("std/string");
_name :: (fn() -> String)(String.from("name"));
_len :: (fn(s : &String) -> usize)(s.len());
n := _len(&_name());
main :: (fn() -> unit)({
  println(&n);
});
export(main);
```

`yo compile p.yo --sanitize address` and a run: `4 byte(s) leaked in 1 allocation(s)`. `_name().len()` and the
typed form `(n : usize) = …` leak too. A lent literal does not: with ``_len(&`YO_X`)`` the run is clean.

## Root cause

The emitted `__yo_main_module_init` has no drop for the temporary that holds `_name()`'s result. The drops of an
initializer's temporaries are attached by `_attach_module_init_temp_drops`
(`src/evaluator/values/anonymous-module.yo`), which finds them in the scope recorded on the right side's node. It
finds the literal's and not the call's. Which of its conditions the call's temporary fails was not traced.

## Test

The program above and the method form, clean under LeakSanitizer.
