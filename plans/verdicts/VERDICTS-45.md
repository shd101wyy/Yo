# VERDICTS-45 — a bare reference binding IS a valid `-> &T` result: the result slot is an R1 reference slot (P8's rule accepted; "keep rejecting" overruled); `&x.*` stays legal; no fmt/fix action

**Binding, 2026-11-10.** Read against `origin/develop` (at or past `8d475cd81`) and `vbd/p8-ctl-ref-results` `c3afd6cfe`
(`src/expr.yo` `_projection_tail` / `_projection_read_tail`, `src/evaluator/builtins/ptr_fns.yo`
`evaluate_address_call`, `_projection_root_name_error`, `_local_borrow_root_error`; `tests/ref_return_ban.test.yo`,
`tests/borrow_spelling.test.yo`, `tests/origins/reference_read_rule.test.yo`), the stat of
`vbd/r3-binder-ref-results`, `issues/fixed/2026-11-08-a-generic-projection-whose-body-is-its-reference-parameter-emits-invalid-c.md`,
the two 2026-11-07 issues (ctl `return(key)`, closure literal), VERDICTS-23 R1–R3, VERDICTS-25, VERDICTS-41 Q1.
Probed with the P8 lane's own binary (`Yo-wt/plane-p8/yo-out/.../yo`, built from `c3afd6cfe`); probe results are
marked "measured" below. Nothing else was built or run.

## Verdict

1. **Accept.** `(fn(x : &i32) -> &i32)(x)`, its generic twin, `return(x)`, a ctl operation's `return(key)` and a
   closure literal `(v : &i32) => v` are valid. The coordinator's un-consulted "keep rejecting" and the sentence in
   the fixed issue ("a projection body's tail is the place-lend position, not one of those") are overruled. P8's
   reading of R1 is the correct one.
