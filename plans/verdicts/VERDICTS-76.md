# VERDICTS-76 — binding a mut reference to a new local; destructuring an owned local (GLM-5.3 consultation, 2026-11-22)
Status: the verdict as delivered. Adoption is the coordinator's and the maintainer's.

Fact base: the two question docs (`Yo-wt/v0280-diag-codes/issues/questions/`), VERDICTS-75 §3 and §8, VALUES_BY_DEFAULT decisions 18/19/26/35/42/43, REFERENCES_AND_ORIGINS §5 (routes 3 and 6), both maintainer notes, tree facts re-verified on the read-only `Yo-wt/v0280-deref-base`. Every Rust claim compile-verified with `~/.cargo/bin/rustc` (edition 2021) in a fresh `/tmp` dir, deleted after.

## Q1 — `a := m` with `m : &mut T`: it is a MOVE (Option 1, Rust's rule). Confidence 0.85

**Rust (verified).** Bare `let a = m;` moves: a later use of `m` is E0382; the loan transfers (`x = 5` while `a` lives is E0506). An ANNOTATED `let a: &mut i32 = m;` is a coercion site, so rustc inserts an implicit reborrow of `*m` (`m` usable after `a`'s last use). Moving a `&mut` parameter into a local — even returning it — compiles; a struct holding `&mut` moves whole. The settled rule for the bare form: move, loan inherited.

**Yo today.** `a := m` is E0911: the binding registers a fresh `&mut` loan over `x` (ref-binding-passed-bare, `src/evaluator/exprs/initialization-assignment.yo:983-999`) and `_lb_raise_conflict` (`src/evaluator/utils.yo:7770`) finds `m` live at its own last-use statement (`utils.yo:7812`). The annotated `(a : &mut i32) = m` is E0901 from the `is_ref` arm (`utils.yo:1512`, "names storage the caller owns" — false for a local borrow). The capture-list check says the opposite (`src/evaluator/values/anonymous-function.yo:1254`, "moves at its last use, decision 35"), and a `&mut`-holding struct moves whole (`tests/origins/unsound/mut-field-holder-moved-whole-pos.yo`). Three rules, one operation; option 2 would keep the exception and reword its diagnostic.

**Verdict: Option 1.** For origins: a move carries identical origins (R&O §5 route 3); `a` is the same `&mut(T, p)` value and inherits `m`'s registered places until `a`'s last use — no new loan is minted, so the false E0911 vanishes and E0911 instead correctly reports an access to `x` while `a` lives. E0909 is untouched: a frame-local move is no escape; storage/return/spawn keep the existing E0909/E0912 rules, so the E0901 `is_ref` arm loses its local-borrow case (it said nothing true about one). The annotated form does NOT adopt Rust's implicit reborrow: the reborrow stays spelled `a := &mut m.*` (decision 43; VERDICTS-75 §8's uniform explicitness) — Yo stricter than Rust exactly where Rust is implicit. A `&mut` parameter moves the same way; only escapes differ, and E0909/E0912 already own those.

**Rule text.** *"A reference binding is a value. `a := m` with `m : &mut T` moves `m` into `a`: a later use of `m` is E0901, and `a` inherits `m`'s loan — the places it freezes are `m`'s, until `a`'s last use. The reborrow is spelled `a := &mut m.*`. `&T` copies (`&T` is `Copy`)."*

```yo ignore
mut(x) := i32(1);
m := &mut x;
a := m;        // before: E0911 (m "still live"); after: a moves and inherits the loan
a.* = i32(2);
```

```yo ignore
a := m;
m.* = i32(3);  // before: unreachable; after: E0901, use of moved `m`
```

```yo ignore
a := m;
x = i32(9);    // after: E0911 — x frozen until a's last use (before: the E0911 fired AT the binding)
```

**Follow-ups.** (1) Tests per the question doc: this program positive, the write-while-`a`-lives G-B negative, the use-of-`m` E0901. (2) The capture-list text (`anonymous-function.yo:1254`) becomes consistent, not an exception. (3) The generic-slot rule is unchanged (decision 43: moves at its last use).

## Q2 — `{ a, b } := x` on an owned `x`: it CONSUMES `x` (Option 1). Confidence 0.85

**Rust (verified).** `let Account { name, balance } = a;` moves the fields out of an owned local or by-value parameter (`a.name` after is E0382); the `..` rest drops at the move; destructuring `&Account` borrows (`name : &String`). Rust allows the partial move itself; decision 19 replaces that with whole-value consumption — and names this destructuring as the alternative.

