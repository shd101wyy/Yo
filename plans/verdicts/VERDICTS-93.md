# VERDICTS-93 — the callback slot of the `Option`/`Result` combinators in S-1, and by-value closures (Fable 5.2, 2026-11-27)

Status: the verdict as delivered. Adoption is the coordinator's and the maintainer's.
Fact base: `plans/backlog/STD_RUST_ALIGNMENT.md`, `plans/VALUES_BY_DEFAULT.md` (decisions 37, 38), `plans/backlog/REFERENCES_AND_ORIGINS.md` (O4, O10), `plans/backlog/BORROW_CHECKER_COMPLETENESS.md` (§3, §7 P4) and `plans/backlog/POST_VBD_PLAN.md` on develop `c1f2221be`; VERDICTS-28 Q1 and VERDICTS-82's probe `a2`; the S-1 lane's branch `origin/wip/v0281-s1` at two commits, `9161871a7` (option A as built) and `e7e976d62` (option B as built, the tip); 56 probe programs, 72 runs, on the installed v0.2.80 (`v93-probes/`; `results.tsv` lists every run, `run.sh` reproduces one); a census of the tree (`census_yo.py`) and of 992 Rust crates in the local cargo cache (`census_rust.py`). No compiler was built, nothing in the repository was edited or filed, no network request was made. *Judgment* marks an assessment.

**Verdict: S-1 ships option B, which is what the lane's tip already is. Option C is not a new language item: it is the by-value clause of P4 (first-class closures), already designed and scheduled after VBD. Option A follows P4 as a std-only PR, named here P-5.**

| Claim | Confidence |
| --- | --- |
| S-1 in v0.2.81 keeps `f : &mut Impl(FnMut(...))` (B) | 85% |
| A must not ship on the v0.2.80 seed | 90% |
| C as "a non-escaping by-value parameter" (a mode with an escape proof) should not be planned; P4's by-value clause is the sound form | 85% |
| After P4, the slots switch to by-value `Impl(FnOnce(...))` (A), as a planned PR and no longer "optional" | 75% |

## 1. The lane's facts, checked

A is the lane's std at `9161871a7` (`sink(f) : Impl(FnOnce(...))`), B its std at `e7e976d62`, both extracted into `v93-probes/tree-*/std` and checked with the installed v0.2.80 through `--std-path`.

| Lane's claim | Probe | Result |
| --- | --- | --- |
| a `{ &mut seen }` closure at a by-value `Impl(FnOnce)` slot is E0909 | `a1` (plain), `a2` (`sink`), `a4` (a `&` capture) | **true**, all three |
| the same for a generic `F` by value | `a3` | **true** |
| under A, `opt.inspect({ &mut seen }(v) => …)` stops compiling | `s1` A / B | **true**: A is E0909, B prints `1 1 1 true` |
| under A, `opt.map({ self }(x) => self.f(x))` stops compiling | `s2` A, `h1` A | **false on v0.2.80**: both compile and run. See §2.3: this is an enforcement gap, not a rule |
| under A, "any closure reading a borrowed parameter" stops compiling | `s3`, `s6`, `h6a`–`h6d`, `h7` | **partly**: with no capture list it is E0901 under A and B alike (the closure tries to move the referent, and the help says to write `{ cfg }`); with `{ cfg }` it is E0909 at `and_then`, `map_or`, `is_some_and`, `unwrap_or_else`, and accepted at `map`, `map_err`, `ok_or_else` |
| today's slot accepts them | `b1`, `s1` B, `s2` B, `s6` B, `h1` B | **true** |
| B cannot move a capture out, A can | `s4` | **true**: B is E0913, A runs |
| `Iterator.map` stores `F` by value and already has A's restriction | `m1`, `m2` | **true**: E0909 for `{ &mut count }` and `{ &k }` on the installed std |
| the iterator consumers keep `f : &mut F` and accept a borrowing closure | `m3` | **true**: prints `6` |

Two more facts the question needs:

- **The tree hardly uses these combinators.** Outside comments, `src/` and `std/` have no call site of an `Option`/`Result` combinator that takes a closure. `tests/` has 38 sites of the `Option`/`Result`-only names: 32 without a capture list, 3 with a `&mut` capture, 1 named closure, 2 multi-line (`census_yo.out`). The plan's "`.map(` 7/8/41" counted doc comments. So the choice costs the tree nothing either way. It decides what a model writing Yo is taught.
- **VERDICTS-82 §3.1 was wrong on this point, and I retract it.** Its probe `a2` passed two closures that capture nothing to a by-value `Impl(FnOnce)` and concluded that the slot "type-checks on today's binary". It never tried a capture. It also contradicted decision 37 as VERDICTS-28 Q1 rewrote it ("non-escaping callback parameters take `f : &mut Impl(FnMut(...))`, call-once included … second-class closures cannot be passed by value, E0909") without citing it.

