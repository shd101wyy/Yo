# A generic `&H(T)` parameter at `T = &X` is passed on with one pointer too many

**Severity:** S2 — **fixed** 2026-12-23. A valid program passes `yo check` and its C does not compile.

Found 2026-12-22 by lane `v92-v122q2`. The v0.2.91 seed and the lane's stage 1 fail the same way.

## Reproducer

```yo
{ println } :: import("std/fmt");
H :: (fn(comptime(T) : Type) -> comptime(Type))(struct(v : T));
impl(generic(T : Type), H(T), len : (fn(self : &Self) -> usize)(usize(3)));
count :: (fn(generic(T : Type), xs : &H(T)) -> usize)(xs.len());
main :: (fn() -> unit)({
  a := i32(1);
  xs := H(&i32)(v : &a);
  println(`${count(&xs).to_string()}`);
});
export(main);
```

`yo check` accepts it. `yo compile` with clang (the C type's name is shortened to `H`):

```text
error: incompatible pointer types passing 'H **' (aka 'struct H_struct **') to parameter of type 'H *' (aka 'struct H_struct *')
```

At `T = i32` (`H(i32)(v : a)`) the program compiles and prints 3. Other shapes that fail:

- `xs : &ArrayList(T)` with `xs.len()` in the body, at `T = &i32`.
- A field read, `_take(generic(E : Type), a : &mut H(E), o : &H(E), where(E <: Copy))` with `a.v = o.v` at `E = &X`: the C
  reads `o.v` where `o` is a pointer. The same body as a method over `o : &Self` compiles and runs (v0.2.93's stage 1).
- `x : &H(T)` with a field read `x.v` in the body: the C reads a member of a pointer with `.`.
- `match(o.*, ...)` on `o : &Option(F)` at `F = &Foo`: the C reads `(__yo_v_o).tag`, where `__yo_v_o` is a pointer.

The same bodies compile when the parameter is by value, or is the `self` of a method.

`issues/fixed/2026-11-11-a-where-generic-body-forwarding-a-reference-to-an-origin-generic-impl-passes-its-address.md` has the same symptom from another shape: it needs a `where(T <: Trait)` dispatch and an impl generic over an origin. This one has neither.

## Root cause

The same as `issues/fixed/2026-11-11-a-where-generic-body-forwarding-a-reference-to-an-origin-generic-impl-passes-its-address.md`: the prototype takes the parameter by pointer because `H(&i32)` holds a reference, and the body was bound by the generic signature, where `T` holds nothing. Neither `where` nor an impl's origin parameter is needed.

## Fix

`_specialized_pointer_borrows` in `src/evaluator/calls/helper.yo`; see that doc. Test: `tests/generic-ref-instance-param.test.yo`, which compiles and runs each form above.

A generic body whose result is a reference field (`-> T` with body `x.v`, at `T = &X`) fails in the C compiler for another reason, with `x` by value too: `issues/2026-12-23-a-generic-result-that-is-a-reference-field-returns-its-referent-in-c.md`.
