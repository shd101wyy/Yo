# A holder copied at a loop's head misses the loan its source takes on the back edge: a use-after-free

**Severity:** S1 — memory safety: safe code reads freed memory. A copy of a holder at the top of a loop body
(`n := last;`) holds, from the second iteration on, the loan the bottom of the body joined into `last`; a
write of that loan's place between the copy and a read of `n` is accepted.

- Filed: 2026-12-21, by lane `v91-fix-l-origin` (the ruling `FABLE-L-ORIGIN-HOLE-RULING-2026-12-21` §5 probe
  5: "not L's; file it if it reproduces").
- Status: open. Present on develop `425e1e8ea3` and `5332db3a3a` and in the published v0.2.89 and v0.2.90;
  independent of the arena lend.

## Reproducer

`issues/repros/2026-12-21-a-holder-copied-at-a-loop-head-misses-the-loan-its-source-takes-on-the-back-edge.yo`:

```yo ignore
while(i < i64(40), {
  n := last;                           // iteration 2 on: `n` holds `s`
  s.push_str("0123456789abcdef");      // reallocates `s` while `n` is live
  match(n, .Some(r) => println(r), .None => ());
  last = .Some(s.as_str());
  i = (i + i64(1));
});
```

`yo check` accepts it. Compiled with `--sanitize address`:

```text
==3374748==ERROR: AddressSanitizer: heap-use-after-free on address 0x7c3ff63e0010 at pc 0x5555556774a5 bp 0x7bfff3ffe940 sp 0x7bfff3ffe100
READ of size 37 at 0x7c3ff63e0010 thread T1
```

## Root cause

`n`'s `bind` reads `last`'s flow set at `n := last;`, where, on the first evaluation of the body, `last` holds
nothing (its `.None` initializer). The back-edge check (A19b, `local_borrow_loop_end`) re-judges the body's
accesses against the join entries the bottom's `last = .Some(s.as_str())` makes, but `n`'s own binding never
receives them: the copy is a second holder whose set is computed once, on the forward path. A copy of a holder
inside a loop needs its source's set at the back edge too (the reaching definitions of `last` at the head are
the initializer's and the bottom's).
