# The loan-facts pass refuses a closure that stores what a captured cell holds

**Severity:** S3 (only the loan-facts pass, which decides nothing yet; the switch, B4, would refuse the program)

**Found:** 2026-12-27, by lane v96-b4, writing the accepted twin of `review/captured-cell-filled-after-the-literal`.

## Reproducer

`issues/repros/2026-12-27-the-loan-facts-pass-refuses-a-closure-that-stores-what-a-captured-cell-holds.yo`:

```yo ignore
y := L();                        // a heap string
mut(slot) := Option(&str).None;
cell := Cell(Option(&str)).new(.None);
(mut(c) : Impl(FnMut() -> unit)) = ({ s : &mut slot, k : &cell }() => {
  s.* = k.get();
});
cell.set(.Some(y.as_str()));
c();
match(slot, .Some(r) => println(r), .None => ());
```

The program is right, and the tree checker accepts it. Under `YO_BORROW_FACTS=1 YO_YIR=all` the pass refuses the `match`:
E0911, rule C1. The tree checker also accepts the wrong twin, where `y` ends before `slot` is read. The pass refuses that one
on the same line and for the same reason: its facts do not say that `slot` holds `y`.

## Root cause

What a cell holds can change after the literal, so LOAN_FACTS_PASS §5.6 makes the cell's content and the closure's one
position a single class. The closure holds a `&mut` loan of `slot`, so the cell's content has that loan too. The body stores
the content in `slot`, which is a flow at the literal. So `slot` holds an exclusive loan of itself, and each later read of it
is a conflict.

The refusal is what keeps the pass right here. The flow from the cell into `slot` holds at the literal alone, so a loan that
the cell takes later never reaches `slot`; the loan of itself is what stops every later read. A fix that removed that loan and
nothing else would accept a use after free.

## Fix direction

The two are one class only because a flow holds at one statement. A flow that lasts (from the cell's content into the closure,
and into each capture the body stores it in, at every statement after the literal) would say the same with no loan going from
the closure into the cell. It must follow the closure where it goes: moved to another local, through a function, into a field.
The wrong programs of that kind are refused today for the reason above, so the change needs its own wrong twins first.
`src/` and `std/` have no such closure.
