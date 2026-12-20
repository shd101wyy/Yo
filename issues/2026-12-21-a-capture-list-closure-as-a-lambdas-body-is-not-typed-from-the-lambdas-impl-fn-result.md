# A capture-list closure as a lambda's body is not typed from the lambda's `Impl(Fn(...))` result

**Severity:** S3 — a valid program is rejected with an untyped message: a closure literal with a capture list
written as the whole body of a lambda whose declared result is `Impl(Fn(...))` is
`error: Expected a function type`; binding it to a typed local first and returning that local compiles and runs.

- Filed: 2026-12-21, by the `v91-closures` lane while probing P4-1 (`v0291/closures-p41`).
- Status: open.
- Reproduces on a develop stage 1 (`v0.2.90-65-g8568f354d4`) and on P4-1's stage 1 alike; no borrow is involved.
- Related, not a duplicate: `issues/2026-11-29-the-e0003-help-for-a-capture-list-closure-leads-to-expected-a-function-type.md`
  (a capture-list closure bound with `:=` has no expected type at all; here the expected type exists, the lambda's
  declared result, and is not passed to its body).

## Reproducer

`issues/repros/2026-12-21-a-capture-list-closure-as-a-lambdas-body-is-not-typed-from-the-lambdas-impl-fn-result.yo`:

```yo
main :: (fn() -> unit)({
  (mk : Impl(Fn(x : i32) -> Impl(Fn() -> i32))) = (
    x => ({ x }() => x)
  );
  f := mk(i32(41));
  _ := f();
});
export(main);
```

`yo check` on the same program written on one line (the probe `lam2.yo`, before `yo fmt` split it), verbatim:

```text
error: Expected a function type, got:
_(x : x)() => x
  --> lam2.yo:2:66
  |
2 |   (mk : Impl(Fn(x : i32) -> Impl(Fn() -> i32))) = (x => ({ x }() => x));
  |                                                                  ^^
yo: error: check: 1 file(s) failed evaluator coverage
```

The same lambda with a typed local, `x => { (g : Impl(Fn() -> i32)) = ({ x }() => x); g }`, compiles and runs
(rc=0 under ASan).

## Root cause (not yet traced)

The outer lambda's parameters are typed from the binding's `Impl(Fn(x : i32) -> ...)`, but its call result
`Impl(Fn() -> i32)` is not handed to the body as the inner closure literal's expected type, so the capture-list
literal is evaluated with no function type to fill (the same "Expected a function type" path as the related
issue). Not traced further in this lane.
