# A generic `Iterator` impl that spells its associated type `Item := T` is accepted at the impl and then reported as not implementing `Iterator` at the call

**Severity:** S3 — a generic trait impl with an associated type written `:=` instead of `:` is not diagnosed where it is written (the concrete-impl path does diagnose it), and the mistake surfaces later as a misleading E0602 at a use (`Type Split(origin(s)) does not implement required trait Iterator`).

- Filed: 2026-12-18 from the N2 study (§5 item 4), lane `v91-strings`.
- Status: open (still failing on the merged stage 1 `yo-merged`, 2026-12-19). Reproduced on the v0.2.90 seed and on a stage 1 of `f40e838006` with this tree's std.

## Reproducer

`tmp/fixme.yo` (generic impl; accepted at the impl, E0602 at `.map`):

```yo
{ String } :: import("std/string");
Split :: (fn(comptime(p) : Origin) -> comptime(Type))(struct(rest : &(str, p), done : bool));
impl(
  generic(p : Origin),
  Split(p),
  Iterator(
    Item := &(str, p),
    next : (fn(self : &mut Self) -> Option(&(str, p)))({
      if(self.done, {
        return(.None);
      });
      self.done = true;
      .Some(self.rest)
    })
  )
);
main :: (fn() -> unit)({
  s := String.from("abc");
  n := Split(s)(rest : s.as_str(), done : false).map(q => q.len()).count();
});
export(main);
```

```text
error[E0602]: Type Split(origin(s)) does not implement required trait Iterator.
      --> tmp/fixme.yo:14:49
      |
   14 |   n := Split(s)(rest : s.as_str(), done : false).map(q => q.len()).count();
      |                                                 ^
```

The concrete-impl spelling is diagnosed at the impl:

```yo
Ctr :: struct(i : i32);
impl(
  Ctr,
  Iterator(
    Item := i32,
    next : (fn(self : &mut Self) -> Option(i32))({ .None })
  )
);
```

```text
error[E0602]: Type "Ctr" does not implement required trait "Iterator": member "Item" is not provided and has no default
  --> tmp/fixme.yo:3:11
  |
3 | impl(Ctr, Iterator(
  |           ^^^^^^^^
```

The same generic impl with `Item : &(str, p)` compiles and `.map` works.

## Root cause

An associated type is provided in an `impl` with `:` (`Item : T`); `Item := T` is a trait-constructor argument form that builds no member. The concrete-impl registration (`src/evaluator/values/impl.yo:8216`, the `d_provided` loop) scans `method_exprs` by label and rejects a missing non-default member, producing the E0602 at the impl. The generic-impl registration's member loop (`impl.yo:7515`, `g_method_names` / `gd_provided`) only looks for `is_function_type(&gd_ty)` fields: it fills `?=` defaults for functions and never checks an associated-type member that is absent, so the `impl` registers with `Item` unbound. The trait check then fails at the first call that needs `Iterator(Item := A)`.

## Fix direction

Apply the same provided-member check to generic impls as to concrete ones: for a trait field that is an associated type (`is_type_hierarchy_type` / not a function type) with no matching `g_method_names` entry, report the E0602 at the impl (`Type "<receiver pattern>" does not implement required trait "<trait>": member "Item" is not provided and has no default`). Also consider rejecting `:=` as a member spelling in `impl` with a hint to write `:`.
