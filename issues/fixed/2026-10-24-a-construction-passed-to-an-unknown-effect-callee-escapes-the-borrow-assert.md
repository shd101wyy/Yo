# A construction passed to an unknown-effect callee escapes the borrow assert

**Severity:** S1 — a safe-looking program reads freed memory. A method that
passes a struct built from its receiver's storage
(`poke(Holder(items : self.items))`) to a callee whose mutation mask is `all`
gets no entry invalidation assert. Called through a second handle inside a
borrowed `for(&mut bag, …)`, the callee's push reallocates the walked buffer
and the loop writes through a dangling element pointer.

**Not a `ctl`/`unwind` issue** (VERDICTS-96 §5): "effect" here is the callee's mutation summary (its mask is `all`), not a handler; the doc never involves `unwind`. It was unaffected by the deletion of the mechanism ([`plans/reference/ERRORS_AS_VALUES.md`](../../plans/reference/ERRORS_AS_VALUES.md)).

**Status:** FIXED 2026-12-01 (v0.2.83, branch `v0283/borrow-s1-cluster`); see "Today's form" and "Fix" below. **Found:** 2026-10-24 while reviewing
`issues/fixed/2026-10-23-a-read-only-method-iterating-a-value-field-asserts-its-receiver-unborrowed.md`.
The v0.2.68 seed, develop `f271ed005` and that fix behave the same.

## Reproducer

`issues/repros/2026-10-24-a-construction-passed-to-an-unknown-effect-callee-escapes-the-borrow-assert.yo`:

- `poke(h : Holder)` pushes into `h.items` and also writes a module-level
  counter. The global write makes its mask `all`.
- `Bag.grow(self : &Self)` calls `poke(Holder(items : self.items))`.
- `main` calls `other.grow()` inside `for(&mut bag, x => { …; x = (x + 1) })`,
  where `other := bag`.

Under `--sanitize address --allocator system` this reports a
heap-use-after-free. The expected result is the borrow panic
("container operation while an interior reference … borrows from it").

## Root cause

When a callee's mask is `all`, `_MsP.walk` (`src/evaluator/effects/mutation_summary.yo`)
attributes the unknown effects to each argument's root, deeply, through
`_msp_mask_add_root`. For a SHELL root (fresh storage that holds rooted
handles) that function adds nothing. But a deep mutation through the shell
reaches the handles it holds, which here are `self.items`. The per-parameter
path of the same walk already treats `SHELL && deep` as `all`, so the two
paths disagree.

## Fix direction

Treat a SHELL argument of an `all` callee as `all` in the attribution path,
the same as the per-parameter path does. Measure the precision cost first.
`box` and `rc` are themselves `all`, because a diverging
`.None => __yo_panic(…)` arm joins ROOTED into their `block` local. So every
`RefCell.new(v)` (`box(_RefCellSlot(v))`) would gain an assert on `v` unless
that join is fixed too: a call of `never` type should contribute nothing to
a join.

## Today's form (re-triaged 2026-12-01, develop `99011e747`)

The values-by-default migration removed the reproducer's two ingredients: `Bag` cannot be a `ref`
(E0009), `Holder(items : self.items)` is E0901 (no partial moves out of a `&Self`), and the run-time
borrow assert is gone with `__borrow_guard` (#1953). The mutation summary is still what decides
E0908 (a callee that writes a `&mut` parameter rooted in the caller's `&T` parameter or borrowed
binding) and D3, so the hole survives as a missed E0908. A shell now carries its rooted handle as a
first-class `&mut` (decision 43):

```yo ignore
poke :: (fn(o : Option(&mut i32)) -> unit)({
  g_last = String.new(); // a `String` global: poke's mask is `all`
  match(o, .Some(r) => { r.* = i32(5); }, .None => ());
});
f :: (fn(x : &mut i32) -> unit)(poke(.Some(x)));
g :: (fn(b : &Plain) -> unit)(f(&mut b.n)); // accepted: a write through a `&T` parameter
```

`yo check` accepted this (and the struct-holder form `poke(Holder(p)(r : x))`), while the control
whose `f` writes `x.*` itself is ``error[E0908]: Cannot pass `b.n` as the `&mut` parameter `x`:
`b` is a `&T` parameter, a read-only borrow of the caller's value, and the callee writes it.``
Built and run, `g` saw `b.n == 5` while `main`'s immutable `p` kept `1`.

Four gaps compose, each in `src/evaluator/effects/mutation-summary.yo`:

1. The doc's root cause, unchanged: `_msp_mask_add_root` added nothing for a SHELL root, so the
   `all`-callee attribution dropped a shell argument (`Holder(p)(r : x)`).
2. `_msp_type_may_root` counted a `&mut` reference as inert (it asked only "needs drop or holds a
   raw pointer"), so `.Some(x)` (an enum variant takes its argument's root) and `Holder(p)(r : x)`
   classified `NONE`. A struct field of reference type is the by-value slot `ValueSlot(&mut T)`
   (R3), which a test of the bare `Reference` node misses too. The summary predates first-class
   references: a `&mut` parameter's own writes are found by place (`_msp_inout_param_of_place`),
   which a reference stored in a value escapes.
3. A read of a reference field (`h.r`, decision 43 N1e-2) is typed as the place it refers to
   (`i32`), so the store `h.r.* = v` classified its target `NONE`; the field's reference type lives
   in the `reference_field_read_type` side table.
4. The extraction hop counted only an RC handle (`type_needs_drop`) as a hop to another object, so
   a callee writing through `o`'s `&mut` payload or a holder's `&mut` field recorded a SHALLOW
   write of its parameter, its own storage, which a SHELL argument's fresh storage absorbs (the
   per-parameter path treats only `SHELL && deep` as `all`).

## Fix

- `_msp_mask_add_root`: a `deep` mutation of a SHELL is `all`, the verdict the per-parameter
  attribution already gave (the fix direction above).
- `_msp_type_contains_pointer_inner` takes `mut_refs`; `_msp_type_may_root` passes `true`, so a
  value holding a `&mut` reference can root storage (`_msp_type_is_mut_ref` sees through a
  `ValueSlot` and a resolved binder). The "pointer fabricated from integers" test in
  `_msp_atom_root` passes `false`: a reference is never fabricated.
- `_msp_node_type`: `classify`, `flowing` and the field-read hop take a reference field read's
  reference type, not its place type.
- `_msp_type_is_hop` (needs drop, raw pointer, or `&mut` reference) replaces `type_needs_drop` as the
  hop test of a field/deref read and of a pattern payload, so a write through a held `&mut` is deep.

The precision cost the fix direction warned about was measured, not assumed: with the fix
`yo check ./src` (269 files) and `yo check ./std` stay clean, and the tests that exercise E0908, D3
and the local-borrow judge pass unchanged (see the PR's Verification).

Regression rows (G-B, `scripts/origins-unsound.sh`), each `// expect: E0908` and accepted before the
fix: `tests/origins/unsound/shell-holder-to-unknown-effect-callee.yo` (the `all` path, gaps 1–4),
`shell-variant-to-unknown-effect-callee.yo` (`.Some(x)`, gap 2), `shell-holder-to-writing-callee.yo`
(a callee whose mask is not `all`: gaps 2–4). The positive twin
`shell-holder-to-unknown-effect-callee-pos.yo` runs ASan-clean.
