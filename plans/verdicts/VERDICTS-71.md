# VERDICTS-71 — A3's wall on a bare `&mut` cursor `match` (Fable 5.2, 2026-11-20)

Status: the verdict as delivered. Adoption is the coordinator's and the maintainer's.
Fact base: branch `v0280/clusters` at `8451b0cd4`, its stage-1 binary (`yo-out/x86_64-unknown-linux-gnu/bin/yo`, built after the last `src/` commit `39122d7e3`), commit `1cad75ac9` (the wall), and the A3 issue document. Twenty-two probes were run with that binary; they are listed at the end. Nothing in the repository was edited and no fix was prototyped.

**Verdict: neither (a) nor a carve-out. Remove the wall, and close A3's `&mut` half where the unsafe act is: at the access under a live arm binding.**

- The wall closes nothing. `match(&mut cur.*, …)`, the spelling its help recommends, is the same program to the checker as `match(cur, …)`. The wall's own fixture, respelled that way, passes `check` and is a heap-use-after-free under ASan.
- The bare re-point walk is safe. The unsafe statement in A3 is a write, read or call through `cur` (or to its root) while an arm binding is live. The walk contains none.
- The fix does not need the place model's deref step. It needs the arm bindings registered as borrows derived from `cur`, and one refinement of the re-point check.
- Decision 26's diagnostic, both FLOWABILITY documents, `yo-syntax.instructions.md` and the pack stay as they are. Nothing is swept.

## Q1. What the wall closes, and whether the bare re-point is unsafe

### The unsoundness A3 names

```yo ignore
r := &mut o;
match(r, .Some(x) => { r.* = .None; use(x.*) }, .None => ())
```

`x` is a `&mut` place inside `r`'s referent. The write through `r` drops the payload under `x`. The checker accepts it because the arm bindings hold no loan: when the scrutinee is reached from a local borrow (`lb_scr_source` is `.Some`), `match.yo` only calls `local_borrow_note_match_place`, which records the binding for the `await` rule and registers nothing.

### The wall keys on the spelling, not on that cause

`local_borrow_scrutinee_source` works on the scrutinee's place, and a place is cut at `.*`. So `cur` and `&mut cur.*` have the same source, take the same note-only branch, and get the same verdict on every arm body. Measured:

| Probe | Program | `check` | Run under ASan |
| --- | --- | --- | --- |
| p9 | the wall's fixture with its missing `.None` arm added and the scrutinee spelled `&mut r.*` | accepted | heap-use-after-free |
| p3 | `match(&mut cur.*, .Some(n) => { cur.* = .None; n.value })` | accepted | heap-buffer-overflow read |
| q7 | `match(&mut cur.*, .Some(n) => { l1.head = .None; n.value })`: a write to `cur`'s ROOT | accepted | heap-buffer-overflow read |
| q5 | `match(&mut cur.*, .Some(n) => { cur.is_some(); n.value = 3 })`: a read through `cur` under a `&mut` binding | accepted | (aliasing only) |
| r6 | `match(&mut cur.*, .Some(n) => { clear(cur); n.value })`: `cur` passed to a `&mut` parameter | accepted | aborts at run time |
| r2 | a `&mut` PARAMETER matched bare, then a nested `match(&mut n.next, .Some(m) => { cur.* = .None; m.value = 4 })` | accepted | heap-use-after-free |

Three consequences:

1. **The help text is false.** It says `match(&mut cur.*, ...)` "checks the arm bindings' borrows". It does not (p3, p9). Every program the wall rejects, sound or unsound, becomes an accepted program with the same hole by applying the help verbatim. A model-written fix does exactly that.
2. **The issue document contradicts itself.** Its table lists m03e, which IS the spelled form, as "accepted, same", and its status line says m03e is now rejected.
3. **The parameter exclusion is not fully sound either.** r2 is the same cause one level down: once the outer binding `n` is a registered borrow, the inner match is "reached from a local borrow" and its bindings are note-only.

The wall's fixture (`tests/origins/unsound/a3-match-mut-reference-binding-bare.yo`) has no `.None` arm. E0910 fires before E0607, so the row is green, but the fixture could never have been used to test the spelling the wall recommends.

### The bare re-point is safe

