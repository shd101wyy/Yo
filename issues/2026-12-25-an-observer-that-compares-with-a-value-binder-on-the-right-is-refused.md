# An observer whose body has an `impl`'s value binder as a right operand is refused

**Severity:** S3 — a valid program is refused with E0601; the operands swapped compile.

Reproducer: `issues/repros/an-observer-compares-with-a-value-binder-on-the-right.yo`.

```yo
At :: trait(
  has : (fn(self : &Self, idx : &usize) -> bool),
  at : (fn(self : &Self, idx : usize, requires(self.has(&idx), "out")) -> i32)
);
impl(
  generic(T : Type, N : usize),
  Array(T, N),
  At(has : (fn(self : &Self, idx : &usize) -> bool)(idx.* < N), at : (fn(self : &Self, idx : usize) -> i32)(i32(idx)))
);
```

```
error[E0601]: Cannot unify incompatible types: "usize" and "Type"
```

The caret is on `N`. v0.2.93 and the compiler of develop c2f48fc317 with
`v0294/generic-trait-instance`'s first commit both refuse it. No call is needed.

| Body of `has` | Clause of `at` | Result |
| --- | --- | --- |
| `idx.* < N`, `idx.* == N` | `requires(self.has(&idx))` | E0601 |
| `N > idx.*`, `N == idx.*` | the same | compiles, and the check is right |
| `idx.* < usize(N)`, `idx.* < (N + usize(0))` | the same | compiles |
| `idx.* < N` | none, or `requires(true)` | compiles |

So it is the clause that brings the body in at the definition, and there the
binder `N` as an argument has the type `Type`. Where that evaluation loses the
binder's type has not been traced.

std's `has_index` of `Array(T, N)` (`std/prelude.yo`) is written `N > idx.*`
for this reason.
