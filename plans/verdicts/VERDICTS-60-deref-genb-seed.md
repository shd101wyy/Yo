# VERDICTS-60 — `deref` Generation B against the v0.2.77 seed: no bridging spelling exists; the sweep splits into text (W1, now) and flip (first PR of v0.2.79)

**Binding, 2026-11-14 (times local).** Read against `vbd/deref-genb` `7143769cc`, `vbd/brace-genb` `e75180788`,
`origin/develop` `c7894fcd9`…`688aba288`, the tag `v0.2.77`, VERDICTS-58 (plan) and VERDICTS-59,
`VALUES_BY_DEFAULT.md` §3.13 A2, and the issue
`issues/fixed/2026-11-13-the-v0277-seed-rejects-the-deref-swept-io-async-captures-of-a-reference-parameter.md`.
Probes ran on the installed seed (`yo` 0.2.77) and on the lane's deletion binary `vbd-logs/sweep/bin/yo-del2`;
sources, scripts and outputs are in `v0273/fable/probe-60/`. §6 is the evidence, §7 what is inferred.

| | Verdict |
| --- | --- |
| Q1 | **No.** No capture spelling means "the future holds the `&Self`" under both compilers. 19 candidates probed; the seed's source shows why none can exist. |
| Q2 | **Option 3, refined; option 2 rejected; no extra release.** The sweep is split: the **text** (every edit the seed accepts) lands in W1 now, and the **flip** (93 held-back lines plus the exemption's deletion) is the first PR of v0.2.79. v0.2.78 carries the seed riders. |
| Q2′ | **A second blocker, found here, that `yo check` cannot see:** the swept `MaybeUninit.as_ptr` makes BOTH compilers emit invalid C. The rider is two changes, not one. |
| Q3 | **Brace Generation B lands in W1 independently**, after it is rebased off the two `deref` deletion commits it sits on. **v0.2.78 is still cut Nov 25** (freeze Nov 23 20:00, latest Nov 27). |

## 1. Q1 — is there a spelling both compilers accept, with the right meaning?

1. **There is none.** *Why, from the seed's source (`_evaluate_capture_list`, `v0.2.77:src/evaluator/values/anonymous_function.yo`):
   a capture entry takes one of three paths, and in a tree the seed exempts (std, src, scripts, `build.yo`) exactly one of
   them makes a future that soundly holds a `&T` parameter.*
   - *The borrow path (`&p`, `x : &place`).* The seed keeps the hop list of the place as written. The future's own copy
     of the lent parameter (`__yo_lent_<label>`, `src/codegen/exprs/async.yo`) is made only for
     `root_is_value_param && path.len() == 0`, because C receives this `&T` parameter **by value** (E2: the C for
     `read(self : &Res, io)` declares `yo_id_…(__yo_t_… __yo_v_self, …)`, no pointer). So the seed needs the bare root,
     `&self`, and A2 rejects every hop, a written `*` included. Generation B rejects exactly the bare root (E0926).
     The two sets of accepted borrow entries are disjoint by construction.
   - *The reference-copy path (R-CAP-1, `{ p }` copies the `&T`).* It is gated on `deref_rule_applies`, false in the
     exempt trees. The seed takes the by-value path instead and copies the referent.
   - *The by-value path (`x`, `x : e`).* An atom reads the referent in the seed. A non-atom initializer of reference type
     is read through by BOTH compilers (c11: `{ s : _same(&self.*) }` is E0901 "cannot copy … `Res`" on each).
   - *A hoisted local reference* (`p := &self.*;` first) changes nothing: the entry that then names `p` goes through the
     same three paths (c5, c14: the seed copies the referent), and a borrow of `p` is E0912 in the seed because the
     borrow's root is now a local (c6, c7).
   - *The capture grammar has no typed entry* (c9, c9b), and parentheses do not survive to the evaluator (c8, c10).

2. **The probes** (one program each, the same text checked by both compilers; the seed sees it in `src/` beside its std,
   where it is exempt; `Res` is move-only, so a copy of `Self` is E0901):

   | # | hoisted statement | capture list | seed v0.2.77 | Generation B (`yo-del2`) |
   | --- | --- | --- | --- | --- |
   | c0 | | `{ &self }` | **ok** | E0926 |
   | c1 | | `{ self : &self.* }` | A2 "borrows a `&` parameter whole" | **ok** |
   | c2 | | `{ self }` | E0901 (copies `Res`) | ok (copies the `&Res`) |
   | c3 | | `{ self : self }` | E0901 | ok |
   | c3b | | `{ s : self }` | E0901 | ok |
   | c4 | `p := self;` | `{ p }` | E0901 | E0926 |
   | c5 | `p := &self.*;` | `{ p }` | E0901 (copies `Res`) | ok |
   | c6 | `p := &self.*;` | `{ p : &p.* }` | E0912 (origin names a local) | E0912 |
   | c7 | `p := &self.*;` | `{ &p }` | E0912 | E0926 |
   | c8 | | `{ s : (&self.*) }` | A2 | ok |
   | c9 | | `{ s : &Self = self }` | E0003 (parse) | E0003 |
   | c9b | | `{ (s : &Self) : self }` | "entry is named by an identifier" | same |
   | c10 | | `{ self : &(self.*) }` | A2 | ok |
   | c11 | | `{ s : _same(&self.*) }` | E0901 (copies `Res`) | E0901 |
   | c11b | | `{ s : _same(self) }` | E0901 | E0901 |
   | c12 | | none (implicit capture) | E0901 | E0901 |
   | c13 | `(p : &Self) = self;` | `{ p }` | E0610 (unrelated) | E0610 |
   | c14 | `(p : &Self) = &self.*;` | `{ p : p }` | E0901 | ok |
   | c15 | | `{ s : { &self.* } }` | E0007 (parse) | E0007 |

   No row is ok/ok. c13 fails in both for another reason and was not pursued: its entry `{ p }` is c5's.

3. **Not a fourth option: a compile-time switch per compiler generation, `YO_AUDIT_DEREF=1` for the seed's build, or a
   holder struct around the reference.** *Why: the first two are compatibility scaffolding at 92 sites or in CI (and under
   `YO_AUDIT_DEREF` the seed records instead of stripping, so A2 still fires); the third changes 92 public method bodies
   to route around a seed, to be changed back one release later.*

## 2. Q2 — the decision

4. **Option 2 is rejected.** Generation B does not accept `{ &p }` of a `&` parameter in an `io.async` capture list.
   *Why: under P3 `&r` is a `&&T`, a borrow of the binding `r`, and here the binding is a parameter that dies at the
   return, so the exact reading of the bridged spelling is an error (the future would hold a dead slot). The bridge would
   make one position of one construct mean "borrow the referent" for a release: a coercion rule in the new compiler,
   an exception in the recorder, and a second sweep to remove it. "Exact semantics over a coercion rule" and "no
   scaffolding" both decide against it, and decision 5 below makes it unnecessary.*

5. **The sweep is split in two, and that is what keeps W1.** Generation A′ (v0.2.77) already reads every written `r.*`
   on a reference binding as the reference's own deref in the exempt trees. So everything the sweep writes is valid
   under the seed, except the spellings where the seed's capture path or codegen still looks at the syntax.
   - **`deref` text (W1, now).** The whole `yo fix --migrate deref` rewrite of std, src, scripts and `build.yo`, MINUS the
     held-back lines of decision 7. The exemption stays; the compiler source's logic is untouched.
   - **`deref` flip (first PR of v0.2.79).** The held-back lines, the deletion of `is_deref_rule_exempt`
     (`c18c9f556`, `591d50484`, `e17fe2fe9`, `afdb96e3c`), and a re-run of the migration over whatever was written in
     between.
   *Why: of the sweep's 4,874 changed lines in 291 files (6,341 edits), the seed objects to 93 lines in 21 files, and
   with those 93 left as they were the seed type-checks all of std and src and builds a working stage 1 (§6, E5
   and E6). The conflict cost of a
   tree-wide sweep (every lane merges develop once) is in the other 4,781 lines, not in the flip. Paying it in W1 as
   planned keeps VERDICTS-58 decisions 14 and 24 intact, and v0.2.79 gets a 93-line PR on day 1 instead of a sweep in
   front of the retype, the outcome VERDICTS-58 decision 14 was written to avoid. The agent's options 1 and 3 are one
   plan; this is that plan with the bulk moved forward.*

6. **No extra release is cut for this.** *Why: the alternative that keeps the flip inside W1 is a rider release now
   (v0.2.77 plus the riders), which shifts every "v0.2.78"/"v0.2.79" in the schedule, the verdicts and the source
   comments by one, and costs a frozen develop for a battery in the middle of M0, a release run and a curation pass.
   After decision 5 it would buy 93 lines and one deleted predicate ten days earlier. The price VERDICTS-58 decision 17
   put on a rider ("one battery") was for holding a cut that had not happened yet.*
   - **One exception, decided now so nobody reopens it:** if a rehearsal of VERDICTS-58 decision 22 shows, by
     Nov 16, that ANOTHER Generation B scheduled inside v0.2.78 (S2's flip, G3, G2 piece 3) needs a seed capability
     v0.2.77 lacks, a rider release is cut then, carrying every rider, and the `deref` flip rides it. One stranded
     lane does not justify a release; two do.

7. **The held-back lines (as measured on `7143769cc`; the lane regenerates and recounts).**
   - Every capture-list edit inside an `io.async(` literal: **92 lists, 113 entries, 20 files** (85 lists borrow a `&`
     parameter, the seed's A2 error; 7 are `&mut` only). They stay `{ &p }` / `{ &mut p }`.
     *Why all 92 and not the 85: one rule ("an `io.async` capture list is not swept until the flip") instead of a
     per-entry one, and it is the configuration the probes below ran.*
   - `std/prelude.yo`, `MaybeUninit.as_ptr`: stays `__yo_maybe_uninit_as_ptr(Self, BaseType, addr_of(self))` (§3).
   - The 256 ordinary closures the sweep rewrote to `{ x : &x.* }` are NOT held back: the seed accepts them.

8. **Rules for std and src between the text PR and the flip** (one paragraph in `yo-syntax.instructions.md`, deleted by
   the flip): new code follows VERDICTS-58 decision 23; an `io.async` capture of a reference parameter is written
   `{ &p }`; a by-value entry `{ r }` of a reference binding is not written at all (`{ r : r.* }` to copy the referent).
   *Why: `{ r }` is the one entry whose meaning flips silently for a `Copy` referent (the seed copies the value,
   Generation B the reference).*

## 3. The second blocker: the swept `MaybeUninit.as_ptr` is invalid C under both compilers

9. **Fact.** The sweep rewrites `std/prelude.yo`'s `as_ptr` body from `addr_of(self)` to `addr_of(self.*)`.
   `yo check` passes on both compilers. Every program then fails in the C compiler:

   ```text
   error: expected expression
     return ((Array_uint8_t_32*)(__yo_t_10162023767588829246));
   ```

   *Cause: `_inline_body_passes_params_through` (`src/codegen/utils/index.yo`) recognizes an inline-builtin alias only
   when each argument is a bare parameter under `&(…)`/`unsafe(…)`. `self.*` is a call node, so the method stops being
   an alias and is emitted as a function, and the direct emission of `__yo_maybe_uninit_as_ptr`
   (`src/codegen/exprs/inline_fns.yo`) prints operand 0, which in the direct form is the type argument `Self`.
   Reproduced with the seed and ONE changed line of its own std, and with `yo-del2` on the swept std. `addr_of(self)`
   is E0926 under Generation B, so this line has no bridging spelling either.*
   *Consequence: the lane's "the deletion binary accepts the swept tree" was a `check` result. The Generation B tree
   has never been built; its stage 2 would have failed here even with a perfect seed.*

10. **File it:** `issues/fixed/2026-11-14-an-inline-builtin-alias-that-derefs-its-reference-parameter-emits-a-type-as-the-operand.md`,
    **S2** (a loud failure: invalid C, never a wrong binary), reproducer `probe-60/seed2.diff` (one line of std) with
    any program that reaches `MaybeUninit.as_ptr`; `probe-60/src/c0.yo` does.
    The two `__yo_array_index(addr_of(self.*), idx)` bodies lose their alias the same way; their direct emission
    happens to be valid C, so they only stop being inlined.

## 4. The seed riders (one PR, in v0.2.78, merged before the text PR's review ends)

11. **Rider 1, the capture path** (`_evaluate_capture_list`, borrow entries): the reference's own written `.*` is
    dropped from the hop list wherever a written `.*` has that meaning, not only where the bare form is rejected.

    ```yo ignore
    cap_root_is_ref_binding := (variable_is_reference_binding(&root_var) && !is_reference_deref_site(&root_tok));
    cap_root_is_reference := (cap_root_is_ref_binding && deref_rule_applies(&root_tok, ctx));
    // … the E0926 test on a bare root keeps `cap_root_is_reference` …
    if(cap_root_is_ref_binding && deref_spelling_applies(&root_tok, ctx) && !deref_rule_recording() && (fields.len() > usize(0)) && (fields(usize(0)) == "*"), {
      _dropped_star := fields.remove(usize(0));
    });
    ```

    *Why this and nothing wider: it is A′'s own rule ("only the sites that give a written `.*` its meaning consult
    `deref_spelling_applies`") applied to the one such site A′ missed. With the hop gone the entry is the whole
    parameter, so A2 accepts it and codegen makes the lent copy. It also corrects the hop list of the 256 swept
    ordinary closures, whose freeze path is `["*"]` under v0.2.77.*
    - It is a no-op on develop's text: no capture entry in std, src, scripts or `build.yo` spells `x : &r.*` before
      the sweep (grep count 0 at `c7894fcd9`, 348 after). Gate: C emit-diff of zero for `src/main.yo` between a develop
      binary and the rider binary, on the pre-sweep tree.
    - Rows, in `std/deref_spelling.test.yo` (the exempt tree is where the behaviour is observable): an `io.async`
      `{ b : &b.* }` of a `&` parameter is accepted and the awaited future reads the referent; `{ b : &b.*.n }` keeps
      A2's error; an ordinary `{ r : &mut r.* }` closure freezes `r.n` while it lives (E0910).
    - The by-value entry `{ r }` is NOT changed in the exempt trees. *Why: that is the flip.*

12. **Rider 2, the alias rule** (`_inline_unwrap_transparent`): under `&(…)`/`addr_of(…)`, the deref `p.*` of a
    parameter declared `&T`/`&mut T` is that parameter. *Why: `&(*p)` is `p` in C, so the alias is exact; a `.*` on a
    by-value parameter (a `Box`, a pointer) stays a computed argument and keeps failing the rule.* The direct emission
    of `__yo_maybe_uninit_as_ptr` is then unreachable again; make it a codegen error naming the builtin rather than
    leave it printing operand 0. Row: beside the test of `issues/fixed/inline-builtin-alias-drops-body-arguments.md`.

13. **Ownership.** Rider 1 is in the capture region `modes` owns (VERDICTS-58 decision 21) and rider 2 in
    `src/codegen/` near `c8c`. The `sweep` lane writes both and gets each owner's ack before opening the PR; if an
    owner already has a branch in the function, the owner carries the hunk.

14. **The rider is proved by a rehearsal, not by its tests: the flip is built before v0.2.78 is cut.**
    By **Nov 22 12:00**, on a develop tip that has the riders: build that tip, install the binary as the stand-in
    seed, and on the flip branch run what CI runs: seed `check ./std`, `check ./src`, `yo build --std-path ./std`
    (stage 1, through the C compiler), stage 2, `fixpoint_only.sh`, `gates_fast.sh`, Tier 1. A third gap found there
    is a rider that merges before the Nov 23 20:00 freeze.
    *Why: this is VERDICTS-58 decision 17 done at the right time. Two gaps were found for `deref` only because
    someone compiled; `check` found one.*

## 5. Q3 — the schedule

15. **W1 (Nov 15–16) keeps both merges; their content changes as follows.**
    1. **`deref` text** (new branch `vbd/deref-text` off the develop tip; `vbd/deref-genb` is kept for the flip).
       - Regenerate with the deletion binary as the TOOL (`yo-del2 fix std src scripts build.yo --migrate deref`), on
         a tree that does not contain the deletion commits. Then apply the hold-back of decision 7
         (`probe-60/gen/revert85.py` does the capture lists from the sweep commit's own diff, and
         `probe-60/held-back-93-lines.diff` is the result as a patch on the cherry-picked sweep; adapt either).
       - The recorder fix `fc80e38da` and its issue `c6d1ba80e` are independent of the flip in intent but were
         written on top of `c18c9f556` (the cherry-pick onto develop conflicts in `utils.yo` and
         `anonymous_function.yo`). Re-apply them by hand in this PR, or leave them to the flip; either is fine.
       - Tier 1: SEED `check ./std`, `check ./src`, `yo build --std-path ./std`; stage-1 `fmt --check`; stage 2 and
         `fixpoint_only.sh`; `tests/async_await.test.yo`, `tests/closure_capture_list.test.yo`,
         `std/deref_spelling.test.yo` and the files the lane's selection names; cli-diff-test (std text moved, so
         std line:column in goldens can move).
       - The A2 hint change of `7143769cc` ("`{ p : &p.* }`") and its test in `tests/async_await.test.yo` do not
         wait for the flip: develop's hint names `{ &p }`, which is already E0926 in every judged file. They land
         in the rider PR (after rider 1 the exempt trees accept the hinted spelling too).
    2. **Brace Generation B.** `vbd/brace-genb` is not stacked on the sweep, but its history starts with
       `c18c9f556` and `591d50484` (the exemption's deletion). **Rebase it onto develop without those two**
       (`git rebase --onto <develop-or-deref-text tip> 591d50484 vbd/brace-genb`). The overlap is five files
       (`match.yo`, `main.yo`, `yo-syntax.instructions.md`, `DESIGN.md` en/zh). It needs nothing from `deref`:
       capture lists keep their braces (`io.async({ cmd, io }(e : IoExn) => …)` on the branch), and its std/src diff
       is 23 files.
       - Order: text first, brace second, as VERDICTS-58 decision 14 has it. If the text PR's gates are not green
         by Nov 15 20:00, brace merges first; the text is regenerated on top and loses nothing.
       - Its own seed stage 1 (`yo build --std-path ./std` with v0.2.77) is part of its Tier 1 like any Generation B.
         "Needs no rider" is the lane's reading of `check`; §3 is why that is not enough.
    3. No hand-written `src/` PR merges inside the window, except the rider PR (decision 13), which touches two
       functions and may merge before or after the text.
16. **v0.2.78: freeze Nov 23 20:00, cut Nov 25, latest Nov 27. Unchanged.** *Why: nothing on v0.2.78's forced list
    (what v0.2.79's retirements need published) depended on the exemption being deleted; the riders are two small
    hunks; and the rehearsal of decision 14 lands a day before the freeze.* v0.2.78's notes list the two issues
    (the capture one stays open, the alias one is fixed) and say std and src are in the Generation B spelling except
    `io.async` capture lists.
17. **v0.2.79.** Day 1, before S3b and 3c: the `deref` flip (regenerated; its Tier 1 is decision 14's list with the
    real seed). `--migrate deref` retires in v0.2.80, so v0.2.79 is its last release; VERDICTS-58's "four mode
    retirements" in v0.2.79 become three. Claim (L) is unaffected ("retired or in its last release").
    The 3c rehearsal of VERDICTS-58 decision 29 is written on the post-text tree and does not wait for the flip.
    *Why the retirement moves: the store's exemption ends with the flip, so a fetched dependency is first judged in
    v0.2.79, and the release that starts judging keeps the migration, as every earlier mode did.*
18. **Record keeping (the lane, in the text PR unless noted).**
    - The capture issue: add this verdict's table and "decided: split; flip in v0.2.79"; severity stays S2; it moves
      to `issues/fixed/` with the flip.
    - `plans/backlog/SEED_VERSION_AUTOMATION.md`: `afdb96e3c`'s "Landed (v0.2.78, Generation B)" text is not merged;
      the entry reads "text v0.2.78; flip at `SEED_VERSION` ≥ v0.2.78 (v0.2.79); riders: capture path, alias rule".
    - Source comments that say "Generation B (v0.2.78) deletes the exemption" (`utils.yo`, `memory_safety.yo`): v0.2.79.
    - The schedule's v0.2.78 and v0.2.79 rows and §5g: one line each (text/flip split; retirement count), in the
      coordinator's next plans PR.

## 6. Probe evidence

Everything is in `v0273/fable/probe-60/` (`gen/` scripts, `src/` programs, `out/` logs, `seed2.diff`,
`held-back-93-lines.diff`). The trees were under `/tmp/fable60/` and are removed; the scripts rebuild them:
`seed/` = v0.2.77's bundled std beside a `src/` holding the probes (the seed exempts `<std>/../src/`); `genb/` = the
swept std of `7143769cc` beside the same probes. Checks ran under load (about 20 s per single-file check, 27 min for
`check ./src`, an hour for the build).

**E1. The 19 capture candidates** (table in decision 2). `gen/mk.sh` writes one program per candidate
(`Res :: struct(n : i32, tag : String)` with a counting `Drop`; `read : (fn(self : &Self, io : Io) -> Impl(Future(i32)))`
whose body is the `io.async` under test; `main` awaits it). `gen/run.sh`:

```text
cd /tmp/fable60/seed && yo check ./src/<n>.yo --std-path ./std            # yo 0.2.77
cd /tmp/fable60/genb && yo-del2 check ./src/<n>.yo --std-path ./std
```

```text
c0 { &self }            seed rc=0 | genb error[E0926]: `self` is a reference (`&Res`): borrowing the value it refers to is spelled `&self.*`
c1 { self : &self.* }   seed error: An `io.async` body borrows a `&` parameter whole: `(self.(*))` is a place inside the parameter `self` … | genb rc=0
c2 { self }             seed error[E0901]: … cannot copy `self`, whose type `Res` is move-only … | genb rc=0
c5 p := &self.*; { p }  seed error[E0901]: … cannot copy `p`, whose type `Res` is move-only … | genb rc=0
c6 … { p : &p.* }       seed error[E0912]: Cannot return a value holding `p.*`: the origin names a local of this function … | genb E0912
c11 { s : _same(&self.*) }  both: error[E0901]: … cannot copy `_same(&((self.(*))))`, whose type `Res` is move-only …
```

(the other rows: `out/c*.txt`).

**E2. Why the seed needs the bare root: the parameter is a C value, and the future copies it.**
`yo compile ./src/c0.yo --std-path ./std --emit-c --skip-c-compiler --optimize 2` (seed):

```c
static inline …_sync_fut_t* yo_id_9494506837000799531000000(__yo_t_6110365539224436412 __yo_v_self, … __yo_v_io) {
  … __capture_closure_…_0 = (…){ .__yo_v_self = (&(__yo_v_self)) };
  …->__yo_lent___yo_v_self = *(…->__capture.__yo_v_self);
  …->__capture.__yo_v_self = &…->__yo_lent___yo_v_self;
```

and `v0.2.77:src/codegen/exprs/async.yo:1369` makes that copy only for
`b.root_is_value_param && (b.path.len() == usize(0)) && (b.label == f.label)`.

**E3. Rider 1's path is already sound where it is taken.** The same `c1` (`{ self : &self.* }`) as a JUDGED file
(outside std/src, the seed's own std), `yo compile ./c1.yo --optimize 0 --sanitize address --allocator system`: builds,
prints `10` then `0` (no `Res` was dropped before `main` ends, so nothing was copied), ASan silent. The hoisted forms
c5 and c14 do the same there, and c5's C has the `__yo_lent_` copy.

**E4. The `MaybeUninit.as_ptr` blocker.** `seed2/` is `seed/` with one line of `std/prelude.yo` changed:

```text
<     __yo_maybe_uninit_as_ptr(Self, BaseType, addr_of(self))
>     __yo_maybe_uninit_as_ptr(Self, BaseType, addr_of(self.*))
```

```text
$ cd /tmp/fable60/seed2 && yo compile ./src/c0.yo --std-path ./std --optimize 2 --sanitize address --allocator system -o …
/tmp/fable60/out/c0s2.bin.c:8785:59: error: expected expression
 8785 |   return ((Array_uint8_t_32*)(__yo_t_12805417507200264469));
yo: error: compile: C compiler failed (exit 1)
$ cd /tmp/fable60/genb && yo-del2 compile ./src/c1.yo --std-path ./std …        # the swept std, the deletion binary
/tmp/fable60/out/c1.bin.c:8794:59: error: expected expression
 8794 |   return ((Array_uint8_t_32*)(__yo_t_10162023767588829246));
```

(`__yo_t_…` is `typedef Array_uint8_t_32 …; // MaybeUninit(Array(u8, 32))`.) With the line put back to
`addr_of(self)`, `yo-del2` says `error[E0926]: `self` is a reference (`&mut MaybeUninit(Array(u8, 20))`): reading the
value it refers to is spelled `self.*``. The seed with the swept std, the 92 capture lists and this one line put back
(`m85b/`): the probe builds and runs (`10`, `0`), and a fixed-array probe through the swept
`__yo_array_index(addr_of(self.*), idx)` bodies (`user2/arr.yo`, reads, writes, `fill`) prints `24`, `3` under ASan.

**E5. The seed accepts the swept tree once the capture lists are put back** (`m85/` = `git archive 7143769cc std src
scripts build.yo`, then `gen/revert85.py`: "reverted 92 capture lists (113 entries) in 20 files"):

```text
== 23:53:27 yo 0.2.77 check ./std --std-path ./std      std rc=0
== 23:56:47 check ./src --std-path ./std                src rc=1   check: 268/274 file(s) passed
```

All four errors of the `src` run are `Module not found: … markdown-yo` (the archive has no `yo.toml`), on
`src/doc/render_html.yo` and its five importers. E6 is the same check in a full checkout.

**E6. The text tree, as the seed sees it.** `/tmp/fable60/clone` (a `--shared` scratch clone): `c7894fcd9`, then
`git cherry-pick -X ours a3f88b2b8` (290 files; develop wins two hunks in files the deletion commits also touched),
then `revert85.py` and the `as_ptr` line: 93 lines in 21 files differ from the sweep. The exemption is in place.
`gen/stage1.sh`, seed v0.2.77, under the heavy lock:

```text
== 00:02:12 check ./std --std-path ./std     std rc=0
== 00:05:33 check ./src --std-path ./std     src rc=0     check: 275/275 file(s) passed
== 00:32:49 build --std-path ./std           build rc=0   (yo v0.2.77-7-g18e184d62; 138 MB of C, through clang)
== 01:34:06 stage 1: compile + run c0 (in src/, `{ &self }`), ASan     probe build rc=0, prints 10 / 0, run rc=0
== 01:34:34 stage 1: check ./std --std-path ./std                      s1 std rc=0
```

So the v0.2.77 seed type-checks AND builds the text tree, and the compiler it builds works on that tree's std.

**E7. Counts.** Capture entries spelled `x : &x.*` / `x : &mut x.*` in std, src, scripts and `build.yo`
(`git grep -E '\{[^}]*\b[a-z_]+ : &(mut )?[a-z_]+\.\*[^}]*\}\('`): 0 at `c7894fcd9`; 348 lines at `a3f88b2b8`, 92 of
them `io.async(` literals.

**E8. Brace.** `git merge-base --is-ancestor a3f88b2b8 vbd/brace-genb` is false; `git log 6c90536aa..vbd/brace-genb`
is 12 commits whose first two are `c18c9f556` and `591d50484`. Files both halves touch: `yo-syntax.instructions.md`,
`DESIGN.md` (en, zh), `src/evaluator/exprs/match.yo`, `src/main.yo`. Its diff under std and src: 23 files, +368/−367.

## 7. Not verified here

- **The riders are not written or built.** Decision 11's code is a sketch against v0.2.77's text
  (`deref_spelling_applies` is not imported in `anonymous_function.yo` today). That its path is sound rests on E3: a
  judged file takes the same strip in the seed and runs clean. Decision 12 assumes the alias rule can see a
  parameter's declared mode from the `FuncVal` it already receives; if it cannot, fix the direct emission's operand
  instead and accept that the three bodies are emitted as functions.
- **Stage 2 and the fixpoint of the text tree did not run**, nor any test file, nor `fmt --check`. E6 is the seed's
  half (check, stage 1, one probe, stage-1 `check ./std`), on a cherry-picked tree (two conflict hunks resolved to
  develop), not on the lane's regenerated one.
- **Nothing was run for brace Generation B.** E8 is history and file lists. That the seed builds its stage 1 is the
  lane's claim.
- **Whether a third seed gap exists for the flip.** Only `check` (both compilers) and the two single-file compiles of
  E4 have seen the fully swept text. Decision 14's rehearsal is the test; until it passes, "v0.2.78 as seed is
  enough" is a prediction.
- **That no other v0.2.78 Generation B needs a rider** (decision 6's exception): not examined.
- **c13** fails in both compilers with E0610 for a reason I did not chase; it cannot be the missing spelling, because
  its capture entry is c5's.
- The 85/7 split of the 92 lists is the lane's count plus mine (`io.async(` lines with a swept entry); the script
  works on single-line capture lists, which is all the sweep produced at `7143769cc`.
- Whether `yo fmt` (stage 1 of the text tree) lays the 93 held-back lines out as the sweep's tree does. The lines are
  develop's own text, so I expect no diff.
