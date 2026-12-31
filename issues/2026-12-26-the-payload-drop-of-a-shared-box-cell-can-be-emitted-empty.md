# The payload drop of a `Box` of a closure can be emitted empty, depending on the order of generated names

**Severity:** S3 — seen only in dead code (functions the C defines and never calls), so no program is known to leak from it. The C of one compiler source differs in what a destructor does when an unrelated edit shifts expression ids, and one of the two bodies releases nothing although the payload owns an `Rc`.

- Filed: 2026-12-26 (lane `rest-patterns`), from the C identity check of the `.V(..)` sweep. Pre-existing: the empty body is in the C the compiler emits for the unswept source.

## Where it was seen

The C of `src/main.yo`, emitted twice by the same compiler binary: once for the source as it is, once after rewriting `.V(_, _)` to `.V(..)`. The rewrite changes no meaning. It changes the number of nodes, hence expression ids, hence generated names and the order in which types are met.

The closure is the suspension detector of `analyze_await_points` (`src/evaluator/async/await-analysis.yo`):

```yo ignore
detect : dyn(
  Box.new({ await_extras : Rc.clone(await_extras), get_info : get_info.* }(expr, parent_expr) => {
    // ...
  })
)
```

Its capture struct has two spellings of one box type, `Box(<the capture struct>)` and `Box(Impl(Fn(...)))`, which share one C type. The C holds one `Drop` of the box, and its payload drop differs.

Unswept source (`T` is the capture struct, fields `await_extras` and `get_info`):

```c
static inline void __yo_fs_11283510632279045868(__yo_t_16090137901094505217* __yo_v_p) {
}
```

Swept source:

```c
static inline void __yo_fs_14331150158013107659(__yo_t_3100082855374912850* __yo_v_p) {
yo_id_4683339436075136311000286(&(((*(__yo_v_p))).__yo_v_await_extras));
}
```

In both outputs the function is reached only through `yo_id_…` box drops that are declared and defined and never referenced again. The box is consumed by `dyn`, and the `Dyn` disposal and drop-in-place functions drop `await_extras` explicitly, in both outputs.

A second, harmless difference of the same kind is beside it: the function that frees the cell of a box of a zero-sized capture reads `sizeof(T)` / `_Alignof(T)` in one output and `1ULL` / `1ULL` in the other. Both are 1.

## Reproducer

Not reduced. Three small programs under AddressSanitizer with leak detection (a closure boxed through a generic function with `Box(F).new(f)`, a closure that captures a closure, and a `Box(Dyn(Fn()))` field) emitted the field drop and ran clean.

## Suspected cause

Not established. The candidate is `generate_yo_drop_in_place` (`src/codegen/exprs/rc-fns.yo`): it asks `resolve_some_type_param_type` for the concrete type behind an `Impl(...)` pointee before generating the drop. A specialization reached with the unresolved `Impl(Fn)` spelling would emit nothing, and which of the two spellings supplies the body of the shared C type would follow the order of generated names.

## What to do

Make the drop of `Box(Impl(F))` and `Box(<concrete capture>)` one specialization over the concrete type, or refuse to emit a drop body for an unresolved `Impl` pointee, so that a live one can never be empty.
