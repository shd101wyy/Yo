# An enum payload carries no sort in the verifier: a binder is one bit wide, and a list behind an `Option` is an `Int`

**Severity:** S2 — two shapes of one gap. A function that indexes a list with, or divides by, the payload of a
`match` arm's pattern is a `solver-error`, so an index returned as `Option(usize)` cannot be verified; and a
`logic` function whose parameter is an `Option` of a reference to a list makes every caller a `solver-error`

**Found:** 2026-12-14, porting the Dafny tutorial's search examples for `plans/backlog/DAFNY_ADOPTION_CANDIDATES.md`
§4.4.

## Reproducer 1: the payload as an index or a divisor

`tmp/fixme.yo`:

```yo
pragma(Pragma.Verify);
{ ArrayList } :: import("std/collections/array-list");

// An enum payload binder as a list index.
at_payload :: (
  fn(xs : &ArrayList(i32), o : Option(usize), requires(match(o, .Some(i) => (i < xs.len()), .None => true))) -> (r : i32)
)(match(o, .Some(i) => xs(i), .None => i32(0)));

// An enum payload binder as a divisor.
by_payload :: (
  fn(
    o : Option(usize),
    requires(match(o, .Some(i) => (i > usize(0)), .None => true)),
    ensures(match(o, .Some(i) => (r == (usize(10) / i)), .None => (r == usize(0))))
  ) -> (r : usize)
)(match(o, .Some(i) => (usize(10) / i), .None => usize(0)));

// The same binder only compared: proves.
cmp_only :: (
  fn(
    o : Option(usize),
    requires(match(o, .Some(i) => (i < usize(10)), .None => true)),
    ensures(match(o, .Some(i) => (r == (i + usize(1))), .None => (r == usize(0))))
  ) -> (r : usize)
)(match(o, .Some(i) => (i + usize(1)), .None => usize(0)));
```

