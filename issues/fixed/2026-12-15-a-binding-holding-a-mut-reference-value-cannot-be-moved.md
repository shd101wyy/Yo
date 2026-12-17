# A binding that holds a `&mut` reference VALUE cannot be moved (`t2 := t` is E0901 "it is borrowed")

**Severity:** S2 — a valid program is rejected: `t := ident(&mut y); t2 := t;` (and every other by-value use that
moves `t`: a re-point `r = t`, a by-value argument) is E0901 with a help that blames a parameter the program does not
have.

Found 2026-12-15 by lane `v0290/p1b1b` (BORROW_CHECKER_COMPLETENESS P1b-1b) while writing the two-statement twin of
the `&mut` re-point row. Reproduces on the v0.2.89 integration chain `707fca59c` (stage 1 of the v0.2.88 seed).

## Reproducer

```yo
World :: struct(tick : u64, load : i64);
ident :: (fn(generic(T : Type), x : T) -> T)(x);
main :: (fn() -> unit)({
  mut(y) := World(tick : u64(0), load : i64(2));
  t := ident(&mut y);
  t2 := t;
  t2.*.load = i64(3);
});
export(main);
```

```text
error[E0901]: use of moved value: cannot copy `t`, whose type `&mut World` is move-only, and it cannot be moved either: it is borrowed (a `&T` parameter or a `match`/`for` binding), and a borrow cannot give the value away. Take the parameter by value (`x : T`, without `&`) to own it.
   --> tmp/fixme.yo:6:9
   |
 6 |   t2 := t;
   |         ^
```

## Root cause

`t := ident(&mut y)` binds a VALUE of type `&mut World` (a generic result at `T := &mut World` is a reference value,
VERDICTS-23 R3), not a reference binding: the binding owns the pointer. `transfer_explicit_copy_value`
(`src/evaluator/utils.yo`) moves a `&mut` only through `moves_reference_itself`, which asked for a reference binding
(`variable_is_reference_binding`). Such a value binding is not marked owning either, so the store fell to the last arm,
"it is borrowed".

## Fix

`moves_reference_itself` takes a binding that holds a reference value as well (`variable_holds_reference_value`): the
reference moves and the binding is consumed, as `a := m` moves a `&mut` reference binding (VERDICTS-76 Q1). A later
use of `t` is E0901 "use of moved value: `t`".

## Tests

`tests/origins/unsound/p1b-repoint-value-mut-pos-two-stmt.yo` (accept, runs under ASan) and
`p1b-repoint-value-mut-moved-two-stmt.yo` (E0901 at the later use), and the `&mut` rows of
`tests/borrow-spelling.test.yo` ("`r = t` with `t` holding a `&mut` moves it into `r`"). Both twins were E0901 at
`t2 := t` before the fix.
