# A contract result named like a variant's field renames the field in a pattern of the clause

**Severity:** S3: a right `ensures` is refused, with a message that names a compiler's own identifier. Another name
for the result avoids it.

Found on 2026-12-27 by lane loans-solve, in `src/evaluator/loans/relate.yo`.

## Reproducer

```yo
{ assert } :: import("std/assert");
V :: enum(Named(id : i32, n : i32), Bare);
first :: (
  fn(
    v : &V,
    ensures(match(v, .Named({ id : own }) => (id == own.*), .Bare => (id == i32(0))))
  ) -> (id : i32)
)(
  match(v, .Named({ id : own }) => own.*, .Bare => i32(0))
);
main :: (fn() -> unit)({
  v := V.Named(id : i32(1), n : i32(2));
  assert(first(&v) == i32(1), "one");
  assert(first(&V.Bare) == i32(0), "none");
});
export(main);
```

`yo check` (v0.2.94, and the tree at d21a0611e5):

```text
error[E0406]: Label "__yo_contract_ret_5" not found in variant "Named". Available labels: id, n
```

With the result named `r` (`-> (r : i32)`, `r == own.*`, `r == i32(0)`) the program is accepted.

## Root cause

At each exit the clause is rebuilt with the result's name replaced by the exit's own (`_checked_exit`,
`_rename_result_label` in `src/evaluator/builtins/contracts.yo`). The walk leaves a member name alone
(`x.id`) and replaces every other identifier with that text, and so the label of a field in a pattern, which names a
field and no variable.

## Fix

Not written. `_rename_result_label` must leave a field's label alone (the left side of `label : pattern` in a
pattern's braces, and of `label : value` in a call); a bare field name in braces (`{ id }`) both names the field and
binds a variable that hides the result in its arm.
