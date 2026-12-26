# An `impl` member written with `::` is dropped without an error

**Severity:** S1 (filed as S3; raised 2026-12-25): inside a trait entry the written member is left out and the trait's
default runs in its place, with no diagnostic.

**Status:** FIXED in v0.2.95. Found 2026-12-23 by lane v93-self-in-field-default.

## Reproducer

```yo
H :: struct(x : u64);
impl(H, WIDTH :: usize(7), broken :: nosuch(usize(1)));
main :: (fn() -> unit)({});
export(main);
```

`yo check` accepts it, unbound `nosuch` included. `H.WIDTH` is then `error[E0406]: No member "WIDTH" on the type H`.
The right form is `WIDTH : usize(7)`.

Inside a trait entry it is worse, because the trait may have a default (measured with v0.2.93):

```yo
{ println } :: import("std/fmt");
H :: struct(x : u64);
T1 :: trait((n : (fn(self : &Self) -> i32)) ?= (self -> i32(1)));
impl(H, T1(n :: (fn(self : &Self) -> i32)(i32(2))));
main :: (fn() -> unit)({
  h := H(x : u64(1));
  println(h.n()); // printed 1
});
export(main);
```

Everything else that is no member, trait entry or clause was left out the same way, in a plain and in a generic `impl`:

| Written | Then |
| --- | --- |
| `name := value`, `name = value` | the member did not exist, or the default ran |
| `impl(H, T1)`, `impl(H, Conv(i32))` | nothing was implemented |
| `impl(H, H(n : i32(2)))`, `impl(H, !(H))` | nothing: `H` is no trait |
| `T1((fn(self : &Self) -> i32)(i32(2)))` | the default ran |
| `T1(n : a, n : b)`; `n : a, n : b` in a generic `impl` | `b` was left out |
| a member the trait does not declare, in a generic `impl` | the member was left out (a plain `impl` reported it) |
| `impl(H, where(H <: M), …)` | the clause was not judged |

## Root cause

`impl` (`src/evaluator/values/impl.yo`) takes a `name : value` pair as a member and every other call as a trait with its
members, so `WIDTH :: usize(7)` is read as a trait called `::`. No trait has that name (`_try_lookup_trait_type` answers
`.None`) and nothing reports it. It should be an error at the member that names the `:` form.

## Fix

`_check_impl_arguments` reads the arguments of every `impl` before anything is evaluated, and `_impl_entry_trait` each
trait entry (`src/evaluator/values/impl.yo`). An argument that no part of the `impl` reads is E0640, at that argument,
with the form to write. The generic path checks a member's name against the trait as the plain one does (E0602). A
`where(...)` needs type parameters to bound, so it is E0640 on an `impl` without `generic(...)`.

## Tests

`tests/impl-arguments.test.yo`: each row above, in a plain and in a generic `impl`, and the accepted forms beside them.
