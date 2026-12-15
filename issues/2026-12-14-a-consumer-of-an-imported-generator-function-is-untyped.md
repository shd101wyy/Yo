# A consumer of an imported generator function is a subset error: "untyped expression"

**Severity:** S3. Never a false proof: a verified consumer of a generator
function from another module is reported `subset-error`, so G15b's consumer
rule works only when the generator function is in the consumer's own module.

Found by the G15b lane (`v0289/g15b`, 2026-12-14) while probing the
hand-written-iterator fix across modules.

## Symptom

`tmp/fixme-evens.yo` (no pragma):

```yo
evens :: (
  fn(
    n : i32,
    requires(n >= i32(0), n <= i32(2147483646)),
    ensures(yields(g, v => ((v >= i32(0)) && ((v < n) && ((v % i32(2)) == i32(0))))))
  ) -> (g : Impl(Iterator(Item := i32)))
)(
  gen({ n }() => {
    mut(i) := i32(0);
    while(i < n, {
      invariant((i >= i32(0)) && ((i % i32(2)) == i32(0)));
      yield(i);
      i = (i + i32(2));
    });
  })
);
export(evens);
```

`tmp/fixme.yo`:

```yo ignore
pragma(Pragma.Verify);
{ evens } :: import("./fixme-evens.yo");
first_even :: (fn(n : i32, requires(n >= i32(1), n <= i32(2147483646)), ensures(r >= i32(0), r < n)) -> (r : i32))(
  match(
    evens(n).next(),
    .Some(x) => x,
    .None => i32(0)
  )
);
```

```text
$ yo verify tmp/fixme.yo --std-path ./std   # v0289/g15b at cd7d04f1a
  subset   fn@tmp/fixme.yo:2 [verify] — cannot verify: untyped expression
           n >= i32(0)
```

A `for(evens(n), v => { invariant(...); … })` consumer gives the same report.
With `evens` in the same file both prove (`tests/spec/fixtures/valid/yields-next-arm.yo`).
An imported contracted callee called as an argument proves (`inc(i32(1))` with
`requires`/`ensures` in another file is `ok` on the v0.2.88 seed).

## Root cause

A contracted call's clauses are typed in the callee's own module table; a
caller in another module walks the call-site instance that
`_prepare_callsite_contracts` (`src/evaluator/builtins/contracts.yo`) stashes
for each contracted call of a task body. That walk recurses into a call's
ARGUMENTS and into a lowering's expansion, but never into the call's callee
expression. A contracted call in receiver position — `evens(n)` in
`evens(n).next()`, and in a `for`'s lowering `evens(n).into_iter()` — is
therefore never stashed, and the verifier falls back to the raw clauses, whose
nodes have no type in the consumer's table. G15b is the first verifier path
that walks a contracted call in receiver position (`_gen_next_term`,
`_for_gen_term`).

## Fix (not in this lane)

Recurse into the callee expression of a method call (the receiver of a dot
callee) in `_prepare_callsite_contracts`, so the receiver's contracted call is
stashed like an argument's; a fixture pair (an imported generator function and
a `next`/`for` consumer) in `tests/spec/fixtures/valid` that is `subset-error`
before and `ok` after.
