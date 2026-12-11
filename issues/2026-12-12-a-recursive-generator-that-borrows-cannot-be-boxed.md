# A recursive generator that borrows cannot be boxed: `Box.new(walk(t, n.left))` with `t : &Tree` is E0909

**Severity:** S3 — GENERATORS §4's own example does not compile: a recursive
generator whose captures borrow (a `&Tree` parameter captured as `{ t }`)
cannot walk its recursive call through a box, because a box takes no value
that carries an origin. A recursive generator over a shared (`Rc`) or owned
source, or one that walks with an explicit stack, works.

- Filed: 2026-12-12 by lane `gen23` (v0.2.88, GENERATORS G-2).
- Status: open; waits for cells that carry origins
  ([`REFERENCES_AND_ORIGINS`](../plans/backlog/REFERENCES_AND_ORIGINS.md)
  O4's table, `Box(&(T, p))` legal where `p` is in scope; N2d, post-VBD).
- No duplicate: `plans/reference/VALUES_AND_OWNERSHIP.md` §4 states the
  wall ("A reference as a collection element or a cell payload
  (`ArrayList(&T)`, `Box(&T)`) is E0909 today; that is open parity work"),
  and no issue doc names a generator behind it.

## Reproducer

```yo
{ ArrayList } :: import("std/collections/array-list");
TNode :: struct(value : i32, left : i32, right : i32);
derive(TNode, Clone);
walk :: (fn(t : &ArrayList(TNode), at : i32) -> Impl(Iterator(Item := i32)))(
  gen({ t, at }() => {
    if(at < i32(0), {
      return();
    });
    n := t(usize(at)).clone();
    for(Box.new(walk(t, n.left)), v => yield(v));
    yield(n.value);
    for(Box.new(walk(t, n.right)), v => yield(v));
  })
);
```

```text
error[E0909]: A value of `Box(gen@tmp/rec1.yo:6:3)` carries an origin (it holds a reference) inside a container or a cell, and those positions take no reference: an element of a collection (`ArrayList(&T)`, `HashMap(K, &V)`) and the payload of a cell or a counted handle (`RefCell(&T)`, `Box(&T)`, `Rc(&T)`, `Arc(&T)`) must be an owned value.
   --> tmp/rec1.yo:14:13
```

## Root cause

Not a generator bug: the generator carries the origin of its borrowing
capture (G7, an elided origin argument), and `Box(T)` rejects every `T` that
carries one (E0909), the second-class wall REFERENCES_AND_ORIGINS O4 replaces
with "a cell carries its payload's origin". Until then E0944's `yo fix`
repair is offered only for a generator that carries no origin, and its help
names the explicit stack and an `Rc`-shared source for one that does.

## Fix

Lands with cells that carry origins (N2d). The test is the reproducer, and
GENERATORS §4's `walk`, which then compile; `tests/generators.test.yo`'s
`in_order` can go back to a `&ArrayList` parameter.
