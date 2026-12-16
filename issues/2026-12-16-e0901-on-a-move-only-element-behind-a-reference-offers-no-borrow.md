# E0901 on binding a move-only element behind a reference offers only `derive` or moving the owner

**Severity:** S3 — a misleading help: for `n := t.nodes(usize(i))` with `t : &Tree` the help offers
`derive(TreeNode, Copy, Clone)` (a type the author may not own) or "move its whole owner" (impossible through a `&`),
and not the repairs that work there: read the fields in place (`t.nodes(i).left`) or bind the projection
(`n := t.nodes.index(i)`).

- Filed: 2026-12-16 by lane v90-scope-run, found by GENERATORS §9.3's scope run (arm K, task `in_order`, round 0; the
  head the task fixes declares `TreeNode` without `derive`). The author repaired it by reading each field.
- Status: open.

## Reproducer

```yo
{ ArrayList } :: import("std/collections/array-list");
TreeNode :: struct(value : i32, left : i32, right : i32);
Tree :: struct(nodes : ArrayList(TreeNode));
left_of :: (fn(t : &Tree, i : i32) -> i32)({
  n := t.nodes(usize(i));
  n.left
});
main :: (fn() -> unit)({
  mut(t) := Tree(nodes : ArrayList(TreeNode).new());
  t.nodes.push(TreeNode(value : i32(1), left : i32(-1), right : i32(-1)));
  _l := left_of(&t, i32(0));
});
export(main);
```

```text
error[E0901]: use of moved value: cannot copy `(t.nodes)(usize(i))`, whose type `TreeNode` is move-only (it is neither `Copy` nor `Clone`), and it cannot be moved either: it is borrowed from the value that holds it (an element, or a binding into another value).
help: `TreeNode` is neither `Copy` nor `Clone`, so it is move-only: give it `derive(TreeNode, Copy, Clone)` to copy it implicitly, or move its whole owner.
```

## Root cause

`transfer_explicit_copy_value` (`src/evaluator/utils.yo`) reports an element read with the type's generic help
(`move_only_type_help`), which knows the type and not the place: it cannot tell that the owner is behind a reference,
so it offers the owner's move.

## Fix sketch

For an element (an index call) whose owner is reached through a reference, add the place's own repairs to the help:
"read the fields you need in place (`t.nodes(i).left`), or borrow the element with its projection
(`n := t.nodes.index(i)`)". Test: a cli case on the reproducer pinning the help.
