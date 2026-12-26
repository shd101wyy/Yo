# A lambda member of a generic impl must use the trait's parameter names

**Severity:** S2: a valid program is refused with E0401.

- Filed: 2026-12-26 by lane impl-resolution. Seen on a compiler of `develop` 7c281c71f9. Open.

## Reproducer

```yo
Pr :: trait(pr : (fn(self : &Self, other : i32) -> i32));
P :: struct(v : i32);
impl(P, Pr(pr : ((me, n) -> (me.v + n))));
G :: (fn(comptime(V) : Type) -> comptime(Type))(struct(v : V));
impl(generic(T : Type), G(T), Pr(pr : ((me, n) -> n)));
```

The `impl` for `P` is accepted. The generic one is refused:

```text
error[E0401]: Variable "n" not found.
```

With `(self, other) -> other`, the trait's names, it is accepted.

## Root cause

Not looked into. The body of the member appears to be evaluated with the parameters of the trait's signature in scope, not with the lambda's own.

## Workaround

Use the trait's parameter names, or write the member with its own signature, `(fn(me : &Self, n : i32) -> i32)(n)`.
