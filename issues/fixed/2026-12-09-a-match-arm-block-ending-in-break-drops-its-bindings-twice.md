# A `match` arm block that ends in `break` or `continue` drops its binding and its locals twice

**Severity:** S1 — a double free / heap use-after-free in ordinary code, no `unsafe`, with no diagnostic. It reaches every consuming `match` inside a loop whose arm is a block ending in `break` or `continue`; since #2363 that includes the common `{ …; break; }` spelling, which the compiler itself uses (`generate_main_wrapper`).

- Filed: 2026-12-09 by lane v86-fixuaf, reduced from develop's red battery (run 48163348162 at 85492e07b): "Compiler internal tests (tests/internal, self-hosted differential shard 6)" failed `tests/internal/main-wrapper-console-cp.test.yo`, both tests, with `heap-use-after-free … in __yo_decr_rc`.
- Status: fixed on `fix/develop-main-wrapper-uaf` (`src/codegen/exprs/match.yo`, `generate_case_body`).

## Reproducer

```yo
{ ArrayList } :: import("std/collections/array-list");
{ assert } :: import("std/assert");

_Item :: enum(Hit(n : i32), Miss);
_first_hit :: (fn(xs : &ArrayList(Rc(_Item))) -> i32)({
  mut(found) := i32(-1);
  for(xs, x => {
    match(
      Rc.clone(x),
      Rc(.Hit(n)) => {
        found = n;
        break;
      },
      _ => ()
    );
  });
  found
});
main :: (fn() -> unit)({
  mut(xs) := ArrayList(Rc(_Item)).new();
  xs.push(Rc.new(_Item.Miss));
  xs.push(Rc.new(_Item.Hit(n : i32(7))));
  assert(_first_hit(&xs) == i32(7), "the hit");
  assert(Rc.strong_count(&xs(1)) == usize(1), "one owner left");
});
export(main);
```

`yo compile tmp/fixme.yo --sanitize address --allocator system -o fixme && ./fixme`
with a stage 1 built from develop b63bdc73f:

```text
==3613797==ERROR: AddressSanitizer: heap-use-after-free on address 0x6de0ce9e0036 at pc 0x56cc272078ad bp 0x6dc0cc3febb0 sp 0x6dc0cc3feba8
READ of size 2 at 0x6de0ce9e0036 thread T1
```

A stage 1 built before #2363 (d349d45fd's codegen) runs it clean; both fail
the same program with `break` instead of `break;` (no `;`): that form was
already broken. In the compiler, `generate_main_wrapper`
(`src/codegen/functions/generation.yo`) finds `__yo_user_main` with
`match(Rc.clone(entry.value), Rc(.FuncVal(__fvd1, _)) => { …; break; }, _ => ())`
inside a `for`, and the emitted C of that arm read:

```c
yo_id_4683339436075136311000440(&(_file____home_temp_10080194515928890670));
yo_id_4683339436075136311000440(&((__yo_v_entry).__yo_v_value));
yo_id_4683339436075136311000430(&((__yo_v_entry).__yo_v_c_name));
yo_id_4683339436075136311000430(&((__yo_v_entry).__yo_v_def_module));
yo_id_4683339436075136311000440(&(_file____home_temp_10080194515928890670));
              goto loop_generate_main_wrapper_r4c2_n0;
```

The arm's copy of the `Rc` is released twice, so the registered function's
`EvalValue` is freed while `CodeGenContext.functions` still holds it.

## Cause

The same as
`issues/fixed/2026-12-04-a-match-arm-block-ending-in-return-drops-its-bindings-twice.md`,
for the other two exits. `generate_case_body` puts the arm block's deferred
drops on `context.pending_deferred_drops`, generates the block's final
expression, then flushes the block's drops; the caller emits the final
expression's text after that. A `break` or `continue` that jumps to a loop
label (`_generate_atom_read`, `src/codegen/exprs/atom.yo`) emits the pending
drops itself and hands back the text `goto <label>`, so the final flush ran
the same drops a second time, before the jump. The 2026-12-04 fix skipped
the flush only for a tail `return(…)`.

`{ …; break; }` parses with a synthesized `()` after the `break`. Before
#2363 that `()` was the block's final expression: the `break` was a
statement, emitted at once, and the flush after it was dead code. #2363
(`live_block_statements`) cuts the statements after one that always exits,
so the `()` went and the `break` became the final expression, which turned
the latent bug into a live one in every such arm.

## Fix

`generate_case_body` skips the arm block's final flush when the block's last
expression is an exit that released the pending drops: a `return(…)`, or a
`break`/`continue` atom while a loop label is set (the condition under which
`_generate_atom_read` flushes; with no label it hands back a bare
`break`/`continue` without flushing, and the arm's flush stays).

Regression test: `tests/shadowed-binding-early-return-drop.test.yo`, "a
consuming arm block ending in break or continue releases its binding once"
(`break;`, `break` and `continue;` arms; fails with an ASan double free
before the fix).
