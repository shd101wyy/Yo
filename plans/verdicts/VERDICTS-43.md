# VERDICTS-43 — amendment to VERDICTS-40 (decision 49 S1d): fat `*Dyn`/`&mut Dyn` moves to S2's flip; in S1 a `dyn(&v)` reference is a temporary of its statement, and three escape paths plus one aliasing path the lane's head accepts must be closed before S1d merges

**Binding, 2026-11-10.** Amends VERDICTS-40 amendments 1 and 5, traps 3, 8 and 11, and §4/§5. Read against `origin/develop` `983a05e69`, the lane's head `origin/vbd/d49-s1-dyn` `725c06568` (stacked on `vbd/d49-s1-places` `f6dfb4d37`), `~/Workspace/Yo-wt/vbd-logs/d49s1d/STATE.md`, the lane's question doc `issues/retired/2026-11-10-fat-pointer-to-dyn-versus-the-sized-alias.md`, the revert `bd93cfa24`, `src/evaluator/builtins/ptr_fns.yo` (`_projection_root_error`, L231-305), `src/evaluator/utils.yo` (`projection_call_mode_of` L7893, `projection_call_root_args` L8020, R-TEMP: `ORIGIN_TEMPORARY_ROOT` L8679, `is_temporary_operand` L8688, `_reject_temporary_root` L8731, the return arm L10249), `src/expr.yo` (`rewrite_projection_tails`), `src/expr_info.yo` (`note_unsize_reference`).

Measured, not inferred: seven probes were checked and compiled with the lane's own binary (`d49s1d/yo-out/…/bin/yo`, built at `725c06568`, `--sanitize address --allocator system`). Results are in "Evidence" below. The lane's report understated the hole: it is not only "a `dyn(&mut v)` returned out of its frame would dangle" in principle — two such programs pass `yo check` today and ASan reports `stack-use-after-return` on both, and a fourth program shows `dyn(&mut v)` does not lend `v` exclusively.

---

## Verdict

1. **The deferral is accepted.** The lane is right and VERDICTS-40 was self-contradictory: amendment 5 ("a pointer to `Dyn` is the fat struct in every position") cannot hold while trap 3 keeps a `Type` binder legal at `Dyn`. There is no S1 way to have both: the alias makes "pointer to a legacy value `Dyn`" and "reference-kind `Dyn`" ONE type, so no lowering can tell them apart, and generic `*T`/`&mut T` at `Dyn` cannot be made E0619 while std and src still spell `Dyn` as a value. The fat `*Dyn`/`&mut Dyn` lowering, `&Dyn` fat in value structure, raw `dyn(p : *V)`, `drop_in_place` of a `Dyn` place through the vtable, and every test-local `?Sized` handle over `Dyn` move to **S2's flip PR**, where `type_is_sized(DynT)` turns `false` and `is_unsized_pointee` needs no `DynT` arm at all (it stays `!type_is_sized(pointee)`, as the lane left it). Confidence 0.95.

2. **In S1 a `dyn(&v)`/`dyn(&mut v)` value — and the result of `upcast(r, Dyn(…))` over a reference — is a TEMPORARY OF ITS STATEMENT (R-TEMP) for every escape rule, and a LEND OF `v` for every exclusivity rule.** It is accepted in one position: directly as a call argument (a `&Dyn`/`&mut Dyn` parameter, or the operand of `downcast`/`upcast`/`size_of_val`/`align_of_val`). Everything that would let the fat struct's frame storage outlive its statement is rejected with the diagnostics that already exist for a temporary: **E0912** on a return (direct tail, forwarded through a projection call, inside a result holder such as `Option(&Dyn)`), **E0911** on a bind or store past the statement (`_reject_temporary_root`), **E0910** on an overlapping argument. The named-local form `(d : &Dyn(T)) = dyn(&v)` is rejected in S1 (E0911, R-TEMP's bind rule) and its codegen (`__yo_dyn_ref_<name>` in `_generate_inout_local_binding`) is deleted. These are stated gaps in the amendment-3 sense — the programs are legal under the final design and S2 accepts them — and each message says so. S1d does not merge until the five "must reject" rows and the one "must conflict" row below are in `tests/dyn_pointer_kinds.test.yo`. Confidence 0.9.

