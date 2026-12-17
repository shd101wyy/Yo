# A false property through a transparent callee is unproven, never refuted

**Severity:** S3 — a false `ensures` that reads an uncontracted callee's result is reported `unproven` ("rlimit exhausted") after 20–50 s instead of `refuted` with a counter-example. The outcome is still a failure (never `ok`), but the user gets no counter-example and a slow run.

Found by COROUTINES CV-1b (lane `cv1b`, base `integ/v0289` `f06953731`) on `tests/spec/fixtures/negative/coro-completes-violated.yo`, whose `_check` helper had no contract; reproduced with the stage 1 of `f06953731` (no CV-1b code involved).

## Reproducer

```yo
pragma(Pragma.Verify);
_pos :: (fn(x : i64) -> i64)(cond((x >= i64(0)) => x, true => i64(0)));
exits :: (fn(first : i64, ensures(r >= i64(10))) -> (r : i64))(_pos(first));
```

`yo verify tmp/fixme.yo`:

```text
  ok       fn@tmp/fixme.yo:1 [verify] — no obligations
  unproven  fn@tmp/fixme.yo:2 [verify]
    fn@tmp/fixme.yo:2/ensures#0: UNPROVEN  unknown: rlimit exhausted (100000021 of 100000000)
verify: 1 ok, 0 assumed, 0 outside-subset, 1 unproven, … 23987 ms
```

`first = 0` is a counter-example. The same with a `Result`-valued callee (`_check(x) = cond(x >= 0 => .Ok(x), true => .Err(x))`, matched by the caller) takes 46 s.

## Root cause

An uncontracted callee whose body is in the subset is transparent (A3, `_transparent_call_term` in `src/verifier/vc.yo`): `_logic_fn_app_term` declares it as an uninterpreted function and adds the definitional axiom `∀ ps. f(ps) = body[ps]` with `f(ps)` as its trigger. That encoding is what a recursive `logic` function with `decreases` needs (R2); for a non-recursive callee it turns every query through it into a quantified one. When the negated goal is satisfiable, z3 has to build a model of the quantified axiom over 64-bit vectors and runs out of its budget (`unknown`), so the obligation is never refuted. When the goal is valid, E-matching on the trigger proves it quickly, which is why proofs through transparent callees work.

The captured query (`--solver-path` a script that copies each `.smt2`) has the shape:

```text
(declare-fun __yo_c8 ((_ BitVec 64)) __yo_c0)
(assert (forall ((__yo_c9 (_ BitVec 64))) (! (= (__yo_c8 __yo_c9) (ite (bvsge __yo_c9 (_ bv0 64)) (__yo_c1 __yo_c9) (__yo_c3 __yo_c9))) :pattern ((__yo_c8 __yo_c9)))))
…
(check-sat)   ; unknown
```

## Fix

Fixed on `v0291/s2-verifier` (v0.2.91). `_logic_fn_app_term` (`src/verifier/vc.yo`) now declares a function
without `decreases` with its definition, `(define-fun f ((__yo_gfp0 S0) …) R body)`, instead of
`(declare-fun f …)` plus the quantified axiom; such a function does not recurse (a transparent callee that
reaches itself without `decreases` is refused before). z3 expands a `define-fun` at each application, so a
query through the callee stays quantifier-free and a false goal comes back `sat` with a model. The
definition is pushed after the body's own callees are declared, so it only names earlier symbols.
`VcFunDecl` carries the definition (`definition : Option(VcFunDef)`, `src/verifier/terms.yo`), and
`encode_fun_decl` renders it. As with an axiom, a query whose declarations do not cover a constant the body
names keeps only the signature (`_fun_decl_for_query`). A function with `decreases` (a recursive `logic`
function, a recursive transparent callee) keeps the triggered axiom (R2).

The reproducer is now `refuted` in about 5 s: `first = #x0000000000000000`.

## Test

`tests/spec/fixtures/negative/transparent-callee-false-ensures.yo` (the reproducer) and its case in
`tests/internal/verifier-negative.test.yo` ("a false ensures through a transparent callee that does not
recurse is refuted, naming the input"), expecting `exits` refuted with `first = ` in the counter-example.
Before the fix it was `unproven` (rlimit exhausted after 24–90 s).
