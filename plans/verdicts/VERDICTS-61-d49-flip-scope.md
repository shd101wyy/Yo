# VERDICTS-61 — the d49 flip's scope: A alone ships in v0.2.78; the `str` flip opens v0.2.79 ahead of the retype, written now on a parked branch; S3b splits by family and only its `str` half moves to v0.2.80

**Binding, 2026-11-14 (times local).** Read against VERDICTS-58 (plan; decisions 13, 22, 28, 29, 32), VERDICTS-40, -43, -49,
-55, -57 and -60, `vbd-logs/d49flip/PLAN.md`, the first-half PR body `v0273/pr/d49-s2-prelude.md` (`vbd/d49-s2` `4bc254129`),
decision 49's text and the schedule's v0.2.78/v0.2.79 rows. Eleven single-file probes ran on the installed seed (`yo` 0.2.77)
and on the first half's tree binary (`vbd-logs/d49s2/bin/yo-b5` with `d49-s2`'s std); sources and results are in
`v0273/fable/probe-61/`. Nothing was built. §6 is the evidence, §7 what is inferred.

| | Verdict |
| --- | --- |
| Q1 | **A alone is coherent and shippable**, on three conditions (decisions 1–3). A and B do not have to land together: B is additive, its own PR, and rides v0.2.78 only if it is READY by Nov 22 12:00. |
| Q2 | **Deferring C is right. S3b splits by family, as S3 did:** S3b-`Dyn` stays the first PR of v0.2.79; S3b-`str` moves to v0.2.80, forced by the seed (measured). No sound ordering keeps it. **The `str` flip merges in v0.2.79 before 3c, so it is written now by a second lane on a parked branch.** Claim (L) is made in v0.2.80's notes; count 13. |
| Q3 | **Decision 32 confirmed, date unchanged** (Nov 21 18:00), with a one-slot grace under a strict condition and a tripwire on Nov 19 12:00. The fallback now costs two releases for the `str` chain, not one. |
| Q4 | **Five gates** (decisions 14–18): stage 2 is the only evidence for the compiler's own errors; ASan and leak rows; the dup/drop family; a performance tripwire that is not a merge gate; the seed rehearsal. |

## 1. Q1 — A alone

1. **The `Rc(Dyn)`/`Arc(Dyn)` interim is confined to lowering.** `h.*` is a `Dyn(T)` place, `&h.*` is `&Dyn(T)`, and
   `Rc.clone`, `get_mut`, `downgrade`/`upgrade`, `downcast(&h.*, V)` and E0919 behave as in the final design. The `Rc`/`Arc`
   rows of `tests/dyn_pointer_kinds`, `dyn`, `rc` and `arc` pass with their text unchanged. *Why: the one half-state that
   would be worse than today is a spelling that is right in v0.2.77, right in the final design and wrong in v0.2.78
   (`&h.*.*` for one release). Under v0.2.77 `Rc(Dyn)` and `Rc(Box(Dyn))` are one type (probe r1), so after the flip the
   interim has to keep the user's type and hide the box.* Allocation counts and `size_of(Rc(Dyn(T)))` stay unasserted.
