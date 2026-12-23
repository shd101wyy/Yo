# An arrow-literal `impl` member does not check the `yields` clause it inherits

**Severity:** S1 (silent: `yo check` reports the contract as asserted at run time, and no check is in the program).

**Found:** 2026-12-22, by lane v92-clause-scope, while fixing the scope of inherited clauses. Older than that fix and
independent of it.

## Reproducer

```yo
{ println } :: import("std/fmt");
W :: trait(
  w : (fn(self : &Self, n : i32, ensures(yields(g, v => (v == i32(10))))) -> (g : Impl(Iterator(Item := i32))))
);
A :: struct(a : i32);
impl(
  A,
  W(
    w : (
      (self, n) -> gen({ n }() => {
        yield(i32(0));
      })
    )
  )
);
main :: (fn() -> unit)({
  a := A(a : i32(1));
  mut(g) := a.w(i32(1));
  v := match(g.next(), .Some(x) => x, .None => i32(-1));
  println(`${v}`);
});
export(main);
```

The program compiles, prints 0 and exits 0, and the report says:

```text
  checked  fn@f.yo … [verify+] — its contract is asserted at run time; the body is outside the verifiable subset: …
```

Expected: `yields failed: yields(g, v => (v == i32(10)))`. Writing the member as a `fn(...)` literal,
`w : (fn(self : &Self, n : i32) -> (g : Impl(Iterator(Item := i32))))(gen(…))`, gives that.

## Root cause

The per-step checks are spliced by `splice_yields_checks` (`src/evaluator/builtins/gen.yo`), which only
`try_to_implement_function_by_function_type` (`src/evaluator/calls/function-type.yo`) calls. A `->` or `=>` literal
goes through `src/evaluator/values/anonymous-function.yo`, which splices the inherited `requires` and `ensures`
(`wrap_function_body_with_contracts`) and not the per-step clauses. The same holds for a coroutine's `accepts`,
`yields` and `completes`.

## Which clause of a trait member ran, before the fix

One broken program per cell, on develop at 5d68fa0a3f. "ran" means the program
went on and exited 0.

| Implementation | `requires`, `ensures` | `yields`, `accepts`, `completes` | `decreases` |
| --- | --- | --- | --- |
| `fn(...)` literal | checked | checked | dropped |
| `fn(...)` literal in a generic `impl`, or as a `?=` default | checked | **ran** (the generator's type was the verifier trial's: [2026-12-22-two-instances-of-a-generic-generator-function-share-one-body.md](2026-12-22-two-instances-of-a-generic-generator-function-share-one-body.md)) | dropped |
| arrow function, in every position | checked | **ran** | dropped |
| arrow function in a block or an `if` | **ran**, and no E0633 | **ran** | dropped |
| literal that states only a `requires` | the `ensures` **ran** | **ran** | |
| named function without a clause, or one a block, an `if` or a call yields | E0633 | E0633 | |
| named function that states only a `requires` | the `ensures` **ran** | **ran** | |
| derived `impl` | the derivable traits state no clause | | |

A clause on a plain function type (`f : (fn(d : i32, ensures(r > d)) -> (r : i32))`)
was checked by nothing either, whatever was bound to `f`.

`decreases` does not run in any form; it is a claim for the verifier, which
never saw a trait member's.

## What was left out of the table

- The `yields` of a `?=` default written as a `fn(...)` literal ran for a second reason: two impls that take one
  default shared its generator's body, so the second one's checks were the first one's
  ([2026-12-23-two-impls-that-take-one-trait-default-share-its-closure-and-generator-bodies.md](2026-12-23-two-impls-that-take-one-trait-default-share-its-closure-and-generator-bodies.md)).
- A coroutine that a trait's default returns cannot be resumed, so its clauses are not covered there
  ([2026-12-23-a-coroutine-returned-by-a-trait-default-cannot-be-resumed.md](../2026-12-23-a-coroutine-returned-by-a-trait-default-cannot-be-resumed.md)).

## Fix

- The arrow path (`src/evaluator/values/anonymous-function.yo`) calls
  `splice_yields_checks` with the inherited clauses. An arrow function spells
  no result type, so a yielded value and a coroutine's result are bound at the
  type the body's slot spells (`__yo_step_type`, `_step_type_expr`).
- An arrow function that is not the literal the `impl` entry or the default
  binds to the member no longer gets a copy of the member's clauses, so E0633
  reports it as it reports a wrapped `fn(...)` literal. A trait's own default
  is held to the same rule.
- E0633 also reports a function that states a clause and no guarantee when the
  trait states one, and quotes the trait's.
- A contract on a function type no body and no trait member owns is E0947.
- A trait member's `decreases` is inherited with the other clauses.

Tests: `tests/contracts-inherited-steps.test.yo`,
`tests/cli-cases/contracts-runtime-inherited-steps`,
`tests/cli-cases/a-member-that-leaves-out-its-traits-ensures-is-e0633`,
`tests/cli-cases/a-contract-on-a-function-type-is-e0947`.
