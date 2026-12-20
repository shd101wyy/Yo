# A reference local stored in a holder whose type spells its referent's origin is E0923

**Severity:** S2 — a valid program is rejected: `h = .Some(r)` with `r := &x` and `h` declared
`Option(&(i32, x))` reports that `h`'s origin does not name `r`. The workaround is to leave the holder's origin
unspelled (`Option(&i32).None`), which the flow inference accepts and tracks correctly.

- Filed: 2026-12-21, by lane `v91-arena-std`: a chain of `std/heap/bump.yo` arena nodes built in a loop
  cannot use the origin-parameterized node type of ZIG_STYLE_ALLOCATORS §4.1
  (`Node(p)` with `next : Option(&(Node(p), p))`): `last = .Some(&n.*)` and `last = .Some(n)` into
  `mut(last) := Option(&(Node(arena), arena)).None` are both E0923. `std/heap/bump.test.yo` builds its chain over a
  `Self`-linked node with an unspelled origin instead.
- Status: open. Present on develop `425e1e8ea3`.

## Reproducer

```yo
f1 :: (fn() -> i32)({
  x := i32(1);
  mut(h) := Option(&(i32, x)).None;
  r := &x;
  h = .Some(r);
  match(h, .Some(v) => v.*, .None => i32(0))
});
export(f1);
```

```text
error[E0923]: Cannot assign a value holding origin `r` to `h`: its type is declared over `Option(&i32)`, whose origin does not name `r`, and a holder points only into the places its origin lists.
  --> e0923b.yo:5:7
  |
5 |   h = .Some(r);
  |       ^
help: declare the holder over `r` too (a union), or assign a value that does not hold it
help: run `yo explain E0923` for more information
```

With `mut(h) := Option(&i32).None;` the program is accepted, and a write to `x` while `h` is live is E0911,
so the flow-inferred holder resolves `r` to `x`.

## Root cause (not yet traced to a line)

The declared-origin containment check of a holder store compares the value's origin names with the holder's
spelled names without resolving a reference local to the places it holds (`r` → `x`). The flow-inferred
path does resolve it. Related: `issues/2026-11-10-a-generic-function-wrapping-its-by-value-reference-parameter-in-an-option-is-e0923.md`
(a by-value reference parameter rooted at the parameter, not at its type's origin).

## Fix and test

Resolve a reference local to its held places before the containment check. Test: the reproducer passes `yo
check` (a row in `tests/origins/` or `tests/borrow-spelling.test.yo`), and a write to `x` while `h` is live
stays E0911.