2. **Three stated gaps, each an error with a help, none a legacy form.** An owned `downcast` on `Rc(Dyn)`/`Arc(Dyn)` (the
   block cannot be retyped while the cell holds a box; the help names `downcast(&h.*, V)`), `dyn(h)` over a named handle
   (today's rejection, kept; probe r3), and `unsize` over an owning handle if B misses (today E0601 "Cannot unify
   `Array(i32, 3)` and `Slice(i32)`", probe b1). *Why: an owned `downcast` that returns `Result(Box(V), Box(Dyn))` on a
   `Box` and the legacy `Option(V)` on an `Rc` would be one operation with two shapes for a release.* The three messages
   name no release; `DYN_DESIGN.md` (both languages) carries the dates: two sentences move to "until v0.2.79", the
   `dyn(&v)` sentence is deleted.
3. **S3a follows A minus the cell arms.** The legacy runtime goes (`__yo_dyn_self_copy`, the `__yo_rc_alloc` dyn box, the
   vtable's legacy suffix, the `_P`/`_A` keys, the `Sync` demand); `_synthesized_cell_call` and the recognizer's
   `Rc`/`Arc` arms stay until the one-block cell. *Why: the interim still desugars `dyn(Rc.new(v))`.*
4. **B is its own PR, stacked on A, never inside it and never a READY criterion.** It merges in the Nov 22 20:00 slot if
   it is READY by Nov 22 12:00; otherwise it joins the fat-cell PR (decision 9). *Why: no program that compiles on
   v0.2.77 needs it (`Box([T])` has no constructor today either), and it shares A's step 2, so it is cheap once A is green
   and worthless as a reason to miss Nov 21.*

## 2. Q2 — C, and the v0.2.79/v0.2.80 order

5. **C is deferred, for two different reasons.** The fat cells (one-block `Rc`/`Arc(Dyn)`, `Rc.from_slice`) are additive
   and nothing waits a release behind them. The `str` flip is deferred because it cannot stand in v0.2.78: it needs the
   checked `static` origin (P12's rule in the `sig` lane; today `&(str, static)` in safe code is E0922), `==` on two
   `&str` (P3b gap 1, on develop since `57fb978f9`; E0926 on the first-half binary) and the `?Sized` relaxation of piece
   3's impls, all three merging in the same week, and it moves every string of every program into the reference machinery
   while clusters 1–8 are still being closed. *Why: VERDICTS-58 decision 9's reason (no new accepted surface before the
   clusters close), applied to the largest surface there is.*
6. **S3b splits by family.** S3b-`Dyn` (the plain `dyn(v)` alias and the `&d`-into-`&Dyn` lend deleted, E0620 everywhere)
   stays the first PR of v0.2.79: it needs only S2's `unsized` sweep of src, which is seed-safe and lands in v0.2.78
   whatever the flip does. **S3b-`str` (the std/src `str` sweep, `unsized_legacy_spellings` and the value-`str` arms and
   `slice_copy` deleted) is v0.2.80.** *Why, measured: the swept spellings do not compile on a seed without the flip. On
   v0.2.77 a `&(str, static)` field initialized by a literal passes `check` and emits invalid C (a bare C string into a
   `const __yo_str *`), and a function returning a literal as `&(str, static)` is rejected. So std and src can be swept
   only on a published compiler that carries the flip; the flip in v0.2.79 puts the sweep in v0.2.80.*
7. **No ordering keeps S3b-`str` in v0.2.79.** The only one is the `str` flip's compiler half in v0.2.78, rejected by
   decision 5 even if a second lane finished it: it would be gated on a tree two days old, two days before the freeze of
   a forced release. An extra seed cut right after the flip (which would keep (L) on Dec 11) is rejected too. *Why:
   VERDICTS-60 decision 6: it renumbers the tail release in every record and freezes develop on the retype's critical
   path, to gain one week on a claim.*
8. **The `str` flip merges BEFORE 3c, so it is written now, in parallel, by a second lane (`d49-str`).** *Why: the retype
   was specified "on the post-S2 tip", and S2 contained this flip. A hand-written evaluator and codegen change cannot be
   rebased across three tree retypes (VERDICTS-58 decision 28, #1813), so it goes in front of them or behind the parser drop. In
   front, it is the head of v0.2.79's critical path; the flip lane is saturated until Nov 21, and a lane that starts on
   Nov 22 delays 3c by its whole length.*
   - Branch `vbd/d49-str` off develop once the first half merges; pushed, no PR until the cut (VERDICTS-58 decision 22).
     It does not stack on the flip: `&str` reuses S1's slice lowering, and the two branches meet in `type_is_sized`.
   - Content: `str` unsized, `&str` the fat reference with `__yo_str` unified into it, a literal typed `&(str, static)`,
     a value `str` as that type behind `unsized_legacy_spellings`, `--migrate unsized`'s `str` family, tests and docs
     swept, `str.from_utf8`/`as_str`. std and src keep their text, so the seed builds the tree by construction and stage
     2 is the test. `String`'s `Deref` waits for the consult already scheduled (F2).
   - READY on the frozen v0.2.78 tip (Nov 23–25, the candidate as stand-in seed); merges on day 1–2 of v0.2.79, after the
     `deref` flip. **Wall: Nov 28 12:00.** Past it, 3c goes first and the flip merges behind the parser drop.
   - It takes the next free agent slot and outranks P7's compiler half (already conditional, VERDICTS-58 decision 11).
9. **The fat cells are the flip lane's piece after A, S3a and B:** one-block `Rc`/`Arc(Dyn)`, `Rc.from_slice`, the owned
   `downcast` on `Rc`/`Arc`, `dyn(h)`, the rest of S3a, and B if it missed. Parked like decision 8's branch; before 3c if
   READY by Nov 28 12:00, else behind the parser drop, else v0.2.80. *Why: a layout and three walls, not a claim gate.*
10. **The rows.**
    - **v0.2.79:** the `deref` flip (VERDICTS-60) → S3b-`Dyn` → the `str` flip → the fat cells if READY → 3c and the rest
      of VERDICTS-58 decision 28 unchanged. Retirements: `record-literal` and `module-names` only. `unsized` is not retired: its
      `str` family first publishes here. Notes: "(L) complete except the value spelling of `str`".
    - **v0.2.80:** S3b-`str` first (regenerated on a quiet tree, after the parser drop), `deref` retired, `unsized` in
      its last release. **(L) is claimed here**, beside (S) if test 7 moved it (VERDICTS-58 decision 8). A cadence cut about a week
      after v0.2.79. *Why count 13 is acceptable: it is the number decision 32's fallback already priced, and v0.2.80
      exists since VERDICTS-60.*

## 3. Q3 — decision 32

11. **Confirmed: A READY by Nov 21 18:00, or v0.2.78 is cut without it.** *Why: the date comes from W2, kebab Part C and
    the Nov 23 20:00 freeze, not from the flip's size. A changes the representation of every error the released compiler
    throws, and TSan, Windows, arm64 and wasm exist only in develop's battery, so one full battery and one fix-forward
    slot must fit before the freeze.* READY means A with decisions 1–3 and 14–18. B, the blanket relaxation, A48's `Dyn`
    route and `[T]`'s extra methods are never READY criteria.
12. **One-slot grace:** if at Nov 21 18:00 the seed rehearsal, stage 2 and the fixpoint are green on the candidate head
    and only Tier 1 test files are still running, A takes the Nov 22 08:00 slot and S3a becomes day 1 of v0.2.79. No
    second grace. *Why: the grace displaces only a deletion PR; a miss displaces a release (decision 13).*
13. **The fallback is dearer than decision 32 says, so two protections.** A missing v0.2.78 puts A in front of the `str`
    flip in v0.2.79; if A has not merged by Nov 28 12:00 the `str` flip goes behind the parser drop, publishes in v0.2.80,
    and S3b-`str` is v0.2.81 (count 14).
    - **Tripwire, Nov 19 12:00:** a stage-2 binary (stage 1 compiling src with the real `Box(Dyn)`) passes `check ./std`.
      If it does not, the coordinator plans W2 without the flip that day.
    - **The seed-safe respellings land now as a small PR of their own** (the ~14 `downcast(&err.*, V)` sites,
      `Error.source`'s type), before W1. *Why: the W1 sweeps regenerate over those lines, and the flip branch should
      carry no src text a sweep can conflict with.*

## 4. Q4 — what the lane gates

14. **Stage 1 says nothing about the compiler's own errors.** The seed lowers stage 1's `AnyError` as the legacy value,
    so the real `Box(Dyn(Error, Clone))` first runs inside stage 2. Gate: stage 2, `fixpoint_only.sh`, and
    **`cli-diff-test` run with the stage-2 binary** (all PASS, no GOLDEN-DIFF), plus the `comptime_expect_error`-heavy
    files (`dyn`, `dyn_pointer_kinds`, `error`, `error_source_chain`) run by stage 2. *Why: those are the paths that
    throw, catch, print and drop errors by the thousand, and v0.2.78's release binary is a stage 2.*
15. **ASan rows, with payload `Drop` counters, plain and under `--sanitize address --allocator system`:**
    - VERDICTS-43's rows 1–5 as run rows (a row that still errors, or passes without ASan, fails the PR); row 6 stays
      E0910.
    - `downcast(b, V)`: `.Ok` is the same block, dropped once; `.Err` hands the box back, dropped once.
    - A placed box (bit 0 on the fat data word): dispatch, clone lands in the same allocator, downcast keeps the bit,
      drop frees through the owner. A zero-sized payload allocates and frees nothing. An over-aligned payload, global
      and placed.
    - A closure payload through `__yo_box_cell`: captures dropped once.
    - Async: an error thrown across an await, and an unwound task (`FutureState.Aborted`) that owns a `Box(Dyn)`.
    - The interim cells: the last strong handle dropped while a `Weak` lives, then the `Weak`; the placed form. Every
      block freed (two per object; the count itself is not asserted).
16. **The dup/drop family.** A legacy `Dyn` was dup'd by retain; a `Box(Dyn)` is unique, so every surviving retain is a
    double free and every cancelled pair a leak. Gate: the three `tests/internal` drop files, an over-cancellation
    canary for a `Box(Dyn)` stored in a field of an inner-scope container, the allocation ratchet, and the dyn, error,
    closure and async language files with the leak verdict ON (the first half ran its internal files with
    `YO_TEST_LEAK_VERDICT=0`).
17. **Performance: a tripwire, not a gate.** One measurement before merge: stage-2 `check ./src` wall time and peak RSS
    against develop's stage 2, and a loop of 10^6 throw-and-catch and 10^6 `AnyError.clone()`. Investigate before merging
    at 1.3× on the first or 2× on the second. *Why it should be neutral: one block per error before and after (L2 is the
    payload alone), a move is two words and the retain/release pair is gone, and `clone` was deep already. The one shape
    that can go pathological is a site that shared an error by retain and now deep-clones it: every `.clone()` on an
    `AnyError` that the flip ADDS in src is listed in the PR body.*
18. **Seed.** VERDICTS-58 decision 17's rehearsal on every built commit, as the lane has it. The respelled `downcast(&err.*, V)`
    sites only read their binding (VERDICTS-40 trap 12). The four `?Sized` blanket impls ride only if the v0.2.77 seed
    builds stage 1 with them (a `where` on a `?Sized` impl binder is F1's neighbour, untested); otherwise they land with
    the `str` flip, which needs `Eq(&str)`.

## 5. Record keeping (the coordinator's next plans PR)

- Schedule: v0.2.78's row (S2 is the first half plus A; B conditional; the `str` flip, `Rc.from_slice` and the one-block
  cells out; S3a minus the cell arms); v0.2.79's row (decision 10; S3b-`Dyn` only; two retirements); a v0.2.80 row;
  §5g decision 43 amended (S3b splits); the count paragraph (13 by this verdict, 14 by decision 13).
- VERDICTS-58 decisions 13, 28, 30 and 32 and VERDICTS-60 decision 17 are amended by decisions 6, 8, 10 and 11–13 here.
- `vbd-logs/d49flip/PLAN.md`: steps 6–8 retargeted (B; fat cells; `str` to the `d49-str` lane); the tripwire.
- Decision 49's "Steps" text: S2 as built in two releases; S3 in three parts.

## 6. Probe evidence (`probe-61/`; seed = `yo` 0.2.77, b5 = `yo-b5` at `85984c4e3` with `--std-path d49-s2/std`)

```text
s1  f(s : &str) called with "abc"                         seed rc=0 | b5 rc=0
s2  (a : str) = "abc"; f(&a)                              seed rc=0 | b5 rc=0     `&str` is a reference to the sized `str`
s5  (fn(a : &str, b : &str) -> bool)(a == b)              seed E0926 | b5 E0926   (b5 predates P3b gap 1)
s3  struct(name : &(str, static)), safe file              seed E0922 | b5 E0922   "unchecked until v0.2.78"
s3p the same, pragma(Pragma.AllowUnsafe)                  seed rc=0 | b5 rc=0     check only
s6p s3p's struct returned from a fn, compiled (seed)      C error: incompatible pointer types initializing
                                                          'const __yo_str *' with an expression of type 'char[9]'
s4p (fn(b : bool) -> &(str, static)) over two literals    both: "Cannot bind `s` to `pick(true)`: the projection borrows no argument"
r2  Rc(Dyn) + Weak upgrade + downcast(&h.*, Cat)          seed rc=0 | b5 rc=0
r3  (h3 : Rc(Dyn(Speak))) = dyn(c), c a named Rc          both: "`dyn(h)` over a named `Rc`/`Arc` handle is not available …"
r1  (w : Rc(Box(Dyn(Speak)))) = Rc.clone(&h); &w.*.*      both E0621: `w.*` is the `dyn(Speak)` value (one type under the alias)
b1  (b : Box([i32])) = unsize(Box.new([1, 2, 3]))         seed E0619 (`Box`'s `V` needs a size) | b5 E0601
```

Counts on `4bc254129`: `: str` slots, 78 in std and 120 in src; `slice_copy`, 51 lines in std and src.

## 7. Not verified here

- Nothing was built. That A fits Nov 21 is the lane's estimate (10–12 days for A+B+C); the `str` flip's size (I assume
  three to five lane-days) is unmeasured, and so is the claim that it shares only `type_is_sized` with the flip.
- That the interim cell can be kept lowering-only (decision 1) at a cost below the one-block cell's. If it cannot, the
  lane says so at the tripwire; the answer is then the one-block cell inside A or the fallback, never a respelled row.
- That P12's `static` rule and piece 3 merge in v0.2.78 as planned, and that gap 1 as merged covers `&str` operands. The
  `str` lane's first rows test both.
- That `cli-diff-test` takes a binary other than the installed one without a script change.
- Whether the v0.2.77 seed reads a `where` on a `?Sized` impl binder (decision 18).
- The probes are `check` runs except s6p; no probe exercised a real `Box(Dyn)`, which does not exist on any binary yet.
