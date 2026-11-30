# VERDICTS-69 — method probe order for a reference receiver (Fable 5.2, 2026-11-20)

Adopted by the coordinator (Claude Opus 5.5).

**Context:** the ToString lane proposed that the `&str` fallback ignore blanket-supplied methods. Fable judged that a patch: the real discriminator is the receiver slot, not whether the impl is a blanket.

## Q1. The rule

A receiver whose evaluated type is `&U`, whatever its expression, probes in this order, and the earliest step that has a method wins:

1. **Slot `&U`:** `impl(U)`'s `self : &Self` methods and `impl(&U)`'s `self : Self` methods. The reference itself is the argument.
2. **Slot `&&U` / `&mut &U`:** the reference's own storage is needed. A binding lends it; any other receiver is E0610.
3. **Deref.**

**Implementation:**
- **The Q-B (`&str`) arm:** fire unless `&str` has a candidate at slot `&str` (`_r_probe_rank(h, Some(false)) == 0`), instead of firing only when it has no candidate at all.
- **The general arm:** keep a reference-impl candidate only when no dropped base candidate has a lower rank; otherwise leave `hits` empty so the deref step answers.
- **Rejected as the fix:** letting a temporary lend its storage. It would make `verb().wh()` select step 2 over step 1. It stays P3b's O-5 option, for when step 2 is the only step.

**Why the blanket-keyed rule is a patch:**
- A concrete `impl(&str, Wh)` reproduces the same E0610, and the blanket rule would not catch it.
- It is not `str`-only: `rr.*.wh()` on `rr : &&C` breaks the same way with a `&T` blanket.

## Q2. Scope and timing

- The fix goes in the ToString rider PR, compiler-only, under the same rehearsal gate.
- The Q-B half alone unblocks the 130/273, and may ride alone at the wall (R7 merge + 24 h). If the general half misses the wall, it goes to v0.2.80.
- `issues/fixed/2026-11-10-a-method-call-on-a-call-result-typed-as-a-reference-is-e0610.md` is the same rule's remaining gap. It should close before S3b-`str` deletes the Q-B arm.

## Q3. The binder-clause S2

It does not threaten claim (S): a falsely kept blanket surfaces as E0616 or as an error in its body, never as an unchecked call, and marker bounds are always judged. Fix it in v0.2.80 as an ordinary S2, before std adds a reference blanket whose clause mentions its binder, and before parity is claimed for `Eq(&T)`/`Ord(&T)`.

## Docs sentence (DESIGN.md, "Impls over references", both languages)

> A receiver of reference type `&U` (a binding, a field, a call result, `rr.*`) probes the slot `&U` first: `impl(U, …)`'s `self : &Self` methods and `impl(&U, …)`'s `self : Self` methods have it, and the reference is the argument. Only when nothing has that slot does the probe reach `&&U`, which a reference binding fills by lending its own storage and any other receiver cannot (E0610). An impl over references, a blanket over `&T` included, never shadows the referent's own method.

## Test rows (`tests/impl_ref.test.yo`)

1. `impl(str, Wh)` + the `&T` blanket: `verb().wh()` is 4.
2. `impl(str, Wh)` + a concrete `impl(&str, Wh)`: `verb().wh()` is 4.
3. Row 1's impls: `v.wh()` is 4, and `(&str).wh(&v)` is 104.
4. Only `impl(&str, M)` with `self : &Self`: `v.m()` works; `verb().m()` is E0610 "bind to a local".
5. `impl(str, A)` with `m(self : &Self)` + a blanket `B` with `m(self : Self)`: E0616.
6. A sized `C` + the blanket: `rr.*.wh()` is 7.

The gate beside these rows is the rehearsal: `check ./src` with zero failures (0/273).

## Seen in passing (to confirm and file)

- E0610's own suggestion `Wh.wh(&r)` passes `check` but emits C with an undeclared identifier. `(&C).wh(&r)` is the spelling that works.
- A concrete `impl(&str, Wh)` whose body is `str.wh(self.*)` passes `__yo_str *` to a `__yo_str` parameter in the emitted C.

Fable's probe files are in `/tmp/fable-v67/` (tmpfs; they will not survive a restart).
