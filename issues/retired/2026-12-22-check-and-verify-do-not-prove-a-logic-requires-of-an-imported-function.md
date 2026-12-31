# `yo check` and `yo verify` do not prove an imported function's `requires` that calls a `logic` predicate

**Severity:** S2 (a false precondition passes `yo check` and `yo verify` with rc 0, and such a clause has no run-time
check either; `yo compile` refutes it).

**Retired (2026-12-31):** no command proves a `requires` at a call site now: with yo-b1c (961fe83f18) `yo check --report` lists a `logic` clause as "cannot run", for a local function as for an imported one.

**Found:** 2026-12-22, by lane v92-clause-scope, while its clause-scope fixtures were counted. Not a regression of that
fix: a develop-built binary (`49793c7018`) reports the same rows.

## Reproducer

`l.yo`:

```yo
above :: logic((fn(x : i32) -> bool)(x > i32(10)));
need :: (fn(x : i32, requires(above(x)), ensures(r == x)) -> (r : i32))(x);
export(need);
```

`lu.yo`:

```yo
{ need } :: import("./l.yo");
f :: (fn() -> i32)(need(i32(5)));
g :: (fn(ensures(r == i32(5))) -> (r : i32))(need(i32(5)));
main :: (fn() -> unit)({
  _ := f();
  _ := g();
});
export(main);
```

`yo check lu.yo` and `yo verify lu.yo` exit 0. `verify` prints:

```text
  n/a      fn@lu.yo:1 [verify+] — no contracts; body outside the verifiable subset: untyped expression
  checked  fn@lu.yo:2 [verify+] — its contract is asserted at run time; the body is outside the verifiable subset: untyped expression; contract satisfiable
           x > i32(10)
```

Expected: both calls refuted, `requires#0: REFUTED`, as when `above` and `need` are written in `lu.yo` itself (rc 1),
and as `yo compile` reports for a caller of an imported function.

A plain predicate (`requires(big(x))` with an imported `big` that has no contract) is skipped the same way, with
`call to a callee without contracts (not spec-transparent: …untyped expression)`; its run-time check still fires.

## Root cause

`check` and `verify` do not evaluate the body of an imported function that has no contract, so the nodes of `above`'s
body have no `ExprInfo`. The verifier unfolds the predicate at the call and meets an untyped expression, which puts the
whole caller outside the subset. `compile` evaluates the body for code generation. Not traced to a line.
`issues/2026-12-14-a-consumer-of-an-imported-generator-function-is-untyped.md` has the same symptom for a generator.

## Fix and test

Evaluate the body of an imported function when a clause the verifier reads calls it. Tests: in
`tests/internal/verifier-generics.test.yo`, "a clause proves with the constants of the module that declares it" and its
twin count the callers of `need_fn` and `need_logic` as `runtime-checked`; they become `ok` and `refuted`.