3. **Status changes in VERDICTS-40 §4:** the whole "Owning kind through a test-local `?Sized` newtype" block (five rows) → S2; trap 11's "specialized C declares the fat struct" assertion → S2; `drop_in_place` of a `Dyn` pointee → S2; raw `*Dyn`/`?*Dyn` from `dyn(p)` → S2. The reference-kind rows stay final in S1 with every `dyn(&v)` written as a direct argument. New S1 rows: the six of §2 below. Detail in §3.

4. **S2's flip PR grows and gets an internal order;** S1e narrows one help text and scopes its E0619 rows; S1f gains one "do not rewrite" shape and confirms one rewrite; S1g's docs carry a third "until v0.2.78" sentence. Detail in §4.

---

## 1. Why deferral, and what stays final in S1

The conflict is structural. Under the alias `Box(Dyn(X))` ≡ `Dyn(X)` ≡ one `DynT`, so `*Dyn(X)` written today is, and in S1 remains, a thin pointer to a legacy fat VALUE (the final design's `*Box(Dyn(X))`). `ArrayList(Dyn)`, `Option(Dyn)`, `mem` replace/swap and `match` reference bindings all instantiate generic `*T`/`&mut T` code at that type and dereference `*p` as the struct. A fat lowering of the same type breaks all of it (the lane measured 56 rows of `tests/dyn.test.yo`); a second type would be option (b) by the back door.

What S1d still ships as final, unchanged from VERDICTS-40: the `Box(Dyn)` alias and printer; `dyn(Box.new(…))`, `dyn(Rc.new(…))`, `dyn(Arc.new(…))`; the named-handle rejection; the nine-slot vtable with the legacy functions written through `drop_in_place`/`clone_into`; the `_P` payload-convention instances; `dyn(&v)`/`dyn(&mut v)` as a direct argument; `&b.*`/`&mut b.*` on a legacy value; `downcast` and `upcast` through a reference; `size_of_val`/`align_of_val` of a `Dyn` through the vtable.

What is interim in lowering only (type and semantics final): a `&Dyn` slot is the fat struct by value; a `&mut Dyn` slot, a `&Dyn` in value structure, and a projection's `&Dyn`/`&mut Dyn` result are a thin pointer to a fat struct that lives in an owner's place or in a statement temporary.

Two readings that change meaning at the flip, to be kept out of the tree rather than diagnosed:

- **`*Dyn(X)` spelled in S1 is `*Box(Dyn(X))`.** Behind `unsized_legacy_spellings` it keeps today's meaning; S1f rewrites the spelling (§4). `drop_in_place(p : *Dyn)` is therefore the legacy value drop in S1 (the lane is right that routing it through the vtable slot would leak every `ArrayList(Dyn)` element's cell). VERDICTS-40 trap 8's sentence "`drop_in_place(p)` on a `*Dyn` drops the payload and frees nothing" describes S2, not S1.
- **`dyn(p)` with `p : *V`/`?*V` against an expected `*Dyn(…)`/`?*Dyn(…)`** is rejected in S1 with a plain evaluator error, no code, replacing today's misleading E0605 ("cannot infer the Dyn type"): "unsizing a raw pointer arrives with the `?Sized` prelude (v0.2.78); in this release `*Dyn(T)` is a pointer to an owned `Box(Dyn(T))`". Against an expected VALUE `Dyn` the legacy auto-box arm is unchanged (the pointer is the payload, when `*V` implements the trait).

## 2. The dangling-return hole: what S1d must enforce

### The cause

