# VERDICTS-28 — BRIEF-28: call-once callback slots after G1; the type of a `mut(name)` binding in a `&` match

Written 2026-11-06 by the coordinator session, under the maintainer's standing delegation
("design questions are decided by a Fable consult"; no fable model is configured on this
host's harness, so the coordinator session conducted the consult on the session model at max
reasoning, against develop `8d475cd81`). Binding verdicts. Read against BRIEF-28
(`v0273/fable/BRIEF-28-callonce-slots-and-mut-binding.md`).

Standing preferences applied: the semantically exact model over a coercion or patch rule;
breadth and a release slip are acceptable; no backward-compatibility scaffolding; explicit
beats cheap for LLM-written Yo; "design Yo correct".

---

## Q1 — call-once callback slots once `fn_slot_admits_capture_fnmut` is deleted

### Verdict

**(B) Uniform `&mut Impl(FnMut(...))` for every non-escaping callback slot in std,
call-once included.** `&Impl(Fn(...))` survives only where the callback is shared, stored
beyond the call, or called from another thread. No fourth parameter mode is introduced.

The exact model: a non-escaping callback the callee may call **zero or more times** before
returning has exactly the callee's obligation "mutable access through a reference" — and a
call-once slot is a special case of call-repeatedly (a slot that admits `FnMut` admits every
call-once use; the converse is false, which is precisely why `FnMut` is the wider slot and
`Fn` the narrower lie once a body writes a capture). Option (A)'s taxonomy — "call-once for
a side effect becomes `FnMut`, call-once for a value stays `Fn`" — rebuilds the exemption
lattice G1 deletes: which category a slot falls into is a per-slot judgment about *how
callers happen to use it*, not about what the callee does, and every slot that stays `Fn`
under (A) does so only because no current test writes a capture. One rule, no categories.

By-value `Impl(FnOnce)` — Rust's exact call-once slot, the only one that admits moving a
capture out — is unreachable today: a closure holding a capture is second-class (decision
43) and cannot be passed by value (E0909), and the "non-escaping consuming" fourth mode that
decision 37 rejected would resurrect the `sink` machinery (`param_is_sink`) whose deletion is
already scheduled after V5 Generation B. That rejection stands. The by-value `FnOnce` slot
question therefore rides with `sink`'s deletion (v0.2.77), not with G1; `io.async` remains
the one spelled consuming exception, and `with_mut`'s `sink(body) : Impl(FnOnce)` is
untouched until then.

