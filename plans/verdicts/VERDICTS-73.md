# VERDICTS-73 — Yes: delete member forwarding through `Deref`. `.` reads through references only, `.*` is the only dereference, and `Deref`/`DerefMut` stay as the traits that define `.*`; one sweep and one deletion PR in v0.2.80, no seed split (Fable 5.2, 2026-11-21)

Status: the verdict as delivered. Adoption is the coordinator's and the maintainer's.
Fact base: develop `6e2cb0352`; `plans/VALUES_BY_DEFAULT.md` §3.3 and decisions 32, 36, 43, 46, 49; VERDICTS-25 (R-PROBE), -63, -66, -70; the uncommitted std edits in `Yo-wt/seed-rehearsal-v0280` and `origin/v0280/deref-std-impls`. Probes in `v73-probes/src/` (`p1`–`p4b`, `d1`–`d8`), run with the installed seed v0.2.79 and the `v0280/integration` binary (`5d301cb6c`, which carries the `std/sync` reshape). The counts come from a census compiler: a scratch copy of `6e2cb0352` with one `eprintln` at each forwarding hook (`v73-probes/census-tree/`, the two files' diff is the instrumentation), run as `check ./src` and `check ./std`. Nothing in a repository was edited.
Companion: VERDICTS-74 (the checked `static` origin), which gates `String`'s `Deref`.

## 1. What "auto-Deref" is today

Forwarding fires in one syntactic position, `x.name`, and nowhere else. Measured (both binaries agree):

| Position | `r : Rc(P)`, `b : Box(P)`, `a : Arc(Mutex(T))` | Today |
| --- | --- | --- |
| field, method, callee | `r.x`, `r.norm1()`, `b.x = v`, `h.items(i)`, `h.f(x)`, `pp.y` on `Rc(Rc(P))`, `a.with_lock(…)`, `box_dyn.area()` | **forwards** (p1, d1, d3); each is also accepted written `r.*.x`, `pp.*.*.y`, `a.*.with_lock(…)` |
| index | `r(i)` on `Rc(ArrayList(i32))` | E0606 "not callable" (d4); written `r.*(i)` |
| iteration | `for(&r, …)` | E0901 (d4b); written `for(&r.*, …)` |
| pattern | `match(rc_enum, .A => …)` | E0609, help `Rc(.A)` (d4c) |
| operator | `r + i32(1)` | E0610 (d4d); written `r.* + i32(1)` |
| slot | `takes(&r)` for `p : &P` | E0601 (p4); written `takes(&r.*)` |

Inside `x.name`, five rules decide what is reached:

| # | Rule | Where | Explicit spelling | Measured in the tree |
| --- | --- | --- | --- | --- |
| 1 | **Handles forward** (`Box`, `Rc`, `Arc`): a member the handle lacks is the payload's, through any number of handles | field hook in `evaluate_property_access`; miss path of `_try_find_receiver_method` | `w.*.x`, `w.*.m()` | 6,176 positions (5,905 in `src/`, 271 in `std/`; census hooks, positions deduplicated): 4,685 field reads, 24 fn-field callees, 1,467 method calls |
| 2 | **A name both have is E0616** (decision 32), except in a generic body, where the handle's wins silently (d6; open S3) | `_reject_wrapper_payload_clash` | `Rc.clone(&w)` / `w.*.clone()` | `Rc.clone(`/`Box.clone(`/`Arc.clone(`: 5,252 in `src/`, 774 in `tests/` |
| 3 | **Owners forward, and the owner's member wins silently** (`Array(T, N)` → `[T]`, a user owner; planned `ArrayList`, `String`; VERDICTS-63 decision 7) | R-PROBE's deref step | `a.*.is_empty()` | 0 positions in `src/`+`std/` (census hook, probe-verified to fire; 7 positions exist in `tests/`, all in `deref-owner.test.yo`) |
| 4 | **Raw pointers forward fields and function-typed fields, not methods** (decision 36; unsafe-capable files only, d2, d2c) | the pointer walk in `evaluate_property_access` | `q.*.x` | 0 positions in `src/`+`std/`; 28 in `tests/` (census hook; one more in a store dependency, markdown-yo's `html-inline.yo`) |
| 5 | **Callee order**: handle field, handle method, payload field, payload method | both hooks | as 1 | — |

Not part of the question, and kept: `r.x` / `r.m()` / `r(i)` through `&` and `&mut` (R-PROBE; a reference has no fields of its own, and without it every method body is `self.*.x`), the receiver's auto-borrow (decision 33), and the choice of `deref` or `deref_mut` by use, which is `Index`/`IndexMut`'s rule.

Half of the tree already writes the explicit form: `.*.member` occurs 996 times in `src/`, 485 in `std/`, 888 in `tests/`, and `&x.*` lends 2,009, 135 and 520 times.

## 2. Position: option B

- **The rule today is five rules, and two of them are silent.** Rule 3 re-resolves a call when an owner gains a member. Rule 2's exemption picks the handle's member in a generic body. The rest are loud but not local: deriving `Clone` on a payload turns every `w.clone()` on its handles into E0616.
- **Forwarding teaches a wrong model.** A model that sees `r.len()` work concludes that an `Rc(T)` behaves as a `T`, and the five other positions then reject it with five different codes, two of which (E0606, E0901) do not mention the handle.
- **The compiler pays for it in bugs.** Eight issue documents have forwarding as their cause: two S1 (`…a-receiver-reached-through-an-rc-auto-deref-is-not-kept-alive…`, `…a-temporary-reached-through-a-handle-deref…`), five S2 (two `derive` E0616s, the derive-later `Clone`, a blanket over `&T` answering an `Rc` receiver, a `Dyn` listing `Clone` shadowing the box's), one open S3. The prelude's `derive` carries four arms that exist only to step around rule 2.
- **Why not A.** It keeps all of the above and adds two std owners to rule 3.
- **Why not C (handles only, with E0616; delete rules 3 and 4).** It is the best narrow rule, and I reject it for one reason: it keeps a second namespace under `.` and therefore rule 2, its generic-body hole and the `derive` arms. Its one real advantage is the reference-to-handle case of §3.4.
- **Why not "the payload always wins" (handles get no dot members).** `w.clone()` would silently be the payload's deep copy, the opposite of what a Rust-trained model means.
- Under B every spelling a Rust-trained model writes either means what it meant or is one error with a mechanical repair. Nothing changes meaning silently (§5).

## 3. The rule

1. **`x.name` is a member of `x`'s own type**, read through any number of `&`/`&mut`. R-PROBE keeps its first two steps (the exact type, then `&`/`&mut` of it) and its reference step; the `Deref` step is deleted.
2. **`x.*` is the only dereference**: a reference's referent, a raw pointer's pointee, a handle's payload, an owner's `deref`/`deref_mut` place (VERDICTS-63 decisions 1–5, unchanged).
3. **`Deref` and `DerefMut` define `.*` and nothing else.** Who may implement them is unchanged (VERDICTS-63 decision 10, E0622). `where(D <: Deref(Target := str))` still covers `String`.
4. **A reference to a handle takes two stars.** `x : &Box(Node)` (a `for` element, a `match` binding of a borrowed scrutinee) reaches the payload as `x.*.*.value`: the first star is the reference's, as it is today for a whole-value read. Measured (d7): `b.*.*.total2()` and `for(&xs, x => x.*.*.value)` are accepted now. The idiomatic forms are the `Box(n)` pattern (`.Some(Box(n)) => n.total()`) and `x.as_ref().value`.
5. **`w.clone()` on a handle is the handle's `clone`**, as in Rust. `Rc.clone(&w)` stays valid; the tree's 6,000 uses are not swept.

This amends VERDICTS-63 decision 7 (an owner forwards nothing) and restates decision 32 as "there is no clash, because there is one namespace".

## 4. What is deleted

- `evaluate_property_access`: the label-miss rewrite and its callee arm; the raw-pointer walk for a member read and its clash arm. `_deref_chain_has_field` stays, to build the repair.
- `_try_find_receiver_method`: the `Deref` arm of the miss-path retry (the `recv_is_reference_value` arm is the reference step and stays). `_reject_wrapper_payload_clash` and the payload walk of `_reject_explicit_destructor_call`.
- E0616's wrapper and raw-pointer texts and the `yo fix` repair `fix-spells-a-wrapper-member-clash`. The code stays for R-PROBE's two-traits-at-one-step.
- `issues/retired/the-wrapper-payload-clash-is-not-reported-inside-a-generic-body.md` moves to `issues/retired/`.
- In v0.2.81, once the seed is v0.2.80: the prelude's four `Type.impls(field_type, Deref)` arms in `derive(Clone)` and `derive(Hash)` become `self.f.clone()` and `self.f.hash(hasher)`.
- Kept: `deref_target_type`, `is_deref_handle`, `deref_owner_target` (they type and lower `.*`), `note_rewritten_node` (the reference rule and an owner's `.*` use it).

## 5. The diagnostic

**E0623**, `E_MEMBER_BEHIND_DEREF` (free on develop and on all 20 `origin/v0280/*` branches). Raised where forwarding fired, with a structured repair that inserts the stars the old rewrite inserted:

```text
error[E0623]: `p` is an `Rc(Point)`, which has no member "norm1"; its payload `Point` has one. `.` does not read through a handle.
  --> main.yo:6:12
help: write `p.*.norm1()`: `p.*` names the payload (`yo fix` applies this)
```

- The chain is spelled in full: `pp.*.*.y`, `x.*.*.value` for a reference to a handle, `a.*.is_empty()` for an owner ("the `[i32]` its `.*` names"), `q.*.x` for a raw pointer.
- When no type in the chain has the member, E0406 and E0610 keep today's text ("its payload `Point` has no field "z" either").
- The four positions that already refuse get the same help line: E0606 (`r(i)` → `r.*(i)`) and E0901 at a `for` head (`for(&r.*, …)`) name the handle; E0609 and E0601 already do.
- LSP completion after `w.` on a handle lists the handle's members, then the payload's with the insert text `*.name`.

## 6. Migration, release, seed

- **No generation split.** The v0.2.79 seed accepts every explicit spelling (p1, d1, d5, d7, d9 on the seed), so the swept tree builds on it, and the deletion only makes the compiler accept less.
- **Size (census, positions deduplicated):** 6,176 positions in `src/`+`std/` (5,905 + 271), plus 2,406 in `tests/` — 8,591 tree positions in all (the census hooks, run as `check ./src`, `check ./std` and `check ./tests` on develop `ed7ef09d5`)
- **F1, the sweep.** Generated by a local sweep binary: the deletion branch plus a recorder that emits every site's edit in one evaluation. The recorder is not merged (the precedent is `deref`'s Generation B, "regenerated on the tip with a local deletion binary"), and no `--migrate` mode is added. It is regenerated on the tip right before merging, because its diff touches every lane. It covers `src/`, `std/`, `tests/`, `scripts/`, `build.yo`, the Yo blocks of `docs/` (both languages), `pack/context.md`, `.github/` and AGENTS.md's three escape hatches (seed-run test steps, embedded programs, programs in string literals).
  Gate: one binary, pre-sweep and post-sweep `src/main.yo`: the C emit-diff is empty, or differs only in expression ids; then the fixpoint.
- **F2, the deletion.** §4 and §5, the docs (`DESIGN.md` "Auto-dereference" becomes "Dereference"; `OWNERSHIP_AND_BORROWING.md` §"`Rc` and `Arc`" and its Rust table row; `ARC.md`; `INDEX_TRAIT.md`; `LSP.md`; both languages), the pack, `yo-syntax` and `yo-design` instructions, the prelude's `Deref` doc comment. Gate: `check ./src`, `check ./std` and the tests of §8 with the tree binary, which prove the sweep complete; cli-diff.
- **Release: v0.2.80**, F1 and F2 back to back, after `std/sync`, IO-1a and the S1 lanes have merged, so the sweep sees them. Wall: READY by **2026-12-08 12:00**. Past it, F1 and F2 open v0.2.81, and v0.2.80 ships today's rules with PR D's tests written explicitly.
- Open lanes rebase by re-running the sweep binary on their own files, or `yo fix <path>` once F2 is in.

## 7. Dependencies: go or no-go

| Piece | Verdict |
| --- | --- |
| `ArrayList` `Deref`/`DerefMut` with `Target : [T]` (PR D, `v0280/deref-std-impls`) | **Go, as the definition of `.*` only.** `&list.*` is the `&[T]`; `list.*.m()` reaches a slice-only method. Its "forwards" test rows are rewritten explicitly now and become E0623 rows with F2. It need not wait for F2 |
| prelude `Target : ?Sized`; `impl(String, Deref(Target : str))` (PR E) | **Go on the same terms, behind VERDICTS-74's P12**: `&s.*` is safe code's first non-static `&str` |
| "Which methods move from the owner to the view" (VERDICTS-63 decision 17) | Nothing moves silently any more. `String` and `ArrayList` keep the methods they have; a view method the tree calls on an owner is either a one-line delegate written in std or `s.*.m()` at the call. Decide per family, by use count |
| S3b-`str` PR A, B, C | No dependence on this verdict. The hold is lifted for A and C; B follows VERDICTS-74 |
| `std/sync` reshape (VERDICTS-70 Q2) | Unchanged in shape. Its sentence becomes "`a.*` names the `Mutex`, and the `&Self` receiver borrows it": `total.*.with_lock(v => …)`, `n.*.fetch_add(…)` (d1, accepted today on the integration binary). The branch merges as it is and F1 sweeps it |
| Borrow checker and origins | No rule changes. The checker already sees the explicit chain, because both hooks rewrite to it. What goes is one class of reader that had to remember `ast_rewritten_node` |
| `FUNCTION_OVERLOADING_POLICY.md` | Unaffected: one candidate per name per type, and now one type per `.` |

## 8. Tests

1. `tests/deref-auto.test.yo` becomes `tests/deref-explicit.test.yo`. Positive: every row of §1's first table in its explicit form, on `Box`, `Rc`, `Arc`, nested handles, `Box(Dyn(T))`, `Arc(Mutex(T))`, a reference to a handle (two stars, the `Box(n)` pattern, `as_ref()`), a raw pointer; `w.clone()` is the handle's on a `Clone` payload, in and out of a generic body (d6's program, with a counter in the payload's `clone`).
2. Negative (`comptime_expect_error`, E0623 with the help text): field read, field write, method, callee index, function-typed field, nested, reference to a handle, owner (`Array` and a user owner), raw pointer field; E0606 and E0901 with the new help.
3. `tests/deref-owner.test.yo`: `b.is_empty()` flips to E0623 and `b.*.is_empty()` stays; `b.len()` is the owner's with no shadowing row needed.
4. A cli-case `fix-inserts-a-deref` (one-, two- and reference-to-handle chains; second run is a no-op) replaces `fix-spells-a-wrapper-member-clash`; `explain-list` and `tests/internal/diagnostics-registry.test.yo`.
5. `derive(Clone)` and `derive(Hash)` over `Rc`, `Box` and `Arc` fields, with the payload's impl derived later (the three fixed S2 programs), unchanged and green.

## 9. To file and not verified

- **To file (S3, diagnostics):** `r(i)` on an `Rc(ArrayList(T))` is E0606 "not callable", and `for(&r, …)` is E0901 "use of moved value: cannot copy `r.*`"; neither names the handle or `.*` (d4, d4b). F2 fixes both.
- F1 and F2 are not written. That §4 is the whole deletion is my reading of the callers of `deref_target_type`; §4's line count is not measured.
- The census sees only what a host-target `check` evaluates: forwarding in other targets' `cond` arms, in the content-store dependencies and on paths no evaluation reaches is not counted, and `check ./tests` evaluates 956/1358 files fully (the rest are negative fixtures whose intended error stops the pass).
- The emit-diff gate assumes expression ids do not reach the C beyond temporary names. Not checked.
- How many of the census sites are references to a handle (two stars) is not measured: the hooks see the receiver after its reference is read.