`_evaluate_dyn_over_lend` calls `note_unsize_reference`, which makes the `dyn(&v)` node a PROJECTION of `v`'s place: `projection_call_mode_of` answers `.Some`, `projection_call_root_args` answers `v`, `is_temporary_operand` answers `false`. That is exactly right for `unsize(&a)` (a slice's fat pointer travels by value) and exactly right for `Dyn` after the flip. Under the interim lowering it is wrong for one question: the pointer that escapes points at the frame's fat struct, not at `v`. So every escape rule concludes "rooted at a parameter, fine" about storage that ends with the statement.

### The rule

A `dyn(&v)`/`dyn(&mut v)` node, and an `upcast(r, Dyn(…))` node over a reference (it builds a new fat struct with another vtable), carry TWO facts in S1, kept apart:

- **Escape root = R-TEMP.** `is_temporary_operand` is `true` for the node; `projection_call_mode_of` is `.None` for it; origin computation yields `origin_temporary_entry`. Use a side table of its own (not `g_unsize_reference_modes`, which `unsize` on slices keeps with its current meaning) or a flag on the entry — the lane's choice; the rows are the contract.
- **Lend = the lent place, live until the enclosing statement ends.** The exclusivity rules see `&v`/`&mut v` exactly as if the argument were written without `dyn`, and for as long as a projection argument's lend lasts.

With the first fact, the existing machinery rejects without new rules:

| Shape | Diagnostic | Site that raises it |
| --- | --- | --- |
| A projection's result is the node: `-> &mut Dyn(B)` with body `dyn(&mut z.c)` | **E0912** | A new arm ahead of the body-type mismatch in the projection body check (`projection_body_mismatch_message`'s caller): today this is rejected by accident with a wrong hint ("write `&mut dyn((z.c))`"). |
| Forwarded: `&mut _pass(dyn(&mut z.c))`, `&_pass2(dyn(&z.c))` | **E0912** | `_projection_call_root_error` → `_projection_root_error`'s last arm (`ptr_fns.yo:303`, "this is a temporary: its storage ends with the call"), reached once the node stops being a projection call. |
| In a result holder: `Option(&Dyn(S)).Some(dyn(&z.c))` returned | **E0912** | The R-TEMP return arm, `utils.yo` L10249 ("Cannot return a value holding a reference into … a temporary of this statement"). |
| Bound or stored past the statement: `(d : &Dyn(S)) = dyn(&c)`, `o := Option(&Dyn(S)).Some(dyn(&c))`, `View(d : dyn(&c))` bound to a local, `h.r = dyn(&c)` | **E0911** | `_reject_temporary_root` (L8731; the holder path at L9936). The reference-typed local needs the same check at its binding, since it is not a "holder" today. |
| Overlap: `f(dyn(&mut c), &c)`, `f(dyn(&mut c), dyn(&c))` | **E0910** | The call's value-root rule, exactly as `f(&mut c, &c)`. |

Each E0912/E0911 raised for one of these nodes appends one help line, the same text everywhere: "until v0.2.78 a `dyn(&v)` reference lives for its statement only: pass it directly as an argument, or own the object with `dyn(Box.new(v))`". No new code, no new `yo explain` entry; E0912's and E0911's entries are not edited (the line is S3-deleted with the special case).

`downcast(dyn(&v), V)`'s `Option(&V)` may be rooted at its operand (so R-TEMP: usable in the statement, e.g. as a `match` scrutinee) — an over-rejection, since the `&V` is the payload's address and not the temp's. Rooting it at `v` instead is permitted if the lane finds it free; it is not required.

What needs no rule: a `&Dyn`/`&mut Dyn` PARAMETER forwarded or returned by a projection (`&d.*`) points into the caller's storage and is governed by the caller's rows above; `&b.*`/`&mut b.*` on an owner is rooted at the owner; a `&Dyn` parameter stored into a returned `Option(&Dyn)` is develop's existing reference-payload path (probe k2: ASan clean).

