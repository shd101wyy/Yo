# A generic function's contract clause cannot name its type parameter: `size_of(T)` in an `ensures` is E0401

**Severity:** S2 — a valid contract is dropped: a generic function whose `ensures` names `T` (`size_of(T)`,
`align_of(T)`) gets no written spec, so under D11a it fails `yo check` in any package whose baseline does not
name it.

- Filed: 2026-12-21, by lane `v91-arena-std`: `std/heap/bump.yo`'s `Arena.alloc` could not state that its
  result is aligned to `align_of(T)`; its clause states that the result lies in the arena's newest chunk
  instead.
- Status: fixed in v0.2.92, with
  `2026-12-22-a-contract-clause-naming-an-imported-constant-is-resolved-in-the-callers-scope.md` (one cause).
  Present on develop `425e1e8ea3`; the `requires` form was new in v0.2.91.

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

## Root cause

Two environments a clause was evaluated in lacked the binders:

- At a call, `_contract_instance` (`src/evaluator/builtins/contracts.yo`) evaluated the callee's clauses in the
  **caller's** environment. The instance a call makes closes over the binders it fixes, but its captures were not
  read. A `requires` that fails to evaluate is an error there, and an `ensures` that fails is dropped: the hard form
  and the soft form.
- At the definition, the proving pass bound the parameters and the result label only.

## Fix

- A call evaluates a clause in the callee's own scope, its captures, which hold an instance's type and value binders;
  `_bind_callee_binders` adds the origin binders and any binder the call leaves open. `Self` is the callee's.
- The definition's pass binds what the body's binder binds beside the parameters (`_bind_signature_binders`,
  `src/evaluator/calls/function-type.yo`): `generic(...)` binders, the enclosing `impl`'s, and `comptime(T) : Type`
  parameters. The last form was refused at the definition with E0926 (``T is a reference (`&Type`)``).

A clause that names a binder is still outside the verifier's subset where `size_of(T)` is: the contract is checked at
run time.

## Verification

`tests/cli-cases/check-and-run-a-clause-naming-a-generic-binder`: value and type binders of a function and of an
`impl`, `Self`, an origin binder, `comptime` parameters and a bound's member, checked, compiled and run. It fails
before the fix (E0926; E0401 without that row).

`Arena.alloc` can state its result's alignment now; that clause is not added here.
