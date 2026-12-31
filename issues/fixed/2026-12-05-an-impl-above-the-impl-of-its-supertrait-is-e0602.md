# An `impl` above the impl of its supertrait is E0602

**Status:** fixed (v0.2.94). Test: `tests/lazy-toplevel-bindings.test.yo`, "an impl above the impl or derive that its trait requires".

**Severity:** S2: a valid program is rejected. An `impl` of a trait with a
`where(Self <: ...)` clause fails when the required impl or `derive` comes
later in the module, although `impl` registration is order-independent within
a module (`plans/reference/LAZY_TOPLEVEL_BINDINGS.md`).

Found 2026-12-05 by the GENERIC_CONTRACT_MODEL GCM-1b ruling (probe q2d),
which keeps the prelude's ten `Integer` impls below every impl their
supertraits need for this reason. It reproduces with the tree compiler at
`188e6391d`.

## Reproducer

```yo
Sup :: trait(tag : (fn(self : &Self) -> i32));
Sub2 :: trait(where(Self <: Sup));
P :: struct(x : i32);
impl(P, Sub2());
impl(P, Sup(tag : (fn(self : &Self) -> i32)(self.x)));
main :: (fn() -> unit)({
  p := P(x : i32(1));
  _ := p.tag();
});
export(main);
```

```text
error[E0602]: Type "P" does not implement required constraint "Sup" from trait "Sub2"'s where clause.
  --> tmp/q2d-c.yo:4:1
  |
4 | impl(P, Sub2());
  | ^^^^
```

Swapping the two `impl` lines compiles. A later `derive(P, Clone, Copy)` under
a `where(Self <: Copy)` clause fails the same way.

## Cause

`check_self_constraints_violation_msg` (`src/evaluator/trait-checking.yo`)
retries a failed supertrait check after `force_pending_impls_for_type_name`
(`src/evaluator/context.yo`). That function returns `.NoneForced` at once
when an impl of the same type is in flight and the caller names no member:
"A trait-satisfaction check names no member and keeps the guard." The impl
being checked is itself that in-flight impl, so the later `impl(P, Sup(...))`
is never forced.

## Fix direction

Force the later impls of the type that implement the missing supertrait,
which is safe here: the in-flight impl has registered nothing a supertrait
impl reads. The test is the reproducer above in `tests/`, plus the `derive`
variant.
