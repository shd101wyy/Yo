# `.*` on a reference value moves a move-only referent out of its owner

**Severity:** S1 — safe code compiles without a diagnostic and frees the value twice.

**Found:** 2026-12-23, by lane `v0293/call-ref-reads`, while testing `issues/fixed/2026-11-22-a-deref-of-a-call-result-typed-as-a-reference-does-not-evaluate.md`. In the released v0.2.92 for a bound reference value and for a reference to a reference; #2666 (develop, unreleased) added the call and `try` spellings, which v0.2.92 rejects with an internal error.

**Fixed:** 2026-12-23, v0.2.93.

## Reproducer

```yo
{ String } :: import("std/string");
main :: (fn() -> unit)({
  y := String.from("hello");
  r := &y;
  rr := &r;
  c := rr.*.*;
});
export(main);
```

```text
free(): double free detected in tcache 2
```

Expected: E0901, as `r.*` gives. The same for `k := o.unwrap(); c := k.*` on an `Option(&String)`, and on develop for `o.unwrap().*`, `try(pick(s)).*` and `cell.into_inner().*`: in a binding, an argument, a by-value receiver, a field, an element, a payload, a capture, a return and an async body. `match(k.*, …)` and `match(&k.*, …)`, which is valid, were the internal error "Failed to evaluate the match scrutinee expression".

## Root cause

A by-value use is judged by the variable that names the value (`transfer_value_into`, `src/evaluator/utils.yo`): an expression with no `variable_name` has nothing to move, so nothing is checked. `_evaluate_property_access_node` (`src/evaluator/exprs/property-access.yo`) attaches a non-owning temp to the referent of a raw pointer, of a `Box` and of a cell handle, and a `.*` on a reference binding, a reference field or a projection call reads as that expression, which has a name. The arm for every other operand whose type is a reference recorded the referent's type and place and no name. `match` needs a name for its scrutinee, which is the internal error.

## Fix

The arm attaches the same non-owning temp. A by-value use of a move-only referent is E0901, and a `match` has a scrutinee. `match(&k.*, …)` then reached codegen for the first time, where a borrowed payload's `T*` was initialized through the reference value's `const T*`: `_emit_place_binding_decl` (`src/codegen/exprs/match.yo`) casts it, as `_emit_pattern_binding_decl` does.

## Test

`tests/reference-value-move.test.yo`.
