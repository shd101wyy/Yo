# A local copied from a `&str` field or parameter roots its origin at the local, not the referent

**Severity:** S2 — valid iterator and view code that copies the borrowed string to a local (`r := self.rest`, where `rest : &(str, p)`; `r := t` for a `&str` parameter `t`) is rejected with E0912 when the local is sliced or returned, although returning `t` itself or reading `self.rest` directly is accepted.

- Filed: 2026-12-18 from the N2 study (`plans/backlog/STD_RUST_ALIGNMENT.md` P-3, study §5 item 2), lane `v91-strings`.
- Status: fixed in v0.2.100.

## Reproducer

`tmp/fixme.yo`:

```yo
{ String } :: import("std/string");
Split :: (fn(comptime(p) : Origin) -> comptime(Type))(struct(rest : &(str, p), done : bool));
impl(
  generic(p : Origin),
  Split(p),
  Iterator(
    Item : &(str, p),
    next : (fn(self : &mut Self) -> Option(&(str, p)))({
      if(self.done, {
        return(.None);
      });
      r := self.rest;
      if(r.len() > usize(1), {
        head := &r(usize(0) .. usize(1));
        self.rest = &r(usize(1) .. r.len());
        return(.Some(head));
      });
      self.done = true;
      .Some(r)
    })
  )
);
main :: (fn() -> unit)({
  s := String.from("abc");
  for(Split(s)(rest : s.as_str(), done : false), part => {});
});
export(main);
```

```text
error[E0912]: Cannot return a value holding `r`: the origin names a local of this function, and a result may name only origin parameters or reference-typed parameters' places.
   --> tmp/fixme.yo:11:14
   |
11 |       return(.Some(head));
   |              ^
```

With the `self.rest = &r(...)` line removed, the error is on the store:
`error[E0912]: Cannot store a reference to the local r through self: self's pointee belongs to the caller and outlives this call, while the origin names a local of this function, whose storage ends with the body.`

The direct forms check: `head := &self.rest(0 .. 1)` and `sub(self.rest, 0, 1)` are accepted.

## Root cause

`origin_of(r)` for the binding `r` resolves through `_origin_of_into`'s atom arm: a reference binding's loan is read from `_holder_roots_into` / `g_ref_payload_held`. `r := self.rest` (`reference_field_binds_reference` / `field_read_binds_reference` at `src/evaluator/exprs/initialization-assignment.yo:3050`) is a plain `:=` binding whose RHS is a field read of a reference field. `bind()` (`src/evaluator/utils.yo:13600`) calls `origin_of(rhs)` — for the field read `self.rest`, the atom arm's R-DEREF/R-FIELD path sees `self.rest` as a place rooted at the parameter `self`, with NO origin entries because `self` is a reference parameter whose pointee is `&(str, p)` (a struct holding a `&(str, p)` — `origin_of` returns the field's spelled origins only when the field is `&(str, p)`: the field's own type here IS a reference `&(str, p)`). In `r := s.rest`'s trace the field read `origin_of` returns `[s(imm)]` for a `S` parameter (`S :: struct(rest : &str)`), so the binding's loan registers the place `s`, i.e. `r`'s loan is rooted at the `S` parameter `s`, which is right when `S` is an owned struct holding the reference.

The failing case is the difference between `S` (a struct parameter whose field is `&str`) and `Split(p)` where the struct's `rest : &(str, p)` carries a spelled origin parameter `p`. In `Split(p)`, the field type is `&(str, p)`: `origin_of(self.rest)` yields no root (the origin parameter `p` is the caller's storage, outside this function), so `bind(r)` registers no loan at all (trace: `[n2b] bind r: roots=[]`). `r` is therefore a reference binding with an empty loan table; `_projection_root_error` / `return_check` then judge a lend or slice of `r` as a place rooted at the local `r`, E0912.

Wait — the base `S(rest : &str)` case also returns `[s(imm)]`? For `S`, `rest : &str` has no origin parameter (elided → origin of `&str` in a struct field is `&(str, static)`-ish? Actually a struct field `&str` in a non-parameterized struct keeps an elided origin which names the receiver `s`), so the loan is rooted at `s`. For `Split(p)` the origin is spelled `p`, an origin parameter (caller's storage), so `origin_of` records nothing and `r` appears rooted at itself.

## Fix direction

`origin_of` for a reference binding with no registered places should carry the origin the binding's slot type spells (the caller's place, `p`), not fall back to the local's own place: `_origin_push_place(&stripped, ...)` at the end of the atom arm of `_origin_of_into` (`src/evaluator/utils.yo:12389`) pushes the local `r` whenever `out` is empty and the variable is not a parameter or bound holder. A reference binding whose loan table is empty but whose declared type carries an origin parameter should push no local place (so `return_check`/`_projection_root_error` treat it as the caller's storage, as `t` is).

## Fix

Fixed in v0.2.100. The refusal was the tree borrow checker's, which is deleted; the loan-facts pass accepts the program, and it runs clean under the address sanitizer.

Test: `tests/origins/accepted/a-local-copied-from-a-str-field-roots-its-origin-at-the-local.yo` (`scripts/origins-unsound.sh`).
