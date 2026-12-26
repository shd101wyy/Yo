# The drop glue of a counted cell has no YIR body

**Severity:** S2: under `YO_BORROW_FACTS=1` (what B4 makes the default) or `YO_YIR=all`, `yo compile` ends with a panic on every program with an `Rc` or an `Arc` of something that has a drop. Nothing without a knob.

Found on 2026-12-26 by lane loans-solve.

## Reproducer

```yo
{ String } :: import("std/string");
P :: struct(s : String);
main :: (fn() -> unit)({
  _c := Rc.new(P(s : String.from("first")));
});
export(main);
```

`YO_YIR=all yo compile` on it prints:

```text
[yir] fault place-type: body auto-generated:1:28#280196: a step of the place does not fit: field(0) is applied to the counted cell __yo_cell(P), whose payload is reached by deref-own at auto-generated:1:30
```

`yo check` does not show it: the body is made in codegen.

## Root cause

`_synthesize_and_register_dispose` (`src/codegen/functions/collection.yo`) writes the glue of every struct type as
one text, `{ <label> : __yo_disp_f0 } := self; __yo_drop(__yo_disp_f0);`. A counted cell is a struct with reference
semantics whose one field is the payload, so it takes the same text. In YIR a cell has no `field(0)`: the payload is
`handle.deref-own`, spelled from the handle, and in the glue `self` is the cell and no handle is in reach
(`step_type`, `src/yir/place-type.yo`). The builder's destructuring (`src/evaluator/yir-build/bindings.yo`) asks for
`field(0)` and faults.

## Fix

The builder leaves the body out: one that codegen wrote (`auto-generated://`) whose one parameter is a counted cell
is counted as `skipped: drop glue of a counted cell` (`_is_cell_glue`, `src/evaluator/yir-build/build.yo`). The glue
lends nothing, so the pass loses no verdict by it, and the printer takes the C of it from the tree emitter's leaf, as
it does for the other glue (`plans/backlog/LOWERED_IR.md`, "The printer shares the tree emitter's leaves"). A
`field(0)` that is allowed on a cell only here would give the payload two spellings, which is what `deref-own` exists
to prevent.

Test: `tests/cli-cases/compile-lowers-a-program-that-drops-a-counted-cell`.