```yo ignore
cur := &mut list.head;
while(cur.is_some(), match(cur, .Some(n) => { cur = &mut n.next; }, .None => ()))
```

- `n` points into the referent (list memory). `cur = &mut n.next` writes the binding `cur`, a local slot `n` does not point into. It does not read, write or drop the referent.
- After it, `cur` holds a place inside `n`, and `n` is frozen: a later mention is E0911 (p6, measured).
- The declared place stays frozen for `cur`'s live range (p4, measured).

So every part of the old referent has at most one usable name at any point. This is the program Rust's NLL accepts (`while let Some(n) = cur { cur = &mut n.next; }`), for the same reason: assigning `cur` is a shallow write that no loan of `*cur` forbids.

### On the coordinator's coverage point

The seven `comptime_expect_error` cases would survive a re-spelling. Measured with `&mut cur.*`: "Cannot write `l1.head` here" (p4), "Cannot re-point `cur` here" (p5), "Cannot read `n" (p6) and the `Rc` "read-only through the handle" text (p8) are byte-identical, and the decision-26 case (p7) fires before the wall. So (a) would not lose that coverage. But the reason it survives is the reason the wall is void: the two spellings are one program to the checker. Under (a) the suite would pin walk diagnostics on a spelling whose bindings are as unchecked as before, and decision 26's help would send a user from E0901 to `match(cur, …)`, which is E0910, whose help sends them to `match(&mut cur.*, …)`.

## Q2. Position

**(a) is rejected.** It sweeps four documents, two test files and a diagnostic toward a spelling that buys no safety. It also leaves two spellings of one thing. Decision 26's table says a `&mut` binding is matched through its borrow, and `match(&v, …)` on a reference is already E0926 because the marker is redundant. `match(&mut cur.*, …)` is the explicit reborrow of the same match; it may stay legal, but the bare form is the one obvious spelling.

**(b) as "let the bare re-point idiom through the wall" is rejected too.** A carve-out that recognises the idiom's shape is a patch, and it would leave the wall rejecting sound in-place edits such as `match(cur, .Some(v) => { v.* = (v.* * i32(3)); }, …)` (`tests/local-borrows.test.yo:616`) while still accepting p3 through p9.

**Chosen: (c), which is (b) done exactly.** Delete the wall and give the arm bindings the loan that R-ARM says they have. The walk then passes because it is sound, and the unsound bodies fail at the statement that is unsound, in either spelling, for locals and parameters alike. This is the semantically exact option, it keeps one spelling, and it leaves decision 26's rule and message intact.

## Q3. The rule and its soundness argument

### The rule

In a `match` in `&mut` mode whose scrutinee place is rooted at a local borrow `r`, or at an arm binding of another `&mut` match (the `lb_scr_source` is `.Some` case, in either spelling):

1. **Each place binding `n` of an arm is an exclusive local borrow of the scrutinee's place, derived from `r`.** It is live from the arm's entry to its last mention in the arm, extended by borrows derived from it. In code terms: call `local_borrow_register_match_place` in this case too, as the parameter case already does, and keep the two `note` calls for the re-point validation and the `await` rule.
2. **A re-point through a binding does not leave that binding behind.** `local_borrow_require_no_live_derived` (decision 38 A, "Cannot re-point `cur` here") skips the one derived borrow that is the root of the re-point's right-hand place, provided its last mention is inside that right-hand side. Every other live derived borrow still rejects the re-point.

Nothing else is new. With the bindings registered, the existing rules give:

