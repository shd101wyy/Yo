# A generic function's clause that reads a supertrait member through a subtrait bound is dropped, and the function is reported `ok`

**Severity:** S1: `yo verify` reports `ok — no obligations` for a function whose `ensures` is false. The clause does not evaluate at the function's types and is dropped without a word, so neither the function's task nor its report shows that nothing was proved.

Found by VERDICTS-114 (`plans/verdicts/VERDICTS-114-lh2-observer-definition.md`, finding 2, probes P3b and P3d) on `v0288/lh2b` `7503156f8`.

## Reproducer

`tmp/fixme.yo` (probe `p3b-subtrait-clause-false.yo`):

```yo
pragma(Pragma.Verify);

Sized2 :: trait(
  size : (fn(self : &Self) -> i64)
);

Growing :: trait(
  grow : (fn(self : &mut Self, ensures(self.size() == (old(self.size()) + i64(1)))) -> unit),
  where(Self <: Sized2)
);

impl(
  i64,
  Sized2(
    size : (fn(self : &Self) -> i64)(self.*)
  )
);
impl(
  i64,
  Growing(
    grow : (fn(self : &mut Self) -> unit)({
      self.* = (self.* + i64(1));
    })
  )
);

claims_three :: (fn(generic(C : Type), c : &mut C, where(C <: Growing), ensures(c.size() == (old(c.size()) + i64(3)))) -> unit)({
  c.grow();
  c.grow();
});

concrete_three :: (fn(c : &mut i64, requires(c.* < i64(10)), ensures(c.size() == (old(c.size()) + i64(3)))) -> unit)({
  c.grow();
  c.grow();
});
```

`yo verify tmp/fixme.yo` on `v0288/lh2b` `7503156f8`:

```text
  ok       fn@p3b-subtrait-clause-false.yo:16 [verify] — no obligations
  ok       fn@p3b-subtrait-clause-false.yo:22 [verify] — 1 obligation(s) proved
  ok       fn@p3b-subtrait-clause-false.yo:28 [verify] — no obligations
  refuted  fn@p3b-subtrait-clause-false.yo:33 [verify]
    fn@p3b-subtrait-clause-false.yo:33/ensures#0: REFUTED  counter-example: __yo_mut0_c = #xfffffffffffffffd, __yo_mut2_c = #xfffffffffffffffe, c = #xfffffffffffffffc
```

`claims_three` (line 28) claims three steps for two calls of `grow` and is `ok — no obligations`. `concrete_three`, the same claim on `i64`, is refuted. The seed (`yo 0.2.87`) reports `claims_three` as `n/a — no contracts`, which is also wrong: it has a contract. With a real observer in the supertrait (probe P3d), `lh2b` reports the performer `n/a — no contracts`, and the call is "the bound member `jump` whose clauses do not evaluate at this call's types".

## Root cause

The `ensures` of `claims_three` reads `size`, a member of `Sized2`, through `C <: Growing`, whose `where(Self <: Sized2)` makes it a supertrait. The clause does not evaluate at the generic function's own types, and it is dropped from the function's contract. The function then has no clause left, and its task has no obligation. A dropped clause should leave the function `subset`, with the reason. It should never be `ok — no obligations` or "no contracts". `plans/backlog/LEXICAL_HANDLERS.md` Q4 recommends exactly this shape (a second trait with a supertrait bound), so the read has to work too.

## Plan

- F3 of VERDICTS-114, the report fix: a generic function's clause that does not evaluate is `subset` with the reason. It belongs to the GCM-4 lane (v0.2.88), and is built on `v0288/gcm4` (`VerifyTask.clause_failure`; the fixture `tests/spec/fixtures/negative/generic-subtrait-clause-unevaluated.yo`).
- The supertrait read: a supertrait's observer is readable through a subtrait bound (`p3d-subtrait-reads-observer.yo`: `good` proved, `bad` refuted). It ships in v0.2.89 with LH-3.
