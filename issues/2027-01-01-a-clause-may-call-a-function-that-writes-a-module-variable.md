# A clause may call a function that writes a module's variable

**Severity:** S3: a clause can change what the program does, which E0959 is there to prevent. The write is in a function that the clause names, not in the clause.

Found on 2027-01-01 in the sweep of the manual for v0.3.0, with a compiler of that base.

```yo
{ println } :: import("std/fmt");
mut(calls) := i32(0);
positive :: (fn(x : i32) -> bool)({
  calls = (calls + i32(1));
  x > i32(0)
});
id :: (fn(x : i32, requires(positive(x))) -> i32)(x);
main :: (fn() -> unit)({
  a := id(i32(4));
  b := calls;
  println(`${a} ${b}`);
});
export(main);
```

It prints `4 1`: the count comes from the clause. Written in the clause itself, `requires({ calls = (calls + i32(1)); x > i32(0) })`, the write is E0959.

## Cause

`reject_write_in_clause` (`src/evaluator/utils.yo`) tests a write while the clause is evaluated. The body of a function that the clause calls was evaluated
before, in its own context. `plans/reference/SPEC_AND_PROOF.md` §4.2 speaks of the clause and of the locals of a function it calls, and not of a module's
variable, a cell, or output.

## Direction

Give a function a mark when its body writes a module's variable or calls a function with the mark, and refuse a marked function in a clause. Until then the
manual says that it is accepted.
