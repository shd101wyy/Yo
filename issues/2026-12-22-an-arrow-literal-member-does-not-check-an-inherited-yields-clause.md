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

## Fix and test

Call `splice_yields_checks` on the literal's body there, before the contract wrapper, with the inherited clauses, the
literal's own parameter names and its clause scope. Test: an `arrow.yo` row in
`tests/cli-cases/run-an-inherited-clause-in-its-traits-scope`.
