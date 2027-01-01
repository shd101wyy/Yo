# The order of an impl's members decides which method a call reaches

**Severity:** S1: a program prints a wrong value and nothing says so; swapping two members of an impl changes the answer.

**Status:** OPEN. Found 2027-01-01 by the prover's fourth reader, in v0.2.98 and in the v0.2.99 batch.

## Reproducer

```yo
{ println } :: import("std/fmt");
T :: struct(k : i32);
A :: trait(val : (fn(self : &Self) -> i32));
impl(T, A(val : (fn(self : &Self) -> i32)(i32(1))));
impl(
  T,
  go : (fn(self : &Self) -> i32)(self.val()),
  val : (fn(self : &Self) -> i32)(i32(2))
);
main :: (fn() -> unit)({
  t := T(k : i32(0));
  println(t.go());
  println(t.val());
});
export(main);
```

It prints 1 and 2. A type's own method shadows a trait's of the same name, so both are 2, and with `val` written before `go` they are. `Self.val(self)` and `T.val(self)` do the same as `self.val()`, and so does an associated function, `Self.mk()`.

Two more shapes:

- Where `val` calls `go` and `go` calls `val`, `go` reaches the trait's `val` in both orders.
- `impl(T, B(go : ... self.val() ..., val : ...))` beside `impl(T, A(val : ...))` takes `A`'s `val`. With `val` before `go` it is E0616, ambiguous, as it is for a call outside the impl.

**Workaround:** write the member that is called before the one that calls it. It does not help two members that call each other: give one of them a name that no trait of the type has.

## Root cause

A member of an impl that is not registered yet was evaluated early only when the lookup found nothing of that name (`force_in_flight_field`, `src/evaluator/values/impl.yo`), or when what it found was the member of another instance of the same trait (`in_flight_instance_members`). The member of any other trait that was registered already answered the lookup.
