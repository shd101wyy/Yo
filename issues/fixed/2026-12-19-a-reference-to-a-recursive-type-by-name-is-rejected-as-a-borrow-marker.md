# `Option(&Node)` in a recursive type's own definition is rejected as a borrow marker

**Severity:** S2 — `Node :: struct(v : i32, next : Option(&Node))` (the origin-elided spelling of a recursive reference type) is rejected with the misleading diagnostic "`&Node` lends a borrow … it is not an expression of its own" instead of the cyclic-definition error, and `Option(&mut Node)` reports the same borrow-marker error. A valid program written with the name instead of `Self` is rejected. Reproduces on develop without the arena code.

**Found:** 2026-12-18, from the N2 study §5 bug 1 (`a4f.yo`). **Status:** FIXED in `3d1090931d` (2026-12-19).

## Reproducer

```yo
{ println } :: import("std/fmt");
Node :: struct(v : i32, next : Option(&Node));
main :: (fn() -> unit)({
  mut(a) := Node(v : i32(1), next : .None);
  mut(b) := Node(v : i32(2), next : .Some(&a));
  println(i32(0));
});
export(main);
```

On a stage 1 built from `f40e838006`:

```text
error: `&Node` lends a borrow: it is written as a call argument to a `&T` parameter, as a `match` scrutinee, as a tuple element, or as a local borrow (`y := &Node`), and is not an expression of its own. Take a raw pointer with `addr_of(Node)`; a method receiver is written bare (`Node.m()`).
  --> tmp/a4f.yo:2:39
  |
2 | Node :: struct(v : i32, next : Option(&Node));
  |                                       ^
```

`Node :: struct(v : i32, next : Option(&mut Node))` gives the `&mut x` borrow-marker error instead; `Option(&(Node, static))` gives E1101 (`Parameter T is comptime … the argument is a runtime value of type unit`). By contrast `Option(Node)` and `Option(Box(Node))` give `cyclic definition: Node (line 2) → Node`, and `Option(&Self)` / `Option(&(Self, p))` are accepted.

## Root cause

`src/evaluator/exprs/dispatch.yo`: `_borrow_operand_is_type` (line 593) evaluates `&T`'s operand only to ask whether it is a type, and turns ANY evaluation error into `false`:

```yo
ev := match(_evaluate_expression(operand, env, ctx), .Ok(v) => v, .Err(_err) => return(false));
```

When the operand names the type being defined, evaluating it raises the cyclic-definition error (or `Variable … is not defined`), which is swallowed; the `&Node` one-argument arm then takes the borrow-marker branch and reports "`&Node` lends a borrow". `_origin_reference_operand_is_type` (line 583) has the same swallow for the two-argument form.

## Fix

`_borrow_operand_is_type` and `_origin_reference_operand_is_type` (`src/evaluator/exprs/dispatch.yo`) now return `Result(bool, AnyError)` and propagate the operand evaluation's error (`try(...)` at the 1-arg `&`/`&mut` arms and the 2-arg `&(T, o)` arm) instead of returning `false`. `Option(&Node)` in `Node`'s own definition reports `cyclic definition: Node -> Node`. Test: `tests/borrow-spelling.test.yo` ("recursive type by name: `&Node` in its own definition reports the cycle, not a borrow marker").
