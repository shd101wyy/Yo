# A method over a type parameter does not relate its arguments at the call

**Severity:** S1 — `yo check` accepts a method call that copies a reference from one argument into another, and nothing keeps what the reference points at borrowed. Reading it afterwards is a stack-use-after-scope, in safe code and through std (`list.append(&mut other)`).

**Status:** OPEN on develop (checked 2026-12-24 with a compiler that has #2723: accepted, and AddressSanitizer reports the read). The parked branch `v0292/deref-store-root` refuses it; the loan-facts pass (`plans/backlog/LOAN_FACTS_PASS.md`, v0.2.96) replaces this checker and is to judge it.

**Found:** 2026-12-22, by lanes `v0293/array-origins` (`append`) and `v0292/deref-store-root` (the general case). The v0.2.91 seed accepts `append`.

## Reproducer

```yo
{ ArrayList } :: import("std/collections/array-list");
{ assert } :: import("std/assert");
T :: ArrayList(i32);
main :: (fn() -> unit)({
  mut(l) := ArrayList(&T).new();
  {
    mut(xs) := T.new();
    xs.push(i32(7));
    mut(z) := ArrayList(&T).new();
    z.push(&xs);
    l.append(&mut z);
  };
  assert(l(usize(0))(usize(0)) == i32(7), "read");
});
export(main);
```

Compiled with `--sanitize address`, the read is `ERROR: AddressSanitizer: stack-use-after-scope`.

The same holds for a written method, `take_from : (fn(self : &mut Self, o : &Self) -> unit)({ self.v = o.v; })` in `impl(generic(E : Type), Bx(E), …)` at `E := &T`: through `self.v = o.v`, `.Some(o.v)`, a struct literal, a push, a local, a `match` payload, and with a holder whose origin is hidden as `E`. It holds for a trait's method, the qualified call `Bx(&T).take(&mut a, &b)`, and a function value. The same bodies written as a free function `_take(&mut dst, &src)` are refused (E0911).

## Root cause

`lend_through` (`src/evaluator/calls/function.yo`) joins into a `&mut` argument what the call's other arguments hold, when both parameters name the same origin or the same type variable. It read a method's slots off its specialization, where `E` is replaced by `&T`. No variable was left to relate `self` and `o`; only an argument whose whole type is one of the pointee's type arguments (`push(v : E)`) was still joined.

## Fix direction

Read the type variables off the callee's definition for a method as for a free function, and count a bound's argument (`I <: Iterator(Item := E)`) as part of its binder's type. A callee known by its type alone (a `Dyn` member, a function value) has no definition to read.
