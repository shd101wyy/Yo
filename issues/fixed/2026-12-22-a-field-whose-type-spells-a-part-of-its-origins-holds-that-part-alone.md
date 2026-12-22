# A field whose type spells a part of its origins holds that part alone

**Severity:** S1: `yo check` accepts a store through a struct's `&mut` field into a local that outlives what is stored. The local's next read is a stack-use-after-scope in safe code.

**Found:** 2026-12-22, by lane `array-origins`, in a probe of every origin walk against every type constructor. It is not about arrays: the reference form fails too. The v0.2.92 candidates accept it.

## Reproducer

`tests/origins/unsound/field-part-spelled-origin-flow.yo`, in short:

```yo ignore
Slot :: (fn(comptime(z) : Origin) -> comptime(Type))(struct(dst : &mut &(T, z)));
mut(h) := &base;
{
  xs := T(n : i32(7), m : i32(0));
  s := Slot(xs)(dst : &mut h);
  s.dst.* = &xs;
};
_see(h);
```

`yo check` exits 0. Compiled with `--sanitize address` and run: `AddressSanitizer: stack-use-after-scope`. With an annotated local in place of the struct (`(s : &mut &(T, xs)) = &mut h`) or an elided field (`dst : &mut &T`) it is E0911.

## Root cause

The type of `s.dst` has two origins: the outer reference's, elided, and the inner one's, `z`. `_origin_field_into` (`src/evaluator/utils.yo`) answered a field read with the places the type's spelled names bind to and asked the receiver only when there were none. So `s.dst` pointed into `xs` and not into `h`, and the store joined `xs`.

The holder passed by value to a call had a second cause. `_put(Slot(xs)(dst : &mut h), &xs)`, with `_put : fn(generic(p : Origin), s : Slot(p), v : &(T, p))`, stores through the `&mut` inside `s`. `lend_through` (`src/evaluator/calls/function.yo`) paired the names of that `&mut`'s pointee with the other parameters' names, and the pointee, read from the field's type, still spelled the constructor's `z` where the slot says `p`. No parameter names `z`, so `v` joined nothing.

## Fix

A field type that spells one origin and elides another adds what the receiver holds. A `&mut` nested in a by-value argument also names the origins its slot's instance binds (`_nested_mut_origin_names`).