## 2. A against B

### 2.1 What each rejects on v0.2.80

| Closure at a combinator | Rust | A | B |
| --- | --- | --- | --- |
| captures nothing, or a `Copy` local with no list (`x => (x + k)`) | ok | ok | ok |
| writes a local: `{ &mut seen }(v) => …` | ok | **E0909** (`s1`, `g5`) | ok |
| reads a local it must not consume: `{ &name }(x) => …` | ok | **E0909** (`a4`, `m2`) | ok |
| reads a `&T` parameter or `self`: `{ cfg }(x) => …` | ok | **E0909 at 4 of the 7 combinators probed**, accepted at 3 through a gap (§2.3) | ok (`h1`, `s2`, `s6`) |
| moves an owned capture out: `{ name }(x) => name` | ok | ok (`s4`) | **E0913** |
| `opt.as_ref().filter(p)` or `.inspect(f)`, result bound to a name | ok | ok (`p1`, `p1b`) | **E0911** (`p1`, `p1b`, `p1c`); see §2.4 |
| a named closure | `opt.map(g)` | `opt.map(g)` | `mut(g)`, `opt.map(&mut g)` (`s7`) |

### 2.2 How often each shape occurs

The lane's reason was "real Rust combinator closures borrow far more often than they move a capture out". Measured over 14,912 closures passed to `map_err`, `unwrap_or_else`, `ok_or_else`, `and_then`, `or_else`, `map_or_else`, `is_some_and`, `is_ok_and`, `is_none_or` and `inspect_err` in 992 crates (`census_rust.out`; text only, no types):

| Class | Count | Share |
| --- | --- | --- |
| captures nothing | 9,238 | 62.0% |
| mentions `self` (a reference capture in a `&self` method) | 1,279 | 8.6% |
| captures a local or parameter, every use borrow-shaped (`&x`, `x.m()`, `x[i]`, a macro argument) | 1,925 | 12.9% |
| captures a local or parameter, some bare use (`Error::new(e, path)`, `x + n`) | 1,431 | 9.6% |
| the body is one captured name (`\|\| default`) | 13 | 0.1% |
| spelled `move` | 69 | 0.5% |
| body too complex for the scan (`let`, `match`, a nested closure) | 1,259 | 8.4% |

- A bare use is a move only when the name is an owned, non-`Copy` value. In a random sample of 40 of the 1,431 (`census_rust_lbare_sample.txt`), I read 1 as moving an owned capture out, 2 as unclear and 37 as passing a `Copy` value or a reference on. *Judgment*, from names without types.
- So **the rule A relies on (a closure that holds a reference fills no by-value slot) rejects at least 8.6% of what Rust code writes at these slots, and plausibly about 20%**: the closures that name `self`, plus the local-capturing ones whose capture is a reference or must survive the call. **B rejects about 1%**, the closures that move an owned capture out. The 8.6% is measured; the other two figures are *Judgment*.
- On the v0.2.80 binary A would reject fewer than its rule says, because of the gap in §2.3. That is an accident of the seed and a defect to file, so I do not count it in A's favour.
- Each B rejection has a spelling without a closure: `unwrap_or(default)`, `ok_or(err)`, a `.clone()` in the body, or a `match`. An A rejection has only the `match`, or a clone of the borrowed place, which for a `&mut` capture changes the program's meaning.

### 2.3 A's accepted set on v0.2.80 is not a rule

A `{ cfg }` capture that copies a `&T` parameter in is E0909 at a non-generic by-value slot (`h4`, `h2`, `h5`) and accepted at a slot whose result type is a generic the closure decides (`g1` prints `8`). Under A that makes `map`, `map_err` and `ok_or_else` accept `{ self }` while `and_then`, `map_or`, `is_some_and` and `unwrap_or_else` reject it. A `{ &x }` or `{ &mut x }` capture is rejected at all of them (`g2`, `g5`).

