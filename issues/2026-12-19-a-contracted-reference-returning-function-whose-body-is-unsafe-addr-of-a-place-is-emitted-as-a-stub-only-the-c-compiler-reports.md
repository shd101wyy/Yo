# A reference-returning function with an `ensures` whose body is `unsafe(addr_of(place))` is emitted as a transpile stub that only the C compiler reports

**Severity:** S2 — a function that returns a reference and carries an `ensures`, whose body takes the address of a place (`unsafe(addr_of(s.ptr().*))`), compiles and runs without the `ensures`; with it `yo check` passes and `yo compile --skip-c-compiler` exits 0, and the only report is the C compiler's, on an opaque generated symbol: `call to 'yo_id_…' declared with 'error' attribute: yo: the body of yo_id_… failed to transpile — its definition-time evaluation failed and was swallowed`. No Yo diagnostic names the function's line, and the message names a cause this failure does not have. The workaround is one spelling: write the body as the projection `&s.ptr().*`.

**2026-12-31:** changed. with yo-b1c (961fe83f18) there is no C stub: with the `ensures`, `yo check` refuses the body with E0601 ("Expected: &u8, Given: *(u8)"). Without the `ensures` the same body is accepted and prints `104`.

**Status:** OPEN.
**Found:** 2026-12-19 by the `v91-cells-u0` lane, when it gave `std/sync/once.yo`'s `_once_lock_value_ref` its `ensures` (at `46627aa820` of `origin/v0291/cells-u0`; the cli case `once-reentrant-call-panics` then scored NO-GOLDEN). Reduced to the standalone program below on `origin/develop` `82994ab254`, so it is not new in that branch: the v0.2.90 seed, the stage-1 `yo-m5` of `origin/v0291/s6a` and U0's stage-1 binary all behave the same.

## Shape

Three things together:

1. the function's result is a reference: `-> (r : &u8)`, where `r` names the result in the contract;
2. it has an `ensures` that mentions `r`;
3. its body is the tail `unsafe(addr_of(<place>))`, a raw pointer to a place reached through an argument, rather than the projection `&<place>`.

Without (2) the same body compiles and runs. With (2) the contract wrapper's rewrite of the tail does not transpile, and the function is emitted as a stub.

## Reproducer

`issues/repros/2026-12-19-a-contracted-reference-returning-function-whose-body-is-unsafe-addr-of-a-place-is-emitted-as-a-stub-only-the-c-compiler-reports.yo`:

```yo
pragma(Pragma.AllowUnsafe);
{ println } :: import("std/fmt");

first_byte :: (
  fn(s : &str, ensures(addr_of(r.*) == s.ptr())) -> (r : &u8)
)(
  unsafe(addr_of(s.ptr().*))
);

main :: (fn() -> unit)({
  s := "hi";
  b := first_byte(s);
  println(`${b.*}`);
});
export(main);
```

