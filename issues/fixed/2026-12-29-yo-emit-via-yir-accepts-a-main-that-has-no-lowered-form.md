# `YO_EMIT_VIA=yir` accepts a program whose `main` has no lowered form

**Severity:** S3 — the program is right, because the old emitter writes these functions. But the mode that must refuse every fallback passes, and the counts of `YO_EMIT_REPORT=1` leave them out, so the exit check of the frames step (`plans/backlog/LOWERED_IR.md` §14.4, F7) can pass with functions left.

**Status:** fixed 2026-12-29 (v0.2.97). Found 2026-12-29 with the compiler of `7d3b68f241`, while fixing kind 5 of `issues/fixed/2026-12-28-bodies-that-do-not-suspend-and-the-yir-printer-leaves-to-the-old-emitter.md`.

## Reproducer

```yo
{ println } :: import("std/fmt");
d2 :: (fn(c : usize) -> usize)({
  s :: size_of(int);
  s + c
});
main :: (fn() -> unit)({
  n := runtime(usize(1));
  z :: size_of(int);
  println(`${z}`);
  println(`${d2(n)}`);
});
export(main);
```

`YO_EMIT_VIA=yir YO_EMIT_REPORT=1 yo compile` ends with rc 0 and says:

```
[emit] yir: printed 84 of 84
[emit] yir: no body names 2 functions without a lowered form
```

The two are `main` and `d2`. Without the two lines of `z`, `main` is lowered and names `d2`, and the same command refuses `d2` with an error.

## Cause

`_settle_never_closed` (`src/codegen/yir/switch.yo`) counts a function without a lowered form only when a lowered body names it (`g_named`), because the trial of a generic body has no caller. Two kinds of live function have none either:

- an entry of the program: no body names `main`;
- a function that only such a function calls: the callers without a lowered form add nothing to `g_named`.

## Expected

Both are counted, and refused under `yir`. A function is dead when nothing the program writes calls it, whichever emitter writes the caller.

## Fix

`print_emit_report` (`src/codegen/yir/switch.yo`) follows the calls. It starts at `main`, at the exported functions, at what the lowered bodies name, and at what the C outside the functions names (a vtable, a task, the initializer of a module variable). A function that the tree emitter wrote names what its C looked up (`take_lookups` in `src/codegen/utils/index.yo`). A function without a lowered form that is reached this way is counted, and refused under `yir`.

Test: `the functions a program calls, through bodies in any order` in `tests/internal/yir-printer.test.yo`. The reproducer has a lowered form by now, so no program shows the message.
