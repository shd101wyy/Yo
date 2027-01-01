# `see(&a.into_b(), n)` is E0910: the lend of a consuming method's result is taken for a lend of the receiver

**Severity:** S2

A right program is refused. Found on v0.2.94 with `see(&handle.await(), n)`, where `handle` is a `JoinHandle`.

```yo
A :: struct(n : Rc(i32));
B :: struct(n : Rc(i32));
impl(A, into_b : (fn(self : Self) -> B)(B(n : Rc(i32).new(self.n.*))));
into_b :: (fn(a : A) -> B)(B(n : Rc(i32).new(a.n.*)));
see :: (fn(b : &B, n : i32) -> i32)(b.n.* + n);
main :: (fn() -> unit)({
  a := A(n : Rc(i32).new(i32(1)));
  _x := see(&a.into_b(), i32(2));
});
export(main);
```

```
error[E0910]: This argument moves `a`, which an earlier argument of the same call lends to it (`&(a.into_b())`): the arguments are evaluated in order, so the callee would read and write a place whose value was already moved out and dropped.
```

`&` lends the temporary that holds the `B`, not `a`. The call form of the same program, `see(&into_b(a), i32(2))`, is accepted, and so is
`b := a.into_b(); see(&b, i32(2))`.

## Cause

Not traced. The place that `&(a.into_b())` lends is read as `a`, the receiver, although the method takes `self` by value and its
result is a new value; and the argument that moves `a` is compared with itself, since there is no other.

## Fix

Fixed in v0.2.100: the rule was the tree borrow checker's, which is deleted. The loan-facts pass reads the lowered body, where the result of the call is a local of its own.

Test: `tests/local-borrows.test.yo`, "a lend of what a consuming call returns".