`yo check` on it (v0.2.90 seed, `--std-path` at develop's `std`):

```text
check: parsing issues/repros/2026-12-19-….yo
check: parsed 7 top-level exprs
check: invoking evaluate_anonymous_module_begin_exprs
check: issues/repros/2026-12-19-….yo — evaluator OK
```

Exit 0. `yo compile <file> --emit-c --skip-c-compiler` also exits 0 and prints nothing; the emitted C declares the function with the `error` attribute. `yo compile <file> -o prog` stops in the C compiler (exit 1):

```text
prog.c:2449:23: error: call to 'yo_id_9623031352389722116000000' declared with 'error' attribute: yo: the body of yo_id_9623031352389722116000000 failed to transpile — its definition-time evaluation failed and was swallowed (run yo check with YO_DEBUG_SWALLOW=1); this call would abort at runtime
yo: error: compile: C compiler failed (exit 1) on prog.c
```

`YO_DEBUG_SWALLOW=1` shows where the untranspilable expression comes from:

```text
[trial] issues/repros/2026-12-19-….yo:6:2
[ftt-marker] yo_id_9623031352389722116000000:   return (&// Failed to transpile (__yo_contract_ret_9.(*)));
[ftt-stub] kind=value fn=yo_id_9623031352389722116000000 site=issues/repros/2026-12-19-….yo:6:2 spec=false recorded=false
```

### Controls

- **The projection body.** The same file with the body `&s.ptr().*` and nothing else changed: exit 0, no stub, and the program prints `104`.
- **No `ensures`.** The same file with the contract removed and the result written `-> &u8`: the body `unsafe(addr_of(s.ptr().*))` compiles, has no stub and prints `104`. So the spelling is accepted for a reference result, and the `ensures` is what breaks it.
- **The occurrence in std.** At `46627aa820` of `origin/v0291/cells-u0`, `_once_lock_value_ref` (`std/sync/once.yo:163`) was

  ```yo ignore
  _once_lock_value_ref :: (
    fn(generic(T : Type), c : &UnsafeCell(T), ensures(addr_of(r.*) == c.get())) -> (r : &T)
  )(
    unsafe(addr_of(c.get().*))
  );
  ```

  `YO_SELF_BIN=<U0's stage 1> scripts/cli-diff-test.sh once-reentrant-call-panics` scored `NO-GOLDEN … (stdout_keep_match matched nothing — vacuous)`, because `yo build run` failed in the C compiler on `yo_id_6351644575347116533000000_i32_…_ret_5784`; the debug lines were the same with `site=…/std/sync/once.yo:165:2 spec=true recorded=false`. Writing the body `&c.get().*` (`dc87624377`) made the case pass. Genericity plays no part: the standalone program is not generic.

## Root cause

Not traced to the wrapper's branch; what the debug output establishes:

- A contracted body's tail is spliced by `wrap_function_body_with_contracts` (`src/evaluator/builtins/contracts.yo:4917`, `:5256`): the tail's value is bound to the unspeakable `__yo_contract_ret_K`, the `ensures` is asserted, and the binding is returned. For a reference result the declared result type is passed as `.None` ("`.None` for a reference result", `:4961`).
- The wrapper's marker shows what it built for this tail: `return (&// Failed to transpile (__yo_contract_ret_9.(*)))`. The body is a `*u8` value, so the binding is not a pointer and its dereference is not a place; the projection spelling `&s.ptr().*` is the form the wrapper rewrites successfully (the evaluator lowers it to an auto-generated `projection-ref`, visible in the same debug log as `owner=auto-generated://projection-ref`).
- Codegen finds the `// Failed to transpile` marker and, for a value-returning function, emits an abort stub (`src/codegen/functions/generation.yo:743–798`). Only a marker in the program's `main` is a `yo` error (the entry-point gate); elsewhere the stub's declaration carries the C `error` attribute, so a live call fails in the C compiler. The text there says "definition-time evaluation failed and was swallowed" because that is the failure the stub path was built for; here `recorded=false`; nothing was swallowed, the definition evaluated cleanly and the wrapper's own splice is what did not transpile.

## Workaround

Write the body of a reference-returning function as the projection of the place it lends: `&s.ptr().*`, `&c.get().*`. `yo-design.instructions.md` and the note after S6a carry this rule.

## Why it matters now

S6a (report by default, D11a) makes every function with a body owe an `ensures`. Every std helper that lends a reference through a raw pointer and now receives its contract fails this way if its body is spelled `unsafe(addr_of(…))`.

## Recommendation

1. The wrapper: when a reference-returning body is `unsafe(addr_of(p))`, treat it as the projection `&p`; or, if that spelling is not meant to name a projection (the call-site rule that a projection borrows an argument cannot see through it), reject it where the function is defined, with an E-code whose repair is the projection (`write the body as &s.ptr().*`). The second is the smaller change and keeps origin tracking intact; choose it unless the first is needed for a std body the projection cannot spell.
2. `yo compile` itself: a stub that is neither the program's `main` nor a superseded generic original should fail the command with the function's source line, as the entry-point gate does, instead of leaving the report to the C compiler's `error` attribute; and its message should not claim a swallowed definition-time evaluation when `recorded=false`.
