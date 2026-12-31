# A `&mut` lend of a constant in a payload or a tuple passes the check and fails in the C compiler

**Severity:** S2. An invalid program passes `yo check`, and the error the user gets is the C compiler's. No write is lost: the program does not compile.

**Status:** fixed in v0.2.96. Both sites run `component_lend_require_mut` (`src/evaluator/utils.yo`):
`place_require_mut`, and the check for a `mut(...)` compile-time variable. A constructor whose argument folds
skipped the call's own check, which returns early for a call with a known value. A tuple element had no check of
its place at all, so three more programs passed there: `(&mut x, …)` of a local without `mut` and of an unmarked
module-level binding (E0917 now), and a lend through a `&T` parameter or a local `&` borrow (E0908 now); each one
wrote the value. Rows: `tests/origins/unsound/` `constant-lent-mut-payload`, `-field`, `-tuple`,
`immutable-local-lent-mut-tuple`, `immutable-global-lent-mut-tuple`, `shared-parameter-lent-mut-tuple`,
`shared-local-lent-mut-tuple`, and `component-lent-mut-pos` for what stays accepted.

Found 2026-12-23 while probing the positions a constant can be lent in (`issues/fixed/2026-12-22-a-mut-lend-of-a-mutable-compile-time-variable-to-a-run-time-call-loses-the-write.md`). v0.2.92 behaves in the same way.

## Reproducer

`issues/repros/2026-12-23-a-mut-lend-of-a-constant-in-a-payload-or-a-tuple-passes-the-check-and-fails-in-c.yo`:

```yo
{ println } :: import("std/fmt");
Foo :: struct(n : i32);
S :: Foo(n : i32(1));
main :: (fn() -> unit)({
  o := Option(&mut Foo).Some(&mut S);
  match(
    o,
    .Some(z) => {
      z.n = i32(8);
    },
    .None => ()
  );
  println(S.n.to_string());
});
export(main);
```

`yo check` accepts it. `yo compile` stops in clang:

```text
error: expected expression
```

With `C :: i32(7)` and `.Some(&mut C)` the message is `cannot take the address of an rvalue of type 'int'`. A tuple element, `(&mut S, i32(1))`, fails as the payload does.

`f(&mut S)`, `match(&mut S, …)` and a `&mut self` method on `S` are E0917. `z := &mut S` and a record field `.{ a : &mut S }` are refused with other messages.

## Root cause

E0917 comes from `place_require_mut` (`src/evaluator/utils.yo`), which a call argument, a `match` scrutinee and a local borrow run. The two sites that take a lend as a composite's component, `src/evaluator/calls/type.yo` (payloads and fields) and `src/evaluator/values/tuple.yo`, do not call it. This is read from the source, not traced.

## Fix

Run `place_require_mut` at both sites. Test: rows with `// expect: E0917` in `tests/origins/unsound/`, beside `constant-lent-mut.yo`: the payload, the tuple element, and a field of a named struct.