2. **The rule (R-RESULT), stated by type, not by syntax.** The result position of a function, closure or ctl
   operation whose result type is `&T` / `&mut T` is a **reference slot** in R1's sense, exactly like a `&T`
   parameter slot, payload or field. Each leaf of the body's result chain (the tail, every `return(e)`, block tails
   and `cond`/`match` arm tails, recursively) must be a reference-typed expression, and it IS the reference:
   - `&place` / `&mut place` (decision 24's form, unchanged);
   - a **reference binding read**: a parameter, a local borrow (`r := &b.v`), a re-pointable borrow, a `match`
     reference-payload binding, a borrowed-scrutinee binding. This is what P8 lands;
   - a **reference-typed field read** (`h.r` with `r : &T`) and a **projection call** (`r.get()`). Same rule, not in
     P8: follow-up **P8b** (item 7). Until P8b they keep today's errors and today's spellings (`&h.r.*`,
     `&r.get()`).
   Because the slot's type is declared, the check is **per leaf**: a value leaf is the decision-24 error at that
   leaf. VERDICTS-41's all-leaves test is for the *unannotated* `:=`, where the chain decides the type; here the
   signature decides it. Same leaf set, same R1, two slot kinds — that is the consistency.
3. **Modes.** `&` binding into `&T`: the reference (a copy; `&T` is `Copy`). `&mut` binding into `&mut T`: a
   reborrow for the result's origin; no "moved-out" state is needed, since every result position is an exit and the
   binding dies there (Rust moves or reborrows; unobservable). `&mut` binding into `&T`: accepted, a shared reborrow
   (Rust accepts `fn f(k: &mut i32) -> &i32 { k }`). `&` binding into `&mut T`: error, P8's text ("is a `&`
   reference: it cannot be handed out as `&mut`").
4. **Origin checks are exactly `&x.*`'s — one code path, no second rule.** A parameter: its origin must be in the
   result's origin set (the spelled-origin / elision check, E0925 on a mismatch). A local borrow: every place it
   freezes, over its re-points, must be rooted at a reference parameter that passes the same check (P8's
   `_local_borrow_root_error`; it also fixes `&r.*`, which is right: one rule for both spellings); a body local is
   E0912. A payload / borrowed-match binding: the existing scrutinee rules. A closure capture: E0923 (O2, per-call
   origin). A handler resuming with a capture E0923, with a local E0912. A by-value name, a `::` constant, a
   module-level binding: evaluated as written, i.e. the decision-24 "this body has type `T`" error. A raw `*(T)`
   name in a `pragma(AllowUnsafe)` file stays what it was.
5. **`&x.*` stays legal, forever.** It is not a special spelling to retire: it is `&place` with the place `x.*`,
   and it is the only form that extends (`&x.*.f`, `&x.*(i)`). No warning, no lint.
6. **`yo fmt`: nothing. `yo fix`: nothing, no `--migrate` mode.** The change only widens what is accepted. No tree
   sweep: **`src/` and `std/` must keep `&x.*` until `SEED_VERSION` carries P8** (the seed rejects the bare form at
   stage 1); after that, new code may write either, and nobody rewrites old code.
7. **Staging.** P8 merges with the binding leaf (plus the three required fixes in "Before P8 merges"). R3
   (`vbd/r3-binder-ref-results`) stays stacked on it unchanged. P8b (field read and projection call as bare result
   leaves; deletes the "write `&r.get()`" diagnostic of #1838 and makes `rrb_forward_bare` positive) is a separate
   PR in the same release if a slot is free, else the next; it is not a P8 gate.

## Reasoning

**The rejection rested on a category that decision 43 deleted.** Decision 24 (pre-43) said a `-> &T` body "yields a
place written `&place`" because a borrow was a mode, not a type: there was no reference *value* to return, so the
tail had to be a lend site. Since decision 43 and N1e-2b, `&T` is a type, a reference binding's `Variable.ty` is
`Reference(T, m, origin)`, and R1 says: "where the slot is a reference, an unbound binder, or a binder bound to a
reference, the read IS the reference". A function result declared `&T` is a slot of type `&T`. The fixed issue's
argument that it is "the place-lend position, not one of those" enumerates R1's *examples* (slot, payload, field,
binder) as if they were an exclusive list; R1's criterion is the expected type. Nothing distinguishes "the callee's
`&T` parameter slot receives `x`" (accepted, `f(x)`) from "the caller's `&T` result slot receives `x`".

**Develop is already inconsistent with itself, and VERDICTS-41 fixed the direction.** R-TAIL makes
`z := { r }` and `z := cond(c => a, true => b)` bind the reference when the leaves are reference binding reads; I
noted there that the function-result chain "already follows block tails" and that two readings of one syntax chosen
by the enclosing construct is what must not be frozen. Keeping the rejection would give exactly that: `r` at a block
tail is a reference for `:=` and a `T` value for `-> &T`. And the message a user gets today — "this body has type
`i32`" for a binding whose hover, `type_of` and E0926 text all say `&i32` — is false under N1e-2b.

**The one-spelling argument does not hold.** "Explicit over cheap for LLM-written Yo" favours a single spelling
only when the two differ in meaning or cost. `x` and `&x.*` in a `&T` slot denote the same pointer with the same
origin; `&x.*` is a deref-then-relend that exists only to satisfy the pre-43 grammar. Every model trained on Rust
writes `{ x }` first; the rejected program is the common one (`id`, `min_by_ref`, `get_or(&self, d : &T) -> &T`),
and the ctl / closure-literal issues are that same program in two more positions. R1 already removed the parallel
`.*`/`&` dance at call arguments; the result slot is the last hold-out.

**Why not also retire `&x.*`.** It is not a redundancy to remove but the general construct applied to a trivial
place. Banning `&x.*` while keeping `&x.*.f` would be a special case, which is the opposite of exact.

**On P8's mechanism.** The parse-time rewrite of an identifier in result position to a marked `addr_of(name.*)`,
kept at evaluation only when the name resolves to a reference binding and otherwise evaluated as written, is an
acceptable *implementation* of the binding leaf: resolution happens in the evaluator with types in hand, so it is
type-directed where it matters, and it reuses `&x.*`'s root, mode and origin checks instead of copying them. It is
not the rule. The rule is item 2, and the docs and diagnostics must state it that way; P8b's field and call leaves
should be decided where the leaf's `ExprInfo.ty` is known (the `result_chain_reference_mode_of` walk VERDICTS-41
specified is the natural shared predicate), not by widening the syntactic rewrite to more node shapes.

**Rust parity.** `fn id<T>(x: &T) -> &T { x }`, `fn f(k: &mut i32) -> &i32 { k }`, `|v: &i32| v` into
`impl Fn(&i32) -> &i32`: all accepted; `fn f(k: &i32) -> &mut i32 { k }` rejected. Item 3 matches each.

## Measured on the P8 binary (`c3afd6cfe`)

- `cond(c => a, true => b)` with `a, b : &i32` into `-> &i32`: accepted, runs, returns the right place.
- `r := &k.*; r` as a tail: accepted and runs.
- `g :: (fn(k : &mut i32) -> &mut i32)(k)`; caller `r := g(a); a.* = 4; r.* = 3`: E0911 at the write, naming `r`'s
  borrow of `a`. The result's origin is the parameter's, as required.
