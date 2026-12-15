# A `match` arm or a block cannot yield a reference value, so `Hash` as a fold fails over an enum or a struct without fields

**Severity:** S2. A correct program is rejected. VERDICTS-116 writes `Hash` as a fold whose accumulator is the
`&mut H` hasher. That impl checks at its definition, then fails at each instantiation over an enum, a struct
without fields, or a one-variant enum. The cause is general: a reference value cannot be the value of a `match` or
`cond` arm or of a block. A reference-returning call there is judged a copy of its pointee (E0901). A reference
binding there is a read of its pointee (E0926) unless the arm is in a reference-returning function's tail.

Found 2026-12-12 by the v0.2.89 lane `rf1b` (`rf1bfix`), while adding `Hash` to RF-1b's acceptance battery
(`tests/shape-forms.test.yo`). It reproduces on a develop build at `76e77b0af` plus the `rf1bfix` changes.

## Reproducer

`issues/repros/2026-12-12-a-match-arm-or-block-cannot-yield-a-reference-value.yo`:

```yo
{ assert } :: import("std/assert");
{ DefaultHasher } :: import("std/hash");
hash_field :: (fn(generic(H : Type, F : Type), acc : &mut H, name : &str, f : &F, where(H <: Hasher, F <: Hash)) -> &mut H)({
  f.hash(acc);
  acc
});
_SNone :: struct();
_SSh :: enum(Dot, Seg(a : i32, b : i32));
impl(
  _SNone,
  Hash(
    hash : (fn(generic(H : Type), self : &Self, hasher : &mut H, where(H <: Hasher)) -> unit)({
      _ := Type.fold_fields(self, hasher, hash_field);
    })
  )
);
impl(
  _SSh,
  Hash(
    hash : (fn(generic(H : Type), self : &Self, hasher : &mut H, where(H <: Hasher)) -> unit)({
      hasher.write_u64(u64(Type.variant_index(self)));
      _ := Type.fold_fields(self, hasher, hash_field);
    })
  )
);
_s_hash :: (fn(generic(T : Type), v : &T, where(T <: Hash)) -> u64)({
  mut(h) := DefaultHasher.new();
  v.hash(&mut h);
  h.finish()
});
main :: (fn() -> unit)({
  assert(_s_hash(&_SNone()) == _s_hash(&_SNone()), "none");
  assert(_s_hash(&_SSh.Dot) != _s_hash(&_SSh.Seg(a : i32(1), b : i32(2))), "sh");
});
export(main);
```

`yo compile` with the `rf1bfix` stage 1 (`d375467cb`, sha256 `23073643…e852a`), re-run 2026-12-14:

```text
error[E0926]: `hasher` is a reference (`&mut SipHasher13`): reading the value it refers to is spelled `hasher.*`
   --> issues/repros/2026-12-12-a-match-arm-or-block-cannot-yield-a-reference-value.yo:13:35
   |
13 |       _ := Type.fold_fields(self, hasher, hash_field);
   |                                   ^^^^^^
help: write `hasher.*`; `hasher.field`, `hasher.method()` and `hasher(i)` read through it, and `f(hasher)` passes it to a reference parameter
help: run `yo explain E0926` for more information

note: in `(v.hash)` with H = SipHasher13, instantiated here
   --> issues/repros/2026-12-12-a-match-arm-or-block-cannot-yield-a-reference-value.yo:28:4
   |
28 |   v.hash(&mut h);
   |    ^

note: in `_s_hash` with T = _SNone, instantiated here
   --> issues/repros/2026-12-12-a-match-arm-or-block-cannot-yield-a-reference-value.yo:32:10
   |
32 |   assert(_s_hash(&_SNone()) == _s_hash(&_SNone()), "none");
   |          ^^^^^^^
```

Over `_SNone` the fold's value is `init` itself: the bare `hasher`. Over `_SSh` the `.Dot` arm yields `hasher`, and
the `.Seg` arm yields the helper's `&mut H` result. Writing the fold as a statement (no `_ :=`) changes nothing. A
fold over a struct with fields compiles and runs, because its value is a chain of calls and no arm or block yields it.

## The family

Each row is a whole program around `_S :: struct(n : i32)` and
`bump :: (fn(s : &mut _S) -> &mut _S)({ s.n = (s.n + i32(1)); s })`:

| Function | Result |
| --- | --- |
| `(fn(h : &mut _S, c : bool) -> &mut _S)(cond(c => h, true => h))` | accepted |
| `(fn(h : &mut _S) -> unit)({ bump(h); })` | accepted |
| `(fn(h : &mut _S, c : bool) -> &mut _S)(match(c, true => h, false => bump(h)))` | E0901 "cannot copy `bump(h)`, whose type `_S` is move-only" |
| `(fn(h : &mut _S, c : bool) -> &mut _S)(cond(c => bump(h), true => bump(h)))` | the same E0901 |
| `(fn(h : &mut _S) -> &mut _S)({ { bump(h) } })` | the same E0901 |
| `(fn(h : &mut _S) -> unit)({ { bump(h) }; })` | the same E0901 |
| `(fn(h : &mut _S) -> unit)({ h; })` | E0926 "`h` is a reference (`&mut _S`): reading the value it refers to is spelled `h.*`" |
| `(fn(h : &mut _S, c : bool) -> unit)({ cond(c => h, true => h); })` | the same E0926 |

A shape form's lowering is a `match` for an enum and a block for a form with a context. So a reference accumulator
fails over every enum, and over a struct without fields, where the fold's value is `init`. A lent `init` (`&mut st`)
over an enum is also rejected. An arm cannot yield a lend: "`&mut x` lends a place to a `&mut T` parameter … and
is not an expression of its own".

## Root cause (partial)

The E0901 text is `transfer_explicit_copy_value`'s (`src/evaluator/utils.yo`). This is the transfer of an arm's or
a block tail's value. Here it judges a reference VALUE (a call's `&mut _S` result) by its pointee's type, as the
scrutinee case of `issues/2026-11-11-a-match-over-a-reference-returning-call-is-rejected-as-a-copy-of-a-move-only-value.md`
does. The E0926 is the read rule (decision 43) applied to a reference binding in a value position. A
reference-returning function's tail is a reference slot, so `cond(c => h, true => h)` is accepted there. A
discarded statement or a block's tail is not one.

The fix has two parts. First, an arm or block value of reference type transfers the reference: copied for `&T`,
moved or reborrowed for `&mut T`, and never its pointee. Second, the `match`/`cond`/block result carries the
union of its arms' origins, so the borrow checker sees what it points into. The second part is borrow-checker
work. That is why the `rf1bfix` lane did not attempt it (scope estimate: M, about +150 lines in the evaluator's
transfer and origin code, plus tests).

## Test

`tests/shape-forms.test.yo` writes `Hash` as a fold only over its struct types (`_SPt`, `_SBox(T)`). The fix adds
the battery's enum and field-less shapes to "a fold with a &mut H accumulator is Hash". It also adds the rows above
to a `tests/` file as run tests. Both fail before the fix.
