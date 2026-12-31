# An early exit drops temporaries in the order of their creation, and a local that moves later before the others

**Severity:** S2 (a wrong order of destructors, no diagnostic)

**Found:** 2026-12-31, by a generator of random run-time programs whose answers
a Python model gives. v0.2.97 has it too.

```yo
{ println } :: import("std/fmt");
D :: struct(n : i32);
impl(
  D,
  Drop(
    drop : (fn(self : &mut Self) -> unit)({
      n := self.n;
      println(`drop ${n}`);
    })
  )
);
take :: (fn(d : D) -> unit)(());
take2 :: (fn(a : D, b : D, k : i32) -> i32)(k);
temporaries :: (fn(v : i32) -> i32)(
  take2(D(n : i32(1)), D(n : i32(2)), if(v == i32(0), return(v), v))
);
locals :: (fn(v : i32) -> unit)({
  a := D(n : i32(1));
  _b := D(n : i32(2));
  if(v == i32(0), {
    return;
  });
  take(a);
});
main :: (fn() -> unit)({
  _ := temporaries(i32(0));
  locals(i32(0));
});
export(main);
```

Both print `drop 1`, then `drop 2`. The manual says that the temporaries of a
statement are dropped in the reverse order of their creation
(`docs/en-US/OWNERSHIP_AND_BORROWING.md`, "Temporaries"), and without the
`take(a)` after the exit `locals` does drop 2 before 1.

## Cause

The drops of an exit come from two lists: the values that a later statement
moves (`early_return_only_deferred_drop_expressions`), in the order of their
declaration, and the live ones of each scope, innermost first. `exit_drops`
(`src/evaluator/yir-build/drops.yo`) placed the first list and then the second.
The old printer does the same.

## Repair

`_drop_at_exit` collects the locals that both lists name, and the temporaries
their values were moved into, and drops the one made last first. A captured
variable, which is no local, comes after them.

**Tests:** `tests/exit-drop-order.test.yo`; `scripts/program-fuzz.py`, seeds 7 and 1023.