- I tried five ways out of such a callee: returning the closure (`e1`), a generic `F` field (`e2`), a thread (`e4`), wrapping it in a returned closure (`e5`) and boxing it as a `Dyn` (`e6`). Each is rejected when the callee is instantiated. A callee that only calls it is accepted and correct (`e3`). So I found no unsoundness. This is five probes and not an audit.
- *Judgment:* the gap is the per-instantiation model of §4 already working in one corner, while the call-site wall is applied unevenly. It should be filed (§6). It also means A on this seed would ship an accepted set no sentence in the docs could describe.

### 2.4 B's costs

1. **No move-out** (E0913). About 1% of Rust's closures at these slots, each with a non-closure spelling.
2. **A combinator on an `Option(&T)` whose result is bound roots the lent callback.** `r := opt.as_ref().filter(s => …);` is E0911 (R-TEMP: "its value holds a reference into `s => …`, a temporary"). The same chain consumed in one statement works (`p5`), and so does a named predicate (`p6`). A free function and a user method that return `Option(&T)` followed by the same `filter` both bind (`r1`, `r2`), so this is a narrow checker defect and not the rule: `BORROW_CHECKER_COMPLETENESS.md` §11 records the same defect fixed for `find` on 2026-11-09 ("a generic call's by-value result is rooted by its SPECIALIZED type"). A has no lend, so A cannot hit it. It predates S-1 (today's `filter` has B's slot); S-1 makes it reachable by adding `as_ref`.
3. **A named closure is `mut(g)` and `&mut g`**, where Rust passes `g`.

### 2.5 A after P4 widens B; it breaks nothing

Every inline closure B accepts is an `FnMut`, and `FnMut` implies `FnOnce` (decision 37). Once a by-value slot admits an origin-carrying closure, each of those call sites compiles unchanged under A, and the E0913 and R-TEMP sites start compiling. The only source change is at a named closure (`&mut g` becomes `g`; E0914 already says "pass `g`", `s7` A). The tree has one such site. So shipping B now costs no second sweep later.

## 3. Recommendation for S-1 (v0.2.81)

**Ship B: the item by value, consuming receivers, `filter`/`inspect`/`inspect_err` over `&T`, `as_ref`/`as_mut`, and every callback `f : &mut Impl(FnMut(...))`.** This is the lane's tip `e7e976d62`. Nothing in its std needs to change for this verdict.

- B is the rule decision 37 already states. §3.1's slot sentence was the deviation.
- A cannot be made right inside v0.2.81. The by-value slot needs a compiler change (P4), and std is checked by the seed, so the std switch needs a seed that carries it. The earliest A is the release after the one that carries P4's by-value clause.
- The Rust-facing gain of S-1 is the item mode (`x => (x * i32(2))`, no `x.*`), and B delivers all of it. A model does not see the slot's type at an inline call site.

Riders, in the lane's hands:

