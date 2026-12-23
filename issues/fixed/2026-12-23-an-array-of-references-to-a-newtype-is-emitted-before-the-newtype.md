# An array of references to a newtype is emitted before the newtype

**Severity:** S2 — `(a : Array(&String, usize(2))) = …` passes `yo check` and the C compiler refuses it.

**Found:** 2026-12-23, by the fix of `issues/fixed/2026-12-22-a-call-result-reference-in-a-tuple-is-emitted-as-its-referent.md`. Reproduces with a build of `6df3f4f878`.

**Fixed:** 2026-12-23, v0.2.93.

## Reproducer

```yo ignore
same :: (fn(v : &String) -> &String)(v);
(a : Array(&String, usize(2))) = [same(&s), same(&s)];
println(a(usize(0)).len());
```

```text
error: unknown type name '__yo_t_4537363989828268536'
typedef struct { // Array wrapper struct
  __yo_t_4537363989828268536 const * data[2];
```

## Root cause

An array's C wrapper is emitted as soon as its element's C type is available, and a pointer element counted as always available, since C allows a pointer to an incomplete type. A newtype (`String` is one) is spelled by a `typedef`, which has no forward declaration. The struct, enum and tuple passes order themselves after such a pointee (`_walk_pointee_newtype`); the array pass did not.

## Fix

`_drain_ready_array_wrappers` (`src/codegen/types/generation.yo`) holds a wrapper back until the newtype its element points to is emitted.

## Tests

`tests/origins/unsound/typed-literal-pos.yo` builds `Array(&String, usize(2))` from calls and from a name.