### Rows S1d must add (all in `tests/dyn_pointer_kinds.test.yo`; the first six are the merge condition)

1. `comptime_expect_error` E0912: `(fn(z : &mut Zoo) -> &mut Dyn(Bump))(dyn(&mut z.c))`.
2. E0912: `(fn(z : &mut Zoo) -> &mut Dyn(Bump))(&mut _pass(dyn(&mut z.c)))` and the `&` twin.
3. E0912: `(fn(z : &Zoo) -> Option(&Dyn(Speak)))(Option(&Dyn(Speak)).Some(dyn(&z.c)))`.
4. E0911: `(d : &Dyn(Speak)) = dyn(&c);` and `(d : &mut Dyn(Bump)) = dyn(&mut c);`.
5. E0911: `o := Option(&Dyn(Speak)).Some(dyn(&c));` (a holder outliving the statement).
6. E0910: `_two(dyn(&mut c), &c)` — today ACCEPTED, while `_two2(&mut c, &c)` is E0910.
7. Positive, ASan: `match(_get(dyn(&c)), .Some(d) => …)` with `_get : (&Dyn(S)) -> Option(&Dyn(S))` — the holder is consumed inside the statement; `_speak_via(&_fwd(dyn(&c)))` likewise; `_speak_via(upcast(dyn(&c), Dyn(Speak)))`.
8. Async: a `dyn(&v)` argument in a statement of an `io.async` body, with an await before and after the statement, runs ASan-clean; a statement that contains BOTH the node and an await is either rejected or ASan-clean, and the lane records which in the PR body. If it is neither, that is a blocker of the same rank as rows 1–6.
9. E0619 for `x := upcast(dyn(&c), Dyn(Speak))`-style by-value binds is not asked for: R-TEMP's E0911 covers it.

The lane's open issue `issues/2026-11-10-a-method-call-on-a-typed-ref-dyn-local-finds-no-method.md` describes a form S1 now rejects: retitle its status line to "deferred to S2 (the form is rejected in S1, VERDICTS-43)", keep it open, and S2's flip PR owns its fix and its test.

## 3. VERDICTS-40 §4, row by row

**Stay final in S1d (unchanged):** `dyn(&v)`/`dyn(&mut v)` as arguments, 0 allocations, `v` usable after; `&b.*`/`&mut b.*` incl. the `FnMut` row; `size_of_val`/`align_of_val`; `downcast` through `&`/`&mut` and through `&b.*` (`payload_of`); `upcast` through a reference as an argument; E0618's slot predicate; the `Sync` reference rows; every "Prelude owning kinds" row; the printer row; `size_of(Box(Dyn(X))) == 2 * pointer`.

**Stay in S1d, amended:**

- "`dyn(&mut v)` … exclusivity: a second borrow during the live range is E0911" → the row is §2 row 6 (E0910, same call); the E0911 "live range of a named borrow" half is S2's, since the named form does not exist in S1.
- The `?Sized` `show` row: called at `&p`, `dyn(&p)`, `&b.*`, `&h.*`, `&xs(..)` — functional assertions stay; "the `&Dyn` instantiation's C declares the fat struct (trap 11)" → S2.
- "Places and errors": the E0619 rows hold where the place is written against a CONCRETE `Dyn` pointee (`b : Box(Dyn(X))`, `r : &Dyn(X)`, `h : Rc(Dyn(X))`). Inside a generic body whose pointee is a `Type` binder instantiated at `DynT`, trap 3 governs and the use stays legal until the flip (`dest.* = src` in `mem`, `match(self.*, …)` in `Option`). If the lane cannot separate the two at the use, it says so and the `r.*`/`h.*` rows move to S3; over-acceptance there is sound (a by-value read of a legacy `Dyn` is E0901 or an explicit clone), so this is not a merge condition.

