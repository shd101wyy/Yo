# A generic body copies the pointer when it reads a holder of references through its parameter

**Status: FIXED** — does not reproduce in the code of v0.2.95 (re-checked 2026-12-27); fixed in v0.2.94 or earlier. Test: `tests/s2-triage.test.yo`.

**Severity:** S2: a valid program passes `yo check` and does not compile. The emitted C is refused by the C compiler.

**Found:** 2026-12-23, by lane `array-origins`. v0.2.91 has it.

## Reproducer

```yo
keep :: (fn(generic(A : Type), s : &A, h : &mut A, where(A <: Copy)) -> unit)({
  h.* = s.*;
});
main :: (fn() -> unit)({
  x := i32(7);
  (mut(h) : Option(&i32)) = .None;
  (z : Option(&i32)) = .Some(&x);
  keep(&z, &mut h);
});
export(main);
```

`yo check` exits 0. `yo compile` fails:

```text
error: assigning to '__yo_t_…' (aka 'struct __yo_t_…_struct') from incompatible type '__yo_t_… *'; dereference with *
   (*__yo_v_h) = __yo_v_s;
```

At `A := Option(i32)` and at `A := &i32` the same body compiles and runs. A method call on the parameter, `s.is_some()` for `s : &Option(A)`, passes `&__yo_v_s`, a pointer to the pointer, in the same case.

## Cause (read, not traced)

The body reads `s.*` as `s` where the pointee is a holder that carries a reference: the emitter takes the parameter for the reference value itself. `issues/fixed/2026-11-11-a-where-generic-body-forwarding-a-reference-to-an-origin-generic-impl-passes-its-address.md` looks like the same confusion at a call.
