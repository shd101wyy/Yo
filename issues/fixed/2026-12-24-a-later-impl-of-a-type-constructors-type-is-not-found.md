# A method of an `impl` that stands after its use is not found when the receiver is a type constructor's result

**Severity:** S2. A valid module is refused with E0610. Registration of an `impl` is order-independent within
a module (`plans/reference/LAZY_TOPLEVEL_BINDINGS.md` §4.4), and it is for `P :: struct(…)`, but not for
`Box2(i32)` where `Box2` is a function that returns a struct. Moving the `impl` above the first use avoids it.
Found while the `where` of an `impl` was made repeatable (v0.2.94).

## Reproducer

```yo
{ println } :: import("std/fmt");
Box2 :: (fn(comptime(T) : Type) -> comptime(Type))(struct(v : T));
main :: (fn() -> unit)({
  b := Box2(i32)(v : i32(3));
  println(b.twice());
});
impl(generic(T : Type), Box2(T), twice : (fn(self : &Self) -> i32)(i32(6)));
export(main);
```

```text
error[E0610]: No method "twice" on Box2(i32): the type has no field or method with that name.
Receiver slot types probed: Box2(i32), &Box2(i32), &mut Box2(i32), &&Box2(i32).
```

Measured with a compiler of the code that became `18f929456d` (v0.2.93). The reproducer fails the same way
with the v0.2.94 branch that files this. With the first compiler:

- the same with `impl(Box2(i32), twice : …)`, with a trait's member (`Tw(twice : …)`), with a
  `where(T <: Clone)`, and when another `impl` of `Box2(T)` stands above the use;
- accepted when the `impl` stands above `main`, and for `P3 :: struct(v : i32)` with a later `impl(P3, …)`.

## Root cause

Not traced to the line. A miss forces the pending impls whose receiver has the type's head name
(`force_pending_impls_for_type_name`, `src/evaluator/context.yo`). The impl is pending under `Box2`
(`impl_receiver_head_name`: the callee of the application). The type's side is
`type_head_name_for_impl_forcing`, which reads the struct's own name and, for a nameless one, the name of
its binding (`type_binding_name`). A struct that a function returns has no binding of its own, so the
likely answer is the empty name, for which nothing is forced. The first step of a fix is to print that
name for `Box2(i32)`.

Beside it, the reader of a pending impl's receiver (`src/evaluator/context.yo`, "Case 2") skips a
`duck(...)` between `generic(...)` and the receiver and does not skip a `where(...)`, so
`impl(generic(T : Type), where(T <: Clone), P(T), …)` is pending under the name `where` (read in the code,
not measured apart: the case above hides it).

## Fix

Fixed 2026-12-25 (v0.2.95). Three causes, all in `src/evaluator/context.yo`:

- An instance of a type constructor answered with no name. `type_head_name_for_impl_forcing` now answers with the name
  the constructor is bound to.
- `impl(generic(T : Type), where(…), P(T), …)` was pending under the name `where`. The clauses before the receiver are
  skipped.
- A receiver written through an alias (`Q :: P; impl(Q, …)`) was pending under the alias. The aliases of a module are
  read when its walk starts (`_alias_targets`), for a declared type as for a constructor. This one was found here.

Test: `tests/impl-after-use.test.yo`.
