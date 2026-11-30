# VERDICTS-18 — Fable, 2026-11-04 (binding)

Two consultations on 2026-11-04, the day v0.2.74 shipped.

## A. The v0.2.75 cut

The verdict is (A), amended. It is recorded in `plans/handover/VBD_RELEASE_SCHEDULE.md` §5f, decisions 27–29 (#1749).

- **v0.2.75** is a cadence cut. It carries whatever merges on Tier 1 by the end of 2026-11-06.
  - It waits at most one day (to 2026-11-07), and only for V5 cells Gen B plus W6b as a pair.
  - It deletes no migration, no syntax and no macro machinery.
  - README stage 1 runs on it as a rehearsal.
- **v0.2.76** is FORCED #3, the last release with the migrations. Its must-have is the ref-declaration migration.
- **v0.2.77** retires the migrations and carries V5 parser Gen B.
- The count is 10.
- **Risk:** take the two design verdicts below this week.

## B. Q1: N3 `Future(T, p)` per-place borrow mode — (b), generalized: an origin never carries a mode

**Rule.** An origin stays a set of places. The mode of each borrow comes from the reference that put the place into the origin:

- a named `&` or `&mut` parameter's declared mode;
- a capture-list entry's `&` or `&mut`;
- for an abstract `p : Origin`, the caller's substituted live entry, which carries `(place, mode)`.

**Rejected.**

- (a), a pair of sets: it doubles the kind, breaks O3's subset lattice, and has no Rust precedent.
- (c), `mut(p)`: it is the mode-word spelling that decision 42 deleted (E0009).

A place cannot enter one origin in two modes: that is already E0910.

**The stamp includes captured LOCALS.** Inside a body, a future value's origin is the flow-inferred set: every captured `&`/`&mut` place, whether parameter or local. The elided signature origin stays O2's union of reference parameters.

- The O3 return rule rejects a local in that set: E0912 `async-forward-local`.
- The binding freeze uses the whole set: E0911 `async-cold-start-write`, while `await-first` is accepted.

**`Future(T, E, p)` takes the origin as its trailing argument, recognized by kind.** This matches `&(T, p)`, `Cursor(T, p)` and `Dyn(Trait, p)`. A three-argument form whose last argument is a type is an error.

```yo ignore
_bump :: (fn(c : &mut i32, d : &Cfg, io : Io) -> Impl(Future(unit, Io)))(   // elided = Future(unit, Io, (c, d))
  io.async({ &mut c, &d }(io : Io) => { c = (c + d.step); })
);
fut := _bump(&mut x, &cfg, io);   // x frozen &mut, cfg frozen & until fut's last use
```

**Implementation.**

- `src/evaluator/calls/function.yo` `_stamp_future_origin`: stamp ALL captured borrow places, reusing `_register_borrowing_future`'s capture-struct walk. Call-site substitution maps parameter names to lent argument places by label (`projection_call_root_args`), with each mode taken from the parameter's `Reference` type.
- `src/evaluator/utils.yo` `note_second_class_binding`: the future branch stops raising E0909 and joins the generic holder loop (~L1739) with `(place, is_mut)` entries. Keep the `_ :=` discard diagnostic.
- `collect_type_borrows`: read `FutureTraitT.origin`, and resolve the mode in the evaluator.
- `reject_second_class_return`, `second_class_slot` and E0910's bundle check read the type.
- Then delete the future half of `g_capture_borrows` and `g_checked_future_calls`. The closure half stays (VERDICTS-14 Q3).
- `src/codegen/exprs/async.yo` `_lent_param_capture_fields` stays the source of truth.

**Gate.**

- the four `async-*` corpus rows;
- the A2 block of `async_await.test.yo`;
- combinators and mutex;
- an empty emit-diff;
- a canary: two futures over disjoint fields of one struct passed to `select` must still be accepted.

**Record.**

- O8: "an origin carries no mode"; `Future(T, E, p)` parses with the origin trailing, by kind.
- O2: the value's flow set includes captured locals.
- VALUES_BY_DEFAULT §3.13 A2 "As built": "never bound" becomes "bound with its places frozen".
- `docs/*/ASYNC_AWAIT.md`: one paragraph.

**Residual risk.** A parameter-level origin over-freezes a field capture. That is sound: it is O3's accepted over-freeze.

## C. Q2: V5 part B contexts — VERDICTS-13 Task 4 confirmed, with a mechanical procedure

**The three classes.**

- **R** (never written): a plain `struct`, or `Rc(S)` only if it is copied in loops.
- **L** (written and threaded): an owned value at its root, `&mut S` where it is written, `&S` where it is read. This class adds zero allocations.
- **S** (semantically shared: a stored handle read or written while no caller holds the context): `Rc(RefCell(S))`, or `Rc(S)` with at most two `RefCell` fields when the rest is read-only.

A tie goes to L.

**Procedure, per declaration.**

1. Is it written? Look for any `v.field = …` or `&mut v.field`. If not, it is R.
2. Is it stored? Check `yo doc ./src --format json` for the type in a field, an enum payload, a module `::` binding, or a stored closure, directly or under `Rc`/`Option`/`ArrayList`. If not, it is L.
3. Reachability, by hand (25 cases or fewer): if a stored use always has the context on the path as a parameter, it is L with restructuring; otherwise it is S.

```yo ignore
EvalContext :: struct(expected_type : Option(TypeValue), ...);          // L
saved := replace(&mut ctx.expected_type, .None); ...; ctx.expected_type = saved;   // E0901 residue via std/mem
Env :: struct(frames : Rc(RefCell(ArrayList(Frame))));                   // S, shape (1)
```

**Estimate** (206 `src/` declarations):

- R ≈ 86.
- L ≈ 100: `EvalContext`, `FunctionGenerationContext`, the seven `*Ctx` types, the option/outcome records and the build-runner contexts.
- S ≈ 15–20: `Environment`, `Frame`, `FrameNameIndex`, `ExprInfo` and its table, `Emitter`, `CodeGenContext`, the module-manager and build registries, and `DocState`.
- The three `ref(enum)`s are V4's shared trees and become read-only `Rc`.

**Implementation.**

1. Amend `plans/VALUES_BY_DEFAULT.md` §V5 (~L9719, ~L1064, ~L9396) and the schedule's V5 rows first.
2. Extend `src_census.py` with steps 1–2.
3. Migrate per file, all L declarations before any S.
4. Perf-gate each S type: an ABBA `check ./src` run within 3% wall time and RSS, plus the fixpoint.
5. Re-baseline the ratchet afterwards.

**User form.** The docs and the `yo explain` text for #1707 ask two questions:

1. Is it written after construction?
2. Is it needed by two owners that outlive each other's calls?

The answers lead to a plain struct, `&mut`, or `Rc(RefCell(S))`. The README projects migrate by hand the same way.

**Residual risk.**

- L threading can surface E0910 at a call that lends the context twice (0 such calls measured today). Fix the call, not the type.
- The `replace` residue adds about 126 save/restore pairs.
- The S choices for `Environment` and `ExprInfo` carry the RSS risk.
