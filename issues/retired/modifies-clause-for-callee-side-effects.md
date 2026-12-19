# Which arguments may a callee mutate? The verifier infers it from `old(...)` in the contract

**Kind:** design question (decided; retired into the plan).

**Status:** DECIDED 2026-12-18 by DEFAULT_ON_VERIFICATION.D18 (Fable's ruling on S6a's Q13): the counter-position's default frame, without its clause. `modifies(...)` stays unbuilt. Filed 2026-09-30
by R1 slice 2 of `plans/archive/ATS_STYLE_INDEXED_TYPES.md`.

## The question

Dafny has `modifies`; Yo's contracts have no clause that says which
arguments a callee changes. Two kinds of argument can change under a call:
an `inout` parameter, and a reference-semantics value (an `ArrayList`
handle: `push` writes through `self`). The verifier's call-site rule since
R1 slice 2 (`_callee_call_term`, `src/verifier/vc.yo`) is:

> A named argument bound to a modeled list is rebound to a fresh term after
> the call **iff** the callee's `requires`/`ensures` mention `old(<param>)`
> for that parameter; the callee's ensures then relate the new term to the
> old one, and `old(<param>...)` inside those ensures reads the pre-call
> term (`ctx.call_pre`).

A contract that never writes `old(p)` therefore promises `p` unchanged. That
is the right reading for `assumed()` std specs (they are written to be the
whole truth) and for `inout` integers (the two-state fixture already
assumes it), but it is a convention, not a checked fact: a callee whose
BODY mutates `p` while its ensures says nothing about `old(p)` is verified
at its own body (the body walk sees the mutation through push's contract),
yet callers keep their pre-call knowledge of `p` — unsound if that callee
is `assumed()` and the author forgot the clause.

## Recommendation

Keep the "old mentions modifies" rule for now and make the gap loud rather
than add syntax:

1. When a **walked** (non-assumed) body mutates a list-typed parameter
   (its havoc set contains the parameter name) and no contract clause
   mentions `old(<param>)`, report a subset error naming the parameter
   ("the body mutates `xs` but the contract does not relate it to
   `old(xs)`"). **Done in the same slice** (`verify_function_body`,
   `ctx.mutated_names`; fixture `negative/dml_list_silent_mutation.yo`).
2. For `assumed()` bodies nothing can be checked; the std annotation
   review is the gate. **That gate failed once:** this point used to say
   every mutator in `std/collections/array_list.yo` already wrote its
   `old(self.len())` clause, and only `push` did
   (`issues/fixed/verifier-std-mutators-without-old-self-left-the-list-unchanged.md`).
   Each contracted mutator now mentions `old(self)`, and
   `tests/spec/fixtures/negative/dml_list_mutators_false.yo` pins the
   rebind for each one.
3. Revisit a real `modifies(...)` clause only if (1) turns out to reject
   idiomatic code — it also needs the verifier's heap model (open question
   1 of `FORMAL_VERIFICATION.md`) to mean anything for aliased handles.

## Counter-position (2026-10-14, from the F\* audit's assessment)

The convention should become a surface, and sooner than point 3 says:

- The unchecked corner is exactly the trusted base. Point 2 concedes that
  nothing can be checked for `assumed()` bodies, and that the review gate
  already failed once. Every caller's proof rests on those contracts, so
  the one place where "no `old(p)` means unchanged" is unverifiable is the
  one place it matters most.
- The heap model is not a prerequisite. Dafny's `modifies` and Low\*'s
  `modifies` footprints predate any aliasing precision in those tools: a
  frame clause names what *may* change; the model decides how precisely
  "may" is tracked. Today's per-name list model can consume a clause as it
  consumes `old(p)`.
- VALUES_BY_DEFAULT makes the default free. With unique ownership, a
  by-value parameter cannot be changed by the callee from the caller's
  point of view, and `&mut` is the only way a callee reaches a caller's
  place. So the default frame is "exactly the `&mut` parameters and the
  reference-typed handles", stated by the signature, and a clause is
  needed only to *narrow* it (an `&mut` parameter the callee reads but
  does not write) or to name a ghost footprint. That is Prusti's model
  (ownership gives the frame; permissions only where sharing exists), and
  it is one of the two candidates SELF_VERIFICATION's foundations table
  leaves to L6 ("partially applicable" for parameters; D2 starts L6 with
  singleton `inout` treatment).

Recommendation under this position: keep point 1's loud subset error;
derive the default frame from the signature under VALUES_BY_DEFAULT (by
value: unchanged; `&mut` and reference handles: may change); add
`modifies(...)` only as a narrowing clause; and require every `assumed()`
contract to be explicit about each reference-typed parameter it does not
change, so the trusted base carries no convention. Decide together with
`issues/retired/2026-10-14-effect-operation-contracts.md`, which relied
on the purity frame rule staying as it is for effect operations (retired
2026-11-28: VERDICTS-96 deletes the operations).

## Update (2026-10-23): the convention now covers only checked frames

The convention was also applied to callees nothing checks: a `runtime`-mode
callee that pushes onto its own list parameter under `ensures(true)` left
the caller's list unchanged, and one that reached the caller's list through
a `RefCell` global could not have named it in any clause
(`issues/fixed/2026-10-23-the-call-site-frame-misses-a-list-reached-through-a-refcell-global.md`).
The call site now trusts "no `old(p)` means unchanged" only for a closed
frame: a `ghost_fn`, an `assumed()` contract (point 2's vouched base), or a
function verified in `verify` mode that calls no open-frame callee. Any
other callee rebinds every list in scope after the call, and a `&mut`
argument is always rebound
(`issues/fixed/2026-10-23-a-mut-ref-argument-keeps-its-pre-call-value-at-a-call-site.md`).
That is the counter-position's default frame for the unchecked part of the
call graph; the `assumed()` corner is unchanged and still rests on review.


## Verdict (2026-12-18)

DEFAULT_ON_VERIFICATION.D18: **the frame of a call is its `&mut` arguments.** No other value the caller owns or borrows is havocked, so a refutation never rests on a change the program cannot make. This is the counter-position's default frame read from the signature under VALUES_AND_OWNERSHIP: a by-value argument is the callee's own, and a list is a value, not a reference handle. `modifies(...)` stays unbuilt, since nothing needs narrowing yet.

- The open-frame havoc of the 2026-10-23 update is deleted: it rested on "every `ArrayList` is a reference" and refuted true contracts (`issues/fixed/2026-12-18-an-ordinary-callees-open-frame-refutes-a-true-contract-of-a-caller-that-owns-a-list.md`).
- Point 1's subset error (a walked body that mutates a list parameter with no `old(...)` clause) is deleted too: a `&mut` argument is rebound at every call whatever the contract says.
- What a callee writes through a `&mut` parameter is described by its `ensures`. An `assumed()` contract's silence about a `&mut` parameter still makes the argument unknown after the call, never unchanged.
