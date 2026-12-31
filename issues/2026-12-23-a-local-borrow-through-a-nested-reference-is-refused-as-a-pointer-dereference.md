# A local borrow through a nested reference is refused as a pointer dereference

**Severity:** S2: a valid program is refused, with a message about raw pointers and no code.

**Still there** (2026-12-31, yo-b1d, C backend and `--backend llvm`). The program is `repros/2026-12-23-a-local-borrow-through-a-nested-reference-is-refused-as-a-pointer-dereference.yo`.

- Filed: 2026-12-23, by lane `v0293/mut-reborrow`, on a build of develop `2f247cc007`.
- Status: open.

## Reproducer

```yo ignore
f :: (fn(x : &mut &mut(ArrayList(i32))) -> usize)({
  m := &mut x.*.*;
  m.push(i32(1));
  m.len()
});
```

```text
error: A local borrow cannot reach through a pointer dereference (`p.*`): the storage has no owner the borrow could keep alive. Iterate the collection with `for(&mut coll, x => ...)` to borrow an element, or copy the value out.
```

`m := &x.*.*`, and the same place as a capture (`{ z : &mut x.*.* }() => …`: "A borrow capture cannot reach through an `Rc`/`Arc` (or any `ref` object or pointer dereference)"), are refused too. The place passed as an argument, `f(&mut x.*.*)`, or stored in a holder, `W(x)(m : &mut x.*.*)`, is accepted.

## Root cause

`_evaluate_inout_local_binding` (`src/evaluator/exprs/initialization-assignment.yo`) admits a `*` hop on the root binding, on a reference field, on a handle and on a forwarding step. A second `*` on a reference is none of these and falls to the raw-pointer arm.

## Fix direction

Admit a hop whose receiver's type is a reference and register the binding over `origin_of` of the lend, which names the outer borrow (decision `REFERENCES_AND_ORIGINS.reborrow-outer`). VERDICTS-130 holds back what widens the checker until its step B3.

## Workaround

Pass the place to a function, or use it in full each time.
