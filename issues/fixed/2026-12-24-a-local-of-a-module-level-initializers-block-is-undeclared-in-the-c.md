# A local declared in the block of a module-level initializer is undeclared in the C

**Status: FIXED** — does not reproduce in the code of v0.2.95 (re-checked 2026-12-27); fixed in v0.2.94 or earlier. Test: `tests/s2-triage.test.yo`.

**Severity:** S2 — a valid program that `yo check` accepts fails at the C compiler.

**Found:** 2026-12-24, by lane `v0294/ir-roots`, reading how a module-level initializer is evaluated (develop `b8d6b1d679`, x86_64 Linux).

## Reproducer

```yo
{ println } :: import("std/fmt");
_seven :: (fn() -> i32)(i32(7));
h := {
  a := _seven();
  a
};
main :: (fn() -> unit)({
  println(&h);
});
export(main);
```

```text
error: use of undeclared identifier '__yo_v_a_m16755158554734349577'; did you mean '__yo_v_h_m16755158554734349577'?
```

The same block in a function body compiles.

## Root cause

The evaluator marks a binding module-level when it is evaluated outside a function body
(`is_module_level` in `src/evaluator/exprs/initialization-assignment.yo` and
`src/evaluator/exprs/binding.yo`), and a block inside a module-level initializer is outside one too. So
`a` is registered as a module-level global: its reads get a global's C name, and no statement declares it,
because only a statement of the module itself is recorded (`record_module_level_init_expr`).

The mark has a second effect: `mut(xs) := …` in such a block counts as a mutable global, so
`xs.push(…)` on it is E0916, which names a "mutable module-level binding". A template string with an
interpolation (``n := _len(&`a${i32(3)}`);``) is refused for the same reason, with a message about a name the
user did not write: "Cannot lend `__yo_tpl_154665` to `__yo_tpl_154665.write_str`".

## Fix

A binding is module-level only as a statement of the module's own list. A block's binding inside an
initializer is a local of that initializer.

## Test

The program above, run; one whose block has a `mut` local that it lends; and the template string.