`yo verify ./tmp/fixme.yo` (seed v0.2.88, whose `src/` and `std/` are the tree's at `8f192757d`; z3 5.1.0). The
summary line the run prints between the two `divisor-nonzero` obligations is moved to the end:

```text
  solver-error  fn@tmp/fixme.yo:5 [verify]
    fn@tmp/fixme.yo:5/index-in-bounds@7:24: SOLVER-ERROR  z3 rejected the script: (error "line 12 column 85: Argument (List_bv32_mk_len __yo_vfn_tmp_fixme_yo_5_xs) at position 1 has sort (_ BitVec 64) it does not match declaration (declare-fun bvult ((_ BitVec 127) (_ BitVec 127)) Bool) ")
  solver-error  fn@tmp/fixme.yo:14 [verify]
    fn@tmp/fixme.yo:14/divisor-nonzero@16:35: SOLVER-ERROR  z3 rejected the script: (error "line 11 column 50: Sorts (_ BitVec 64) and (_ BitVec 1) are incompatible")
    fn@tmp/fixme.yo:14/divisor-nonzero@14:51: SOLVER-ERROR  z3 rejected the script: (error "line 11 column 50: Sorts (_ BitVec 64) and (_ BitVec 1) are incompatible")
  ok       fn@tmp/fixme.yo:23 [verify] — 1 obligation(s) proved
yo: error: verify: 2 function(s) not verified (0 refuted) — see the report above
```

`cmp_only` proves, so the binder's width is consulted only when it indexes or divides.

In the script of the first obligation the datatype is declared with the payload at 64 bits, and the index is
zero-extended by 63 (the accessor names differ from the ones z3 prints):

```text
(declare-datatypes ((List_bv32 0)(__yo_c0 0)) (((List_bv32_mk (List_bv32_mk_contents (Array (_ BitVec 64) (_ BitVec 32))) (List_bv32_mk_len (_ BitVec 64))))((__yo_c1) (__yo_c2 (__yo_c3 (_ BitVec 64))))))
(assert (not (bvult ((_ zero_extend 63) (__yo_c3 __yo_c4)) (List_bv32_mk_len __yo_c5))))
```

Each divisor obligation compares the payload with a 1-bit zero:

```text
(assert (not (distinct (__yo_c3 __yo_c4) (_ bv0 1))))
```

## Reproducer 2: a reference to a list as the payload

`tmp/fixme2.yo`:

```yo
pragma(Pragma.Verify);
{ ArrayList } :: import("std/collections/array-list");
{ assert } :: import("std/assert");

// A reference to a list as an enum payload.
len_or_zero :: logic(
  (fn(o : Option(&ArrayList(i32))) -> usize)(match(o, .Some(xs) => xs.len(), .None => usize(0)))
);

// A tautology about it: the payload's sort is what breaks.
len_of :: (fn(o : Option(&ArrayList(i32))) -> unit)({
  assert(len_or_zero(o) == len_or_zero(o));
});
```

```text
  solver-error  fn@tmp/fixme2.yo:10 [verify]
    fn@tmp/fixme2.yo:10/assert: SOLVER-ERROR  z3 rejected the script: (error "line 9 column 77: unknown constant List_bv32_mk_len (Int) declared: (declare-fun List_bv32_mk_len (List_bv32) (_ BitVec 64)) ")
yo: error: verify: 1 function(s) not verified (0 refuted) — see the report above
```

Here the datatype declares the accessor with the wrong sort, `Int`:

```text
(declare-datatypes ((List_bv32 0)(__yo_c0 0)) (((List_bv32_mk (List_bv32_mk_contents (Array (_ BitVec 64) (_ BitVec 32))) (List_bv32_mk_len (_ BitVec 64))))((__yo_c1) (__yo_c2 (__yo_c3 Int)))))
(assert (not (= (ite (is-__yo_c2 __yo_c4) (List_bv32_mk_len (__yo_c3 __yo_c4)) (_ bv0 64)) (ite (is-__yo_c2 __yo_c4) (List_bv32_mk_len (__yo_c3 __yo_c4)) (_ bv0 64)))))
```

## Root cause

An enum payload's sort is not carried from its type to the term.

1. **The width.** `_term_width` (`src/verifier/vc.yo:8712`) answers the width of a term. An enum accessor
   application is a `VcTermNode.Proj`, which carries no sort, so the function answers 64 for the list and string
   `len` accessors and 1 for every other accessor (`vc.yo:8722`, "A Proj carries no sort"). The binder `i` of
   `.Some(i)` is such an accessor. `_idx64` (`vc.yo:6331`) then zero-extends it by `64 - 1` bits, a 127-bit index
   into an array whose index sort is 64 bits, and `_nonzero_term` (`vc.yo:8631`) builds the zero of the divisor
   check as `BvLit(value : u64(0), width : _term_width(t))`, one bit against a 64-bit dividend.
2. **The declaration.** `_note_enum_datatype` (`vc.yo:2605`) declares each accessor with `_type_sort` of the
   payload's type (`vc.yo:2671`), and writes `Int` when that is `.None` (`vc.yo:2684`). A `&ArrayList(i32)` has no
   sort of its own, so the accessor is declared over `Int` while the walk projects a list from it.

`issues/2026-12-11-the-verifier-encodes-a-from-int-literal-divisor-at-the-wrong-bit-width.md` has the same
symptom as the first shape, a divisor at one bit, with another cause.

## Fix

Fixed on `v0291/s2-verifier` (v0.2.91), in `src/verifier/terms.yo` and `src/verifier/vc.yo`:

- **The width.** `VcTermNode.Proj` carries `sort : Option(VcSort)`. A `match` arm's pattern projects an enum
  payload with the accessor's declared sort (`ctx.acc_sorts`, filled by `_note_enum_datatype`), and a list's or
  string's `len` with `(_ BitVec 64)`. `_term_width` reads the width from it, so `_idx64` zero-extends the
  binder of `.Some(i)` from 64 bits and `_nonzero_term` builds a 64-bit zero; `_vc_term_sort` prefers it too.
- **The declaration.** `_note_enum_datatype` declares a payload through `_payload_sort`: the payload type's
  own sort, else for a shared reference `&T` the sort of `T`, which is how the walk reads the payload (as it
  reads a `&T` parameter). A `&mut T` payload, or any other payload with no sort, is still declared over
  `Int` so the datatype stays well formed, but a pattern that binds it is now a subset error ("a binding of
  an enum payload whose type the verifier does not model") instead of a `solver-error`.

Tests: `tests/spec/fixtures/valid/enum-payload-sort.yo` holds both reproducers (`at_payload`, `by_payload`,
`len_of`), each `ok` in both modes (the both-modes sweep); `tests/spec/fixtures/negative/enum-payload-index-unbounded.yo`
is the first one's twin with no bound on the index, `refuted` with `o = (… Some #x0000000000000000)` and an
empty `xs`. `tests/internal/verifier-negative.test.yo` ("an enum payload carries its sort: …") asserts both.
Before the fix the valid fixture's three functions were `solver-error`.
