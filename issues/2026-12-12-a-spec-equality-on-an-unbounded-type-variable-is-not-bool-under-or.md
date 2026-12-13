# A spec's `==` on an unbounded type variable is not a `bool` under `||`

**Severity:** S3. The verifier reports it honestly: the function is `subset`, with the error, not proved. It is a lost proof, not a false one. Writing `where(T <: Eq(T))` is the repair, and the contract model asks for that bound anyway.

- Filed: 2026-12-12 by lane v88-gcm (GENERIC_CONTRACT_MODEL GCM-4, VERDICTS-114 F3), with the stage 1 of `v0288/gcm4`.
- Found when F3 began reporting a generic clause that does not evaluate. Before that, the clause below was dropped, and `tests/spec/fixtures/valid/generic-callee.yo`'s `pick` was reported `ok` with no obligation on its `ensures`. The fixture now declares `T <: Eq(T)` and proves its clause.

## Reproducer

```yo
pragma(Pragma.Verify);
one :: (fn(generic(T : Type), a : &T, b : &T, ensures(result == a.*)) -> (result : T))(a.*);
two :: (fn(generic(T : Type), a : &T, b : &T, ensures((result == a.*) || (result == b.*))) -> (result : T))(a.*);
```

`yo verify` on it:

```text
  ok       fn@eqor.yo:1 [verify] — 1 obligation(s) proved
  subset   fn@eqor.yo:2 [verify] — cannot verify: a contract clause does not evaluate at the function's own types, so it cannot be proved: error: Expected bool type for "or" argument, got:
result == (a.(*))
```

## Root cause

To confirm. A lone `ensures(result == a.*)` on an unbounded `T` evaluates: a clause that is one equality over type-variable values is accepted, and the verifier reads it as SMT equality on the uninterpreted sort. The same equality as an operand of `||` reaches `||`'s `bool` check with a value that is not typed `bool`. The equality's result type over a type variable with no `Eq` bound looks unresolved, and only the top-level clause path tolerates that.

## Direction

Decide it with `issues/questions/2026-12-04-should-a-spec-equality-on-a-type-variable-agree-with-a-hand-written-eq-impl.md`. Either a spec's `==` on any type variable is a `bool` everywhere, or it needs `Eq(T)` everywhere, and E0634 then says so at the definition. The two forms above must agree.
