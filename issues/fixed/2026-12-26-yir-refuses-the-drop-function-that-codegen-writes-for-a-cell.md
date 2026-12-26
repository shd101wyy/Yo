# YIR refuses the drop function that codegen writes for a counted cell

**Severity:** S3 — a body has no lowered form: under `YO_YIR=all` a compile of a program that has an `Rc` of a value with something to drop ends with a fault, and a printer over YIR leaves the function to the old emitter. Without the knob nothing changes.

**Status:** fixed (v0.2.95, YIR families-20). Found by the C printer's count over `src/main.yo`: 49 bodies refused at `auto-generated:1:28`.

## Reproducer

```yo
{ String } :: import("std/string");
{ ArrayList } :: import("std/collections/array-list");
{ println } :: import("std/fmt");
main :: (fn() -> unit)({
  names := Rc.new(ArrayList(String).new());
  println(`${names.*.len()}`);
});
export(main);
```

`YO_YIR=survey yo compile main.yo --skip-c-compiler`:

```
[yir] fault place-type: body auto-generated:1:28#306464: a step of the place does not fit: field(0) is applied to the counted cell __yo_cell(ArrayList(String)), whose payload is reached by deref-own at auto-generated:1:30
[yir] refused: 1
```

## Root cause

`_synthesize_and_register_dispose` (`src/codegen/functions/collection.yo`) writes `{ (*) : __yo_disp_f0 } := self; __yo_drop(__yo_disp_f0);` for a cell and evaluates it while the program's functions are collected. `_part_step` (`src/evaluator/yir-build/bindings.yo`) read the label `*` as a field of the cell's struct, and the payload of a counted cell has one spelling as a place, `deref-own`. `yo check` never makes such a function, so the surveys, which run `check`, did not see it.

## Fix

`payload_step` (`src/evaluator/yir-build/places.yo`), the step that `c.*` takes, is the step of the label `*` in a destructuring too. Test: `tests/cli-cases/yir-lowers-the-drop-function-that-codegen-writes-for-a-cell`.
