# A `&` lend of a compile-time constant is the address of a stack temporary

**Severity:** S1 — a use after return in safe code, with no error.

Found 2026-12-22 by lane `v92-ref-place-origins`. Reproduces with v0.2.91.

## Reproducer

```yo
{ println } :: import("std/fmt");
W :: (fn(comptime(T) : Type, comptime(p) : Origin) -> comptime(Type))(struct(r : &(T, p)));
wrap :: (fn(generic(T : Type, p : Origin), x : &(T, p)) -> W(T, p))(W(T, p)(r : x));
C :: i32(7);
esc :: (fn(q : &i32) -> W(i32, q))(wrap(&C));
main :: (fn() -> unit)({
  a := i32(41);
  w := esc(&a);
  println(w.r.*.to_string());
});
export(main);
```

`yo check` accepts it, which is right: a constant has no scope to outlive, so the lend is `static` (VERDICTS-74 rule 3). The program reads a dead stack slot: `AddressSanitizer: stack-use-after-return`.

Measured on v0.2.91:

- Use after return: the lend is a call argument. The constant is a module-level or a local `::` binding, a `comptime` parameter, a field or an element of one (an element at a run-time index too), or an enum value with no payload.
- Does not compile in C: the lend fills an enum payload or a struct field (`.Some(&C)`, `W(Foo, q)(r : &C)`), or the payload is bound by `match(&C, …)`.
- A lost write: `set(&mut C)`, `set(&mut c)` with a `comptime` parameter `c`, and `C.bump()` with a `&mut self` method were accepted and wrote the temporary.

## Root cause

A constant has no C object. Its read is rendered as a literal at each use, and `_apply_ref_amp` (`src/codegen/exprs/other-fn-call.yo`) took the address of a compound literal or of a `__yo_ref_spill_N` local, whose lifetime is the enclosing C block. `reference_slot_operand` put `&` before the literal, which is not C. A payload of an aggregate that is a constant as a whole (`.Some(&C)`) went through `generate_comptime_value`, which put the value itself into the reference slot.

`place_require_mut` (`src/evaluator/utils.yo`) exempted every compile-time root from the immutability rule of decision 47.

## Fix

A shared lend of a place rooted in a constant takes the address of a static object that holds the value (`_lent_constant_address`, over `comptime_pointer_static`, which a compile-time pointer already used). Call arguments, payloads, fields, tuple elements, the array under an index and the scrutinee of a borrowing `match` use it. Inside a constant aggregate, `_component_code` (`src/codegen/exprs/comptime-value.yo`) does the same for each part that is a reference. Equal values of one C type share an object, so each instance of a `comptime` parameter reads its own value.

`&mut` of a constant that is not declared `mut` is E0917, as for any other immutable binding.

## Not changed

- `r := &C`, `(l : &(i32, static)) = &C` and `{ &C }` in a capture list are still refused ("it is a compile-time value with no runtime storage").

`mut(c) :: i32(7); set(&mut c)`, a variable and not a constant, has its own issue: `issues/fixed/2026-12-22-a-mut-lend-of-a-mutable-compile-time-variable-to-a-run-time-call-loses-the-write.md`.

## Tests

`tests/constant-lend.test.yo`; `tests/origins/unsound/constant-*.yo`.
