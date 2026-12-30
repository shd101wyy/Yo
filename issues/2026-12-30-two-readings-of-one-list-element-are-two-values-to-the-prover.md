# `--report`: `xs(i) == xs(i)` of an `ArrayList` is not proved, though nothing writes between the two readings

**Severity:** S3 (the check stays and runs; a test of an element does not count for the next line that reads it).

**Found:** 2026-12-30 by the proved-arm pilot (`scripts/eval/proved`, task `fit-budget`), with the released v0.2.97. Three of five first answers of one model failed on it. All three
were repaired by binding the element to a name.

## Reproducer

```yo
{ ArrayList } :: import("std/collections/array-list");
twice :: (fn(xs : &ArrayList(u32), i : usize, left : u32, requires(i < xs.len()), ensures(r <= left)) -> (r : u32))(
  if(xs(i) <= left, (left - xs(i)), left)
);
once :: (fn(xs : &ArrayList(u32), i : usize, left : u32, requires(i < xs.len()), ensures(r <= left)) -> (r : u32))({
  c := xs(i);
  if(c <= left, (left - c), left)
});
same :: (fn(xs : &ArrayList(u32), i : usize, requires(i < xs.len()), ensures(r)) -> (r : bool))(xs(i) == xs(i));
arr :: (fn(xs : Array(u32, usize(4)), i : usize, left : u32, requires(i < usize(4))) -> u32)(
  if(xs(i) <= left, (left - xs(i)), left)
);
export(twice, once, same, arr);
```

`yo check f.yo --report`, the lines that matter:

```text
twice: overflow: runs (no proof was found; the prover does not know what is in memory that was written to)
once: overflow: proved
same: ensures: runs (no proof was found; the prover does not know what is in memory that was written to)
arr: overflow: proved
```

## Cause

Not traced. An element of an `ArrayList` is read through the list's raw pointer, and it seems that each reading gives a new unknown value; an `Array` is a value, and its
elements are followed. `xs` is a `&` reference and nothing is written between the two readings, so the memory is the same. The words "that was written to" are wrong here.