- `(fn(k : i32) -> &i32)(k)`: rejected with the decision-24 text, **but the span is wrong**:
  `--> auto-generated://projection-ref-read:11:32`, underlining the whole line. The marker token's module path leaks
  into the diagnostic.
- `(fn(h : &H) -> &i32)(h.r)` with `r : &i32`: rejected ("this body has type `i32`"). That is P8b.
- Outside this question but seen: `r := k` with `k : &i32` is E0926 on the P8 binary. VERDICTS-41 R-TAIL lists a
  reference-binding read as a leaf that binds the reference under an unannotated `:=`; whether that leaf has landed
  is the R-TAIL lane's to confirm, not P8's.
- Not probed: `&mut` binding into a `&T` result (item 3's downgrade), a closure literal with no expected type.

## Before P8 merges (required)

1. **The by-value-name diagnostic's location** (measured above): the error for a non-reference name in result
   position must point at the name in the user's file, as on develop. Evaluate the original atom with its own token,
   or restore the path on the error; add the span to the test's expectation if `comptime_expect_error` can pin it,
   else a cli-case.
2. **The decision-24 message** names only `&place`. New text: "its result is a reference: a place written `&place`,
   or a reference binding (`x` for `x : &T`), and this body has type `T`". Same change in `yo explain` for that
   entry and in the E0912 registry sentence if it says "written `&place`".
3. **Tests added to the P8 set** (`tests/origins/reference_read_rule.test.yo`):
   - positive: `(fn(k : &mut i32) -> &i32)(k)` (shared reborrow of a `&mut`); `cond` and `match` arms that are bare
     bindings; a mixed chain `cond(c => a, true => &b.v)`; a move-only pointee (`&String`) through the generic id
     (proves no pointee copy);
   - negative: `(fn(a : &i32, b : &i32) -> &(i32, a))(b)` is the origin-mismatch error, the same code and text as
     `&b.*` gives; the caller-side canary above (E0911 after `r := g(a)`); a closure returning a capture bare is
     E0923; a by-value name is the decision-24 error at the right span.
   - keep `rrb_id` (`&x.*`) beside `rrb_id_bare`: both spellings are pinned as legal.
   P8's edits to `tests/borrow_spelling.test.yo` and `tests/ref_return_ban.test.yo` are approved as written.

## Record keeping

- `issues/fixed/2026-11-08-a-generic-projection-…-emits-invalid-c.md`: do not rewrite; append a dated section
  "Superseded 2026-11-10 (VERDICTS-45)": the bare body is accepted in both forms, as the issue's original
  "Expected" said; #1838's per-instantiation check stays (it is what makes the generic form checked at all).
- `plans/VALUES_BY_DEFAULT.md` decision 24: one dated line — the result slot is a reference slot (R1); `&place` is
  one leaf form, a reference binding another; field read and projection call follow in P8b.
- `plans/backlog/BORROW_CHECKER_COMPLETENESS.md` §7 P8: P8's own 2026-11-09 entry stands; add the P8b row and
  R-RESULT's per-leaf wording beside P2's R-TAIL.
- Cheatsheets / `.github/instructions/yo-syntax.instructions.md` and the language pack (`yo context`): wherever
  "a `-> &T` body is written `&place`" appears, add the bare reference binding. Docs in both `docs/en-US` and
  `docs/zh-CN`. If skills text changes, the 7 cli goldens move.
- Tier 1 for P8: check whether any workflow runs `tests/origins/*` or `tests/ref_return_ban.test.yo` with the SEED
  (the FV-job class of #1440); the new positives fail under a seed that predates P8.

## P8b (follow-up, same rule)

A reference-typed field read (`h.r`, origin = the field type's origin, which must be within the result's origin;
VERDICTS-23 R3's "the payload TYPE's origin, not the holder's place") and a projection call (`r.get()`, roots =
the call's own lent arguments, each checked as P8 checks a local borrow's places) are reference leaves of a `&T`
result. `&h.r.*` and `&r.get()` stay legal (item 5). The #1838 diagnostic "write `&r.get()`" is deleted, and
`rrb_forward_bare` becomes a positive test beside `rrb_forward`. P8's `through_cell` rejection in
`_local_borrow_root_error` ("a place below a reference cell is the cell's storage") is a sound over-rejection for
P8 and is replaced by the field-origin rule here. A closure literal with no expected result type infers `&T` when
all leaves are reference leaves (R-TAIL applied to the inferred result); pin it here if P8 does not already do it.
