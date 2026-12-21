# A `Box.new` of a borrowing closure inside `comptime_expect_error` reports `No method "new" on recur_yo_id_...`

**Severity:** S3 — no program is accepted or rejected wrongly: a negative row gets the wrong error text, so a
test of the real rule fails or has to be written around the defect. Outside `comptime_expect_error` the first
rejection stops compilation, so the stale placeholder never serves a second call.

**Status:** OPEN. Found 2026-12-20 by the `v91-closures` lane (P4-1) while running the Tier 1 gates on stage-1
`yo-p41c` (`tests/closure-capture-list.test.yo`, the R-CAP-2 `Dyn` row).

## Reproducer

`issues/repros/2026-12-20-box-new-of-a-borrowing-closure-in-comptime-expect-error.yo`:

```yo
{ String } :: import("std/string");
_ClNamed :: struct(s : String);
main :: (fn() -> unit)({
  comptime_expect_error(
    (fn(p : &_ClNamed) -> Box(Dyn(Fn() -> usize)))(dyn(Box.new({ p }() => p.s.len()))),
    "second-class"
  );
});
export(main);
```

`yo check` on the accepted base binary (`yo-p40f`, before P4-1) passes the row: the closure is rejected at the
argument of `Box.new` with E0909. Under P4-1 (`yo-p41c`) the row fails with:

```text
error: comptime_expect_error: the expression raised an error, but not the expected one.
- Expected text: second-class
- Raised: No method "new" on recur_yo_id_8723829914560549844000000: the type has no field or method with that name.
raised here, inside the standard library
  --> tmp/p41-probes.yo:4:3
```

A test body with the same shape at a local root is the same failure, and so is a `Box.new(f)` of a named
borrowing closure (`{ &w }() => w.*`): each is a single `Box.new` inside the `comptime_expect_error` operand.

## Root cause

- Under P4-1, `consume_argument_for_parameter` (`src/evaluator/calls/helper.yo`) admits a capture-borrow
  closure at a generic type-variable slot with no `Escapable`/`Send` bound — `Box.new(value : T)`'s `T` is
  one — so the argument check no longer rejects the closure before `Box.new`'s body runs (on the base binary
  that early E0909 is what the row met).
- The rejection now happens deeper, at the `Box(V)` type-constructor's field check
  (`src/evaluator/types/struct.yo:286`, `reject_second_class_escape` on the heap-stored `_cell`) inside the
  generic instantiation.
- `evaluate_comptime_fn_call` (`src/evaluator/calls/comptime-fn.yo`) pushes a temporary cache entry holding
  `_recursive_placeholder(...)` (`recur_<func_id>`, a `SomeT` leaf, line ~1510) before evaluating the body,
  and evaluates the body with `try(evaluate_begin_expression(...))` (~line 1572). A `try` that returns `.Err`
  unwinds past the `_cfc_drop_at(the_entry_idx, temp_cache_index)` cleanups, which run only in the two
  `.None` return arms and on the success path. The placeholder entry is therefore left in
  `g_comptime_fn_caches`.
- `comptime_expect_error` (`src/evaluator/builtins/comptime-expect-error.yo`) catches the error and restores
  the env, the forcing stack and module globals, but not `g_comptime_fn_caches`. When the specialized callee
  body is evaluated again for the same argument types, `Box.new`'s lookup finds the stale placeholder
  (whose value is `recur_yo_id_...`) instead of a `Box` instance and fails with "No method `new`".

This is the same residual-instantiation-cache family as
`issues/2026-11-16-a-second-rejected-box-new-of-one-closure-type-in-comptime-expect-error-finds-no-new.md`,
which records the two-identical-closure shape and notes that either row alone passes. Here the first
`Box.new` fails because the abandoned instantiation runs inside a specialized `fn` body evaluated twice.

## Test

`tests/closure-capture-list.test.yo`'s R-CAP-2 `Dyn` row and "a borrowing closure cannot escape" row put the
`dyn(Box.new(f))` in a named helper (`_cl_box_dyn_usize`, `_cl_box_dyn_i32`) and name this doc in a comment;
the helper shape reaches the intended E0909 ("cannot be the type of the heap-stored field `_cell`").
