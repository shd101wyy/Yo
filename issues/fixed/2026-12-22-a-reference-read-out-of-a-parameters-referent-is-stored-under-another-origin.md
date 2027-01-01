# A reference read out of a parameter's referent is stored under another origin

**Severity:** S1 — `yo check` accepts a function that stores a reference of origin `q` into storage declared over an unrelated origin `p`. The caller trusts the signature, so the stored reference outlives what it points into: the reproducer is a stack-use-after-scope under ASan, in safe code.

**Status:** Fixed in v0.2.96: the loan-facts pass decides (`plans/backlog/LOAN_FACTS_PASS.md` §8.5, item 2) and refuses it. Tests: `tests/origins/facts/review/sr-param-origin-field-method-result.yo` (E0923).

**Found:** 2026-12-22, by lane `v91-fix-k1-origins` while probing H2's exemption for a read through a reference parameter. It predates the lane: the v0.2.90 seed and H2's stage 1 (`66bf555783`, develop `9b0d753442` merged) both accept it.

## Reproducer

`issues/repros/2026-12-22-a-reference-read-out-of-a-parameters-referent-is-stored-under-another-origin.yo`, in short:

```yo ignore
_put :: (fn(generic(p : Origin, q : Origin), a : &mut&(ArrayList(i32), p), b : &mut&(ArrayList(i32), q)) -> unit)({
  a.* = &b.*.*;
});
```

`main` calls it with an `o` that outlives the block and an `r := &xs` of a block-local list, then reads `o`. Compiled with `--sanitize address`:

```text
==43059==ERROR: AddressSanitizer: stack-use-after-scope on address 0x7bffb36ff068 at pc 0x5555556cd0c1 bp 0x7bfff3ffecd0 sp 0x7bfff3ffecc8
READ of size 8 at 0x7bffb36ff068 thread T1
```

The wrapped form is accepted too: `a.* = .Some(b.*)` with `a : &mut(Option(&(ArrayList(i32), p)))`. Its later read aborts with "ArrayList: index out of bounds" on a list that holds one element.

### Every shape probed

Each shape was checked twice with `yo check`: with the source over `q` (must be refused) and over `p` (must be accepted). The v0.2.90 seed and H2's stage 1 give the same verdicts. Below, `a : &mut &(i32, p)`, `b : &mut &(i32, Q)`, `s : &(S(Q))` with `S(z)` holding `r : &(i32, z)`, `o : &(Option(&(i32, Q)))`, and `Q` is `q` or `p`; a wrapped store has `a : &mut(Option(&(i32, p)))` or `a : &mut(S(p))`.

Accepted over `q`, which is this bug (19):

- lends: `a.* = &b.*.*` (also with `b : & &(i32, q)`), `a.* = .Some(&b.*.*)`, `a.r = &b.*.*`, `a.* = .Some(&mut b.*.*)` over `&mut` payloads;
- wrapped reads: `a.* = .Some(b.*)`, `a.* = S(p)(r : b.*, …)`;
- field reads: `a.* = s.r`, `a.* = .Some(s.r)`, `t := s.r; a.* = t`;
- a `match` payload of `o.*`, and `h = .Some(&b.*.*)` followed by a store of `h`'s payload;
- `cond(c => b.*, true => a.*)` and `cond(c => .Some(b.*), true => .None)`;
- results: `&b.*.*` as `&(i32, p)`; `.Some(b.*)`, `.Some(&b.*.*)` and `.Some(s.r)` as `Option(&(i32, p))`; `S(p)(r : s.r, …)` as `S(p)`.

Four of these, besides the reproducer, were compiled with H2's stage 1 and run under ASan, over `ArrayList(i32)`: `a.* = s.r`, the `match` payload, `a.* = S(p)(r : b.*, …)` and the result `.Some(b.*)`. Each is a stack-use-after-scope.

A method's result is one more shape (2026-12-23, lane `dyn-call-origins`): with `f : &W(p)` and `get : (fn(self : &Self) -> Option(&(str, q)))` in `impl(generic(q : Origin), W(q), …)`, both `o = f.get()` into `o : Option(&(str, static))` and `f.get()` returned as `Option(&(str, static))` are accepted. The first was run under ASan: heap-use-after-free.