**Yo today.** Every destructured name binds `is_owning_the_rc_value = false` at the two "(stub)" sites (`src/evaluator/exprs/destructuring-assignment.yo:424`, `:659`), and `_emit_destructurings` emits a bitwise `T name = x.f;` per field with no dup (`src/codegen/exprs/init-assignment.yo:153-216`): `x` keeps ownership, so the names are borrow-views whose types carry NO origin (a `String`-typed non-owning binding — invisible to the origins checker, an E0909-shaped hole), moving one out is E0901 ("it is borrowed", `utils.yo:1520`), and the guide's advice "move the whole value and destructure it" (`docs/en-US/OWNERSHIP_AND_BORROWING.md:149`) is false. Option 2 would keep the stub and correct the docs around it.

**Verdict: Option 1 — the destructuring consumes an owned source, as Rust's rule under decision 19's no-partial-moves.** This DELETES borrow-checker surface: the names become ordinary owning locals (no loan for E0911, no origin for E0909, no shadow kind between owner and borrow); `x` moves at the binding (a later use is E0901 — even of a `Copy` field: Yo has no partial moves, stricter than Rust); an unbound part (`b : _`, spread leftovers) drops at the binding, as a consuming `match` arm drops its hidden bindings (decision 26). A borrowed source (a `&T`/`&mut` parameter, a reference binding, a `match`/`for` binding) keeps the borrowing destructure. It is the exact design where option 2 is the patch; migration size never decides (`prefer-exact-design-over-patch`).

**Rule text.** *"`{ a, b } := x` follows `x`'s mode, as a `match` scrutinee does. An owned local, a by-value parameter or a temporary is consumed: each bound name owns its field and drops at its own scope end, a `_` or unbound field drops at the binding, and a later use of `x` is E0901. A reference binding or a `&`/`&mut` parameter lends: the names are borrows of `x`'s fields."*

```yo ignore
p := Account(String.from("ann"), i64(7));
{ name, balance } := p;   // before: borrows, p stays usable; after: p consumed
s := name;                // before: E0901 "it is borrowed"; after: an owned move
```

```yo ignore
{ name, balance } := p;
q := p.balance;           // after: E0901 — decision 19 has no partial moves (Rust would allow it)
```

```yo ignore
owner :: (fn(a : Account) -> String)({
  { name, balance : _ } := a;   // after: balance drops at the binding, as Rust's `..` does
  name                          // before: E0901; after: owned, returned
});
```

**Follow-ups.** (1) An evaluator + codegen change the size of decision 26's consuming arm, with a sweep: count the existing `{ … } := owned-source` sites used afterwards first (the `match`-style Generation A migration). (2) Give the borrowed-source names honest reference types (`&(T, x)`), closing the shadow-kind hole for that path too — its own change. (3) Say how `mut(name)` in a pattern interacts (decision 47): under consumption it marks the owning binding mutable. (4) Until it lands, the guide (en + zh-CN) shows the `match` form, which works under both options.

## Adoption (coordinator, 2026-11-22)

Both verdicts ADOPTED under the maintainer's standing delegation ("for design questions lets do what fable
recommends"; GLM-5.3 consults since Fable is unavailable). Told the user. Implementation is NOT part of the
diag-codes PR: verdict 1 (a `&mut` binding to a new local moves) is a small fix-PR — the tree today contradicts
itself (a false-E0911 path and an E0901 arm coexist); verdict 2 (an owned destructuring consumes its source) is a
decision-26-sized evaluator+codegen change with a site sweep, scheduled for v0.2.81; the ownership guide's
destructuring sentence is corrected to the current `match` behaviour in the diag-codes PR.

## Fable 5.2 review (2026-11-22) — ADOPTED by the coordinator

`fable/VERDICTS-76-fable-review.md`: Q1 AMEND (0.85) — the move rule stands, with a corrected fact base, an
amended rule (moves at every by-value position; declared `&mut U` parameter/ctor-field slots still lend; `s.r` out
of a holder is a partial move E0901), a 23-row edge-case table and must-nots; Q1 is BREAKING for `&mut` parameters
(today a silent reborrow) → sweep to `&mut m.*`. Q2 AMEND (0.8), direction confirmed, v0.2.81 slot stands. The
review is authoritative where it differs from the GLM text above.
