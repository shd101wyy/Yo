# An exit inside a binding's initializer drops the pattern binding of the same name

**Severity:** S1. Safe code drops a value twice, or drops a value it only borrowed.

- Filed and fixed 2026-12-22 (v0.2.92), found while auditing
  `issues/fixed/2026-12-22-a-short-circuit-drops-a-binding-that-a-later-local-is-named-like.md` for the same mistake elsewhere.
- Releases v0.2.75, v0.2.80, v0.2.83, v0.2.85, v0.2.90 and v0.2.91 have it, the loop-exit form below
  included; earlier ones were not measured.

## Reproducer

`issues/repros/2026-12-22-an-exit-inside-a-binding-s-initializer-drops-the-pattern-binding-of-the-same-name.yo`:

```yo
f :: (fn(a : u32) -> u32)({
  x := match(
    Option(T).Some(T(id : u32(3))),
    .Some(x) => {
      if(a == u32(0), {
        return(u32(7));
      });
      x
    },
    .None => T(id : u32(21))
  );
  x.id
});
```

```text
$ yo compile repro.yo -o r && ./r      # v0.2.91, T's Drop prints
drop 3
drop 3
f(0) = 7
```

It takes an arm (or block) of the initializer that binds the name being initialized, and an exit there: `return`,
`try`, `break` or `continue`. A `mut` binding, a typed one and a destructuring do the same. When the arm binds a
reference (`match(o, .Some(x) => …)` on `o : &Option(T)`) the C compiler refuses the file. In a task or a generator the outer `x` has a
slot of its own, and its `Drop` ran on the empty slot (`drop 0`).

A `continue` or `break` does the same before the declaration too, outside any initializer: in a loop body,
`match(o, .Some(x) => { if(c, { continue; }); }, .None => ()); x := …;` dropped the borrowed `x`.

Workaround for v0.2.91 and earlier: give the two variables different names.

## Root cause

An exit emits the pending drops of the enclosing scopes that are live there. The outer `x` is on that list from the
start of its block. `_keep_pending_drop` (`src/codegen/exprs/return.yo`) and `_emit_loop_body_drops_before_exit`
(`src/codegen/exprs/atom.yo`) tell a local that is not declared yet by two signals. The source position does not help:
`x`'s token is before the exit. The other is the stack of C names in scope (`declared_scopes`), which says "not
declared" for `x := match(…)` because its C declaration follows the `switch`. The arm's binding has put the same C
name on that stack.

## Fix

The generator keeps the left sides of the bindings whose initializer it is generating
(`FunctionGenerationContext.initializing_patterns`). Both gates ask `drop_target_is_being_initialized`: a drop whose
variable is declared (by token) in one of them has nothing to release at that exit. The loop-exit gate also compares
the positions of the exit and the declaration, as the return gate already did. The drops an exit attaches for a
local moved later (`early_return_only_deferred_drop_expressions`) already skip the binding's own statement, by
position.

Test: `tests/same-name-binding-drop.test.yo`.
