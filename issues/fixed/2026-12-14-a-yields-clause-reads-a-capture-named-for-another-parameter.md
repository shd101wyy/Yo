# A `yields` clause reads a capture named for another parameter, so its proof and its check are about the wrong value

**Severity:** S1. A false proof (`yo verify` reports `ok` for a consumer whose
`ensures` is false at run time), and a run-time check that passes on an item
the clause forbids.

**Status: FIXED** (`v0289/g15b`): E0948 accepts a capture a clause reads only
when it is the parameter itself; the verifier's producer reads `P`'s
parameters at their entry terms.

Found by the second reader of G15b (`v0289/g15b` at `630789675`, finding S1-c).

## Symptom

A capture label may repeat a parameter's name (`{ n : m }` compiles: a capture
list entry is not a shadowing binding). `pick`'s clause says each item equals
the parameter `n`; its generator yields the capture `n`, which holds `m`
(`tmp/fixme.yo`):

```yo
pragma(Pragma.Verify);
pick :: (fn(n : i32, m : i32, ensures(yields(g, v => (v == n)))) -> (g : Impl(Iterator(Item := i32))))(
  gen({ n : m }() => {
    yield(n);
  })
);
use_pick :: (fn(ensures(r == i32(1))) -> (r : i32))(
  match(
    pick(i32(1), i32(2)).next(),
    .Some(x) => x,
    .None => i32(1)
  )
);
```

```text
$ yo verify tmp/fixme.yo --std-path ./std   # head 630789675
  ok       fn@tmp/fixme.yo:1 [verify] — 1 obligation(s) proved
  ok       fn@tmp/fixme.yo:6 [verify] — 1 obligation(s) proved
```

Without the pragma, with a `main` printing `use_pick`'s value, G15a's run-time
assert at the `yield` passes and the program prints `r = 2`, exit 0.

## Root cause

Three readers of `P` disagreed on what its `n` is:

- the consumer (`_gen_facts_term`) binds the function's parameters to the
  call's arguments, as GENERATORS §7 says ("`P` reads `v` and the function's
  parameters as they were at the call");
- the producer (`_yield_stmt_term`) evaluated `P` in the generator body's
  state, where `_gen_term` had bound the capture label `n` to `m`'s term;
- G15a's run-time splice copies `P` into the generator body, where `n` is the
  capture.

E0948's rule "`P` reads a parameter only if the generator captures it"
(`splice_yields_checks`) compared capture LABELS with the parameter name, so
`{ n : m }` passed it.

## Fix

- E0948 (`src/evaluator/builtins/gen.yo`, `_capture_of`): a parameter `P` reads
  must be captured as itself — `{ n }`, `{ &n }`, `{ n : n }` or `{ n : &n }`.
  A capture named `n` that holds anything else is "The `yields` clause reads
  the parameter `n`, but the generator's `n` is a capture of something else".
  Since a parameter cannot be reassigned (E0902), a name cannot be shadowed,
  and a capture is immutable (E0917), the generator's `n` is then the
  parameter's value at the call for its whole life, so the run-time check
  reads what the consumer assumes. This is the choice over rewriting the
  splice to snapshot every parameter `P` reads: a snapshot of an owned
  parameter the generator moves in would need a copy the language does not
  make implicitly.
- The producer (`_yield_stmt_term`, `src/verifier/vc.yo`) binds every
  parameter to its entry term while it evaluates `P`, the same binding the
  consumer makes, so the proof does not depend on how the body captures it.

Tests: `tests/generators.test.yo` (the E0948 `comptime_expect_error` and a
`{ n : n }` generator that runs), and the cli case
`tests/cli-cases/check-a-yields-clause-reading-a-parameter-another-capture-holds-is-e0948`.
