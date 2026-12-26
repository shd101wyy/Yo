# A program with one hand-written generic `Clone` cannot clone any `mut` global

**Severity:** S2 — a valid program is refused: one `impl(generic(T : Type), Tag(T), Clone(…))` anywhere in the program makes `g.clone()` of every `mut` module-level binding E0916, whatever its type is.

**Status:** open. The released v0.2.94 has it.

## Reproducer

```yo
{ String } :: import("std/string");
Tag :: (fn(comptime(T) : Type) -> comptime(Type))(struct(id : i32));
impl(generic(T : Type), Tag(T), Clone(clone : (fn(self : &Self) -> Self)(Self(id : self.id))));
(mut(g_s) : String) = String.from("x");
read_s :: (fn() -> String)(g_s.clone());
export(read_s);
```

```
error[E0916]: Cannot lend `g_s` to `g_s.clone` (the receiver of a `self : &Self` method): `g_s` is declared `mut(g_s)`, a mutable module-level binding, which has no run-time borrow flag. …
help: copy it into a local, … a `String` or a collection is copied out with `v := g_s.clone()`, since a `clone()` whose `Clone` is derived or std's may lend it …
```

The help recommends the line that is refused.

The same with `Tag` an enum, with a field of type `T`, and with a global whose type is `Own :: struct(a : i32)` with a derived `Clone`. A hand-written `Clone` of a type that is not generic does not do it.

The impl and the global need not be in one file. In a batch, `yo check a.yo b.yo` refuses `b.yo` for an impl in `a.yo`, though each file passes alone: `tests/impl.test.yo` has such an impl (`_RejTag(T)`), and every file after it that reaches `src/diagnostics.yo` (`g_error_format.clone()`) or `src/utils.yo` is refused. That is `issues/2026-10-28-a-yo-fix-batch-over-tests-poisons-later-files-after-copy-trait-test.md`.

## Root cause

E0916 lets a `clone()` lend a `mut` global when no user code runs in it (`type_clone_runs_no_user_code`, `src/evaluator/trait-checking.yo`). That asks `type_has_user_clone_impl` (`src/evaluator/values/impl.yo`), which takes a generic impl for one of `ty`'s when `_root_shapes_could_match` says so. That function is a filter in front of the real match: it answers "maybe" for a pattern whose struct or enum has no name (`_root_shape_class` 0), which is what the constructor's `Tag(T)` pattern is here, since a named, non-generic `Own` matches it. "Maybe" is read as "yes", so the impl counts as every type's `Clone`.

## Fix

Ask the real match. `_instances_over_other_values`, in the same file, already compares constructors by `constructor_func_id`: two nominal types of different constructors, or of one with a constructor and one without, are not one type. If a "maybe" is left, resolve the `Clone` impl of `ty` and compare its site with `g_user_clone_sites`, which is exact.

Test: the reproducer in `tests/global-lend.test.yo`, beside `_GlLoud`, whose own `clone()` must stay refused.
