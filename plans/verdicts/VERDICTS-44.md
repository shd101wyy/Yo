# VERDICTS-44 — a closure capturing a reference binding: the capture is a by-value capture of a `&T` value (option A, amended)

**Binding, 2026-11-10.** Fable consult for the bugs2 lane's item 6 (`~/Workspace/Yo-wt/vbd-logs/bugs2/STATE.md`, `QUESTION item 6`).
Read against origin/develop `9e4e9956e`: `plans/backlog/REFERENCES_AND_ORIGINS.md` O7 (Closures), O8; `plans/backlog/BORROW_CHECKER_COMPLETENESS.md`
§3 (R-CLOSURE-LIT) and rows P3/P4/P10; `plans/VALUES_BY_DEFAULT.md` decisions 35, 38, 43, 47; VERDICTS-13 §11, VERDICTS-23 (R1), VERDICTS-28,
VERDICTS-31 (P3, P4), VERDICTS-37; `src/env.yo` `is_capture_list_value_binding`; `src/evaluator/utils.yo` `reference_read_wanted`,
`deref_rule_applies`, `reject_reference_without_deref`; the two issues. Probes: 19 programs in `/tmp/fable44/` (tmpfs, not durable), checked with
`/tmp/bugs2_yo_i1` (develop src) against `~/Workspace/Yo-wt/bugs2-i2/std`; one compiled with `--sanitize address` and run. Nothing in the
repository was edited, built or tested.

## Verdict

**(A), amended. (B) and (C) are rejected.**

A capture is a **binder**: the entry `name : e` (pun `name` = `name : name`) evaluates `e` at the literal into the closure's record exactly as
`name := e` would, and an implicit capture of `name` is the entry `name`. A reference binding's value is a `&T` (N1e-2b), so:

1. **`&T`: the capture copies the reference.** `{ y }`, `{ r : y }` and an implicit capture of `y : &T` (a parameter, `self : &Self`, `y := &x`,
   a `match`/`for` binding, a projection result) give the closure a field of type `&(T, o)`, `o` the REFERENCE's origin (what `y` refers to), not
   the binding `y`'s place. `y` stays usable (`&T` is `Copy`). No `___dup`/`___drop` is synthesized for the field. No E0926, no E0901.
2. **`&mut T`: the capture moves the reference** (the lane's "reborrow" is amended). `&mut T` is move-only, so decision 35's by-value rule applies
   as written: the capture must be `m`'s last use, otherwise E0901, whose help names the reborrow entry `{ m : &mut m.* }` (which works today,
   probe `b5`). Same for an implicit capture. Yo's captures are by value (Rust's `move` closure); a borrow is always spelled, as `{ &mut count }` is
   for a local. A reborrow by default would be a second meaning for a by-value entry.
