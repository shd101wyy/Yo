# The verifier builds a `Result(unit, E)` payload as `Bool` where the datatype declares `Int`

**Severity:** S3

**Found:** 2026-12-23, in the proof kernel (`src/kernel/numeral.yo`, `fits` and `_affordable`), with the v0.2.91 seed and Z3.

```yo
E1 :: enum(A, B);
fits :: (fn(bits : usize, ensures(match(&r, .Ok(_) => (bits <= usize(10)), .Err(_) => true))) -> (r : Result(unit, E1)))(
  cond(
    (bits > usize(10)) => .Err(.A),
    true => .Ok(())
  )
);
export(fits);
```

`yo check fits.yo --std-path ./std --require-solver`, rc=0:

```text
  solver-error  fn@fits.yo:2 [verify+]
    fn@fits.yo:2/ensures#0: SOLVER-ERROR  z3 rejected the script: (error "line 9 column 94: unknown constant __yo_denum_std__prelude_Call_s2_r8521c2_n84_Ok (Bool) declared: (declare-fun __yo_denum_std__prelude_Call_s2_r8521c2_n84_Ok (Int) __yo_denum_std__prelude_Call_s2_r8521c2_n84) ")
```

Expected: the clause is proved. It keeps its run-time check, so nothing unsound follows; a clause that could be proved is not.

## Cause

Not traced in the source. The script declares the `Ok` constructor with an `Int` payload and applies it to a `Bool`: the
type's side and the value's side disagree on the sort that stands for `unit`.

A generic function gives a second form of it. `_bad` in `src/kernel/inductive.yo`, `fn(generic(T : Type), …) ->
Result(T, KernelError)` with `ensures(match(&r, .Ok(_) => false, .Err(_) => true))`, tests a value of one instance of the
datatype with the recognizer of another (`…_n152` and `…_n153`).
