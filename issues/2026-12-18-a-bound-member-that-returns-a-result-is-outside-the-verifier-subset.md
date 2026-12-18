# In a generic body, a bound's contracted member that returns a `Result` is outside the verifier's subset

**Severity:** S3 — a lost proof, sound: a generic function that calls a contracted member of its bound is proved from the trait's contract when the member returns an integer (GCM-4), and is a `subset-error` when the member returns a `Result`. With a loop around the call the report names the wrong cause ("a compiler defect").

**Found:** 2026-12-18, probing [`plans/backlog/COMPOSABLE_EFFECTS.md`](../plans/backlog/COMPOSABLE_EFFECTS.md) §5.2 with the released v0.2.90 (bundled std, Z3 5.1.0). Not re-run on develop.

## Reproducer

`tmp/fixme.yo`:

```yo
Attempt :: trait(
  run : (fn(self : &mut Self, ensures(match(&r, .Ok(v) => (v.* >= i32(0)), .Err(c) => (c.* > i32(0))))) -> (r : Result(i32, i32)))
);
once :: (
  fn(generic(A : Type), op : &mut A, where(A <: Attempt), ensures(match(&r, .Ok(v) => (v.* >= i32(0)), .Err(c) => (c.* > i32(0))))) -> (r : Result(i32, i32))
)(op.run());

Attempt2 :: trait(
  run2 : (fn(self : &mut Self, ensures(r >= i32(0))) -> (r : i32))
);
once2 :: (fn(generic(A : Type), op : &mut A, where(A <: Attempt2), ensures(r >= i32(0))) -> (r : i32))(op.run2());

retry_sync :: (
  fn(
    generic(A : Type),
    op : &mut A,
    max : u32,
    where(A <: Attempt),
    requires(max < u32(1000)),
    ensures(match(&r, .Ok(v) => (v.* >= i32(0)), .Err(c) => (c.* > i32(0))))
  ) -> (r : Result(i32, i32))
)({
  mut(left) := max;
  while(left > u32(0), {
    invariant(left <= max);
    decreases(left);
    match(
      op.run(),
      .Ok(v) => {
        return(.Ok(v));
      },
      .Err(_) => ()
    );
    left = (left - u32(1));
  });
  op.run()
});
main :: (fn() -> unit)({});
export(main);
```

`yo verify tmp/fixme.yo`:

```text
  subset   fn@tmp/fixme.yo:4 [verify+] — cannot verify: field/method access (outside the V3 core subset)
           (op.run)()
  ok       fn@tmp/fixme.yo:10 [verify+] — 1 obligation(s) proved
  subset   fn@tmp/fixme.yo:20 [verify+] — cannot verify: the body carries no type information: its definition-time evaluation did not reach the body node and recorded no error (a compiler defect)
           begin(left := max, while(left > u32(0), begin(invariant(left <= max), decreases(left), match((op.run)(), .Ok(v) => begin(return(.Ok(v)), ()), .Err(_) => ()), left = (left - u32(1)), ())), (op.run)())
```

`once2` differs from `once` only in the member's result type, and proves. A `&Self` receiver gives the same two outcomes. The same loop over a concrete contracted function that returns a `Result` proves six obligations.

## Root cause

Not traced to a line. GCM-4's walk of a bound's contracted member resolves the call for an integer result; for a result of an enum sort the call falls through to the generic "field/method access" refusal. In `retry_sync` the body's nodes carry no recorded types, so the walk reports its "no type information" message, whose parenthesis blames the compiler: either the definition-time evaluation of this generic body does not record the loop's nodes, or the message is the wrong one for a body the walk refused earlier.

## Fix direction

The contracted-member rule of `docs/en-US/FORMAL_VERIFICATION.md` ("Generic functions") should hold for any result sort the subset has, `Result` and `Option` included. Tests: `once` and `retry_sync` are `ok`; a `retry_sync` that returns `.Ok(i32(-1))` on the last failure is refuted.