3. **Escape is enforced by the closure's origin, R-CLOSURE-LIT's by-value clause** ("a by-value capture of an origin-carrying value is its
   origin"), which is **not built today** and is an open S1 (below). Every by-value capture whose type carries an origin — a `&T`, a `&mut T`, a
   holder struct, a borrowing closure or future — contributes its origin's places, each in its mode, to the closure's origin. Nothing else is new:
   the existing checks read that set.
4. **Release: v0.2.77, Generation A** (compiler only; std/src text unchanged). `&T` captures plus the S1 clause are one PR and are required;
   `&mut T` moves are a second PR, v0.2.77 if capacity, else v0.2.78.

## Why

- **It is the plan as written.** R-CLOSURE-LIT already defines a by-value capture of an origin-carrying value; row P10 names `let c = || x;`
  with `x : &T`; VERDICTS-23 lists "a capture" among the bindings typed `Reference`. E0926 at a capture entry is VERDICTS-13 §11's retype guard
  ("capture entries follow the same ban"), and the retype has landed, as P3 said when it deleted kind 2.
- **(B) rejected.** It keeps a guard as a permanent rule. `{ q : &p.* }` stays legal, but as the only spelling it forces a rename or a
  self-shadow for the commonest capture (`self`, a `&T` parameter), and it leaves implicit capture of a `Copy` value (`&T`) an error.
- **(C) rejected, for a stronger reason than the lane's.** Since P3 (#1841), `&p` on a reference binding is `&&T` with origin `{(p, &)}`
  (measured: `q := &y` checks). `{ &p }` therefore already has one exact meaning: a borrow of the BINDING. A future built from it borrows the
  local `p`, so returning it must fail, which is the opposite of what issue 2026-11-05 needs.
- **`&mut` moves rather than reborrows** because decision 43 says a `&mut T` in a non-`&mut` slot moves at its last use, and decision 35 says a
  by-value entry of a move-only value moves at its last use. The only observable difference is whether `m` is usable after the closure dies; the
  user who wants that writes the reborrow.

## Measured on develop (the facts the rule rests on)

| Probe | Program | Result |
| --- | --- | --- |
| a2, b6 | `{ y }` on `y := &x`; `{ m }` on `m := &mut x` | E0926 kind 0 |
| b3 | `q := &y` then `{ &y }` | the `:=` checks (P3); the capture pun is still E0926 kind 2 — P3 residue |
| a3 | implicit capture of `y := &x` | untagged error "Cannot capture the borrow 'y' … Name it `{ &y }`" — names a rejected spelling |
| c6 | implicit capture of `p : &P`, move-only `P` | E0901 "the capture moves it" |
| a5, a6 | `{ r : &p.* }` returned | E0909 (correct today; P4 will allow a5) |
| b5 | `{ r : &mut m.* }`, write `m.*` beside the live closure | E0910 (correct) |
| **c1** | holder `h := V(x)(r : &x)`, `{ h }`, then `x = 3`, then `g()` | **accepted** — a write under a live `&` |
| **c2, d2** | the same closure RETURNED over a local | **accepted by `check`; ASan heap-use-after-free at run time** |
| d1 | `q := id(m)` at `m`'s last use, `m : &mut i32` (local and parameter) | E0901 "cannot be moved either" — decision 43's move is unbuilt |
| a1, b2 | `q := y`, `(y, i32(1))` | E0926 kind 0, while `(q : &i32) = y`, `id(y)`, `.Some(y)` check |
| c5 | `q := id(y)` then `{ q }` | E0926 whose text says `&&i32` for a `&i32` binding |

## The rule, exactly

**R-CAP-1 (the read).** A bare reference binding as a capture entry's initializer, or as an implicitly captured name, is a reference read (R1):
the field's type is `reference_binding_read_type`'s result. Gated by `deref_rule_applies` like every R1 read: the exempt trees keep the old
whole-value reading until Generation B deletes the exemption (v0.2.78). The entry stays decision 47's param-like immutable binding.

**R-CAP-2 (the origin; ungated, every tree).** For each by-value capture (entry or implicit) whose type satisfies `type_carries_origin`, the
closure records a capture borrow per place of that value's origin, in the entry's mode: a parameter-rooted reference contributes the parameter's
origin, a local-rooted one the local. From there the existing machinery applies unchanged:
- today: second-class (E0909 at return, store, `dyn`, `sink`, spawn, type argument); the roots are frozen or exclusively held for the closure's
  live range (E0911/E0910); an `io.async` literal is a borrowing `Future(T, p)` whose return rule maps parameter origins to the caller
  (forwarding accepted, a local is E0912);
- after P4: the closure's type carries the origin; returning over a local is E0912, a slot whose origin does not subsume it is E0923, and E0909
  remains only where no origin can follow (`Send`/spawn, `Dyn(Fn(...))` without an origin, module level, `extern`, `Rc`/`Arc` payloads).

**R-CAP-3 (classification).**
- A `&T` capture does not change the closure's trait and keeps it `Copy` when its other captures allow.
- A `&mut T` capture makes the closure `FnMut` by its captures alone and move-only (`capture_struct_is_fnmut` extended from a `&mut` entry to a
  by-value field of type `&mut T`); at an `Fn` slot that is E0913, as for a `&mut` entry today. Decision 38 B (lent exclusively) applies.
- A body write through a captured `&T` is the ordinary immutable-reference error. A re-point of a captured reference is E0917 under
  `Fn`/`FnOnce`; under `FnMut` it is a store into the closure's state, governed by VERDICTS-37 Q2/Q3 as written.
- Not `Send`: never an `io.spawn` or thread capture (O8).

**R-CAP-4 (`{ &y }` on a reference binding)** is `y : &y`, a `&&T` borrowing the binding, origin `{(y, &)}`. Delete E0926 kind 2 at the capture
pun (P3's residue). `{ q : &p.* }` and `{ q : &p.field }` stay as the reborrow and projection entries.

**`&mut` moves (PR 2).** A `&mut T` BINDING is a movable value; only its referent cannot be moved out. Narrow the "it is a `&mut` borrow, which
names storage the caller owns" predicate accordingly, so `q := id(m)` at `m`'s last use checks (d1) and the capture uses the same last-use path.
Until PR 2 lands, `{ m }` and an implicit capture of a `&mut T` binding stay rejected, with the help text corrected to `{ m : &mut m.* }`.

**The same guard outside captures (PR 3, not blocking).** VERDICTS-23 R1 already says "`y := value`: a `&U`" and that kind 0 fires "only where
the expected type is a concrete non-reference". As built, `q := y` and an untyped tuple/array component are still E0926. That is the same guard;
delete it under the same gate so a capture entry and `:=` agree. v0.2.77 if capacity, else with Generation B.

## Diagnostics

- E0926 never fires at a capture entry or implicit capture (kinds 0 and 2).
- The untagged "Cannot capture the borrow … implicitly" error is deleted for `&`; for `&mut` it becomes the E0901 not-last-use text naming
  `{ m : &mut m.* }`.
- E0909/E0912/E0911/E0910 name a by-value reference capture as "the capture `y`, a `&T` copied from `y`", and the root it reaches.
- When the offending capture is `&name` and `name` is itself a reference binding, the help adds: "`{ name }` captures the reference itself, whose
  origin is what `name` refers to".
- `yo explain` E0926/E0909 (en + zh-CN), cheatsheet lines ~633, ~1540, ~1565, the closure skill and `docs/*/` closures pages: teach `{ p }` first,
  `{ q : &p.field }` for a projection, `{ m : &mut m.* }` for a reborrow.

## Tests

Corpus rows in `tests/origins/corpus/` (+ `corpus.tsv`), unit cases in `tests/local_borrows.test.yo` and the capture-list test file.

Positive (run, and under ASan in the corpus job):
- `closure-captures-ref-binding` (the 2026-11-06 reproducer), `-renamed` (`{ r : y }`), `-implicit`.
- `async-captures-ref-param`: the 2026-11-05 reproducer with move-only `P`, as `{ p }` and implicit; the future is returned and awaited.
- `closure-captures-self-ref`: a `self : &Self` method of a move-only type, closure reads `self.field`.
- `closure-captures-fn-ref-param`: `f : &Impl(Fn() -> unit)` captured and called (`Once.call`'s shape).
- `closure-ref-capture-outlives-binding`: `y := &x` in an inner block, the closure `{ y }` leaves the block and is called — the origin is `x`.
- `closure-ref-capture-is-copy`: `d := c`, both called. `closure-captures-ref-reborrow-entry`: `{ q : &p.* }` regression.

Negative:
- `closure-ref-capture-write-root` (E0911), `closure-holder-capture-write-root` (c1, E0911).
- `closure-ref-capture-returned-over-local` and `closure-holder-capture-returned-over-local` (d2): E0909 now, E0912 after P4. Each gets a
  `tests/origins/unsound/` pair (`X.yo` with the expected code, `X-pos.yo` the accepted twin), so the rejected program is the one ASan faults on.
- `async-ref-capture-local-returned` (E0912); `async-capture-ref-of-ref-returned` (`{ &p }`, E0912 naming the binding, help names `{ p }`).
- `closure-ref-capture-spawn` and `-dyn` (E0909); `closure-ref-capture-body-write` (`y.* = 1`).
- PR 2: `closure-mut-ref-capture-last-use` (pos), `-used-after` (E0901 naming the reborrow), `-fn-slot` (E0913), `-copy` (E0901), and
  `mut-ref-moves-into-generic-slot` (d1, pos).

Gates: `check ./std` and `check ./src` must show zero new errors from R-CAP-2 (a std/src closure that captures a holder by value and escapes
would surface here; fix it in the same PR). C emit-diff: no change expected in std/src (R-CAP-1 is gated there).

## Issues the lane files (I edited nothing)

1. **S1**: a closure that captures an origin-carrying value by value carries no origin — returned over a local it is a use-after-free (d2), and
   its root can be written while it lives (c1). Fixed by R-CAP-2 in PR 1.
2. S3: a `&mut T` binding cannot be moved into a generic slot at its last use (d1). Fixed by PR 2.
3. S3: `q := y` and an untyped composite component are E0926 against VERDICTS-23 R1 (a1, b2). Fixed by PR 3.
4. S3: E0926 prints `&&i32` for a `&i32` binding bound from a call result (c5).

## What this enables, and what it does not

- Closes both capture issues in user files in v0.2.77.
- The capture machinery stops synthesizing `___dup(r)`/`___drop` on reference captures in judged trees, so it no longer needs the E0920
  fall-through or the `auto-generated://` guard. Delete the fall-through in PR 1 if nothing else reaches it. Delete the guard only when a
  `YO_AUDIT_DEREF` census over `auto-generated://` code is zero — derive-generated bodies also lean on it, which I did not measure.
- Generation B (v0.2.78, with the exemption deletion): std/src `{ &p }` on a reference binding becomes `{ p }`. A closure that does not leave
  the frame may keep `{ &p }` (it is `&&T` and auto-derefs); one that escapes over a parameter must change. `{ q : &p.* }` is the spelling both
  the v0.2.77 seed and the tree accept if a bridge is needed.