More shapes, checked 2026-12-24 on a compiler of develop `c9c008fe28` with the v0.2.94 train A merged, each accepted over
`q` and over `p`: `S(p)(m : id(s.r))` through `id :: (fn(generic(o : Origin), v : &(L, o)) -> &(L, o))(v)`, `s.o` returned
whole as `Option(&(L, p))`, a nested holder's `s.h.r`, a list element's `l.index(usize(0)).r`, and `S(p)(m : self.r)` in a
method. The first was run under ASan: heap-use-after-free. None of them needs the struct and the function to use one name
for two origins.

A list taken by value is one more (2026-12-25, on ca5ff5db39): with `t : &mut Option(&(T, p))` and `v : ArrayList(&(T, q))`,
each of `t.* = w.pop()` for `w := v`, `t.* = it.next()` for `it := v.into_iter()`, `for(v, e => { t.* = .Some(e); })` and
`t.* = .Some(v(usize(0)))` is accepted. All four were run under ASan, on v0.2.93 as well: stack-use-after-scope. With `p` in
both types the wrong call is E0911.

Refused over `q`, correctly (E0923): `a.* = b.*`, `t := b.*; a.* = t`, `a.r = b.*`, a by-value `s`'s `a.* = s.r`, and the elided form (`a : &mut &i32, b : &mut &i32`, `a.* = b.*`).

Refused over both `q` and `p`: `a.* = &s.r.*` and the result `&s.r.*`. The `p` half is a separate bug, `issues/fixed/2026-12-22-a-shared-reborrow-through-a-reference-field-is-held-to-the-holders-origin.md`. `a.* = .Some(&mut s.m.*)` is refused over both too, and that is right: an exclusive reborrow through `s` cannot outlive the borrow of `s`.

## Root cause

`place_write_join` (`src/evaluator/utils.yo`) returns before `_bind_join_subset_check` when the value has no roots and no by-value parameter names. The bare read `b.*` keeps the parameter `b` as its root, whose slot names `q`. `origin_of(&b.*.*)` and `origin_of(.Some(b.*))` are both empty (`YO_DEBUG_ORIGIN`: `&(((b.(*)).(*))) -> []`, `.Some((b.(*))) -> []`): what `*b` holds is the caller's storage, which has no root here. An empty set reads as "borrows nothing", so the origin `q` in the value's type is never compared with `p`.

## Fix direction

An origin parameter the value holds must reach the containment check even when the value has no root of this body: compare the origin parameters the value's own type spells with the holder's, or give both forms the parameter root the bare read has. The second must not freeze the parameter (`bind`'s and `bind_join_roots_for`'s exemptions for the bare read).

## Test

The reproducer moves to `tests/origins/unsound/` with `// expect: E0923` with the fix. The list above is the acceptance set: a row for each of the 19 shapes, and its `p` twin as a positive control.

## A field of a by-value holder through a local, and a by-value `Option`'s payload (2026-12-27)

Each is accepted by the tree of the v0.2.95 cut and by v0.2.94, and each is a stack-use-after-scope under ASan.

The direct `a.* = h.r` is E0923. Through a local it is accepted:

```yo
{ println } :: import("std/fmt");
T :: struct(n : i32, m : i32);
H :: struct(r : &T);
_put :: (fn(generic(p : Origin), a : &mut&(T, p), h : H) -> unit)({
  t := h.r;
  a.* = t;
});
main :: (fn() -> unit)({
  base := T(n : i32(7), m : i32(0));
  mut(o) := &base;
  {
    xs := T(n : i32(7), m : i32(0));
    _put(&mut o, H(r : &xs));
  };
  println(&o.n);
});
export(main);
```

The payload of an `Option` taken by value, stored in the arm:

```yo
{ println } :: import("std/fmt");
T :: struct(n : i32, m : i32);
_put :: (fn(generic(p : Origin, q : Origin), a : &mut&(T, p), o : Option(&(T, q))) -> unit)({
  match(
    o,
    .Some(w) => {
      a.* = w;
    },
    .None => ()
  );
});
main :: (fn() -> unit)({
  base := T(n : i32(7), m : i32(0));
  mut(out) := &base;
  {
    xs := T(n : i32(7), m : i32(0));
    _put(&mut out, .Some(&xs));
  };
  println(&out.n);
});
export(main);
```

