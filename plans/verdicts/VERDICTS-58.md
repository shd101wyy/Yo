# VERDICTS-58 — (d) `&mut &(T, p)` is a cut gate owned by the o6 lane; capfix's `io.async` half is confirmed, and its codegen crash is fixed or walled, never answered by reverting #1891

**Binding, 2026-11-12, early (times local).** Read against `origin/develop` `64f33c710`, `origin/vbd/o6-method-lend`, VERDICTS-44/57
and the capfix STATE log, by `git show`/`git diff` only. Nothing built, nothing probed; §4 lists what is inferred.

## 0. (a), (b), (c): known issues

Confirmed. The seed v0.2.76 accepts all three, so they ship as KNOWN ISSUES and **no lane grows**: v57a does not take (b) or
(c), v57b does not add "no summarizable body ⇒ Write". Each is filed as an open S1 with a `tests/origins/unsound/` pair and
listed in the notes. (a) joins VERDICTS-57 §3.4's rule-G issue; (b) and (c) are O7's other halves, v0.2.78; (c)'s direct call
is closed by o6-method-lend when it merges.

## 1. (d) `set(&mut r, &inner)` through `dst : &mut &(Rc(X), p)` — CUT GATE

New surface (P3, #1841), a use-after-free in safe code, and the seed cannot spell it. It is not shipped as a known issue.

**Mechanism (read, not run).** O3-3 is applied at the call by `lend_through` (`src/evaluator/calls/function.yo:9225`). The
declared-origin case works (steps 1–2, rows `swap-different-origins`, `ref-mut-ref-repoint`). The hole is step 3, the flow
write-back for a holder whose origin is inferred: its guard is
`type_carries_origin(&variable_value_type(&hv))` (~line 9497), and `variable_value_type` of a reference binding is its
POINTEE (`Rc(X)`), which carries no origin. So the solved set (`inner`) is never joined into `r`. The `Option(&T)` holder
(`flow-slot-lent-mut`) passes that guard; a bare reference binding does not. The corpus has only the positive
(`swap-inferred-locals`), which is why P3 landed green.

**Owner: the o6 lane's agent, as a NEW PR stacked on `vbd/o6-method-lend`.** That branch rewrites ~100 lines of
`lend_through` and does not touch this guard; a second lane in the same function would conflict. Not v57a (declaration
side, other files), not v57b (access/summary side). `vbd/o6-deletions` and `vbd/o6-method-lend` do not grow and keep their
own READY; if o6-method-lend is not merged by Nov 13 08:00, rebase (d) onto develop (the hunk does not overlap).

1. **Diagnose first, no build.** Run the audit program with `YO_DEBUG_N2B=1` on the tip binary. `[n2b] lend-through &mut arg …`
   printed with no `[n2b] write-back r` after it confirms the guard. Any other trace: go straight to the wall (3).
2. **Fix.** In step 3, when the slot's pointee is itself a reference (`t_slot_is_borrow(&t_slot_pointee(&w_slot))`), the
   holder is the reference binding: test `variable_slot_type(&hv)`, then the existing `bind_join_roots_for`. `inner`'s scope
   end with `r` live is then the existing E0911, as in `flow-slot-lent-mut`. One build.
3. **Wall (fallback, same spot).** A `&mut` argument to a slot `&mut &(T, p)` whose own origin step 1 did not fix, with a
   non-empty solved set, is E0923: "`r`'s origin is inferred, and a `&mut r` lend cannot widen an inferred reference in
   v0.2.77"; help: declare `r` over the union, `(mut(r) : &(T, (outer, inner)))`. Steps 1–2 then check it exactly. Cost:
   `swap-inferred-locals` is re-recorded as E0923 with a note; `swap-declared-union` and `ref-mut-ref-repoint` stay positive.
   Do NOT wall the declaration (`&mut &(T, p)` in a signature): that rejects the sound spelled programs too.
4. **Rows.** `ref-mut-ref-store-narrower` (the audit program, plus its `unsound/` pair), `-declared` (`r` spelled over the
   outer place only: E0923 by step 2, expected green already), positive `-same-scope`; `swap-inferred-locals` stays positive
   under the fix.
5. **Run with the fix binary before READY:** `rp := &mut r; set(rp, &inner)` (the write-back would land on `rp`, not `r`).
   If it is dirty, the wall's predicate (3) covers that argument too; do not build a second write-back path this cycle.
6. **Deadlines.** Target READY Nov 13 12:00; decision point Nov 13 18:00 → wall; latest READY Nov 14 06:00. Tier 1: build,
   both checks, `tests/origins/model_corpus`, `tests/origins/reference_read_rule`, `tests/local_borrows`, the new rows, fmt,
   issue-refs.

## 2. (e) capfix, evaluator half — confirmed

Your instruction to capfix is correct (O8; VERDICTS-44 R-CAP-2, first bullet).

- **Callee:** the `io.async` literal's future carries the origin of `p`'s referent, a parameter origin. Returning it is
  accepted (forwarding). No E0909. A local-rooted capture is E0912; `{ &p }` (a borrow of the binding) is E0912.
- **Caller:** the result future roots at the argument, in `&` mode. A write, move, `&mut` lend or scope-end drop of that
  root while the future is live is E0911; returning the future over a caller's local is E0912.
- capfix's root cause (the capture label shadows its own origin root; fix `3b2e40e02`) is the right fix, and the sibling
  `{ s : y }` hole is the same mechanism and in scope. The evaluator PR merges alone, as soon as it is READY.
- Rows: `async-captures-ref-param` stays positive; add `async-ref-capture-caller-writes-arg` (E0911) and
  `async-ref-capture-local-returned` (E0912). The existing positive has no `main`, so it was never run: add a RUN row
  (with `main`, under ASan). That gap is how the crash below escaped.

## 3. (e) capfix, codegen half — fix or wall; the revert is wrong for it

**The revert of #1891 is not the fallback here.** It would bring back a pre-existing S1 (a by-value holder capture with no
origin, a use-after-free in programs the seed accepted) to remove a crash in programs the seed rejected (`{ p }` was E0926).
A wall is sound on both sides. The revert stays only as the last resort for the EVALUATOR half, if `3b2e40e02` is not green
by Nov 13 18:00; I do not expect it to be used.

