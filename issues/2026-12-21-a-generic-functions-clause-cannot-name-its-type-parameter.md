# A generic function's contract clause cannot name its type parameter: `size_of(T)` in an `ensures` is E0401

**Severity:** S2 — a valid contract is dropped: a generic function whose `ensures` names `T` (`size_of(T)`,
`align_of(T)`) gets no written spec, so under D11a it fails `yo check` in any package whose baseline does not
name it.

- Filed: 2026-12-21, by lane `v91-arena-std`: `std/heap/bump.yo`'s `Arena.alloc` could not state that its
  result is aligned to `align_of(T)`; its clause states that the result lies in the arena's newest chunk
  instead.
- Status: open. Present on develop `425e1e8ea3`; the `requires` form is new in v0.2.91. The fix is lane
  `v0292/clause-scope`.

## Reproducer

```yo
g :: (fn(generic(T : Type), x : T, ensures(r == size_of(T))) -> (r : usize))(size_of(T));
main :: (fn() -> unit)({
  _n := g(i32(1));
});
export(main);
```

`yo check` (outside a package, so the missing spec is not an error) reports:

```text
  checked  fn@gq.yo:0 [verify+] — its contract is asserted at run time; the body is outside the verifiable subset: a contract clause does not evaluate at the function's own types, so it cannot be proved: error[E0401]: Variable "T" not found.
  --> gq.yo:1:57
  |
1 | g :: (fn(generic(T : Type), x : T, ensures(r == size_of(T))) -> (r : usize))(size_of(T));
  |                                                         ^
```

Inside a package the same function is `error: g has no written spec` (D11a).

## In a `requires` it is a hard error since v0.2.91

A `requires` that names a binder is refused at each call, by `yo check` and by `yo compile`. v0.2.90 checks,
compiles and runs the same programs, so this form is a regression of v0.2.91:

```yo
{ assert } :: import("std/assert");
at :: (fn(generic(N : usize), a : &Array(i32, N), i : usize, requires(i < N)) -> i32)(a(i));
main :: (fn() -> unit)({
  (a : Array(i32, usize(3))) = [i32(7), i32(8), i32(9)];
  r := at(&a, usize(1));
  assert(r == i32(8), "bad");
});
export(main);
```

```text
error[E0401]: Variable "N" not found.
```

`requires(size_of(T) <= usize(4))` over `generic(T : Type)` gives the same error for `T`, and so does a method of
`impl(generic(T : Type), Cell(T), …)` whose `requires` names `T`. The `ensures` form above is still accepted on both.

Two workarounds were run on both versions: a clause over the arguments (`requires(i < a.len())`), and an `assert` in
the body.

## Root cause (not yet traced to a line)

The clause is evaluated at the function's own types (VERDICTS-114 F3) in an environment that binds the
parameters and the result but not the `generic(...)` type parameters, so `T` is unbound. A clause that reaches
`T` only through a parameter's type (`__yo_slice_len(r) == n` on `r : &mut [T]`) evaluates.

## Fix and test

Bind the function's type parameters, as their own abstract types, in the clause environment. Test: the
reproducer reports the clause (runtime-checked or proved) in `tests/spec/`, and `Arena.alloc` can state
alignment.