| Statement while `n` is live | Verdict | By |
| --- | --- | --- |
| any access through `r` (`r.* = e`, `r.*`, `r.f`, `r.m()`, `f(r)`, a nested `match(r, …)`, a capture) | E0911 naming `n` | place overlap on `r`: the text q3 and q4 already print for a parameter |
| a write, move or read of a place `r` lends (`l1.head`) | E0911 | `r`'s range is extended over its derived borrows' uses (the registry's parent extension) |
| `r = &mut n.next`, `n` not mentioned afterwards | accepted | refinement 2 |
| a mention of `n` after that re-point | E0911 "Cannot read `n…`" | the existing freeze (p6) |
| `r = &mut p` while a sibling binding or `d := &r.*` is used later | E0911 "Cannot re-point `r` here" | decision 38 A, unchanged |

### Why the deref step is not needed

The commit message says the loan "cannot be registered without rejecting every legal re-point", because `r.* = …` and `r = …` are one place. They are one place, but they are not one statement kind. Since the deref flip `r = v` is E0926, so a re-point is always spelled `r = &place` or `r = &mut place`, and it has its own checker path (`initialization-assignment.yo`, the re-point branch), which never calls `access_place` on `r`. p5 confirms it: with `d := &cur.*` live, the re-point is reported by the derived-borrow rule, not as a write of `cur`. So the only thing a registered `n` would trip is that rule, because `n`'s last mention (inside `&mut n.next`) comes after the left-hand token. Refinement 2 is that one case.

A deref step in `LocalBorrowPlace` would add precision, not safety: Rust also accepts a sibling binding used after the re-point, and `d := &r.*; r = &mut other; use(d)`. Those stay rejected here, as decision 25 already rejects the second. That work stays with the `modes` and `flow` lanes.

### Soundness argument

Let R be `r`'s referent when the scrutinee is evaluated, and `n` a binding into R. A violation needs R (or `n`'s part of it) to be accessed by a path other than `n` while `n` is live. The paths:

