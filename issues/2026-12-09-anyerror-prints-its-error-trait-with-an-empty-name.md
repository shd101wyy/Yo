# `AnyError` prints its `Error` trait with an empty name: `Box(Dyn(Display, , Clone))`

**Severity:** S3 — a diagnostic names a type the user cannot read: every
message that shows `AnyError` (the error type of most std I/O) prints a hole
where `Error` belongs.

Found 2026-12-09 while running `yo effects ./std` for LH-5a
(`plans/backlog/LEXICAL_HANDLERS.md`).

## Reproducer

```yo
{ AnyError } :: import("std/error");
f :: (fn(e : AnyError) -> unit)(());
export(f);
main :: (fn() -> unit)({
  (x : i32) = f;
});
```

```text
error[E0601]: Incompatible types:
- Expected: i32
- Given   : fn(e : Box(Dyn(Display, , Clone))) -> unit
```

## Cause

`type_to_string` prints a trait by its `name` (`src/types/string.yo`, the
`TraitT` arm), and a trait gets its name only when its `::` binding stamps
it: `Error :: trait(...)` builds a new `TraitT` with the binding's name and
the same id (`src/evaluator/exprs/initialization-assignment.yo`, "Traits
too"). The `TraitT` that `AnyError :: Box(Dyn(Error, Clone))` holds has an
empty name and no member labels, so the arm prints the empty name. The likely
source is a copy minted before that stamp: `Error` is self-referential (its
`source` member returns `Box(Dyn(SelfTrait, Clone))`), so the trait is
reached while its own definition is still being evaluated. Not yet traced to
the exact site.

`yo effects` names a nameless trait by the binding of its id in the
module's environment and the prelude's (`_effect_env_binding_name` in
`src/main.yo`); that finds no binding for this one, even in
`std/error.yo` itself, so the copy's id is not `Error`'s either, and the
report prints it as `trait` (`root_cause: err : &Box(Dyn(Display, trait,
Clone)) [handler: Display, trait, Clone]`).

## Expected

`fn(e : Box(Dyn(Display, Error, Clone))) -> unit`: either the stamp reaches
the copies taken before it (a trait-id-to-name table that the renderer reads,
as `register_type_display_name` is for struct instances), or the binding
names the trait before its body is evaluated.