**Move to S2 (first rows of the flip PR, see §4):** all five test-local handle rows (`MyBox` build/drop, `downcast(mb, Cat) -> Result(MyBox(Cat), MyBox(Dyn))`, `upcast(mb, …)`, the `MyCell`/`MyRc` tail incl. the over-aligned payload, the captureless-closure `size_of_val == 0`); raw `dyn(p : *V) : *Dyn`; `drop_in_place` of a `Dyn` pointee through the vtable slot (the slot's BODY is still exercised in S1 through the legacy dispose, amendment 4); the fat-struct C declaration; the ACCEPTANCE twins of §2 rows 1–5 (the same programs, run under ASan); the named-borrow E0911 row; the method call on a named `&Dyn` local.

**New "not tested in S1" entries:** `&mut Dyn` returned by a projection over a lend; `Option(&Dyn)` built over a lend and returned; a named `&Dyn` local over a lend — owner S2.

Tier 1 for S1d is otherwise as VERDICTS-40 states (the three dyn files plain and under ASan; cli-diff for the printer; ≤8 `tests/internal` files).

## 4. What S1e, S1f, S1g and S2 do differently

**S1e**

- E0618's help for a reference slot names `dyn(&f)` only when the slot is a call's parameter; for any other `&Dyn(Fn…)` slot (a local, a field, a payload) it names `dyn(Box.new(f))` and lending `&b.*`, because `dyn(&f)` there is §2's stated gap.
- The E0619 whole-value rows follow §3's scoping (concrete pointee only). The rule "no S1e rule reads `Dyn` is unsized from `type_is_sized`" stands.
- Nothing else changes; E0620 stays dormant.

**S1f**

- `*Dyn(…)`/`?*Dyn(…)` bare in source IS rewritten to `*Box(Dyn(…))`/`?*Box(Dyn(…))` (VERDICTS-40's exclusion list — `Box`/`Rc`/`Arc`/`Weak`/`ArcWeak`/`&`/`&mut` — deliberately does not contain `*`; this verdict makes it explicit, 2 sites on develop). After S1g no `*Dyn(` remains in the tree, so the spelling is free for its final meaning at the flip.
- `dyn(p)` with `p` a raw pointer is never rewritten to `dyn(Box.new(p))` silently: it is LISTED ("boxes the pointer today; after v0.2.78 `dyn(p)` unsizes it — choose"), whatever the expected type.
- The fixture `fix-migrate-unsized` gains one of each.

**S1g**

- The tests sweep writes `dyn(&v)` only as a direct argument. `DYN_DESIGN.md` (both languages) describes the final model and marks THREE sentences "until v0.2.78": `Rc(Dyn)` is two allocations; the owning-kind `downcast` is on `&d.*` only; a `dyn(&v)` reference is usable as a call argument only and cannot be named, stored or returned.

**S2** (order inside v0.2.78: sweep → flip → S3 deletions, as VERDICTS-40 §2; the flip PR now carries more and is built in this order, as one stack with one battery if the lane prefers):

1. Flip `type_is_sized(DynT)`, delete the alias. `is_unsized_pointee` is untouched and turns the fat lowering on for `*Dyn`, `&mut Dyn`, `&Dyn` in value structure and projection results; a `Type` binder at `Dyn` becomes E0619.
2. Before any prelude handle is made `?Sized`: land the five test-local handle rows, raw `dyn(p : *V)`, and `drop_in_place` of a `Dyn` place through the vtable. They are the gate for the lowering; the prelude's `Box`/`Rc`/`Arc`/`Weak` are then instances of a rule that already has rows. (VERDICTS-40 wanted this proven a release earlier; this is the price of the deferral, and why the order inside the PR is binding.)
3. Delete §2's special case: the `dyn(&v)` and reference-`upcast` nodes go back to being projections of the lent place (the lane's original `note_unsize_reference` shape), the help line and its side table go, the named local `(d : &Dyn(T)) = dyn(&v)` and `d := dyn(&v)` against an expected type are accepted, method dispatch on a `Reference(DynT)` receiver is fixed (the open issue).
4. §2's rows 1–5 flip from `comptime_expect_error` to run-and-assert under ASan in the same PR — a row that still errors after the flip, or passes without ASan, fails the PR. Row 6 stays E0910 forever.
5. `*Box(Dyn(X))` sites produced by S1f are reviewed by hand in the std/src sweep: each is either really a pointer to an owner (keep) or wants the new fat `*Dyn(X)` (respell after the flip).

S3's deletion list (VERDICTS-40 §2) gains: the R-TEMP special case for `dyn(&v)`/reference `upcast` and its help line (if S2 left any of it), and the raw-pointer rejection message of §1.

---

## Evidence (lane binary at `725c06568`; `Speak`/`Bump`/`Cat` as in `tests/dyn_pointer_kinds.test.yo`, `Zoo :: struct(c : Cat)`)

```yo ignore
// h — `yo check` OK; ASan: stack-use-after-return
_pass :: (fn(d : &mut Dyn(Bump)) -> &mut Dyn(Bump))(&mut d.*);
_esc :: (fn(z : &mut Zoo) -> &mut Dyn(Bump))(&mut _pass(dyn(&mut z.c)));
// c — `yo check` OK; ASan: stack-use-after-return
_get :: (fn(z : &Zoo) -> Option(&Dyn(Speak)))(Option(&Dyn(Speak)).Some(dyn(&z.c)));
// d — `yo check` OK; C rejected only by a const-qualifier error, i.e. by luck
_get3 :: (fn(z : &Zoo) -> &Dyn(Speak))({
  (d : &Dyn(Speak)) = dyn(&z.c);
  &d.*
});
// m — `yo check` OK; `_two2(&mut c, &c)` on plain `Cat` is E0910
_two :: (fn(a : &mut Dyn(Bump), b : &Cat) -> i32)((a.bump() + b.n));
// … _two(dyn(&mut c), &c)
// a/b — rejected, by an unrelated rule with a wrong hint ("write `&mut dyn((z.c))`")
_a :: (fn(z : &mut Zoo) -> &mut Dyn(Bump))(dyn(&mut z.c));
// k2 — sound today, ASan clean: a `&Dyn` PARAMETER into a returned Option(&Dyn),
// a forwarded `&d.*`, and `match(_get(dyn(&c)), …)` inside one statement
// g — `(q : *Dyn(Speak)) = dyn(p)` with p : *Cat: E0605 "cannot infer the Dyn type"
```

Not probed (the form does not type-check on the lane today, so no claim is made): a `dyn(&v)` reference live across an `await`. Row 8 settles it.

## Summary of positions

1. Deferral accepted: fat `*Dyn`/`&mut Dyn`, raw `dyn(p : *V)`, vtable `drop_in_place` of a `Dyn` place and all test-local `?Sized` handles over `Dyn` land in S2's flip PR. `is_unsized_pointee` keeps no `DynT` arm.
2. S1 rule: a `dyn(&v)`/`dyn(&mut v)`/reference-`upcast` node is R-TEMP for escape and a lend of `v` for exclusivity; legal as a direct call argument only. E0912 on any return path, E0911 on any bind/store past the statement (the named `&Dyn` local included), E0910 on overlap. Six rows are the merge condition; three of the programs they reject are accepted and dangle on the lane's head today.
3. §4: handle block, fat-C assertion, raw `*Dyn`, vtable `drop_in_place` → S2; E0619 place rows scoped to a concrete pointee; six new S1 rows; their acceptance twins are S2's.
4. S2's flip PR: flip → test-local handles and raw/vtable rows → prelude handles → delete the R-TEMP special case and turn rows 1–5 into ASan run rows. S1e narrows E0618's `dyn(&f)` help to call arguments; S1f rewrites `*Dyn(` to `*Box(Dyn(` and lists `dyn(p)` over a raw pointer; S1g's docs carry a third "until v0.2.78" sentence.
