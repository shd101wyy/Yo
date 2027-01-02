# A `Dyn` calls the member of another impl of the same generic trait

**Severity:** S1: a program without `unsafe` reads an `i32` as a `String`.

Found 2027-01-02 on `v02100/dyn-entry-origins`; v0.2.99 has it too.

```yo
{ println } :: import("std/fmt");
{ String } :: import("std/string");
Sink :: (fn(comptime(T) : Type) -> comptime(Trait))(trait(take : (fn(self : &Self, v : T) -> unit)));
Two :: struct(n : i32);
impl(Two, Sink(&(String, static))(take : ((self, v) -> println(`string ${v.len()} ${v.*}`))));
impl(generic(q : Origin), Two, Sink(&(i32, q))(take : ((self, v) -> println(`i32 ${v.*}`))));
feed :: (fn(generic(q : Origin), s : &Dyn(Sink(&(i32, q))), v : &(i32, q)) -> unit)(s.take(v));
main :: (fn() -> unit)({
  t := Two(i32(1));
  x := i32(3);
  feed(dyn(&t), &x);
});
export(main);
```

It is accepted, and the vtable of `Dyn(Sink(&(i32, q)))` holds the member of the impl for `&(String, static)`:

```text
ERROR: AddressSanitizer: stack-buffer-overflow
READ of size 24
```

`Two` has the trait for two arguments, by an impl with no binder and by one over an origin. The `Dyn` is over the second, and the wrapper calls the first, with a cast of the argument. Where the cast is no C (`Sink(i32)` beside `Sink(Option(&(i32, q)))`) the C compiler refuses the right program. Where the member does not mention the argument, the wrong function runs and nothing shows it.

## Where the wrong member came from

- **`dyn(...)`** (`_resolve_dyn_trait_values`, values/dyn.yo) took the member with the trait's id, and else ANY member of the type with that name. An id is made at each place that writes `Sink(&(i32, q))`, so it seldom matched, and the next step was not asked about the trait either. So a `Dyn(Nb)` also got the member of a trait `Na` that has one of the same name.
- **A bound in a generic body** (`s.tag()` with `S <: Tag(A)`): `_trait_ids_of_entries` (calls/function.yo) and the lookup after it (env.yo) took each instance of the trait's constructor for the bound's.
- `(T <: Trait).member` and the calls through the concrete type gave the right member or an error.

## Fix

One question, `same_trait` (types/trait-in-env.yo): the constructor and the arguments of the two are the same, without their origins, as E0612 has it. Every one of these lookups asks it. For a generic impl `candidates_of_trait` (values/impl.yo) does, over the candidates of `find_trait_methods_from_generic_impls`, which binds what only the trait's arguments name. Two that answer one `Dyn` are E0616. Nothing falls back to the name alone.

`(T <: Tag(&(i32, static))).tag(x)` by an impl over an origin was E1301 ("nothing resolves the member") and works now.

Tests: `tests/trait-instance-dispatch.test.yo`, with the impls in both orders.
