# A local is stored whole through a parameter typed by a type variable

**Severity:** S1

**Status:** Fixed in v0.2.96: the loan-facts pass decides (`plans/backlog/LOAN_FACTS_PASS.md` §8.5, item 2) and refuses it. Tests: `tests/origins/facts/review/f02-local-into-type-var.yo` (E0912), `tests/origins/facts/review/f02b-local-pushed.yo` (E0912), `tests/origins/facts/review/f02c-local-into-cell.yo` (E0912).

`yo check` accepts, at `T := &str`:

```yo
f :: (fn(generic(T : Type), t : &mut Option(T)) -> unit)({
  w := String.from("own string that is long enough for the heap");
  t.* = .Some(w.as_str());
});
```

`w` is dropped when `f` returns, so the caller reads freed memory (AddressSanitizer: `heap-use-after-free`). In v0.2.93. The same at `t : &mut T`, and with a parameter `v : String` in place of the local `w`. With `t : &mut Option(&(str, p))` it is E0912.

A call that makes the same store (`t.push(&w.*)`, `c.set(.Some(&w.*))`) is refused at the caller today (E0911).

Reproducer: `issues/repros/local-stored-whole-at-a-type-variable.yo` (its header names the code it should be refused with).

## Root cause

`bind_join` and `place_write_join` (`src/evaluator/utils.yo`) compare the places that a stored value holds only where the holder's type names an origin. `&mut Option(T)` names none, so nothing is compared.

## Why not here

The small fix is to judge the places of the function's own frame whatever the holder's type names. It was written and withdrawn: what a call returns at a type parameter still counts as holding its receiver, so it would also refuse these right programs, which v0.2.93 accepts at a reference `T`:

```yo ignore
t.* = it.next();                      // `it` a local iterator: the value counts as holding `it`
t.* = m.get(usize(0)).copied();       // `m` a local `ArrayList(T)`: as holding `m`
```

A result that holds only what its type parameter stands for (`REFERENCES_AND_ORIGINS.O3-tv`) is on the parked branch `v0292/deref-store-root`.
