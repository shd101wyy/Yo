# A field whose type spells a part of its origins holds that part alone

**Severity:** S1 — `yo check` accepts a store through a struct's `&mut` field into a local that outlives what is stored, and the local's next read is a stack-use-after-scope in safe code.

**Status:** Fixed in v0.2.96: the loan-facts pass decides (`plans/backlog/LOAN_FACTS_PASS.md` §8.5, item 2) and refuses it. Tests: `tests/origins/facts/review/field-type-spells-a-part-of-its-origins.yo` (E0911).

**Found:** 2026-12-22, by lane `array-origins`, in a probe of every origin walk against every type constructor. It is not about arrays.

## Reproducer

`issues/repros/2026-12-22-a-field-whose-type-spells-a-part-of-its-origins-holds-that-part-alone.yo`, in short:

```yo ignore
Slot :: (fn(comptime(z) : Origin) -> comptime(Type))(struct(dst : &mut&(T, z)));
_put :: (fn(generic(p : Origin), s : Slot(p), v : &(T, p)) -> unit)({
  s.dst.* = v;
});
mut(h) := &base;
{
  xs := T(n : i32(7), m : i32(0));
  r := &xs;
  _put(Slot((base, xs))(dst : &mut h), r);
};
_see(h);
```

`yo check` exits 0. Compiled with `--sanitize address --optimize 0 --cc clang` and run:

```text
ERROR: AddressSanitizer: stack-use-after-scope on address 0x7bffb35ff060 at pc 0x5555556cba62 bp 0x7bfff3ffec90 sp 0x7bfff3ffec88
READ of size 8 at 0x7bffb35ff060 thread T1
```

At `--optimize 1` the program runs without a report. With an annotated local in place of the struct (`(s : &mut &(T, xs)) = &mut h`, then `s.* = &xs`) it is E0911.

## Root cause

The type of `s.dst` has two origins: the outer reference's, elided, and the inner one's, `z`. `_origin_field_into` (`src/evaluator/utils.yo`) answers a field read with the places the type's spelled names bind to and asks the receiver only when there are none. So `s.dst` points into `xs` and not into `h`, and the store joins `xs`.

The holder passed by value to a call (the reproducer) has a second cause. `lend_through` (`src/evaluator/calls/function.yo`) pairs the names of the `&mut` field's pointee with the other parameters' names, and the pointee, read from the field's type, still spells the constructor's `z` where the slot says `p`. No parameter names `z`, so `v` joins nothing.

## Fix

A field type that spells one origin and elides another adds what the receiver holds, and a `&mut` nested in a by-value argument also names the origins its slot's instance binds. A fix of this shape was written on `v0293/array-origins-wall`, which never merged. Test: the reproducer as a row of `tests/origins/unsound/` (E0911), with an accepted twin.
