# An inherent constant that is computed from a number parameter of its impl is refused

**Severity:** S2: a valid program is refused, with a wrong reason. The same constant in a trait impl is accepted.

**Status:** OPEN. Found 2027-01-01 by the prover's fourth reader; the v0.2.100 branch does it.

## Reproducer

```yo
Buf :: (fn(comptime(N) : usize) -> comptime(Type))(struct(d : Array(u8, N)));
impl(generic(N : usize), Buf(N), LAST : (N - usize(1)));
main :: (fn() -> unit)(());
export(main);
```

```
error[E0610]: No matching call found for operator "-" with receiver type "Type"
 --> last.yo:2:44
```

`CAP : N` is accepted, and so is `impl(generic(N : usize), Buf(N), Caps(LAST : (N - usize(1))))` with `Caps :: trait(LAST : usize)`.

**Workaround:** declare a trait with the constant and implement that.

## Cause

A constant of a generic impl that reads a parameter is kept as a compile-time function, which each read runs (`src/evaluator/values/impl-constant.yo`, `issues/fixed/2027-01-01-a-constant-of-a-generic-impl-that-reads-its-parameter-has-no-value.md`). That function needs the type of its result. A trait declares it; without a trait the type is that of the expression, and the expression is evaluated with `N` still a type variable of kind `Type`.
