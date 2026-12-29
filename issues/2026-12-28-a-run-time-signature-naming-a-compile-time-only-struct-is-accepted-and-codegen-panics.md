# A run-time function whose parameter or result is a compile-time-only struct is accepted, and codegen panics

**Severity:** S2 — `yo check` accepts the program and `yo compile` panics.

**Found:** 2026-12-28, while fixing `issues/fixed/2026-12-28-a-run-time-value-of-a-struct-with-a-generic-function-field-names-an-undeclared-c-function.md`. It does not depend on that fix. **Status:** OPEN.

## Reproducer

```yo
P :: struct(x : comptime_int);
use :: (fn(p : P) -> i32)(i32(4));
main :: (fn() -> unit)({
  _f := use;
});
export(main);
```

`yo check` passes. `yo compile`:

```text
get_type_string: no C type name found for P (type not collected before lowering; current_function=<proto:yo_id_18060148096238057536000000>, key=struct_decl_tmp__pt_P_r0c5_comptime_int)
get_type_string: type not registered in context.types (see stderr) (at src/codegen/utils/index.yo:1758:11)
```

`mk :: (fn() -> P)(P(x : 1));` panics the same way. `H :: struct(f : Type);` in place of `P` does too.

## Root cause

A binding of a compile-time-only type is refused (`Expected "::" instead of ":="`, `type_is_comptime_only_full`). A parameter or a result is judged by `type_requires_comptime_modifier` (`src/types/utils.yo`), which reads the type's head and the members of a tuple or an array only, so a struct or an enum passes it. Codegen then has no C type for the signature.

A struct that holds a generic function is such a type and its C type is emitted, so `use(H(f : id))` with a run-time `h : H` reaches the C compiler and fails there with `use of undeclared identifier 'yo_id_…'`.

## Recommendation

Refuse, at the function type, a parameter without `comptime` and a result without `comptime(…)` whose type `type_is_comptime_only_full` answers for, in a function that is not compile-time itself. `tests/type-soundness.test.yo` writes `g : _HoldsGeneric` as a run-time parameter to compare signatures; it becomes `comptime(g)` or `g : &_HoldsGeneric`, whichever the rule keeps.
