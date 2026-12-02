# A fixed-origin impl satisfies a bound whose reference argument is elided

**Severity:** S1 — a safe program passes `yo check`, compiles, and reads a dead stack slot (ASan: stack-use-after-scope). No `unsafe`, no raw pointer, no `assumed`.

- Filed: 2026-12-01. Source: GitHub #2215 (the audit of `plans/backlog/COROUTINES.md`), Finding 1. The trait is
  user-defined and needs no coroutine syntax: this is a trait-bound-matching bug, not a coroutine one.
- Seen on: a develop-built binary (`yo 0.2.82`, develop `14edb7950`, the tree's std), 2026-12-01.
- Design ruling: O7-b (`~/Workspace/Yo-wt/v0273/rulings/2215-fable.md` item 1, accepted by the coordinator), now in
  `plans/backlog/REFERENCES_AND_ORIGINS.md` O7.

## Reproducer

`tests/origins/unsound/o7b-fixed-origin-impl-generic-bound.yo` (the audit's program, with the trait renamed `Resume`
and the state enum `Step`, so no reserved coroutine name occurs in `tests/`):

```yo
{ println } :: import("std/fmt");
{ ArrayList } :: import("std/collections/array-list");
Step :: (fn(comptime(Y) : Type, comptime(T) : Type) -> comptime(Type))(enum(Yielded(value : Y), Complete(value : T)));
Resume :: (fn(comptime(R) : Type) -> comptime(Trait))(
  trait(
    Yield : Type,
    Return : Type,
    resume : (fn(self : &mut Self, arg : R) -> Step(Self.Yield, Self.Return))
  )
);
Keep :: (fn(comptime(p) : Origin) -> comptime(Type))(struct(kept : Option(&(ArrayList(i64), p))));
impl(
  generic(p : Origin),
  Keep(p),
  Resume(&(ArrayList(i64), p))(
    Yield : usize,
    Return : unit,
    resume : (fn(self : &mut Self, arg : &(ArrayList(i64), p)) -> Step(usize, unit))({
      self.kept = .Some(arg);
      .Yielded(arg.len())
    })
  )
);
drive :: (fn(generic(C : Type), c : &mut C, where(C <: Resume(&ArrayList(i64))(Yield := usize, Return := unit))) -> unit)({
  mut(b) := ArrayList(i64).new();
  b.push(i64(42));
  b.push(i64(99));
  match(c.resume(&b), .Yielded(n) => println(`b has ${n}`), .Complete(_) => ());
});
main :: (fn() -> unit)({
  a := ArrayList(i64).new();
  mut(k) := Keep(a)(kept : .None);
  drive(&mut k);
  match(k.kept, .Some(r) => println(`dangling elem: ${r(usize(0))}`), .None => println(`none`));
});
export(main);
```

The `&mut Impl(Resume(&ArrayList(i64))(...))` parameter form is `tests/origins/unsound/o7b-fixed-origin-impl-impl-param.yo`.

## Output

`yo check`, both forms:

```text
check: tests/origins/unsound/o7b-fixed-origin-impl-generic-bound.yo — evaluator OK
```

`yo compile <file> --optimize 2 --sanitize address --allocator system`, then the binary, both forms:

```text
ERROR: AddressSanitizer: stack-use-after-scope
READ of size 8 at 0x7bffb36ff0a8 thread T1
```

## Root cause

Origins are not part of trait identity (O1), so `Keep(p)`'s impl of `Resume(&(ArrayList(i64), p))` is found for the
bound `Resume(&ArrayList(i64))` by the trait's base key, and `type_implements_trait` answered yes. In the bound the
`&` is elided: inside `drive`, `c.resume(&b)` is checked against the bound's member `resume(self : &mut C, arg :
&ArrayList(i64))`, whose `arg` origin is fresh at that call (as a `Fn(...)` type's elided parameter origin is, O2),
so lending the local `b` for one call is legal there. The impl, though, ties `arg`'s origin to `Keep`'s own `p`
and keeps `arg` in `self.kept`, so the per-call borrow outlives `b`. O7's impl-vs-trait check compared the impl only
with the trait as the impl itself instantiates it (`p` against `p`), never with the trait as the bound does.

A second cause hid the first from any fix: the comptime-call memo (`_ctfe_args_equal`, `src/evaluator/calls/comptime-fn.yo`)
erases origins, so the bound's `Resume(&ArrayList(i64))`, evaluated after the impl's `Resume(&(ArrayList(i64), p))`,
returned the impl's trait value, members over `p` included. The bound read as if it spelled `p`. A struct or enum
instance is restamped over its own origin spellings (`_restamp_instance_origins`); a trait instance was not.

## Fix

- The rule is O7-b (`plans/backlog/REFERENCES_AND_ORIGINS.md`, O7). `impl_bound_origin_tie`
  (`src/evaluator/values/impl.yo`) pairs each member of the bound's trait with the impl's, parameter by parameter
  and the result, and collects the impl's origin names at every position the bound leaves elided (or spells over
  another name). Such a name must be free: an impl origin binder that occurs nowhere else in the header (the receiver
  type, another parameter of the member, an associated type). Otherwise the impl does not satisfy the bound.
  `find_matching_generic_impl` (the generic-impl bucket) and `type_implements_trait`'s registry step both consult it;
  only traits with an impl whose header spells an origin are examined (`_o7b_key_relevant`).
- The E0602 messages (`_unmet_trait_message`, `impl_argument_unmet_trait_message`) append the reason
  (`bound_origin_tie_reason`): "this impl ties the argument's origin to `Keep`'s own; the bound asks for any origin
  at each call (member "resume", origin `p`)". Against a bound that spells its own origin the reason says that the
  fixed-origin reading is reserved (COROUTINES Q4).
- The comptime-call memo no longer hands a trait instance to a call whose origin spellings differ: the trait is
  rebuilt over the call's own arguments under the memo's id (`_ctfe_origin_spellings_equal`), so origins stay out of
  trait identity (O1) while each instance's members carry its own origins.
- Sweep (the ruling asked for one): `std/` and `src/` have no `where`, `Impl(…)` or `Dyn(…)` bound whose trait
  argument holds a reference, `Fn(…)` types aside. The only impls with a reference trait argument are the prelude's
  `Eq(&T)` and `Ord(&T)` (`std/prelude.yo`), both elided, so free; no std trait impl takes `generic(p : Origin)`. The
  rule rejects nothing in the tree.

## Test

`tests/origins/unsound/` (G-B, `scripts/origins-unsound.sh`):

- `o7b-fixed-origin-impl-generic-bound` and `o7b-fixed-origin-impl-impl-param`: E0602. Accepted before the fix.
- `o7b-fixed-origin-impl-spelled-bound`: E0602 against a bound that spells the origin (`Resume(&(ArrayList(i64), q))`),
  the reading reserved for COROUTINES Q4. Accepted before the fix.
- Positive controls: `o7b-fixed-origin-impl-concrete-pos` (the same impl on a concrete receiver, `k.resume(&a)`),
  `o7b-free-origin-impl-generic-bound-pos` (an impl whose argument origin is elided satisfies the bound; the audit's
  `probe1` shape), `o7b-borrowing-impl-param-pos` (the audit's `probe2`: a receiver borrowing `cfg`, a per-resume
  `&World`, passed as `&mut Impl(...)`), and the E0911 twin `o7b-borrowing-impl-returned-write` (`probe2b`, returned
  as `Impl(...)`). The audit's `probe2` itself, returning the receiver as `Impl(...)`, still checks clean; its compile
  fails in codegen on develop too, filed as
  `issues/2026-12-02-a-method-call-on-an-impl-result-over-an-origin-parameterised-type-fails-in-codegen.md`.
