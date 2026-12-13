# A destructuring import bound with `:=` passes `check` and emits an undeclared C identifier

**Severity:** S2 — a valid-looking destructuring binding passes `yo check` and fails in the C compiler on an undeclared identifier; the `:=` destructuring of a compile-time-known value should be rejected at `check`, as the plain form already is.

- Filed: 2026-12-13. Found by the AFA-9 design lane while probing (VERDICTS-119, "Found while probing", item 5); reproduced and root-caused for this doc on develop `cf636d473` (the tree compiler is a stage-1 binary of that commit built by the v0.2.87 seed). Nothing in the tree uses the form (`git grep '} := import('` over `std src tests scripts build.yo docs` is empty).

## Reproducer

```yo
{ println } :: import("std/fmt");
{ AF_UNIX } := import("std/sys/socket");
main :: (fn() -> unit)({
  println(`${AF_UNIX}`);
});
export(main);
```

`yo check` accepts it, `yo compile` fails in the C compiler (the program above, saved as `tmp/afa9-min.yo`; clang inside `nix develop .`):

```text
$ yo check tmp/afa9-min.yo --std-path ./std
check: parsing tmp/afa9-min.yo
check: parsed 6 top-level exprs
check: invoking evaluate_anonymous_module_begin_exprs
check: tmp/afa9-min.yo — evaluator OK
$ yo compile tmp/afa9-min.yo --std-path ./std --optimize 2 --cc clang -o tmp/afa9-min-bin
Using system allocator
tmp/afa9-min-bin.c:2447:107: error: use of undeclared identifier '__yo_v_AF_UNIX'
 2447 |   __yo_t_3351581050485205641 _file____home_temp_19156561417565397280 = fn_yo_id_3967199582377166715000000(__yo_v_AF_UNIX);
      |                                                                                                           ^~~~~~~~~~~~~~
1 error generated.
yo: error: compile: C compiler failed (exit 1) on tmp/afa9-min-bin.c
```

`__yo_v_AF_UNIX` appears exactly once in the emitted C — the read in `__yo_user_main`; no definition is emitted anywhere. The released v0.2.87 seed on its bundled std fails the same way (`use of undeclared identifier '__yo_v_AF_UNIX'` at its own `:2449`, on the same program plus an inert `pragma(Pragma.AllowUnsafe);` first line).

## Root cause

The evaluator, the module-init collector and codegen each handle the atom form `x := rhs` and look straight past the destructuring form `_(x) := rhs`:

1. The plain atom path rejects a `:=` whose value is compile-time-only (`Expected "::" instead of ":=" for compile-time known value assignment`, `src/evaluator/exprs/initialization-assignment.yo:2795-2814`) and registers a module-level binding in the data-keyed registry (`register_module_level_global`, `src/evaluator/exprs/initialization-assignment.yo:3162`). The destructuring path has neither: `handle_member_destructuring` binds each field name with `add_variable_to_env(..., is_compile_time_only, ...)` and no comptime-vs-`:=` gate and no module-level registration (`src/evaluator/exprs/destructuring-assignment.yo:717-730`).
2. The module-init collector records a module-level `:=` only when the LHS is an atom — `if(ast_expr_is_atom(&init_lhs), ...)` (`src/evaluator/values/anonymous-module.yo:862`); the comment above it (`:840-847`) lists exactly three shapes, all atom-LHS. The destructuring LHS is an `FnCall` (`_(AF_UNIX)`), so the statement is never recorded as a module-level init.
3. Codegen's `emit_module_level_variable_declarations` resolves the variable of a module init only for those atom shapes (`_module_init_var_atom`, `src/codegen/functions/generation.yo:1213-1235`, "Returns None for other shapes"), so no `static ... __yo_v_AF_UNIX;` is declared and no initializer runs. The read of `AF_UNIX` in `main` still resolves to the module-frame binding and emits the mangled variable name (`__yo_v_` prefix, `sanitize_for_c_identifier`, `src/codegen/utils/index.yo:1221-1232`) — an identifier nothing declares.

