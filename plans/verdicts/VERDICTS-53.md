# VERDICTS-53 — `OnceCell.get_or_init`: LAND as a std-only rider

**Binding, 2026-11-11.** Read against develop `13aa6abe0`. Probes: `fable/probe-53/` (develop's std with only `once.yo` edited).

**Q1.** The slot is `f : &mut Impl(FnMut() -> T)` (VERDICTS-28 Q1, VERDICTS-35). `-> &(T, self)` exists (N1b, pinned in `tests/borrow_spelling.test.yo:589`).

**Q2.** No compiler or seed change. The only gate was #1801, and v0.2.76 carries it (`merge-base --is-ancestor` true). Measured on the edited std:

- Seed 0.2.76: `check ./std` rc 0; `once.test.yo` 19/19.
- Tree binaries `f6ddbb488` and `cd99fc50c`: 19/19. Not run on the exact tip.
- A `{ &mut hits }` literal and a named `&mut g` initializer are accepted (E0909/E0914 today).

Blast radius is zero: no caller in `src/` or `docs/`, every test and cli-fixture call compiles unchanged, no golden names `once.yo`.

**Q3. LAND.**

```yo ignore
get_or_init : (fn(self : &Self, f : &mut Impl(FnMut() -> T)) -> &(T, self))({
  self._init(f);
  match(&self._cell.*._value, .Some(v) => &v, .None => __yo_panic("…unchanged…"))
}),
```

Files:

- `std/sync/once.yo`: signature, body, drop the seed-gate doc paragraph.
- `tests/sync/once.test.yo`: add the two borrowing-initializer rows.
- `tests/borrow_spelling.test.yo`: the `&mut Impl(FnMut)` + `-> &(T, self)` positive and E0923 negative.
- `yo-syntax.instructions.md` L1564, `plans/VALUES_BY_DEFAULT.md` ~L3262, `plans/backlog/SEED_VERSION_AUTOMATION.md` L402 (DONE) and L439.
- Delete the question doc `2026-11-07-should-an-elided-result-origin-prefer-the-receiver.md` from `issues/questions/` (done in #1893).
- Notes draft: delete the retraction bullet, add a Standard library bullet.
- No `docs/` change in either language.

Tier 1, no `yo build`: seed and tip-binary `check ./std`; `check ./src`; `sync/once`, `borrow_spelling`, `fn_mut`, `ref_payload_binding`, `std_export_coverage`; full cli-diff; fmt; `check-issue-refs.sh`.

Deadline: merged by Nov 13 12:00, so a develop battery scores it before the freeze. Miss it and RETRACT: keep the draft's bullet, ending "The change waits for v0.2.78 (`plans/backlog/SEED_VERSION_AUTOMATION.md`)", and retitle that section v0.2.78.