1. **Classification, by capfix's seed probe.** Use the seed's spelling, `{ q : &p.* }`, returned and awaited.
   - Seed rejects it, or runs clean: new → **CUT GATE**, capfix, second PR.
   - Seed accepts and crashes the same way: pre-existing → KNOWN ISSUE (open S1). The wall below is still the right
     change (the program is undefined on every run, so rejecting it loses nothing), but it is not gating: land it only if
     a cycle is left after the evaluator PR.
2. **Fix only if it is one emission site.** Emit the C for the probe. If `p` is a C pointer in the callee and the capture
   record takes `&p` where it should copy `p`, fix that site (R-CAP-1: the capture copies the reference). If the `&T`
   parameter is lowered as a by-value C copy, the callee has no caller address to capture: that is ABI work, v0.2.78. Wall.
3. **Wall.** An `io.async` literal whose future leaves the function while holding a `&`-mode capture of a `&T` PARAMETER
   (the `{ p }` entry, the implicit capture, and `{ q : &p.* }` if it lowers the same way) is E0909: "a future that captures
   the `&` parameter `p` cannot leave this function in v0.2.77; await it here". `async-captures-ref-param` is re-recorded
   as E0909 with a "v0.2.78" note; `async-forward-param` (`{ c : &mut c.* }`, which has a `main`) stays positive. Add a RUN
   row for the awaited-inside form; if that crashes too, the wall is the literal itself, not its return.
4. **Deadlines.** The evaluator PR keeps its current deadline and is not held for this. Codegen PR: decision point Nov 13
   14:00 → wall; latest READY Nov 14 06:00. One build for either.

## 4. Not verified here

- Nothing ran. (d)'s mechanism is read from `lend_through` step 3 and `variable_value_type`; §1.1's trace decides it.
- That `bind_join_roots_for` holds a join for a reference-binding holder. A reference binding's own set is its re-point
  places (`_lb_has_repoint` is syntactic); the place-write path (`rp.* = ry`) does call it with the reference binding as
  root, which is why I expect it to work. If it does not, §1.3.
- How a `&T` parameter is lowered in C (pointer or copy). §3.2 turns on it.
- Whether the seed accepts `{ q : &p.* }` in a returned future; capfix measures it.
- Three probes for the auditor, each a new issue if dirty: `rp := &mut r; set(rp, &inner)` on the tip (§1.5);
  `sp := &mut slot; _store(sp, &y)` on the seed and the tip (the `Option` holder through a `&mut` local);
  the method and qualified forms of (d) once o6-method-lend merges.