- **Through `r` before any re-point.** Every mention of `r` except a re-point's left-hand side is an access of place `r`, which overlaps `n`'s exclusive loan: E0911.
- **Through `r`'s lent places or anything containing them.** `r`'s own loan is kept live over `n`'s uses: E0911. This is the half the wall never addressed (q7).
- **Through `r` after a re-point.** The re-point is accepted only when no derived borrow is live after it, except the binding it went through. That binding has no later mention (refinement 2's condition), and if the source adds one it is E0911. So after an accepted re-point no usable name for R exists except the new `r`, which holds a place inside the through-binding's part.
- **Through a borrow taken before the match** (`d := &r.*`). The `&mut` scrutinee is already an exclusive access of `r`'s place and conflicts with a live `d`.
- **Through a borrow derived from `n`**, including a nested match's bindings (r2). They are registered by the same rule with `n` as parent, which extends `n` and, through it, `r`.
- **Across a call or an `await`.** Decision 18's rules 3 and 4 already read the registry and `g_local_borrow_match_places`.

The rule is conservative in one known direction: `match(r, .Pair(a, b) => { r = &mut a.next; b.v = 1; })` is rejected although Rust accepts it.

### Implementation hazards (not prototyped)

- `local_borrow_scrutinee_source` prefers `local_borrow_info_of(root)`. Once `n` is a registered borrow, a nested `match(&mut n.next, .Some(m) => { cur = &mut m.next; })` (s1, accepted today) resolves to `n`'s record, and the re-point's `via_pattern` test compares against `cur`. The pattern source must resolve through `n`'s parents to `cur`.
- `_lb_live_at(d, lhs_tok)` is asked at the left-hand token. Refinement 2 compares the through-binding's last mention with the end of the re-point's right-hand side.
- Borrows below a cell (`cell_copy_vars`) take the same path as `place_vars` today and should follow it.

### The gate

Bare and `&mut cur.*` spellings must agree on every row.

- **Accepted:** the three working walks and the line-616 edit in `tests/local-borrows.test.yo`; `tests/borrow-spelling.test.yo:64`; p1; s1 (two-step walk); s2 (a write through `cur` after `n`'s last use); q8.
- **E0911:** p3, p9, q5, q7, r2, r6, and m04 (the variant switch) from the issue document.
- **Unchanged text:** the seven `comptime_expect_error` cases as written today, bare.
- `check ./src` and `check ./std` stay green without the parameter exclusion the wall needed for `std/log.yo`.

### What changes on the branch

- `src/evaluator/exprs/match.yo`: the E0910 block of `1cad75ac9` is removed. The two failing test files pass again with no edit.
- The G-B row `a3-match-mut-reference-binding-bare.yo` gets its `.None` arm and expects E0911. Add its spelled twin, a root-write twin (q7), a nested-parameter twin (r2) and a `-pos` twin (the walk).
- The A3 issue document: the status goes from "WALLED" to "open (`&mut` half)" until the rule lands, records that the spelled form has the same hole, and adds r2. The audit's A3 row and §7's "a reference BINDING as the scrutinee is A3" sentence follow, as does `CLUSTERS-REPORT.md`.
- Documentation: one added sentence in `yo-syntax.instructions.md` ("How a `match` takes its scrutinee") and in both FLOWABILITY documents, once the rule lands:

  > While a binding of a `&mut` match is live, the matched reference is reached only through that binding; `cur = &mut n.next` is the one statement that may name `cur`, because it re-points the binding and does not touch what it points at.

### Diagnostic wording

- Decision 26's message (`match.yo`, E0901) stays byte for byte: "match through the reference: `match(cur, …)` binds the payload as a borrow of the referent, and through a `&mut` reference its bindings write it". It is correct again once the wall is gone.
- The new rejections reuse existing text, so a local and a parameter read alike: "Cannot write `cur` here: `n` borrows `cur` with `&mut` and is still live, and a `&mut` borrow is exclusive: while it is live, `cur`, the places inside it and the places containing it are reached only through `n`." with the help "make the access after `n`'s last use, or make it through `n`".

### If the rule cannot land in this lane

Remove the wall anyway and carry A3's `&mut` half as an open S1 in the release's known issues. That is the honest state: the wall does not change which unsound programs are expressible, and the audit must not count the row as closed.

If a wall is still wanted, it has to be complete: every `&mut`-mode match whose scrutinee is reached from a local borrow or from an arm binding, in any spelling, with a help text that names no checked alternative. That deletes decision 25's `&mut` walk, so I do not recommend it.

## Seen in passing (to confirm and file)

- r2: a `&mut` parameter matched bare, with a nested `&mut` match over its binding, accepts a write through the parameter and is a heap-use-after-free. Same cause as A3; it belongs in A3's document.
- The wall's fixture lacks a `.None` arm (E0607 once E0910 is gone).
- Several `comptime_expect_error` bodies in `tests/local-borrows.test.yo` still end in `cur = .None;` (pre-deref-flip spelling). They pass because the expected error comes first.

## Probes

All in `~/Workspace/Yo-wt/v0273/fable/v71-probes/`, checked with the branch's stage-1 and `--std-path` the branch's `std`. Run results are `--optimize 1 --sanitize address --allocator system`.

| Probe | What | Result |
| --- | --- | --- |
| p1 | the walk, `&mut cur.*` | accepted; runs clean |
| p2 | the walk, bare | E0910 (the wall) |
| p3, p9 | write through `cur` under a binding, spelled | accepted; memory error |
| p4, p5, p6, p8 | four of the pinned walk diagnostics, spelled | same text as bare |
| p7 | `match(cur.*, …)` | E0901; help names `match(cur, …)` |
| q1, q2 | `d := &mut cur.*` / `&cur.*`, then `cur.* = .None`, then `d` | E0911 (derived borrows are registered) |
| q3, q4, r1 | a parameter matched bare: write, read, and write under a borrow derived from the binding | E0911 |
| q5, q7, r6 | read through `cur`, root write, call with `cur`, spelled | accepted |
| q6 | `match(&mut l1.head, …)` on an owned place, root write | E0911 (control) |
| q8 | a local cursor over a parameter's referent, walk | accepted |
| r2 | parameter, nested match | accepted; heap-use-after-free |
| s1, s2 | two-step walk; write through `cur` after `n`'s last use | accepted (must stay) |

---

## VERDICTS-71 addendum — the lane's two questions on rule (c) (2026-11-20)

Fact base: `v0280/clusters-c` at `3ee9b54f7` plus its uncommitted edit to `_lb_repoint_goes_through` (deviation B). **The worktree's binary (22:55) predates that edit**: the pinned read-after-re-point case still answers "Cannot re-point" on it. So B itself was not run. The rows below were measured either on that binary (the conditional text) or on the pre-rule binary with the `&mut cur.*` spelling, where the binding is unregistered and the freeze is the only judge, which is B's situation for the direct binding. Probes are in `v71-probes/addendum/`.

### B. Skipping the direct through-binding unconditionally

**Sound, and it is what I meant.** My text contradicted itself: the condition "its last mention is inside the right-hand side" makes the re-point check fire first, while my own table and gate required "Cannot read `n`" from the freeze. B resolves that in the table's favour. It is also more exact: `cur = &mut n.next; n.value = i32(7);` with `cur` dead afterwards is accepted, as in Rust (a2s).

B rests on three mechanisms. Each needs a pinned row, because B removes the check that used to cover for them.

| What keeps it sound | Row | Measured |
| --- | --- | --- |
| The freeze: after the re-point `cur` holds `n` whole for `cur`'s live range, so a mention of `n` is E0911. It must see a loop's back edge and a conditional re-point | a3 (`while`, `n.next = .None` after the re-point), a6 (re-point inside `if`) | E0911 "`cur` borrows `n`" on the pre-rule binary (a3s, a6s) |
| `n`'s own loan of `cur`'s place runs to `n`'s last mention, extended by borrows derived from `n`. Until then no access through `cur`, and `cur`'s roots stay frozen | b1 (`d := &n.next; cur = &mut n.next; cur.* = .None; use(d)`), b2 (`cur = &mut n.next; l1.head = .None; n.value = i32(7);`) | both ACCEPTED on the pre-rule binary; b2 is a memory error under ASan. Under B both must be E0911 |
| A `&mut` borrow derived from `n` and live across the re-point is rejected at the right-hand side | a4 (`d := &mut n.next`), a8 (`d := &mut n.value`) | E0911 "Cannot read `n.next` here: `d` borrows …" on the clusters-c binary |

Two consequences of the second row:

- **Do not end `n`'s loan at the re-point.** It is the only thing that rejects b1 and b2 once `n` is skipped.
- **a7 is a known conservative rejection.** `cur = &mut n.next; cur.* = .None; n.value = i32(7);` is accepted by Rust and by the pre-rule binary. Under B it should be E0911 at `cur.* = .None` ("`n` borrows `cur`"). Record it in the A3 document beside the sibling case.

Keeping ancestors conditional is right, for the reason the lane gives: the freeze covers the direct binding's place only. a5 (`match(&mut n.next, .Some(m) => { cur = &mut m.next; }); n.next = .None;`) is E0911 on the clusters-c binary and must stay so.

One wrinkle to record, not to fix: in a nested walk a later mention of the direct binding `m` extends its ancestor `n`, so b3 (`cur = &mut m.next; seen = m.value;`) is rejected at the re-point naming `n`, not as "Cannot read `m`". Sound; the text differs from the top-level case.

**Rows to pin once B is built:** a2 accepted; a3, a5, a6, a7, b1, b2, b3 E0911.

### A. The sibling binding

**A sibling case is expressible, so pin it. No gap to file for this rule.** Self-recursion through a generic type constructor works the way `Option(Box(Self))` does:

```yo ignore
Pair :: (fn(comptime(T) : Type) -> comptime(Type))(
  enum(Two(l : Option(Box(T)), tag : i32))
);
PNode :: struct(v : i32, kids : Pair(Self));
// cur := &mut root;   (root : Pair(PNode))
match(cur, .Two(l, tag) => match(l, .Some(b) => {
  cur = &mut b.kids;
  tag.* = i32(1);
}, .None => ()));
```

- sib1 (as above): E0911 "Cannot re-point `cur` here: `tag` borrows from `cur`'s current target and is still live" on the clusters-c binary.
- sib2 (without `tag.* = i32(1);`): accepted.

Add both as G-B rows (`-pos` for sib2). Keep the lane's outside-an-arm `d := &cur.*` cases as well: they pin decision 38 A without a `match`.

The three failed attempts are existing limits, not findings of this lane: mutual recursion is a "cyclic definition"; `(w := .Some(n))` in a `&mut` match is E0901 by design; bindings below a `Box` sub-pattern of a `&mut` match are copies (the fixed cu01 document). A re-point to a `Box` payload whole (`cur = &mut rest.*.*`, sib3) is "not yet admitted (P1b)", already in the backlog.

### Corrections to the verdict above

- Q3 said the re-point path never reads as an access of `r`. Evaluating the re-point's name did; `3ee9b54f7` marks it as a receiver. The rule is unchanged.
- The gate said all seven pinned texts stay as written. Two do not: `d := &cur.*` inside the arm is itself a read through `cur` under the live `n`, so "Cannot read `cur.*` here: `n` borrows `cur`" is the correct new text, and the lane's outside-an-arm twins keep the old one covered.

---

## VERDICTS-71 addendum 2 — a2 on the built B (2026-11-21)

Fact base: `v0280/clusters-c` at `22d02093c`, its binary (00:17, after the commit; `src/` clean). Probes c1–c4, c2b and c2s are in `v71-probes/addendum/`.

**Verdict: (i). Pin a2 as E0911 and file one S3 issue for the family. Do not build the separate freeze range.**

My addendum predicted "a2 accepted" from the pre-rule binary, where `n` was unregistered. The lane's diagnosis is right: `n`'s registration keeps `cur` live to `n`'s last mention, and that extension is the same one that rejects b2. The prediction was wrong; the rule is not.

### Why not (ii)

**It would accept only programs whose re-point is a dead store.** Under rule (c) no access through `cur` can sit between the re-point and a later mention of `n`, because `n`'s loan of `cur`'s place is live there (a7, c1, c3: "Cannot read `cur` here: `n` borrows `cur`", measured). So at a mention of `n` after the re-point, `cur`'s own liveness means "`cur` is mentioned later, or the loop comes back to it". A program that (ii) accepts and (i) rejects therefore never reads `cur` again after the re-point. a2 is exactly that: `cur = &mut n.next;` stores a pointer nobody uses.

**It leaves the realistic rejections where they are.** Both are rejected for other reasons:

| Row | Program | B binary | What (ii) changes |
| --- | --- | --- | --- |
| a7 | `cur = &mut n.next; cur.* = .None; n.value = i32(7);` | E0911 at `cur.*` ("`n` borrows `cur`") | nothing: `n`'s loan rejects it |
| c2 | re-point on one `cond` branch, `n.value = i32(7)` on the next, `cur` used after the `match` | E0911 ("`cur` borrows `n`") | nothing: `cur` is live on its own. Rejected on the pre-rule binary too (c2s), so the freeze was already positional, not per path |
| a2 | re-point, then `n.value = i32(7)`, `cur` never read again | E0911 | accepted |

**It is not the exact design.** Rust accepts a2, a7, c2 and the sibling case for one reason: a re-point starts a new loan, and `n` borrows the old one. Yo keeps one registry record for `cur` across the re-point. The exact fix is a loan per definition of `cur` (the place model's deref step, with the `modes` and `flow` lanes). A second range on the shared record is a patch that fixes the one member of the family nobody writes.

### If (ii) is built anyway: is it sound?

In design, yes. I could not construct a hole, given three conditions:

1. The root loan keeps the `n`-extended range (b2).
2. `n`'s loan of `cur`'s place is untouched (b1, a7, c1, c3). This is what makes own-liveness sufficient: borrows derived from the re-pointed `cur` (c1's `m`, c3's `e`) can only be created after `n`'s last mention, so the freeze never has to see them.
3. The own range sees a loop's back edge (a3) and stays positional across branches (a6).

The risk is in the split itself: one `last_use`/`end` pair serves both the root freeze and the freeze on `n` today, and a mistake in separating them reopens b2, which is a memory error. That risk buys a dead store.

### What to do

- **Pin a2 as E0911** beside a7, with c2 (rejected) and c2b and c4 (accepted: the write branch first; `n` written before the step) as its controls.
- **File one S3 issue**, not a line in the A3 document: that document is in `issues/fixed/`, where triage does not look. Suggested name: `issues/2026-11-21-a-re-point-through-a-match-binding-keeps-the-binding-and-the-cursor-exclusive-longer-than-needed.md`. Contents:
  - rows a2, a7, c2, the sibling case (sib1), and b3's message (the re-point is blamed on the ancestor `n` instead of "Cannot read `m`");
  - the workaround, measured: use `n` before the step (c4), or put the branch that writes `n` before the branch that re-points (c2b);
  - the fix direction: a loan per definition of `cur`, owned by the `modes`/`flow` place-model work; explicitly not a separate freeze range;
  - a2's message wart: "`cur` … is still live" although `cur` has no later mention. The help "make the access after `cur`'s last use" cannot be followed there; "use `n` before the re-point" can.
- The pinned rows cite the issue, so they flip with the fix.

### Correction to addendum 1

"Rows to pin once B is built: a2 accepted" is withdrawn. a2 is E0911.
