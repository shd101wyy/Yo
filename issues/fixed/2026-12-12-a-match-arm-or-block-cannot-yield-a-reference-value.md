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

## Root cause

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

## Fix

Fixed 2026-12-13 on `v0289/armref` (lane `rf1b`). An arm's or a block's reference value is now the reference in
each position the family lists. It carries the union of its leaves' origins through the existing R-ARM/R-TAIL
machinery.

- **A function result** (P8b, VERDICTS-45). `rewrite_projection_tails` (`src/expr.yo`) marks a result leaf
  written as a call with `PROJECTION_*_CALL_PATH`, wrapped as `addr_of(call)`, when the call's head can reach a
  binding. Operators, field reads and compiler forms are not marked: a head the evaluator reaches by spelling
  (`is_builtin_call_head_name`: `dyn`, `upcast`, `unsafe`, `return`, the unit `()`), `comptime(...)` or a
  `__yo_` name keeps its
  position's expected type
  (`issues/fixed/2026-12-14-a-dyn-lend-as-a-projection-result-loses-its-expected-type.md`).
  - `evaluate_address_call` (`src/evaluator/builtins/ptr-fns.yo`) lends a projection call on as `&f(x)` is.
  - Any other call lowers to the call as written, which the body check judges. The decision-24 mismatch
    message drops its "write `&mut f(x)`" clause.
  - `rrb_forward_bare` and the cli case `projection-body-value-call-tail` cover this.
- **A statement whose value is discarded.** `evaluate_begin_expression` registers a statement's result-chain
  leaves (`ref_chain_leaves_of`), as a `:=` initializer's are. So `h;`, `cond(c => h, true => h);` and
  `{ bump(h) };` read each leaf as the reference. A `&mut` binding leaf (`h`) a discarded block, `cond` or
  `match` yields moves there, as into a `:=` binding (`consume_moved_chain_leaves`); a bare `h;` moves nothing,
  as `t;` of an owned value does not.
- **A block whose tail names its own reference binding** (`{ r := bump(h); r }`, `{ m := &mut x; m }`).
  - `ref_chain_leaves_of` takes the tail as a leaf when the binding is a local borrow or its initializer is a
    reference chain (`block_local_tail_binding`, `src/evaluator/utils.yo`).
  - The binding's roots are the block's own origin, which `origin_scope_close` computed while the binding's
    borrow entries still existed (`result_chain_leaves_into`). A root that is a local of the block stays E0911.
- **An arm that yields a `&mut` reference binding** (`match(c, true => h, false => bump(h))`). The binding
  moves `h` (VERDICTS-76 Q1 row 11): the consume reads the variable the leaf's identifier resolved
  (`source_variable`), not the arm block's temporary that shares the leaf's node, once per variable. (A first
  version skipped this consume on the false premise that the arm's own transfer had moved `h`:
  `issues/fixed/2026-12-14-a-mut-reference-binding-yielded-by-an-arm-is-not-moved.md`.)
- **A generic projection in a later arm.** That arm's expected type is the earlier arms' reference.
  `resolve_param_types_from_expected` (`src/evaluator/calls/helper.yo`) and Step 10's adoption now synthesize a
  reference-returning callee's binders from the expected reference's pointee. So `-> &mut H` at `&mut S` binds
  `H := S`, not `H := &mut S`.
- **A shape form's lowering** (`evaluate_shape_form`). It registers the fold's chain leaves by node
  (`chain_ref_leaf_register_node`). The lowering copies `init` under one token into both an arm's value and the
  helper calls' arguments, so a token mark would make every copy a reference.

The reproducer's `_ := Type.fold_fields(...)` binding is still E0901. The fold as a statement compiles and runs.
That binding is filed as `issues/2026-12-13-binding-a-shape-forms-reference-result-with-colon-equals-is-e0901.md`.

Two neighbours were found while writing the tests. Both reproduce before this fix:

- `issues/fixed/2026-12-13-a-reference-reached-through-a-live-mut-local-borrow-by-a-nested-or-arm-projection-call-is-e0911.md`;
- `issues/fixed/2026-12-13-an-annotated-reference-binding-of-a-projection-call-is-e0901.md`.

## Test

- `tests/shape-forms.test.yo`, "a fold with a &mut H accumulator is Hash". It now covers the enum with and
  without payloads, the one-variant enum, the struct without fields and the nested type. It fails to compile
  before the fix.
- `tests/origins/reference-read-rule.test.yo`. Five run tests cover the family's rows: a call as the body, the
  mixed `match`, the `cond` with a nested call, the nested block, the block-local binding, the discarded
  statements, the mixed `:=` chains, and a generic projection in a later arm. Expected errors cover the
  mode mismatch, a block-local root, and the moves of an arm's and a discarded statement's `&mut` binding.
- `tests/ref-return-ban.test.yo`, `rrb_forward_bare`, is now positive.
