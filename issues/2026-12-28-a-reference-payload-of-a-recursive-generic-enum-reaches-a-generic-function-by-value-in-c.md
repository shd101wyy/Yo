# A reference payload of a recursive generic enum reaches a generic function by value in C

**Severity:** S2 — `yo check` accepts the program and the C compiler refuses it.

**Found:** 2026-12-28, by the lane `v0296/checker-gaps`, writing a test of `issues/fixed/2026-12-19-an-origin-parameterized-recursive-enum-with-a-reference-payload-gets-two-c-types.md`. It fails the same without that lane's changes. **Status:** OPEN.

## Reproducer

```yo
{ assert } :: import("std/assert");
_R :: (fn(comptime(p) : Origin, comptime(T) : Type) -> comptime(Type))(enum(End(v : T), More(v : T, next : &(Self, p))));
_first :: (fn(generic(p : Origin, T : Type), l : &_R(p, T), where(T <: Copy)) -> T)(match(l, .End(v) => v.*, .More(v, _) => v.*));
_second :: (fn(generic(p : Origin, T : Type), l : &_R(p, T), where(T <: Copy)) -> T)(match(l, .End(v) => v.*, .More(_, next) => _first(next)));
main :: (fn() -> unit)({
  mut(a) := _R(static, i64).End(v : i64(7));
  mut(b) := _R(a, i64).More(v : i64(2), next : &a);
  assert(_second(&b) == i64(7), "the end of the i64 list");
});
export(main);
```

```text
error: indirection requires pointer operand ('__yo_t_2386039862155074551' (aka 'struct __yo_t_2386039862155074551_struct') invalid)
```

The function made for `_first(next)` takes `l` by value, and its body reads `*l`. The function made for `_first(&b)` takes a pointer.

What works: the same with `T` written out (`fn(generic(p : Origin), l : &_R(p, i64))`), whether the caller is generic in `T` or not; and a payload that refers to another generic type (`next : &(_P(T), p)`). It needs a payload that refers to the enum itself, and a callee that solves `T` from it. The link written `&(_R(p, T), p)` does the same as `&(Self, p)`.

## Root cause

Not known. The payload's type is a reference to the enum's self shell, and the reference is lost where the callee's parameter gets its type from the argument.

`issues/2026-12-25-a-reference-field-read-through-a-recursive-link-of-an-origin-constructor-emits-invalid-c.md` also loses a reference behind a recursive link; whether the cause is one was not looked into.

## Test

The reproducer in `tests/recursive-enum.test.yo`.
