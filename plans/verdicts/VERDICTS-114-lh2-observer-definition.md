# VERDICTS-114 — an observer is a member its own trait's clauses read; no marker in 0.3; E0637 must also check what the body calls (Fable 5.2, 2026-12-12)

Status: the verdict as delivered. The question: OB1 of `plans/backlog/LEXICAL_HANDLERS.md` §7.4, read literally, makes every contract-free `self : &Self` trait member an observer and puts every `impl` of one under E0637. LH-2 narrowed it to members that a clause of the same trait reads. Is that the right definition? No repo file is edited: the edits are listed at the end for the coordinator. The probes, the census script and the logs are in the author's scratch directory `v114-probes/`, not in the tree; P1 is `tests/cli-cases/an-observer-calling-an-impure-function-is-e0637/fixture/impure-observer.yo`, and P3b is the reproducer of `issues/fixed/2026-12-12-a-generic-functions-clause-that-does-not-evaluate-is-dropped-and-the-function-reported-ok.md`.

**Adopted in full 2026-12-12.** The edits of "Edits for the coordinator" are applied with F2 (`v0288/lh2b`): [`LEXICAL_HANDLERS`](../backlog/LEXICAL_HANDLERS.md) §7.4 (OB1, OB3, "As built"), §8 (LH-2's exit test) and §11 (OBQ); [`DEFAULT_ON_VERIFICATION`](../backlog/DEFAULT_ON_VERIFICATION.md) D11a item 2. Finding 1 is `issues/fixed/2026-12-12-an-observer-that-calls-an-impure-function-gives-a-false-proof.md`; finding 2 is `issues/fixed/2026-12-12-a-generic-functions-clause-that-does-not-evaluate-is-dropped-and-the-function-reported-ok.md`, fixed by GCM-4's report fix (F3); the supertrait read is LH-3's (v0.2.89).

Fact base: `origin/v0288/lh2` `91dc0a5d3` and `origin/v0288/lh2b` `7503156f8`, read. **measured** = run today with the binaries built in the worktrees `v88-lh2` and `v88-lh2b`, their own `std`, Z3 5.1.0; the seed is `yo 0.2.87`. **read** = from the source. *Judgment* = an assessment.

## Verdict

**Keep the definition as built. An observer is a contract-free `self : &Self` member that a clause of a member of the same trait reads. No marker in 0.3. Two things need fixing before OB2 ships: E0637 checks only the body's form, and a false proof follows (P1); and the signature test is too wide.**

| Part | Ruling | Confidence |
| --- | --- | --- |
| The definition | As built: the signature, and a clause of the same trait reads it. This is D8's own wording ("contract-free `&Self` members of the same trait, read in its clauses"); OB1's row was the loose one | 85% |
| The literal OB1 | Rejected. It restricts members no proof reads | 95% |
| Any clause anywhere | Rejected. An `impl`'s legality would depend on which other modules are loaded | 95% |
| An explicit marker | Not in 0.3. Recorded as an open question with a counted trigger | 65% |
| Who can make a member an observer | Only the trait's own text. A bounded function, a subtrait, another trait and an `impl`'s contract can read one and cannot make one | 85% |
| A new clause turning existing impls into E0637 | Accepted. It is an error at each impl on the next build, by the trait's owner, the same event as any new clause | 85% |
| The signature | Narrowed: no `&mut` parameter and a result other than `unit` | 80% |
| What E0637 checks | Widened to OB3 as written: the form, and every callee by SPEC_AND_PROOF §4.2's table, transitively; no `unsafe(...)`; no module-level `mut` read | 80% |

## Why this definition

1. **The clause is the declaration.** `ensures(self.count() == (old(self.count()) + i64(1)))` is written by the trait's author and already says that `count` must be a function of the receiver. A marker on `count` would say it a second time. The only other meaning a clause that reads a contract-free member could have is an error.
2. **It is decided by one text, the trait's.** An impl author can answer "is this member an observer" from the trait alone, and so can the compiler, in any load order. "Any clause anywhere" loses this: a downstream function with `requires(c.len() > usize(0))` would make an upstream impl of `len` an error, and only in programs that import both.
3. **It restricts exactly the members a proof reads.** OB2 reads an observer as a function of the receiver's term for every implementation, including ones not written yet. That reading is sound only if every impl was checked. So the set of checked members must contain the set OB2 applies to, and nothing forces it to be larger.
4. **It matches the rule for functions.** A function with no contract and a functional body is spec-transparent with no marker (SPEC_AND_PROOF §4.2, and §9 rejected the marker). An observer is that rule for a member. The difference is where it is judged: a function has one body, judged at the use; a member has a body per impl, so each impl is judged, and the judgment has to be an error in every mode.
5. **Everything outside the definition fails closed.** A clause that reads a member which is not an observer is `subset` through a bound (P2, P2b) and means the impl's body on a concrete receiver (A3: P3b). One exception was found and is a bug, not a property of the definition (P3b, below).

**Why not the literal OB1.** std has 26 members with the as-built signature in 90 `trait(` forms. None is read by a clause of its own trait. Of 184 written impl members that implement one, 23 hold a loop, an assignment, a `return`, a `panic` or an `assert` (`clone` 4, `index` 4, `read` 3, `fmt` 3, `write` 2, `to_json` 2). **measured, approximate** (`census.py`, a regex census; derived impls are not counted). Some of these are not functions of the receiver at all: `Display.fmt` writes through its `&mut Formatter`. `Eq`'s `(==)` takes `lhs : &Self`, so it is not shaped as an observer under any reading that asks for `self`.

**Why no marker now.** *Judgment.* What a marker adds is an observer that no clause of its own trait reads, so that a bounded function or a subtrait can speak through it. std has no such member today, and the natural candidates get a reading clause when their trait gets a contract (`_SpecBytes.spec_byte` will carry `requires(i < self.spec_len())`). Against that: a reserved word before the freeze (`handler` was rejected for that cost, Q1), a second way to say what the clause says, and a pull to reopen the marker for spec-transparent functions. The two questions are one question and should be decided together. Explicitness for the reader is cheaper to get from the tools (F4).

## Who can make a member an observer

| A clause in | Makes an observer | What it reads | Label |
| --- | --- | --- | --- |
| A member of the same trait, a default member included | Yes | OB2 through the trait, the body on a concrete receiver | read; the branch's fixtures |
| A function bounded by the trait | No | An observer: OB2. Any other member: `subset`, "call to an uncontracted, untyped callee" | measured (P2, P2b; `claims_dyn` the same) |
| A subtrait | No | On a concrete receiver the supertrait member's body (A3): the inherited clause is proved, a false claim refuted. Through the subtrait bound: nothing evaluates (finding 2) | measured (P3b, P3d) |
| Another trait | No | The facts are keyed by trait id and member | read |
| An `impl`'s or a concrete function's contract | No | That impl's body (A3) | measured (P3b, line 33) |
| The trait's clause, through a helper (`ensures(cnt(self) > i64(0))`) | No | `subset`: the walk is syntactic, `<Self-typed parameter>.member(...)` | measured (P4) |

So nothing outside the trait's text can change what an impl owes. Adding a reading clause to a trait makes each non-conforming impl an E0637 on the next build. That is not silent, it is done by the trait's owner, and every impl already owes each new clause (inheritance and variance, §7.3). With no external users there is nothing to phase. The reverse edit is the quiet one: deleting the last reading clause makes the member ordinary again, and a bounded function that read it becomes `subset`. That fails closed.

## Two findings from the probes

**1. An observer that is not a function of its receiver gives a false `ok` (P1, measured on `lh2b`).** E0637 looks for a fixed list of call names in the body (`_spec_forbidden_calls`: a loop, an assignment, `return`, `panic`, `assert`) and does not look at what the body calls. OB3 says "no call outside §4.2's table"; `yo explain E0637` says "calls without a contract" are allowed.

```yo ignore
next :: (fn() -> i64)({ g_next = (g_next + i64(1)); g_next });
// impl(Steps, Counter(count : (fn(self : &Self) -> i64)(next()), …))   accepted
same :: (fn(generic(C : Type), c : &C, where(C <: Counter), ensures(r == true)) -> (r : bool))(
  c.count() == c.count()
);
```

`yo verify` reports `ok — 1 obligation(s) proved` for `same`, in a strict module too (P1d). The built program stops at `ensures failed: r == true`. The assert is what caught it, and S6b's `erase` would be entitled to remove it: the proof rests on no callee's clause. On `lh2` alone the same function is `subset` (measured), because an observer read through a bound is not modelled there: the hole opens with OB2. By the same reading of the check, and not run: a body that holds `unsafe(...)`, reads a module-level `mut` itself, or passes a `&mut` parameter on is accepted too.

**2. A bounded function's clause that reads a supertrait's member through a subtrait bound is dropped (P3b, P3d, measured on `lh2b`).** With `where(C <: Growing)` and `Growing`'s `where(Self <: Sized2)`, a performer whose only clause is the false `ensures(c.size() == (old(c.size()) + i64(3)))` is reported `ok — no obligations`. The seed reports the same function `n/a`. When the supertrait's member is a real observer (P3d), the performer is `n/a — no contracts` and the call is "the bound member `jump` whose clauses do not evaluate at this call's types". Q4 of the plan recommends exactly this shape, a second trait with a supertrait bound, so it has to work.

## VERDICTS-111 (proved by default at S7) and D11a

- **E0637 is already in every mode, so S7 changes nothing for an observer's impl.** The definition must not depend on a mode or on what is loaded, and this one does not.
- **An observer that contains `unsafe(...)` is a contradiction under D15.** A function with the token is not proved and its contract is asserted at run time. An observer has no contract to assert, and proofs read its body. E0637 rejects it (F2). The reasoning is that of VERDICTS-112's rule T: a generic caller cannot be marked.
- **D11a needs one class.** At S6c a trait method "owes a contract, or a law of its trait that names it". An observer has no contract by definition, and giving it one makes it uncallable from a clause (E0928). So D11a's second way, "its definition", gains the member form: an observer is specified by its definition in each impl, and the summary counts it. A contract-free member that no clause reads owes as before. The as-built definition makes the class decidable from the trait's text alone, as D11a's own test is ("a law of its trait that names it").
- **An observer is total.** It has no `requires`, so an index or a division in its body has nothing to lean on but a guard in the same expression. Today D6 keeps the guard; at S7 an unguarded one fails the build. That is right for a function specifications read.
- **S7 is where the limit of one expression shows.** A member whose value needs a loop (a linked list's length) cannot be an observer. Its trait speaks through a `logic` member (Q3) or the impl keeps the value in a field. This is the trigger Q3 already names, and std's sweep will count it.
- **The literal OB1 and "any clause anywhere" both get worse at S7**: the first fails 23 std impls for no proof's benefit, the second makes the hard rule depend on the import graph.

## Follow-ups

| | Item | Release |
| --- | --- | --- |
| **F1** | OB1's row is reworded to the as-built definition, and names D8. Docs and `yo explain E0637` already say it | v0.2.88, in LH-2 |
| **F2** | E0637 is OB3 as written. Signature: `self : &Self` first, no `&mut` parameter, a result other than `unit`, no clause. Body: the form; each callee an operator, a field read, a `logic` function, the list model's reads, an observer, or a contract-free function that passes the same check, transitively; no `unsafe(...)`; no module-level `mut`. **OB2 does not ship without it.** File P1 as S1 with `v114-probes/p1-impure-observer.yo`; the test is that file failing with E0637. `yo explain E0637` drops "calls without a contract" | v0.2.88, in LH-2b; if LH-2b slips, OB2 slips with it and LH-2 lands alone |
| **F3** | A generic function's clause that does not evaluate is `subset` with the reason, never `ok — no obligations` and never "no contracts". File finding 2 as S1 (`p3b-subtrait-clause-false.yo`). Then a supertrait's observer is readable through a subtrait bound (`p3d-subtrait-reads-observer.yo`: `good` proved, `bad` refuted) | the report fix in v0.2.88 with GCM-4; the supertrait read in v0.2.89 with LH-3 |
| **F4** | E0637 carries a second label at the clause that reads the member. `yo doc` and the LSP hover mark an observer and name that clause | v0.2.89 |
| **F5** | D11a's class for observers (above), with S6a's plumbing; S6c counts them | v0.2.91, enforced in v0.2.94 |
| **F6** | Open question OBQ, added to LEXICAL_HANDLERS §11 and tied to SPEC_AND_PROOF open question 3: a marker, one word for a spec-transparent function and an observer. Trigger: the first trait in `std/` or an example repository that needs an observer none of its own clauses reads; S6c's sweep counts them. Until then the trait's author writes the clause | decided after v0.3.0, with PROVED_BY_DEFAULT stage A |

## Edits for the coordinator

- **`plans/backlog/LEXICAL_HANDLERS.md` §7.4.** OB1: "An observer is a member with a `self : &Self` receiver, no `&mut` parameter, a result and no `requires` or `ensures`, that a clause of a member of the same trait reads. A clause of a function bounded by the trait may read it and does not make one." OB3: add "no `unsafe(...)`, no module-level `mut`" and "the callees transitively". "As built" keeps its text and gains F2's state. §11 gains OBQ. §8's LH-2 row gains F2 as an exit test.
- **`plans/backlog/DEFAULT_ON_VERIFICATION.md` D11a, item 2.** "Its definition" covers an observer.
- **`issues/`.** Two docs, from findings 1 and 2.
- **`plans/ROADMAP.md`.** No row changes unless OB2 slips.
