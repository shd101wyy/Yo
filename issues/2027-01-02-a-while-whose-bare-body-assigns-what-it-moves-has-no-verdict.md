# A `while` whose bare body assigns what it moves is E1301

**Severity:** S2: a right program is refused as a compiler error.

Found 2027-01-02. v0.2.99 accepts it.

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

It needs the step and the body without braces: `{ xs = grown(xs, i32(1)); }` as the body is accepted, and so is an `if` with the same bare assignment.
