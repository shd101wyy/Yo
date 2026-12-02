# A struct parameter stores one reference field through another, and an inline constructor's `&mut` field takes no write-back

**Severity:** S1 — a safe program passes `yo check`, compiles, and reads a dead stack slot (ASan: stack-use-after-scope). No `unsafe`, no raw pointer, no `assumed`.

- Filed: 2026-12-01. Source: GitHub #2215 (the audit of `plans/backlog/COROUTINES.md`), Finding 2. No coroutine
  syntax is involved; it contradicts COROUTINES §3's exit-table row 6, which relies on both rules below.
- Seen on: a develop-built binary (`yo 0.2.82`, develop `14edb7950`, the tree's std), 2026-12-01.
- Related, fixed: `issues/fixed/2026-11-29-a-spelled-origin-holder-lent-mut-to-a-callee-that-stores-does-not-freeze-the-lent-place.md`
  (#2191: the write-back for a `&mut` parameter and for a `&mut` nested in a by-value parameter, fed by the call's
  OTHER arguments).

Two defects.

## (a) A store between two reference fields of one parameter is not checked

`tests/origins/unsound/byvalue-struct-cross-field-store.yo`:

```yo
{ println } :: import("std/fmt");
{ ArrayList } :: import("std/collections/array-list");
Feed :: struct(world : &ArrayList(i64), out : &mut Option(&ArrayList(i64)));
stash :: (fn(arg : Feed) -> unit)({
  arg.out.* = .Some(arg.world);
});
feed_once :: (fn(seen : &mut Option(&ArrayList(i64))) -> unit)({
  mut(w) := ArrayList(i64).new();
  w.push(i64(77));
  w.push(i64(88));
  stash(Feed(world : &w, out : seen));
});
main :: (fn() -> unit)({
  mut(seen) := Option(&ArrayList(i64)).None;
  feed_once(&mut seen);
  match(seen, .Some(r) => println(`dangling elem: ${r(usize(0))}`), .None => println(`none`));
});
export(main);
```

`yo check` says `evaluator OK`; the ASan build reports `stack-use-after-scope` reading `w`. The same store between
two PARAMETERS (`world : &ArrayList(i64), out : &mut Option(&ArrayList(i64))`) is E0923, as O2 says: each elided `&`
is its own origin, a struct field's included. Also accepted: the same store with `Feed2(p, q)` spelling two origins
(`byvalue-struct-cross-field-store-spelled-distinct`) and through `s : &mut Feed`
(`mut-param-struct-cross-field-store`; that binary indexes out of bounds through the dangling reference).

Root cause: the written place `arg.out.*` is the caller's, reached through the reference field `out`. `origin_of`
gives a by-value parameter no root, so `store_through_mut_join` found no target, and the fallback
`place_write_join(arg, …)` judged the store against `arg`'s WHOLE declared type: holder names `{arg#v1}` (the one
hidden origin `rigid_param_slot` gives a nominal per occurrence) against the value's `{arg#v1}`. No check compared
the field the value reads with the field the store goes through.

## (b) An inline constructor's `&mut` field takes no write-back

`tests/origins/unsound/inline-ctor-spelled-holder-write-back.yo`:

```yo
{ println } :: import("std/fmt");
{ ArrayList } :: import("std/collections/array-list");
Feed :: (fn(comptime(z) : Origin) -> comptime(Type))(
  struct(world : &(ArrayList(i64), z), out : &mut Option(&(ArrayList(i64), z)))
);
stash :: (fn(generic(p : Origin), arg : Feed(p)) -> unit)({
  arg.out.* = .Some(arg.world);
});
main :: (fn() -> unit)({
  mut(seen) := Option(&ArrayList(i64)).None;
  {
    mut(w) := ArrayList(i64).new();
    w.push(i64(77));
    w.push(i64(88));
    stash(Feed(w)(world : &w, out : &mut seen));
  };
  match(seen, .Some(r) => println(`dangling elem: ${r(usize(0))}`), .None => println(`none`));
});
export(main);
```

`stash` is legal: `Feed(p)` types both fields over one origin. `yo check` says `evaluator OK`; ASan reports
`stack-use-after-scope`. After the call `seen` may hold `w` (O3-3), so the read of `seen` after `w`'s block must be
E0911.

Root cause: `lend_through`'s arm for a `&mut` nested in a by-value argument (#2191, audit A24) solves what the
callee may store through it from the call's OTHER arguments (`_lend_through_solve` skips the argument itself). Here
the stored value is a sibling field of the same argument, so the solved set was empty (`YO_DEBUG_N2B`:
`lend-through nested &mut in Feed(w)(world : &(w), out : &mut(seen)): solved=[] targets=[w(imm), seen(mut)]`) and
`seen` kept its empty flow set.

## Fix

- (a) `param_field_reference_store_check` (`src/evaluator/utils.yo`, called from the place-write join in
  `src/evaluator/exprs/assignment.yo`): a write through a reference reached from a field of a parameter
  (`arg.out.*`, `s.out.*`) is checked position by position. The parameter's declared slot names each elided origin
  by where it is written (`arg#@.out*<0>'`, `arg#@.world'`); spelled ones resolve through the constructor's
  arguments. The value's names come from `origin_of` and from each parameter read in it, projected by the part it
  reads; a name the written place does not hold is E0923 (a body local is E0912). The message names both sides by
  position: "the value holds the origin of `arg.world`, and `arg.out` points only into an origin inside
  `arg.out.*`".
- (b) `lend_through`'s nested-`&mut` arm also solves the stores a callee may make from the argument's own sibling
  fields (`_lend_through_sibling_solve`, `src/evaluator/calls/function.yo`): for an inline constructor, the `origin_of`
  of each field argument whose declared type names an origin the `&mut` field's pointee names; for any other
  argument, its non-`&mut` roots. `seen` then carries `w`, and the read after `w`'s block is E0911.

## Test

`tests/origins/unsound/` (G-B, `scripts/origins-unsound.sh`), each accepted before the fix:

- (a): `byvalue-struct-cross-field-store`, `byvalue-struct-cross-field-store-spelled-distinct`,
  `mut-param-struct-cross-field-store`, `mut-param-struct-cross-field-store-spelled-distinct`: E0923, with the
  positive twin `mut-param-struct-cross-field-store-spelled-pos` (one spelled origin for both fields).
- (b): `inline-ctor-spelled-holder-write-back` (E0911 at the read after the block) and
  `inline-ctor-spelled-holder-write-back-write` (E0911 at a push to `w` while `seen` is live), with the positive
  twin `inline-ctor-spelled-holder-write-back-pos` (the spelled `stash` itself stays legal).
