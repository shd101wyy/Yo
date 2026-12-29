# A local borrow of a `Box`'s payload is refused as a pointer dereference

**Severity:** S3 — `s := &b.*` with `b : Box(T)` does not compile, with a message about pointers; a borrow of a field below the box, or passing `&b.*` as an argument, works.

Found 2026-12-29 with a tree-built compiler at develop `7aab056336` (plus verifier-only commits).

## Reproducer

`issues/repros/2026-12-29-a-local-borrow-of-a-boxs-payload-is-refused.yo`:

```yo
{ assert } :: import("std/assert");
main :: (fn() -> unit)({
  mut(b) := Box(u32).new(u32(1));
  s := &b.*;
  assert(s.* == u32(1), "read through the borrow");
});
export(main);
```

```text
error: A local borrow cannot reach through a pointer dereference (`p.*`): the storage has no owner the borrow could keep alive. Iterate the collection with `for(&mut coll, x => ...)` to borrow an element, or copy the value out.
```

The box owns its storage, and the manual says `&w.*` is `w.deref()`, which `Box` implements (`docs/en-US/TRAITS.md`, "`Deref` on owners").

| borrow | result |
| --- | --- |
| `s := &b.*` (`b : Box(u32)`) | refused |
| `s := &mut b.*` | refused |
| `s := &b.*.*` (`b : &Box(u32)`) | refused |
| `s := &mut b.*.*` (`b : &mut Box(u32)`) | refused |
| `s := &b.*.*.k` (`b : &Box(S)`) | accepted |

## Root cause

`_evaluate_inout_local_binding` (`src/evaluator/exprs/initialization-assignment.yo`) treats a `.*` hop as ownerless unless it goes through the reference binding itself, a reference field, a read-only handle (`Rc`, `Arc`) or a forwarding step. A `Box` hop that ends the place is none of them. Why the same hop followed by a field passes was not traced.

## Test

To be added with the fix in `tests/local-borrows.test.yo`: the four refused forms, each reading and (for `&mut`) writing through the borrow.
