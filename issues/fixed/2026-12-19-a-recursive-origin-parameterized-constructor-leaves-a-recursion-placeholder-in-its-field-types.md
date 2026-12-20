# A recursive origin-parameterized type constructor leaves a `recur_<fid>` placeholder in its finalized field types

**Severity:** S2 — a valid recursive origin-parameterized struct or enum (`Node :: (fn(comptime(p) : Origin) -> comptime(Type))(struct(v : i32, next : Option(&(Node(p), p))))`) is rejected with an evaluator internal (`check_if_function_parameter_matches_argument: arg has no ExprInfo`) or `Last expression in "begin" is not evaluated correctly` as soon as a field is read through the recursive reference. Reproduces on develop without the arena code; filed from the N2 study §5 bug 1 (RN).

**Found:** 2026-12-18, inspecting the A4 / arena probes `a4c.yo`, `a4d.yo`, `rn-iso3.yo`, `rn-enum1.yo`. **Status:** FIXED in `ea931aff0c` (2026-12-19).

## Reproducer

```yo
{ println } :: import("std/fmt");
_Node :: (fn(comptime(p) : Origin) -> comptime(Type))(struct(v : i32, next : Option(&(_Node(p), p))));
_sum :: (fn(generic(p : Origin), n : &_Node(p)) -> i32)(
  match(n.next, .Some(c) => (n.v + c.v), .None => n.v)
);
main :: (fn() -> unit)({
  mut(a) := _Node(static)(v : i32(1), next : .None);
  mut(b) := _Node(a)(v : i32(2), next : .Some(&a));
  println(_sum(&a));
});
export(main);
```

On a stage 1 built from `f40e838006`:

```text
error: check_if_function_parameter_matches_argument: arg has no ExprInfo
  --> tmp/rn-t1.yo:4:37
  |
4 |   match(n.next, .Some(c) => (n.v + c.v), .None => n.v)
  |                                     ^
```

The trace (`YO_DEBUG_CTFE=1 YO_DEBUG_TMINT=1`) shows the field type is `Option(&recur_yo_id_<fid>)`:

```text
[ctfe-in] fid=yo_id_... callee=L args=origin(p)
[tmint-mint] struct_tmp__..._L_r0c50_n0
[ctfe-in] fid=yo_id_... callee=L args=origin(p)
[ctfe-hit] fid=yo_id_... result=recur_yo_id_...
[ctfe-in] fid=yo_id_... callee=Option args=&recur_yo_id_...
[ctfe-out] fid=yo_id_... callee=Option result=Option(&recur_yo_id_...)
[tmint-stamp] STAMP sid=struct_tmp__..._L_r0c50_n0 nargs=1
[ctfe-out] fid=yo_id_... callee=L result=L(origin(p))
```

A plain read of the recursive field then reports `error[E0601]: Incompatible types: - Given : Option(&recur_yo_id_...)`. The enum twin (`enum(End, More(next : &(L(p), p)))`) fails with `error: Last expression in "begin" is not evaluated correctly: (c.v)`. The generic-origin spelling (`_Node(static)`) sometimes resolves a second instance (`n1`) but the first-minted instance keeps the leaked placeholder.

## Root cause

`evaluate_comptime_fn_call` (`src/evaluator/calls/comptime-fn.yo`) pushes a temporary in-progress cache entry whose value is `_recursive_placeholder` — a `SomeT` leaf named `recur_<fid>` registered in `g_recursive_type_refs`. A recursive call to the same type constructor inside its own body hits that temp entry and returns the leaf; an outer type built over the reference (`Option(&(Node(p), p))`) embeds the `SomeT(recur_<fid>)` in the finalized struct's `field_types` (and the enum twin's variant payloads). The finalization step in `src/evaluator/types/struct.yo` / `enum.yo` only patches the empty-`Self` shell (`_patch_self_shell`), and nothing replaces the registered recursion placeholder with the final type. `resolve_recursive_type_ref` resolves a placeholder only when it is a callee (`src/evaluator/calls/function.yo:14025`), never nested inside a field/variant type.

## Reproduces without the arena code

Yes — the reproducer is a plain recursive origin-parameterized struct on develop; no arena types or `UnsafeCell` are involved. It is a develop bug independent of L/T/RN's arena work.

## Fix

`evaluate_comptime_fn_call` records in `g_recursive_placeholder_hits` any constructor whose in-progress placeholder was handed out on a recursive cache hit, then walks its returned Struct/EnumT (`_prp_go`, a body-local helper) replacing every `SomeT` whose `RecursiveTypeRef.func_id` is this constructor with its self shell (empty-field Struct / empty-variant EnumT). `update_struct_final_fields` / `update_enum_final_variant_fields` (`src/types/creators.yo`) overwrite the registered struct/enum final so `resolve_struct_shell` / `resolve_enum_shell` at use sites expand the shell to the patched types. Test: `tests/recursive-enum.test.yo` ("recursive origin-parameterized struct: reading the link type-checks", "recursive origin-parameterized enum: reading the payload type-checks").
