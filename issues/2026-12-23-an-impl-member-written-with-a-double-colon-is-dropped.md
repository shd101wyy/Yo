# An `impl` member written with `::` is dropped without an error

**Severity:** S3: the member does not exist, its value is never evaluated, and only a later use fails, with E0406.

Found 2026-12-23 by lane v93-self-in-field-default.

## Reproducer

```yo
H :: struct(x : u64);
impl(H, WIDTH :: usize(7), broken :: nosuch(usize(1)));
main :: (fn() -> unit)({});
export(main);
```

`yo check` accepts it, unbound `nosuch` included. `H.WIDTH` is then `error[E0406]: No member "WIDTH" on the type H`.
The right form is `WIDTH : usize(7)`.

## Root cause

`impl` (`src/evaluator/values/impl.yo`) takes a `name : value` pair as a member and every other call as a trait with its
members, so `WIDTH :: usize(7)` is read as a trait called `::`. No trait has that name (`_try_lookup_trait_type` answers
`.None`) and nothing reports it. It should be an error at the member that names the `:` form.
