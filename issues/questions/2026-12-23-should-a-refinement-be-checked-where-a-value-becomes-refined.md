# Should a refinement be checked where a value becomes refined?

**Kind:** design question

Touches: DEPENDENT_TYPES_POSITION.no-runtime-dependent-types

**Status:** OPEN question. Raised 2026-12-23 (`plans/backlog/BLOOD_ADOPTION_CANDIDATES.md` §5.1, BL1, and §8 F3; probes `p4`, `p4b`, `p4c`). Blood's refined types (`type Month = u8 where self >= 1 && self <= 12`) reject a literal outside the range at compile time and otherwise go through a constructor that traps or one that returns an `Option`.

## Observation

`issues/repros/2026-12-23-should-a-refinement-be-checked-where-a-value-becomes-refined.yo`:

```yo
{ println } :: import("std/fmt");

le_100 :: logic((fn(x : i32) -> bool)(x <= i32(100)));

show :: (fn(p : refine(i32, le_100)) -> i32)(p);

// A compile-time constant that refutes the predicate.
main :: (fn() -> unit)({
  println(`${show(i32(250))}`);
});
export(main);
```

A stage 1 of develop (reports `yo 0.2.92`), std of `825a73e626`, 2026-12-23:

```text
contracts: 1 clause(s) unchecked — nothing checks them at run time, and no command proves them in this release
  fn@issues/repros/2026-12-23-should-a-refinement-be-checked-where-a-value-becomes-refined.yo:5 refine#0
check: issues/repros/2026-12-23-should-a-refinement-be-checked-where-a-value-becomes-refined.yo — evaluator OK
```

rc 0. With a variable in place of the literal the compiled program prints `250` (probe `p4`, clang `-O2`).

## Why it is a question and not a bug

The behaviour is documented: `docs/en-US/FORMAL_VERIFICATION.md` says the predicate "never runs" and "nothing checks either at run time", and `yo check` prints the line above. The registry row says a property of a runtime value is "a contract or an erased `refine(T, p)` checked by the verifier". Since PROOF_KERNEL K0 (v0.2.92) there is no verifier in a build until K6, so for that whole window the row's second half describes a form nothing checks, and three things follow that nobody decided:

1. A `requires(x <= i32(100))` on the same function is an assert in every build. The refinement that states the same thing is nothing in any build. The form that looks stronger is the weaker one.
2. An argument that is a compile-time constant and refutes the predicate is accepted. `plans/backlog/FORMAL_VERIFICATION.md` §7 planned "literal construction (CTFE discharges when the value is known)".
3. A model that reads `denom : NonZero(i32)` in a signature has no reason to think the caller's zero goes through.

## Options

1. **Leave it.** The count line is the answer until K6. Costs nothing; keeps the three points above.
2. **Evaluate a compile-time-known argument.** When the argument at a refined parameter is a compile-time value, the evaluator runs the `logic` predicate on it. False is a coded error at the call that prints the predicate and the value. True discharges the obligation, which leaves the `unchecked` count. A run-time argument stays `unchecked`.
3. **Option 2, and the obligation runs under `yo test`.** VERDICTS-128's step 2 (pending its Q3) makes every clause run in a test build, `logic` calls included. `refine#N` is named among them: an assert at the call, before the call.
4. **An assert in every build.** The predicate runs at every call with a run-time argument. This makes `refine(T, p)` a second spelling of `requires`, and makes a `logic` function run outside a test build: the manual's rule is that it "never runs", and Q3 would lift that for test builds only.

## Recommendation

Option 3, in two steps: option 2's check in v0.3.1 (its theme is "nothing assumed silently", and a refuted constant is the plainest case of it), and the test-build assert with step 2 in v0.3.2, if Q3 is answered yes. Not option 4: a signature that wants the check in release builds writes `requires`, and the manual should say that in one sentence under `refine`.

Option 2 rejects a program v0.3.0 accepts, so it lands under ROADMAP's rule for a breaking change in 0.3.x: this row amended, a coded diagnostic that names the repair (pass a value that satisfies the predicate, or take it through `check_non_zero` and its siblings), the pack and both manuals changed in the same PR, and a bullet under `### Breaking changes`.

Not recommended from Blood's design: a one-byte `Option` of a refined integer (a layout rule with no demand), and a proof from an enclosing `if` guard as a rule of its own (it is what CODEGEN_PERFORMANCE's CP2f range pass would compute, and it can discharge a `refine#N` later without new surface).

## What would change the recommendation

- If Q3 is answered no, step 2 is dropped and only option 2 remains.
- If a census finds refined parameters called with constants that today's std or tests rely on being unchecked, each is a bug to fix first; `std/spec/refine.yo`'s own documentation already describes the checked behaviour (`issues/2026-12-23-std-spec-refine-says-a-plain-value-does-not-coerce-silently-and-it-does.md`).
