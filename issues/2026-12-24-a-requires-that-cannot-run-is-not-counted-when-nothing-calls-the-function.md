# A `requires` that cannot run is not counted `unchecked` when nothing calls its function

**Severity:** S3: `yo check` prints nothing for a file whose only contract is checked by nothing, and the manual says the clause is counted.

**Found:** 2026-12-24, while `plans/reference/VERIFICATION_COVERAGE.md` was written. Seen with the released v0.2.93.

**2027-01-01:** the manual (v0.3.0) says that such a `requires` is counted at each call and not at its function. Counting it at the function stays the better fix.

## Reproducer

```yo
{ ArrayList } :: import("std/collections/array-list");
pos :: logic((fn(x : i32) -> bool)(x > i32(0)));
two :: (fn(a : &ArrayList(i32), b : &mut ArrayList(i32), requires(distinct(a.*, b.*))) -> unit)({
  b.push(i32(a.len()));
});
q :: (fn(a : i32, requires(forall(k : i32, (k > a) ==> (k > i32(0))))) -> i32)(a);
l :: (fn(a : i32, requires(pos(a))) -> i32)(a);
```

`yo check` of this file exits 0 and prints no `contracts:` line. With a caller of `two` in the file, it prints
`contracts: 1 clause(s) unchecked` and names the call:

```text
  fn@d2.yo:3 requires#0@3:89
```

An `ensures` that cannot run is counted at its own function, called or not.

## What the manual says

`docs/en-US/FORMAL_VERIFICATION.md`, "What runs and what is counted": a clause that quantifies, uses `==>` or
`distinct`, or calls a `logic` function "never becomes an assert", and "Each of these is type-checked, and the run
counts it". "Two lists: `distinct`" says of a `requires`: "the clause is counted `unchecked`".

## Root cause

`unchecked_clause_ids` (`src/verifier/driver.yo`) counts a function's `ensures` clauses at the function, and a
`requires` only at each call ("each call whose callee's `requires` nothing checks"). A library that exports such a
function has no call, so nothing tells its author.

## Fix

Count the clause once at its declaration too, or say in the manual (both languages) that a `requires` is counted at
its calls. The first is better: the author who writes the clause is the one who should hear that nothing checks it.
A CLI case holds whichever is chosen.
