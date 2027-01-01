# A method of the payload, named on the `Arc` in a generic body, is E1301 instead of E0623

**Severity:** S3 — a wrong program gets an internal compiler error, where the same program outside a generic body gets a message with a repair.

- Filed: 2027-01-02, found by the crossed set of `issues/fixed/2027-01-01-a-mut-self-method-through-an-arc-of-dyn-writes-in-safe-code.md`.
- Seen with `try/v100` at ec36cca1ee.

## Reproducer

```yo
Tr :: trait(bump : (fn(self : &Self) -> i64));
P :: struct(n : i64);
impl(P, Tr(bump : (self -> self.n)));
f :: (fn(generic(T : Type), h : &Arc(T), where(T <: Tr)) -> i64)(h.*.bump());
main :: (fn() -> unit)({
  a := Arc.new(P(n : i64(1)));
  _x := f(&a);
});
export(main);
```

```text
error[E1301]: internal compiler error: `bump` in a generic body: the receiver has type `Arc(P)`, 0 reference(s) above the type parameter `T`, which is `P` here. This is a bug in the Yo compiler, not in your program.
  --> gen6.yo:4:70
```

`h.*` is the handle, and `h.*.*` is the payload that has the method. `h.bump()` in the same body is E0623 with
"write `h.*.*.bump(...)`", and so is `h.*.bump()` wanted to be.

## Root cause

Not traced. The body of a generic function is checked at its definition, and a call of a bound's method is rewritten for the
receiver's references above `T`; an `Arc` above `T` is not a reference, and the rewrite counts zero of them.
The member lookup, which has the E0623, is not asked.
