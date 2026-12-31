# A module that is evaluated again takes a trait instance whose functions are gone

**Severity:** S2

`yo fix` repairs a file and then reports an error in it that `yo check` does not find, with exit code 1. The language server and `check --watch` evaluate a module again in the same way.

## Reproducer

```yo ignore
Any :: struct(v : i32);
impl(Any, Index(bool)(Output : i32, index : (fn(self : &Self, _idx : bool) -> &Self.Output)(&self.v)));
probe_value :: i32(3);
probe_use :: (fn() -> i32)(probe_valeu);
```

`yo fix main.yo` writes `probe_value` and says "1 file(s) still do not evaluate". The error of its second evaluation:

```
Type "Any" does not implement required trait "(Output : ?Sized, has_index : fn(self : &Self, idx : &bool) -> bool, …)"
```

With an impl of `Index(usize)` beside it the error is `Cannot unify incompatible types: "usize" and "bool"`. `yo check main.yo` passes.

## Root cause

The call `Index(bool)` was made by the module, so the functions in its result, the default `has_index` among them, are the module's functions. `mm_invalidate_document` drops their types and the other tables of theirs. The remembered call stayed: only calls with an argument declared in a dropped module were forgotten, and `bool` is not one. The second evaluation got the old trait with functions that have no type.

## Fix

A remembered call says which module's evaluation made it (`CalledComptimeFnCache.made_by`), and `purge_comptime_calls_of` forgets it with that module.

Test: `tests/cli-cases/fix-evaluates-closures-and-instances-again`.
