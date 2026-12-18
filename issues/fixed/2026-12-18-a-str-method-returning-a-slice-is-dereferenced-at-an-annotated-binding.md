# A method returning `&[T]` or `&str`, read as a reference value, is emitted as a dereference of the fat pair (invalid C)

**Severity:** S2. A valid program binding a method's unsized reference result under an annotation, such as
`(bs : &[u8]) = s.as_bytes()`, passes `yo check`. `yo compile` then writes C that does not compile:
`indirection requires pointer operand ('__yo_slice_t' invalid)`.

- Filed: 2026-12-18 by lane v91-gh-codegen, from GitHub issue #2527 (found by markdown-yo's crossnote port, in
  linkify-it's byte-walking validators). Seen on `yo` 0.2.89 and the v0.2.90 release.
- Status: fixed (see Fix).

## Reproducer

```yo
{ println } :: import("std/fmt");

first_byte :: (fn(s : &str) -> i32)({
  (bs : &[u8]) = s.as_bytes();
  i32(bs(usize(0)))
});

main :: (fn() -> unit)({
  println(`${first_byte("hi")}`);
});

export(main);
```

```text
$ yo compile repro.yo -o prog
prog.c:3683:30: error: indirection requires pointer operand ('__yo_slice_t' invalid)
  __yo_slice_t __yo_v_bs = ((*yo_id_12520149679313960855000000(__yo_v_s)));
```

The receiver is not the trigger: a `str` local (`s := "hi"; (bs : &[u8]) = s.as_bytes();`) fails the same way, and
the unannotated `bs := s.as_bytes()` compiles. What matters is that the call is not a plain call of a named function
(a method, a Dyn slot or `recur`), its result is a reference to an unsized type, and it sits where a reference is
expected. All of these fail:

- `(t : &str) = o.as_str()` (a `String` method);
- `(t : &[u8]) = o.as_str().as_bytes()`;
- `Option(&str).Some(o.as_str())`;
- `(t : &str) = { o.as_str() }`;
- `(t : &str) = d.name()` through a `&Dyn(T)` vtable slot;
- `(t : &str) = recur(...)` in a function returning `&str`.

A free function with the same signature (`(t : &[u8]) = bytes(s)`) compiled.

## Root cause

A projection call (decision 24: a call returning `&T` whose origin is a parameter) is emitted as the place it names.
For a sized `T` that place is `(*f(args))`. For an unsized `T` (`[U]`, `str`, `Dyn(U)`) it is the fat pair `f(args)`
itself (decision 49). The emitters decide between the two with `_projection_result_unsized(t)`
(`src/codegen/exprs/other-fn-call.yo`), and `t` has to be the PLACE type.

The read rule (`_projection_result_as_reference`, `src/evaluator/exprs/dispatch.yo`) re-types a projection call that
is read where a reference is expected (an annotated `&U` binding, a `&U` payload or field, a reference chain's leaf).
The call gets the reference VALUE type `&U` in place of the place type `U`. `&[u8]` is sized, so the emitter took the
thin path, `thin_deref_code(call, &[u8])`. That path reads a fat REFERENCE stored behind a thin pointer as `((*p))`,
and here it wrapped a call that returns the pair by value.

The direct-call path was immune: it reads the place from the callee's declared result (`fn_result_pointee`), not
from the call's recorded type. The other emitters read `ei.ty()`:

- method dispatch through a resolved impl member (`cm_call`);
- the inline-builtin alias call (`_inline_alias_call_code`);
- a Dyn vtable slot (`dm_call`);
- `recur`.

## Fix

`_projection_place_type(callee_ft, recorded)` (`src/codegen/exprs/other-fn-call.yo`) returns the callee's declared
result pointee, which is what its C function returns a pointer to or the fat pair of. It falls back to the recorded
type only when the declared result still names an unresolved `SomeT`, as the direct-call path does. All four
emitters now use it, each with its own callee type:

- the resolved method's function type;
- the alias's function type;
- the Dyn slot's member type under the bound's bindings (`_dyn_slot_member_type`, the type the vtable slot is
  spelled from);
- the current function's type for `recur`.

A fat reference held behind a thin pointer, such as an `ArrayList(&str)` element, still reads as `((*p))`. Its
declared place type is the sized `&str`.

Test: `tests/str.test.yo`, "a method's unsized reference result binds under an annotation, in a payload and through
a Dyn". It compiles and runs every shape listed above. Before the fix, the C compile failed with
`indirection requires pointer operand`.