The named-closure cost — `mut(g)` on the binding, `&mut g` at the call — is the explicitness
the maintainer prefers; inline literals infer the bound and are unchanged at every existing
call site (verified on the seed by the G1 agent's probe3).

### Rule text (replaces decision 37's call-once bullet, `plans/VALUES_BY_DEFAULT.md` ~L3209)

> **Non-escaping callback parameters take `f : &mut Impl(FnMut(...))`, call-once included**
> (`Option`/`Result` `map`/`map_err`/`and_then`/`or_else`/`inspect`/`map_or`/`map_or_else`/
> `unwrap_or_else`/`ok_or_else`/…, `Once.call`, `OnceCell.get_or_init`/`get_or_insert_with`,
> the `*_lazy` loggers, `RefCell.with`/`replace_with`, the `with_lock` bodies, the Iterator
> and stream adapters): the callee calls the closure zero or more times before returning and
> never stores it, so mutable access through a reference is exactly the callee's obligation,
> and `FnMut` — never `Fn` — is what a body that writes a capture needs. A named closure
> passed to such a slot is bound `mut(g)` and passed `&mut g`; an inline literal infers the
> bound. `&Impl(Fn(...))` stays only where the callback is shared, stored beyond the call,
> or called from another thread (`thread.spawn_blocking`'s `sink(cb) : Impl(Fn() -> T, Send)`
> until `sink`'s deletion, the http `handler`). A closure that must move a capture out still
> has no slot (second-class closures cannot be passed by value, E0909); `io.async` is the
> spelled consuming exception, and the by-value `FnOnce` slot question rides with `sink`'s
> deletion (decision 30's schedule).

### Rejected options

- **(A) Side-effect call-once slots only.** Rejected: a per-slot side-effect/value taxonomy
  is the exemption lattice again — semantics by census of current callers. The `map(f)` that
  stays `&Impl(Fn)` under (A) rejects the same closure `inspect` accepts, with no difference
  in what the callee does.
- **(C) Keep `&Impl(Fn)`, rewrite the tests** (a `RefCell`, or a loop). Rejected: it guts
  `inspect`, `Once.call` and `OnceCell.get_or_init` — their tests exist to show a capture
  being written once — and it leaves decision 37's bullet claiming "bodies may borrow `&mut`
  captures" while the evaluator raises E0913 for exactly that.
- **Revisit decision 37; add a non-escaping consuming mode / by-value `FnOnce` slots now.**
  Rejected for this window: it is the `sink` design question, and it is scheduled with
  `sink`'s deletion after V5 Generation B (v0.2.77). G1 must not grow it.

### Tests that pin it

- The existing call-once call sites keep passing unchanged (inline literals):
  `tests/prelude.test.yo` (`inspect` ×3), `tests/sync/once.test.yo` (`Once.call`,
  `OnceCell.get_or_init`), `tests/std_export_coverage.test.yo` (the `*_lazy` family).
- New E0913 pins in `tests/fn_mut.test.yo`: a generic `F <: Fn` bound slot, an annotated
  `Impl(Fn)` local, and `dyn` into `Dyn(Fn)` — each holding a `&mut` capture — all E0913
  once the predicate is gone (G1 STATE step 3).
- A committed version of probe3: a named `mut(less) : Impl(FnMut)` passed `&mut less` to a
  call-once slot, writing its capture.
- Corpus rows `closure-push-capture`, `closure-push-capture-then-write`,
  `closure-param-into-capture` switch to `f : &mut Impl(FnMut(v : &i32) -> unit)` and the
  `today` column is re-recorded where a verdict moves (G1 STATE step 4).

### Placement

Inside **G1's PR** (`vbd/g1-fnmut-slots`), **v0.2.76**: the call-once switch is std + tests
only, stacked as a commit before the predicate-deletion commit (the agent already holds the
deletion last for exactly this). Not seed-gated: seed v0.2.75 carries `FnMut`, `check ./std`
was 170/170 before the switch, and probe3 compiles and runs on the seed.

---

## Q2 — the type of a `mut(name)` binding in a `&` match

### Verdict

**(1) Rust's reading: the binding is a by-value binding of type `T`.** Finish what #1798
started: the runtime binding already IS an owned copy, so the typing must say so.
`is_borrow_match_binding` stays unset on a `mut(...)` binding of a `&` match, under both
spellings of a borrowed scrutinee (`match(&x, …)` and a reference binding matched bare).

- The binding is read and written without `.*`, and is reassignable: `x = i32(10)` works and
  changes only the copy. `x.*` on it is an error (it is not a reference) — pin whatever
  diagnostic the non-reference spelling gives.
- A `Copy` `T` is a plain copy. A move-only `T` is **E0901** ("cannot copy a move-only value
  out of a borrow"), with a help line pointing at the reference binding: bind it without
  `mut` and read/mutate through the reference where the lend allows. Never a bitwise copy
  whose drop would release the owner's data — that hazard is what #1798 fixed and E0908
  guards; E0901 keeps guarding it at the new typing.

**Why not Rust 2024's hard error (option 2).** Rust 2024 rejects `mut` under a non-move
default binding mode because in Rust `mut x` historically did NOT mean by-value — it made a
mutable binding *of the reference*, a lie about what the program does. In Yo, `mut(name)`
DOES mean by-value: that is #1798's landed semantics, and it is what `mut(c) := e` means in
every other binding position. There is no lie to remove; the marker does exactly what it
says, and it means the same thing in a match arm as everywhere else. One meaning everywhere
beats two spellings for the same copy. Option 2 would also re-litigate a fix that landed
yesterday for an S1 use-after-free, to recover explicitness the marker already carries.

### Rule text (`plans/VALUES_BY_DEFAULT.md`, decision 43's match-bindings section)

> **A `mut(name)` binding of a `&` match is a by-value binding of type `T`** — a copy of its
> part, as Rust 2021's `mut` resets the default binding mode: it is read and written without
> `.*`, it is reassignable, and a write changes only the copy. The deref rule does not apply
> to it. The rule is the same under both spellings of a borrowed scrutinee (`match(&x, …)`
> and a reference binding matched bare). A `Copy` `T` is a plain copy; a move-only `T` is
> E0901 (cannot copy a move-only value out of a borrow) — bind the reference instead. The
> non-`mut` bindings of a `&` match remain references into the scrutinee's place.

### Rejected options

- **(2) Reject the marker with a repair.** Rejected: see above — Rust 2024's error removes a
  lie that does not exist in Yo's semantics; #1798 already made the marker truthful.
- **(3) Keep today's behavior.** Rejected: the marker is currently unusable under
  `match(&x, …)` (`x = 10` is E0926, `x.* = 10` is E0908) while meaning something different
  under the bare-reference spelling — the worst of the three.

### Migration

**No `yo fix` mode.** Under `match(&x, …)` both whole-value spellings are errors today, so
no working program can be relying on the marker there — only error pins change, to pins of
the new behavior. Under the bare-reference spelling, field writes into the copy work today
and keep working; only the typing changes from `&T` to `T`. Sweep `tests/` and `src/` for
`mut(` bindings in `&` matches to confirm (expect only the #1798-era pins).

### Tests that pin it

- `match(&e, .Two(mut(x), _) => …)`: `x = i32(10)` then `x == i32(10)`; a read without
  `.*`; `x.*` is an error (pin the diagnostic).
- Move-only `T` under `mut(...)` in a `&` match: E0901 with the copy-out message.
- `r := &o; match(r, .Some(mut(d)) => d.n = i32(7))`: still writes only the copy, and
  `d = <new T>` now also works (same typing as the `match(&x, …)` spelling).
- The E0926/E0908 error pins from #1798's tests (`tests/borrow_spelling.test.yo`,
  `tests/local_borrows.test.yo`) update to the new behavior; the S1 write-through-shared
  corpus rows stay red-by-design.

### Placement

A small standalone evaluator PR, **v0.2.76** (it completes the binding semantics family the
N1e-2b gate tests exercise, and #1798's pins must not ship a release claiming a typing the
deref rule contradicts). Not seed-gated. Owner: the first free lane after the current wave
(the N2 lane after E0613 is the natural owner — same files, same tests). The implementing
PR closes `issues/retired/2026-11-06-a-mut-binding-of-a-borrowed-match-reads-as-a-reference.md`
with this verdict and cites it in the body.
