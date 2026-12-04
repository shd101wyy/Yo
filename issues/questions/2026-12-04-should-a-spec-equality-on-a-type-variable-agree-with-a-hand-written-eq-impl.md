# Should `==` on a type variable in a spec agree with a hand-written `Eq` impl?

**Kind:** design question — an open decision, not a defect. Filed 2026-12-04 from the GENERIC_CONTRACT_MODEL ruling (§7 item 5). **Not yet reproduced:** the mismatch below is reasoned from the source and from measurement M12, not run.

## The question

A contracted generic body is verified once, abstractly: its type parameter is an opaque sort and `==` on it is SMT equality (`plans/backlog/GENERIC_CONTRACT_MODEL.md`, measurement M12; `docs/en-US/FORMAL_VERIFICATION.md` §Generic functions).

```yo ignore
pick :: (
  fn(generic(T : Type), flag : bool, a : T, b : T, where(T <: Eq(T)), ensures((result == a) || (result == b))) -> (result : T)
)(if(flag, a, b));
```

Under the contract model `ensures(result == a)` needs `where(T <: Eq(T))`: a run-time `ensures` executes the comparison, so the bound makes the contract runnable. The verifier reads that `==` as SMT equality for every `T`. Nothing requires a hand-written `Eq` impl to agree with it: a type whose `eq` ignores a field (or is not reflexive) can satisfy `result == a` at run time while the proof assumed structural equality, or the reverse. At a call site the caller's `T` is concrete, so the contract is checked against whatever `eq` the type has, but the abstract proof of the body was done against SMT equality.

Is that a soundness gap, and what should `==` on a type variable mean in a spec?

## Reproducer

None yet. A reproducer needs a type with a hand-written `Eq` whose `eq` is not structural, a generic function whose `ensures` compares two values of `T`, and a caller whose own post-condition is proved through that `ensures`. Reproduce before deciding.

## Recommendation

Use SMT equality where the `Eq` impl is builtin or derived (it is structural by construction), and an uninterpreted relation for a hand-written impl: the abstract proof then assumes only that `eq` is some relation, and a caller of a hand-written type that needs more states it as a `requires` or a lemma. Trait laws (reflexive, symmetric, transitive) stay with `plans/backlog/FORMAL_VERIFICATION.md` V6. Decide after the reproducer exists.
