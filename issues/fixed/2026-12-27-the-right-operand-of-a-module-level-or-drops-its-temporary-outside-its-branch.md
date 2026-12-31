# The right operand of a module-level `||` drops its temporary outside its branch

**Severity:** S2. `yo check` accepts the program and the C compiler refuses the C.

- Filed: 2026-12-27, seen with the v0.2.95 candidate (develop cb9e4146fb). The same expression in a function compiles.
- Found by a module-level binding of the compiler, `(g_asked : bool) = (knob(a).is_some() || knob(b).is_some())`.

## Reproducer

`issues/repros/2026-12-27-the-right-operand-of-a-module-level-or-drops-its-temporary-outside-its-branch.yo`:

```yo
{ String } :: import("std/string");
{ println } :: import("std/fmt");
_find :: (fn(name : String) -> Option(String))(if(name.len() > usize(3), Option(String).Some(name), Option(String).None));
(g_asked : bool) = (_find(`one`).is_some() || _find(`three`).is_some());
main :: (fn() -> unit)({
  println(`${g_asked}`);
});
export(main);
```

```text
error: use of undeclared identifier '_file____tmp__temp_164917046130201855890'
```

## Root cause

The right operand's `Option(String)` is a C local of the `if` that `||` becomes. Its drop is emitted with the ones of the
whole initializer, after the `if` has closed. A function's block emits it inside the branch. Related, in a `match` arm and
not at module level: `issues/fixed/match-arm-and-or-rhs-temp-drop-leaks-arm-scope.md`.

## Fixed

In v0.2.98: the initializer of a module-level variable is printed from its lowered body, as a function's body is, and each
branch drops what it made. Test: `asked` in `tests/cli-cases/emit-via-yir-prints-module-initializers`. The printer that
walks the evaluated tree (`YO_EMIT_VIA=tree`) keeps the fault until it is deleted.