`AF_UNIX` is an ordinary `::` constant of the module (`AF_UNIX :: i32(1);`, `std/sys/socket.yo:41`) with a compile-time-known value and no C symbol behind it, so the binding needs Yo-side runtime storage that no pass emits.

## Controls

- The same file with `::` — `{ AF_UNIX } :: import("std/sys/socket");` — compiles and runs (rc=0): the comptime binding needs no runtime storage.
- `{ O_RDWR } := import("std/sys/constants")` compiles and runs (prints 2): `O_RDWR` reaches `std/sys/constants` from `std/libc/fcntl`'s `c_include("<fcntl.h>", ...)`, an extern-C global, so the read is emitted as the header's own `O_RDWR` symbol (`_codegen_name_of_variables`, `src/codegen/utils/index.yo:2365-2370`). The rule for when the `:=` destructuring form works is therefore, on these two data points, "exactly when every destructured name lowers to a symbol C itself declares"; a name that would need a Yo-side `static` emits an undeclared identifier. A complete rule was not derived.
- The plain form is rejected at `check` with the error the destructuring form bypasses:

```text
error: Expected "::" instead of ":=" for compile-time known value assignment:
sock := import("std/sys/socket")

Type:
module (AF_UNSPEC : i32, AF_UNIX : i32, ...)
  --> tmp/afa9-plain-module.yo:2:6
```

## Fix direction

Reject at `check`, mirroring the atom gate: a destructuring `:=` whose right-hand side is a compile-time-known value (a module value among them) takes the same `Expected "::" instead of ":=" for compile-time known value assignment` error, pointed at the pattern's binding (`handle_member_destructuring` learns the gate; the per-RHS form — the whole module value is comptime-only — is the natural spelling, and under it the `{ O_RDWR } := import(...)` control above is rejected too, which is consistent: its acceptance today leans on the header's symbol, not on the binding). The alternative is to make the form work (register each name via `register_module_level_global`, record the statement in the module-init list, teach `_module_init_var_atom` the destructuring LHS) — but nothing in the tree uses it and the plain form's precedent is rejection, so the fixing lane should default to the error.

## Fix

Adopted the ruling (coordinator, 2026-12-13): rejection at `check`, the plain form's diagnostic. `handle_member_destructuring` (`src/evaluator/exprs/destructuring-assignment.yo`) gains the gate after its shape checks, before any binding is made — so every binding of the pattern and every spelling (plain name, `label : new_name` rename, `...` spread) is rejected at once. The predicate is the atom gate's own (`src/evaluator/exprs/initialization-assignment.yo:2783-2794`), applied to the RHS type (the pattern binds the RHS's fields, so the LHS has no one type to judge), with the same definition-time-trial SomeTs guard: `type_requires_comptime_modifier(rhs) || (type_implements_comptime(rhs) && !type_implements_runtime_full(rhs))`. A lending destructuring (`lends`, a runtime place) and the `::`/CTFE paths (`is_compile_time_only`) are exempt, so `{ a, b } :: import("m")`, `{ a, b } :: SomeModule` and `{ x, y } := s` for a RUNTIME record `s` keep working; the message is byte-for-byte the atom form's (`Expected "::" instead of ":=" for compile-time known value assignment:` + the pattern + the RHS type), uncoded as the atom form's is.

Under it the `{ O_RDWR } := import("std/sys/constants")` control is rejected too, as the ruling directs: the right-hand side is still a compile-time-known import (settled by probing — the bound name there was a runtime ALIAS of `std/libc/fcntl`'s extern-C global via `_record_extern_c_alias`, its read emitting the header's own `O_RDWR` symbol, so its acceptance leaned on C's own symbol, not on the binding; the manual documents no `:=` import spelling). Test: `tests/module.test.yo` `Test := destructuring of a compile-time module value errors` (fails before, passes after).
