# `--report`: nothing is proved of a `Result(unit, E)` or an `Option(unit)` that two paths make

**Severity:** S3 (the check stays and runs; but a validating function, the usual `Result(unit, E)`, is out of the prover's reach).

**Found:** 2026-12-30 by the proved-arm pilot (`scripts/eval/proved`), with the released v0.2.97: a model wrote `expect_colon`, a helper of this form with the right contract, and
gave the helper up because of the line.

## Reproducer

```yo
Bad :: enum(Empty, At(at : usize));
with_unit :: (
  fn(b : u8, i : usize, n : usize, requires(i < n), ensures(match(&r, .Ok(_) => true, .Err(.At(at)) => (at.* < n), .Err(_) => true))) -> (r : Result(unit, Bad))
)(
  if(b == u8(58), .Ok(()), .Err(.At(at : i)))
);
with_byte :: (
  fn(b : u8, i : usize, n : usize, requires(i < n), ensures(match(&r, .Ok(_) => true, .Err(.At(at)) => (at.* < n), .Err(_) => true))) -> (r : Result(u8, Bad))
)(
  if(b == u8(58), .Ok(b), .Err(.At(at : i)))
);
opt_unit :: (fn(b : bool, ensures(r.is_some() == b)) -> (r : Option(unit)))(if(b, .Some(()), .None));
export(with_unit, with_byte, opt_unit);
```

`yo check f.yo --report`, without the lines of `requires`:

```text
with_unit: ensures: runs (no proof was found; the prover does not know a value that differs between two paths, an operation of a form that is not followed)
with_byte: ensures: proved
opt_unit: ensures: runs (no proof was found; the prover does not know a value that differs between two paths, an operation of a form that is not followed)
```

The two functions differ in the payload of `.Ok` alone. A body that makes only the `.Err` is proved with `unit` too, so it is where the two paths meet that the value is lost.

## Cause

Not found yet. The place to look is what the walk in `src/verifier/yir/gen.yo` does with a payload that has no bits, at the point where two paths join.
