# A list read at the top of a loop's body holds, from the second turn, what the body pushes into it below

**Severity:** S1 — a reference read out of a list in a loop outlives the value the list took later in the same body; the program reads freed memory with no error.

**Status:** Fixed in v0.2.96: the loan-facts pass decides (`plans/backlog/LOAN_FACTS_PASS.md` §8.5, item 2) and refuses it. Tests: `tests/origins/facts/review/element-read-loop-late.yo` (E0911).

- Filed: 2026-12-25. Found by the lane of the named origins on develop `6a1502a126`, which has both the rule for
  a holder assigned in a loop (#2731) and the rule for an element read by index (#2732).

## Reproducer

`tests/origins/facts/review/element-read-loop-late.yo`; its accepted twin is `element-read-loop-late-pos.yo`,
where the list takes `x`.

```yo
{ println } :: import("std/fmt");
{ String } :: import("std/string");
{ ArrayList } :: import("std/collections/array-list");
main :: (fn() -> unit)({
  x := String.from("x, long enough to be on the heap");
  mut(out) := x.as_str();
  {
    y := String.from("y, long enough to be on the heap");
    mut(k) := ArrayList(&str).new();
    mut(i) := usize(0);
    while(i < usize(2), i = (i + usize(1)), {
      if(k.len() > usize(0), {
        out = k(usize(0));
      });
      k.push(y.as_str());
    });
    println(y.as_str());
  };
  println(out);
});
export(main);
```

## What happens

`yo check` accepts it (rc 0 on develop `6a1502a126`, the coordinator's run; rc 0 with a develop build of
`8bb4715883` here). Built with `--optimize 2 --sanitize address` it reads `y`'s buffer after `y` ended:

```text
ERROR: AddressSanitizer: heap-use-after-free on address 0x… at pc 0x… bp 0x… sp 0x…
READ of size 32 at 0x… thread T1
freed by thread T1 here:
previously allocated by thread T1 here:
SUMMARY: AddressSanitizer: heap-use-after-free
```

The twin runs clean.

## Root cause

In the first turn `k` is empty and `out` is not written. The push below the read puts a borrow of `y` into `k`,
and the second turn's `out = k(usize(0))` copies it out. So what `out` holds depends on a statement that stands
after the read in the body and runs before it on the next turn.

The tree checker judges the read with what `k` holds where the read stands in one walk of the body. The rule of
#2731 goes round the loop again for a holder that is assigned in the body (`o = .Some(…)`). A holder that a
`&mut` call fills (`k.push(…)`) is not such an assignment, so the read is never judged with the later push in it.

## Closed by the facts pass at B4

The tree checker gets no fix for this. The loans pass has no order of statements to get wrong: the push makes
the list's element origin hold the loan of `y` at that statement, the read makes `out` hold what the element
origin holds, and both facts hold on the loop's back edge. On the combined tree of 2026-12-24 (`b1bcd43438`) it
rejects the program with E0911 at `y.as_str()` (17:14, rule C1: `y` ends while the loan is held) and accepts the
twin. The pair is in the pass's corpus as `review/element-read-loop-late` and `review/element-read-loop-late-pos`,
with a `hole` row in `tests/origins/facts/DISAGREEMENTS.tsv`.
