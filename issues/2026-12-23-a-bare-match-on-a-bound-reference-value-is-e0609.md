# `match(k, .A(s) => …)` on a binding that holds a reference value is E0609

**Severity:** S2 — a valid program is rejected, and the message names no repair. `match(&k.*, …)` is the spelling that works.

**Found:** 2026-12-23, by lane `v0293/ref-value-move`, on develop `825a73e626`.

## Reproducer

```yo
E2 :: enum(A(s : i64), B);
h :: (fn(e : &E2) -> i64)({
  r := e;
  rr := &r;
  k := rr.*;
  match(k, .A(s) => s.*, .B => i64(0))
});
main :: (fn() -> unit)({
  _ := h(&E2.A(s : i64(2)));
});
export(main);
```

```text
error[E0609]: Pattern .A needs an enum value to match against, but this position has type &E2
```

A reference binding (`r := &e; match(r, …)`) is matched through (VERDICTS-13 §14). `k := o.unwrap()` on an `Option(&E2)` is the same as `k := rr.*`.

## Root cause

`match` reads through a scrutinee that is a reference BINDING (`variable_is_reference_binding`, `src/evaluator/exprs/match.yo`). `k` is a binding that HOLDS a reference value (`variable_holds_reference_value`), so the scrutinee keeps the type `&E2`, and no variant pattern matches it. Member reads and calls treat the two alike.
