# A raw pointer binding as the result of a `-> &T` function passes check and aborts at run time

**Severity:** S1 — a wrong program passes `yo check`. With a binding the call aborts; with a CALL that returns
the raw pointer (`mk()` for a `mk : (fn() -> *(W))`) it runs, and safe code reads freed memory (AddressSanitizer:
heap-use-after-free). Filed as S2, for the binding form alone.

**Status:** fixed in v0.2.96. `_reject_raw_pointer_result` (`src/evaluator/builtins/ptr-fns.yo`) refuses a raw pointer
at a `-> &T` result with E0601 and names the form that lends its pointee, `unsafe(&p.*)`. A call or a field that gives
the pointer stays accepted inside `unsafe(...)`, where it was the program's own claim before. Rows:
`tests/origins/unsound/raw-pointer-binding-reference-result`, `raw-pointer-call-reference-result` and
`raw-pointer-reference-result-pos`.

Found 2026-12-26 beside `2026-12-26-a-coroutine-cannot-return-a-reference-it-captured.md`. The seed `yo 0.2.93` and the v0.2.95 tree do the same.

## Reproducer

`issues/repros/2026-12-26-a-raw-pointer-binding-as-the-result-of-a-reference-function-passes-check-and-aborts-at-run-time.yo`:

```yo
{ println } :: import("std/fmt");
W :: struct(n : i32);
f :: (fn(k : &W) -> &W)({
  s := Box.new(W(n : i32(7)));
  p := unsafe(addr_of(s.*));
  p
});
main :: (fn() -> unit)({
  k := W(n : i32(1));
  r := f(&k);
  println(&r.n);
});
export(main);
```

`yo check` accepts it. The compiled program ends in:

```text
yo: FATAL: reached yo_id_2160476064430190620000000, whose body failed to transpile - its definition-time evaluation failed and was swallowed. Re-run `yo check` with YO_DEBUG_SWALLOW=1 to see the original error.
```

`YO_DEBUG_SWALLOW=1` names the function (`[ftt-stub] kind=value … recorded=false`) and prints no error of its own for it.

## What is known

`rewrite_projection_tails` (`src/expr.yo`) rewrites a bare name at a result position to the address of `name.*`. For a name that is no reference binding, `evaluate_address_call` (`src/evaluator/builtins/ptr-fns.yo`) evaluates the name as written and leaves the verdict to the body check, "and the body check judges it". That check (`calls/function-type.yo`) compares the body's type with `*(T)`, which is the type of a place's address and of the raw pointer both, so it passes. The rewritten node has no `ExprInfo` of its own, and the emitter writes the stub.

The root cause is read from the code, not confirmed by a change. `_ends_in_references` (`src/evaluator/builtins/gen.yo`) asks the missing question for a `coro`.

The contracted form in `2026-12-19-a-contracted-reference-returning-function-whose-body-is-unsafe-addr-of-a-place-is-emitted-as-a-stub-only-the-c-compiler-reports.md` also ends in this stub, for a right program.