1. Pin both walls in `tests/option-result-combinators.test.yo` with `comptime_expect_error`, so P-5 flips them on purpose: the E0913 of `s4`, and the E0911 of `p1` beside its two working spellings (`p5`, `p6`).
2. File the R-TEMP defect of §2.4 item 2 (S3; reproducer `p1` against the branch's std, controls `r1`, `r2`). If its fix is as local as the `find` one, take it in S-1; otherwise the doc comment of `as_ref` shows the one-statement form.
3. Optional, with S-0's follow-ups: at an inline closure lent to a `&mut Impl(FnMut(...))` parameter, E0913's help says "type the closure `FnOnce(...)`", which a caller of a std combinator cannot do. It should say to clone the capture in the body or to take the value out with a `match`.

## 4. Option C

### 4.1 It is already designed, and it is not a parameter mode

- A "non-escaping by-value parameter" is a fourth parameter mode with an escape proof attached to the slot. Decision 37 rejected it and VERDICTS-28 Q1 confirmed that ("a *non-escaping consuming* fourth parameter mode beside `&`, `&mut` and by-value remains rejected"). **Do not plan it.**
- What the lane wants is `BORROW_CHECKER_COMPLETENESS.md` §7 **P4**: "Decision 38 A's second-class caste is deleted: a closure is an origin-carrying value … passed BY VALUE to `Impl(FnOnce(...))`/`Impl(Fn(...))` slots (the by-value `FnOnce` slot VERDICTS-28 deferred … becomes ordinary: the slot takes an origin-carrying value like any `v : T`)". Decision 38 A's own text in `VALUES_BY_DEFAULT.md` records the supersession. So C reopens nothing.
- P4 has not started. `g_capture_freezes` and the closure half of the capture tables are still in `src/evaluator/utils.yo` on develop, and P4-0 has not landed. `POST_VBD_PLAN.md` places it in lane A after VBD closes (v0.2.82).

### 4.2 Why it is sound without a "does not escape" proof

The property the checker enforces is "no value outlives a place its origins name" (O1–O4). It is checked where the value goes, not at the slot that receives it.

1. A closure's type carries the origins of its capture record (R-CLOSURE-LIT).
2. At the call, the argument's value is a loan the call holds (R-CALL, decision 38 B), and the result carries whatever origins its type can name.
3. The callee is checked per type instantiation with the closure's concrete type. A return is the return rule. A cell, a thread and a module-level binding are the no-origin positions, which carry O10's `Escapable` bound. A struct field makes the struct origin-carrying, and the same rules then apply to the struct.

O10 chose the positive bound: the slots that keep a value say so (`Rc`, `io.spawn`, a `Send` bound), and an unmarked slot admits a borrowing value. That is Rust's `F: FnOnce()` against `F: FnOnce() + 'static`, and it is why no "non-escaping" annotation is needed.

All of this runs today for a hand-written closure, a struct that holds `&mut i32` and has a consuming `call` method:

| Probe | Shape | v0.2.80 |
| --- | --- | --- |
| `c1` | the holder passed by value to `f : F`, consumed, the root read afterwards | accepted, prints `7` |
| `c2` | the callee stores it in an `Rc` | E0909, "the bound `where(V <: Escapable)`", at the instantiation |
| `c3` | the callee returns it and the caller writes the root while the result lives | E0911 |
| `c4` | it is returned over a local of an inner block | E0911 at the block end |
| `c5` | the holder and `&mut` of its root in one call | E0910 |
| `c6`, `c7` | a generic adapter stores it (`IterMap`'s shape); the root written while the adapter lives | accepted, prints `4 2 2`; E0911 |
| `c8` | a thread captures it | E0909 |

`e1`–`e6` (§2.3) show the same checks firing for a real closure wherever the call-site wall lets one through. So the only thing between today and C is the wall itself (`reject_second_class_escape` in `consume_argument_for_parameter`) and the side tables that stand in for the closure's origins.

### 4.3 What it takes, and where it lives

- **Plan:** `BORROW_CHECKER_COMPLETENESS.md` §7 P4. Split out its by-value clause as **P4-1**, right after P4-0. It needs neither N2d nor N2e (those are cells and `Dyn(Fn, p)`), and nothing from `sink`: a plain by-value `Impl(FnOnce)` parameter already consumes (`a1`).
- **Work:**
  - P4-0 (captures become ordinary loans; already specified, about a day);
  - the by-value argument check stops rejecting a closure;
  - a non-generic function with an `Impl(...)` parameter is checked with the closure's concrete type, as a `generic` callee is today, or keeps E0909;
  - E0909 at the call fires only for a slot that carries `Escapable` or `Send`, and names the bound.
- **Rows** (the plan's `closure-fnonce-by-value`, plus a closure twin of each probe above): by-value and consumed (pos); the root usable after the call when the result carries no origin (pos); returned then root written (E0911); returned over a local (E0912); stored in an `Rc` (E0909); spawned (E0909); wrapped in a returned closure (E0912); `&mut` of the root in the same call (E0910); stored in a generic adapter then root written (E0911). `a1`–`a4` and `m1`, `m2` flip to accepted, and the gap of §2.3 closes by becoming the rule.
- **Size:** *Judgment*, not measured: two to three days of compiler work with its rows, inside the four the plan gives P4.
- **Release:** Generation A in the first post-VBD release (v0.2.83 on today's map). Do not pull it into v0.2.81 or v0.2.82: those delete implicit dup and drop, and VERDICTS-58 decision 9 holds new accepted surface back until the audit clusters close.

### 4.4 A follows C

Yes. The P4 row calls the std switch "optional, not a campaign item". Make it a planned PR, **P-5** of `STD_RUST_ALIGNMENT.md`:

- the 22 `Option`/`Result` callback slots become `f : Impl(FnOnce(...))` by value, spelled without `sink`;
- `Iterator.map`, `filter` and `filter_map` need no change: they store `F` already and start accepting borrowing closures with P4-1 (`c6` is their shape);
- the tests pinned in §3 rider 1 flip;
- one decision is left for that PR: whether the iterator consumers (`for_each`, `fold`, `any`, `all`, `position`, `find`) also take `F` by value as Rust's do. That needs `&mut F` to implement `FnMut`, so a named closure can still be used twice.

Reasons: it is Rust's signature and the exact one for a callback that runs at most once; it admits the move-out; it removes the lend that §2.4 item 2 trips on; and it widens without breaking (§2.5).

## 5. Plan edits

### `plans/backlog/STD_RUST_ALIGNMENT.md` §3.1

In the code block, replace the first five lines:

````text
// Option(T). Result(T, E) the same way: map, map_err, and_then, or_else, unwrap_or_else, map_or, map_or_else.
map : (fn(generic(B : Type), self : Self, f : &mut Impl(FnMut(a : T) -> B)) -> Option(B))
and_then : (fn(generic(B : Type), self : Self, f : &mut Impl(FnMut(a : T) -> Option(B))) -> Option(B))
is_some_and : (fn(self : Self, f : &mut Impl(FnMut(a : T) -> bool)) -> bool)
filter : (fn(self : Self, predicate : &mut Impl(FnMut(a : &T) -> bool)) -> Option(T)) // &T, as Rust
````

Replace the first bullet under the block ("Receivers consume … so it may move its captures.") with:

````text
- Receivers consume (`unwrap` already does); `opt.as_ref().map(…)` is the borrowed form, as in Rust.
- **The callback stays lent: `f : &mut Impl(FnMut(...))`** (decision 37 as VERDICTS-28 Q1 wrote it; VERDICTS-93). A closure that holds a reference cannot be moved into a by-value slot (E0909), so a by-value `Impl(FnOnce(...))` would reject `opt.inspect({ &mut seen }(v) => …)` and a closure that reads a `&T` parameter. Over 14,912 closures at these combinators in 992 Rust crates, at least 8.6% capture a reference (they name `self`) and about 1% move a capture out (VERDICTS-93 §2.2). VERDICTS-82's by-value slot here was probed with capture-free closures only and is retracted. What the lent slot cannot do: a closure cannot move a capture out (E0913), and a named closure is passed `&mut g`. The by-value `FnOnce` slot is PR P-5, after first-class closures (`BORROW_CHECKER_COMPLETENESS.md` §7 P4).
````

### §4, class D: add one row (temporary; P-5 deletes it)

````text
| `f : &mut Impl(FnMut(...))` on the `Option`/`Result` combinators and the iterator consumers; a named closure is passed `&mut g`; the closure cannot move a capture out | `F: FnOnce` by value | A closure that holds a reference cannot be moved into a by-value slot (E0909) until closures are first-class (P4). Inline call sites read as Rust's. Temporary: PR P-5 |
````

### §5: the S-1 row's Content cell

````text
§3.1 (item modes, consuming receivers, `as_ref`/`as_mut`; the callback slot stays `&mut Impl(FnMut(...))`, VERDICTS-93); row 12 (`From`/`Into`/`TryFrom`/`TryInto`, `from_iter_add` by value); `IterPair` → `Tuple` (row 10, first half)
````

Add to the same row's Extra gates: `` `comptime_expect_error` pins for the E0913 move-out and for `r := opt.as_ref().filter(…)` (E0911), which P-5 flips ``.

### §5: a new row after P-4

````text
| P-5 | the release after the one that carries P4-1 | the `Option`/`Result` callback slots become `f : Impl(FnOnce(...))` by value (§3.1; VERDICTS-93 §4.4); the class-D row of §4 is deleted; decide by-value `F` for the iterator consumers | `BORROW_CHECKER_COMPLETENESS.md` §7 P4-1 in the seed | the S-1 pins flip; `closure-fnonce-by-value` and its negative rows; `option-result-combinators`, `iterator-combinators`, `prelude` |
````

### The Progress paragraph (the lane's branch has rewritten it)

Replace "Which slot S-1 ships is VERDICTS-93's question." with: "VERDICTS-93 confirms the lent slot for S-1; the by-value `FnOnce` slot is PR P-5, after P4-1."

### `plans/backlog/BORROW_CHECKER_COMPLETENESS.md` §7, P4 row

- In the last cell, replace "a later std PR may switch call-once slots back to by-value `Impl(FnOnce)` once a seed carries P4 — optional, not a campaign item" with "`STD_RUST_ALIGNMENT.md` PR P-5 switches the call-once slots to by-value `Impl(FnOnce)` once a seed carries P4-1 (VERDICTS-93)".
- After the P4-0 sentence, add: "**P4-1, the second PR:** the by-value clause alone (a closure fills a by-value `Impl(FnOnce(...))`, `Impl(Fn(...))` or generic `F` slot; E0909 at a call only where the slot carries `Escapable` or `Send`). It needs no N2d or N2e. Rows: VERDICTS-93 §4.3."

`plans/VALUES_BY_DEFAULT.md` needs no edit: decision 37's bullet is the rule B keeps.

## 6. Found on the way, not filed (I may not file)

| # | Finding | Probes | Suggested |
| --- | --- | --- | --- |
| 1 | E0909 at a by-value closure slot depends on the callee's shape and the capture's spelling: a `{ r }` copy of a reference passes a slot whose result is a closure-decided generic, and is rejected elsewhere | `g1` against `h4`; `h1` A, `h6b`, `h6c` against `h6a`, `h6d`, `h7`; escapes `e1`–`e6` | S2 until audited (no escape found in five routes); P4-1 closes it |
| 2 | `r := opt.as_ref().filter(…)` and `.inspect(…)` are E0911 R-TEMP on the lent callback | `p1`, `p1b`, `p1c` B; controls `r1`, `r2`, `p5`, `p6` | S3; S-1 lane files it |
| 3 | `opt.as_ref().map(s => s)` is E0912 ("the origin names a local", for a by-value parameter that holds a reference), under A and B | `p2`, `p3` | S3; S-1 lane files it |
| 4 | Rust's `.map(\|u\| &u.name)` has no spelling: `u => &u.name` is "not an expression of its own" (uncoded) | `p4` | P2's row (`&x` as an expression); it needs a code |
| 5 | E0909's help for a `&mut` capture says "capture a value instead (`{ seen : seen.clone() }`)", which silently drops the writes | `a1`, `s1` A | S3, diagnostics |
| 6 | The reserved-builtin-name exemption is keyed on the path suffix `std/prelude.yo`: a `--std-path` directory not named `std` fails with E0407 on `unsafe`, and any user file at `…/std/prelude.yo` is exempt | the first run of the `s` probes | S3 |

## 7. Not verified

- No compiler was built. The lane's two std snapshots were checked and run with the installed v0.2.80, which is what the seed gate does, not with the branch's own binary.
- Under A, `filter`, `inspect`, `or_else`, `map_or_else` and `Result`'s `and_then` were not probed with a reference-copy capture; §2.3 covers seven combinators.
- The Rust census reads text. Names inside format strings are not seen, so "captures nothing" is an over-count. `map_or` is not counted (its closure is the second argument), and the move-out rate rests on a hand-read sample of 40.
- P4-1's size and its independence from N2d are read from the plan and from where the wall sits in `src/evaluator/calls/helper.yo`. I did not prototype it.
- Finding 1 was probed along five escape routes. That is not an audit.
- No model was run to measure which rejection a model recovers from faster.

## 8. For the maintainer

S-1 should keep the callback of `map`, `and_then`, `unwrap_or_else` and the rest as a lent `&mut Impl(FnMut(...))`, as the lane's branch now has it, and take everything else in §3.1 (items by value, consuming receivers, `as_ref`/`as_mut`). On today's compiler a closure that holds a reference cannot be moved into a by-value parameter, so Rust's by-value `FnOnce` slot would reject `opt.inspect({ &mut seen }(v) => …)` and, by that rule, every closure that reads `self` or a borrowed parameter: at least 8.6%, and by my estimate about a fifth, of what Rust code writes at these combinators. The lent slot rejects about 1% (a closure that moves a capture out). The v0.2.80 binary applies the rule unevenly (`map` lets a `{ self }` closure through and `unwrap_or_else` does not), which I list as a defect to file and which is one more reason not to build the API on it. My earlier audit (VERDICTS-82) proposed the by-value slot after testing it only with closures that capture nothing; that was an error and is retracted. The lane's option C needs no new language feature: letting a borrowing closure fill a by-value slot is the by-value clause of P4, first-class closures, which the borrow-checker plan already designs and which is sound for the reason a struct holding a `&mut` can already be passed by value today (the callee is checked with the closure's real type, and every way to keep it is already an error). I recommend splitting that clause out as P4-1 in the first release after VBD closes, and then switching these slots to Rust's by-value `FnOnce` in a std-only PR (P-5). Every call site written under the lent slot keeps compiling when that happens, so choosing B now costs no second migration.
