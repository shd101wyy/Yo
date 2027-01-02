# A `while` whose bare body assigns what it moves is E1301

**Severity:** S2: a right program is refused as a compiler error.

**Fixed:** v0.2.100, with `tests/bare-assignment-body.test.yo`. v0.2.99 accepts the program.

```yo
{ ArrayList } :: import("std/collections/array-list");
grown :: (fn(xs : ArrayList(i32), n : i32) -> ArrayList(i32))({
  mut(all) := xs;
  all.push(n);
  all
});
f :: (fn() -> usize)({
  mut(xs) := ArrayList(i32).new();
  mut(i) := usize(0);
  while(i < usize(3), i = (i + usize(1)), xs = grown(xs, i32(1)));
  xs.len()
});
main :: (fn() -> unit)({
  _a := f();
});
export(main);
```

```text
error[E1301]: internal compiler error: the borrow checker has no verdict on `f` (refused: V7, s5 uses _1 on a path where _1 was moved out or dropped and not assigned again)
```

It needs the body without braces: `{ xs = grown(xs, i32(1)); }` as the body is accepted, and so is an `if` with the same bare assignment. A step makes no difference to the body, and a step that moves and assigns (`while(c, xs = grown(xs, i32(1)), { … })`) has the same error.

## Root cause

An assignment whose right side moved its target has no old value, and its record says so: it has the type `()` and no temporary. The lowering asked for the temporary alone. A loop's body and its step are evaluated as blocks, and a block of one expression shares its record with that expression. The block then attaches the temporary of its own result, the `()`, to the shared record. The lowering took it for the old value's and read the variable a second time, where it was moved out.

v0.2.99 had the same lowering. It accepts the program because a body on which the loan-facts pass had no verdict kept the tree checker's, and that one accepts it.

## Fix

The lowering takes the record's temporary for an old value only where the assignment has a value, which is where its type is not `()`.
