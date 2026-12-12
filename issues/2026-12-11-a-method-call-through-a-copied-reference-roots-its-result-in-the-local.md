# A method call through a copied reference roots its result in the local, not in the reference's origin

**Severity:** S3 — a sound program is rejected (E0912), and a helper function that names the origin is the
workaround. It is what `std/error`'s `ErrorChain.next` works around (`_source_of`).

- Filed: 2026-12-11 by the `v88-p14` lane (STD_RUST_ALIGNMENT P-4 row 14, the lending `error_chain`).
- Reproduces with the v0.2.87 seed over the tree std.

## Reproducer

`tmp/fixme.yo`:

```yo
{ String } :: import("std/string");
Holder :: struct(s : String);
impl(Holder, name : (fn(self : &Self) -> &String)(&self.s));
Walk :: (fn(comptime(p) : Origin) -> comptime(Type))(struct(_cur : Option(&(Holder, p)), _out : Option(&(String, p))));
step :: (fn(generic(p : Origin), w : &mut Walk(p)) -> unit)(
  match(
    w._cur,
    .Some(cur) => {
      w._out = .Some(cur.name());
    },
    .None => ()
  )
);
start :: (fn(h : &Holder) -> Walk(h))(Walk(h)(_cur : .Some(h), _out : .None));
main :: (fn() -> unit)({
  h := Holder(s : String.from("a"));
  mut(w) := start(&h);
  step(&mut w);
  ()
});
export(main);
```

```text
$ yo check tmp/fixme.yo
error[E0912]: Cannot store a reference to the local `cur` through `w`: `w`'s pointee belongs to the caller and outlives this call, while the origin names a local of this function, whose storage ends with the body.
 --> tmp/fixme.yo:9:16
help: store an owned value instead, or a reference the caller passed in
```

## Root cause

Not traced to a line. `cur` is a copy of a `&(Holder, p)`; `cur.name()` lends `self : &Self` from the place `cur.*`,
whose origin is `p`, so the elided result origin is `p`. The checker roots the result at the binding `cur` (the
holder of the reference) instead of at the place it points to. Binding the payload with `match(&w._cur, ...)`
gives E0911 the same way. Calling a function that names the origin,
`_name_of :: (fn(generic(p : Origin), h : &(Holder, p)) -> &(String, p))(&h.name())`, is accepted.

## Fix

Give a projection call whose receiver is a reference-typed local the origin of that reference's type, not the
local. A test in `tests/origins/` stores `cur.name()` through `w` (accepted) and still rejects a store of a
reference to `cur` itself.
