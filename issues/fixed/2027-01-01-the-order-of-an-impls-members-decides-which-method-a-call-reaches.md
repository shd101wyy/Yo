# The order of an impl's members decides which method a call reaches

**Severity:** S1: a program prints a wrong value and nothing says so; swapping two members of an impl changes the answer.

**Status:** FIXED 2027-01-01 (v0.2.100). Found by the prover's fourth reader, in v0.2.98 and in the v0.2.99 batch.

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

More shapes of it:

- Where `val` calls `go` and `go` calls `val`, `go` reaches the trait's `val` in both orders.
- `impl(T, B(go : ... self.val() ..., val : ...))` beside `impl(T, A(val : ...))` takes `A`'s `val`. With `val` before `go` it is E0616, ambiguous, as it is for a call outside the impl.
- The same with the members in impls of their own: `impl(T, go : ... self.val() ...)` above `impl(T, val : ...)`. With a type called `T` the answer was right by chance: `std` has an impl over the references of a parameter `T`, and a receiver of that name had its pending impls evaluated first.
- `impl(T, go : ... self.val() ..., C(val : ...))`: a trait entry that stands after the member. With no other `val` on the type it is E0610.
- `G(i32).val(&x)`, where a generic impl gives every `G(X)` a trait's `val` and `G(i32)` has a `val` of its own: the trait's, in every order, while `x.val()` is the type's own.
- `T.inner(b)` in a member above `inner : (fn(x : &Box(i32)) -> i32)(...)`, with an owned `b` passed bare to the `&` parameter: accepted, and E0914 with the two members swapped.
- `f := T.val` as a value, with a method of the type's own and a trait's of that name: `Failed to evaluate`, in one order.

**Workaround (v0.2.99 and before):** write the member that is called before the one that calls it. It does not help two members that call each other: give one of them a name that no trait of the type has.

## Root cause

A member of an impl that is not registered yet was evaluated early only when the lookup found nothing of that name (`force_in_flight_field`, `src/evaluator/values/impl.yo`), or when what it found was the member of another instance of the same trait (`in_flight_instance_members`). The member of any other trait that was registered already answered the lookup. An impl further down the module was asked, too, only after a miss. And a read through the type's name, `T.val`, had lookups of its own, which asked the generic impls before the type.

## Fix

A lookup knows the candidates before it answers:

- `in_flight_instance_members` gives the type's own member of the impl being evaluated, and otherwise the member of its trait entry beside the other traits'.
- `force_members_declared_later` (`src/evaluator/context.yo`) evaluates the impls and derives of the type that declare the name further down the module. What it leaves out stands in `plans/reference/LAZY_TOPLEVEL_BINDINGS.md` §4.4.
- `_member_at_hand` (`src/evaluator/exprs/property-access.yo`) does both for a read through the type's name, and the type's registered method comes before a generic impl's.
- An `impl` with several parts, own members or trait entries, is an impl for each part (`module_statements`, `src/evaluator/context.yo`), so their order is the order of impls.

In the body of a function, statements are evaluated in their order, and two `impl`s of one type there are two statements: a call in the first does not know the second. Inside one `impl` the order does not matter there either.

A program that depended on the order changes: a call that took a trait's method takes the type's own, and one that took the first of two traits' is E0616.

## Test

`tests/member-order.test.yo` has each shape in every order of its parts. `tests/cli-cases/check-the-order-of-members-and-the-ambiguous-call` has the E0616 and the E0914 in both orders.
