# A local in a block of a module-level initializer is an undeclared C name

**Severity:** S2 (a valid program passes `yo check` and its C does not compile)

**Status: FIXED 2026-12-24** (v0.2.94, with the `??` operator, whose expansion is such a block).

## Reproducer

```yo
get :: (fn(n : i32) -> Option(i32))(if(n > i32(0), .Some(n), .None));
G := {
  s := get(i32(0));
  match(s, .Some(v) => v, .None => i32(7))
};
main :: (fn() -> unit)({
  _n := G;
});
export(main);
```

`yo check` accepts it. `yo compile` emits, in `__yo_main_module_init`, a read of `s` with no declaration and no
assignment of it:

```text
error: use of undeclared identifier '__yo_v_s_m16556981072023723276'
```

`G := match(get(i32(0)), …)`, with no local, compiles. `G := (get(i32(0)) ?? i32(7))` and any other expansion that
binds a hidden local failed the same way.

## Cause

`:=` and `(x : T) = v` called every run-time binding outside a function body module-level
(`src/evaluator/exprs/initialization-assignment.yo`, `src/evaluator/exprs/binding.yo`). So `s` was registered as a
global: codegen named it as one and skipped its declaration, and the module's initializers, which are what declares the
globals, hold only the statements of the module itself. Its scope-end drop was skipped for the same reason.

## Fix

A binding is module-level when it is outside a function body and the innermost scope is no `{ … }` block
(`Environment.in_block`). A local of the block is then declared in the init function and dropped at the block's end.

Test: `tests/module-level-initializer-block.test.yo`.
