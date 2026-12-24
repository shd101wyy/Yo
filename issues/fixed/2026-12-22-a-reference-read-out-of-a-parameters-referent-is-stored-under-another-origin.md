# A reference read out of a parameter's referent is stored under another origin

**Severity:** S1 — `yo check` accepts a function that stores a reference of origin `q` into storage declared over an unrelated origin `p`. The caller trusts the signature, so the stored reference outlives what it points into: the reproducer is a stack-use-after-scope under ASan, in safe code.

**Found:** 2026-12-22, by lane `v91-fix-k1-origins` while probing H2's exemption for a read through a reference parameter. It predates the lane: the v0.2.90 seed and H2's stage 1 (`66bf555783`, develop `9b0d753442` merged) both accept it.

**Fixed:** 2026-12-22, by `REFERENCES_AND_ORIGINS.param-held-origin` (see Fix).

## Reproducer

`tests/origins/unsound/param-origin-lend.yo`, in short:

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

### Shapes added 2026-12-24

Lane `mut-reborrow` found these accepted on develop `c9c008fe28`, each over `q` and over `p`: `S(p)(m : id(s.r))` through a generic identity call (a heap-use-after-free under ASan), `s.o` returned whole as `Option(&(L, p))`, a nested holder's `s.h.r`, a list element's `l.index(usize(0)).r`, and `S(p)(m : self.r)` in a method. All are E0923: rows `param-origin-in-a-holder-of-a-call`, `param-origin-option-field-returned`, `param-origin-nested-field-in-a-holder`, `param-origin-element-field-in-a-holder`, `param-origin-element-payload-in-a-holder`, `param-origin-self-field-in-a-holder` and `param-origin-self-field-stored` in `tests/origins/unsound/`.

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

Refused over `q`, correctly (E0923): `a.* = b.*`, `t := b.*; a.* = t`, `a.r = b.*`, a by-value `s`'s `a.* = s.r`, and the elided form (`a : &mut &i32, b : &mut &i32`, `a.* = b.*`).

Refused over both `q` and `p`: `a.* = &s.r.*` and the result `&s.r.*`. The `p` half is a separate bug, `issues/2026-12-22-a-shared-reborrow-through-a-reference-field-is-held-to-the-holders-origin.md`. `a.* = .Some(&mut s.m.*)` is refused over both too, and that is right: an exclusive reborrow through `s` cannot outlive the borrow of `s`.

## Root cause

`place_write_join` (`src/evaluator/utils.yo`) returns before `_bind_join_subset_check` when the value has no roots and no by-value parameter names. The bare read `b.*` keeps the parameter `b` as its root, whose slot names `q`. `origin_of(&b.*.*)` and `origin_of(.Some(b.*))` are both empty (`YO_DEBUG_ORIGIN`: `&(((b.(*)).(*))) -> []`, `.Some((b.(*))) -> []`): what `*b` holds is the caller's storage, which has no root here. An empty set reads as "borrows nothing", so the origin `q` in the value's type is never compared with `p`.

## Fix

What a value read out of a parameter holds is known by the origins the parameter's declared type spells at the part read, rigid where they are elided. `origin_of` now carries each of them as an entry whose root is `#held:<origin>` (`_held_origin_entry`, `_param_held_into`). No binding has that name, so nothing is frozen by it. The entry goes wherever the value goes: through a lend, a wrapper, a field, a `match` payload, an element, a call's result, a local, a capture. Every check that compares origins reads the name back: a store (`_subset_root_names_into`), a result (`return_check`, and the place rule in `src/evaluator/builtins/ptr-fns.yo`), a call's parameters (`value_origin_names`), a `static` slot. A value with no root of this body is no longer an empty set, so the early returns on an empty set are right again: they mean "holds no reference".

The written side is read by its part as well: `a.r = v` with `a : &mut S(p, q)` is checked against what the field `r` names. Before, any origin of `S(p, q)` would do.

Three more positions lost the origin in H2's stage 1 too, and are closed here:

- a type parameter: `-> Option(E)` returning a payload of `x : Option(&T)`, and `e.* = x` with `e : &mut E, x : &T`, at `E := &T`. A type parameter names no origin, so an origin the definition writes elsewhere never flows into it (`_return_check_held_origin`, `_type_variable_store_check`);
- a closure that copies two parameters whose origins are elided, `{ a, b }() => { a.* = b.*; }`: a capture-list copy of a parameter now has the parameter's slot (`note_param_capture`);
- a specialized body or callee, whose types spell the caller's origins or none: both are read under their definition's names (`body_definition_type`, `_callee_written_type`).

The same rule closes `issues/fixed/2026-12-22-a-by-value-holder-parameter-is-returned-under-an-origin-it-does-not-have.md` (a by-value parameter returned under another origin) and gives an element read its origins (`issues/fixed/2026-12-22-an-element-reference-read-out-of-a-local-list-escapes-the-lists-loans.md`).

## Test

`tests/origins/unsound/param-origin-*.yo`: the 19 shapes above and the ones the audit added (locals, `match` payloads, element reads, call and method results, `push`, captures, the written part), each with a `-pos` twin over `p` that is accepted and runs clean under ASan.
