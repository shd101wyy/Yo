# VERDICTS-106 — `gen` and `coro`: one suspendable body, two heads; keep both (Fable 5.2, 2026-12-10)

Status: adopted by the maintainer 2026-12-10. The plan edits of "Text to paste" are applied in `plans/backlog/GENERATORS.md` (§10, §11) and `plans/backlog/COROUTINES.md` (§4, §9, §10, §11); no ROADMAP row changes. The probes (`v106-probes/`) stay in the coordinator's directory, not in this repository. The text below is the consultation as delivered.

Fact base: `origin/develop` `30e942a90`; `origin/v0287/g1b` `f89f2fde8` (G-1b in progress, M1 repair round 1); `origin/v0287/g1b-bench` (GENERATORS §9.6); the eval run `research/g1b-gates/m2-r0` (compiler `70b8bfebc`); GENERATORS, COROUTINES, LEXICAL_HANDLERS, ASYNC_GENERATORS, TRAIT_COHERENCE, AGENT_ONLY_POSITION and its A1 results, ROADMAP, VERDICTS-98, -100, -101. **measured** = run or counted today; **read** = from a plan or the source; **recalled** = another language, from memory; **estimated** = my arithmetic on read facts. *Judgment* marks an assessment.

## The question

Yo plans two suspendable-body surfaces. `gen(...)` yields items and takes nothing back; its value is an `Iterator`. `coro(...)` takes a value at each resume and returns a final value; its value is a `Coroutine(R)`. A generator's body is a coroutine's body with resume type `unit` and return type `unit`. The maintainer asks: "Wouldn't having coroutines be enough? Right now we are having two concepts in Yo."

Options: (a) both, as planned; (b) only `coro`, with an explicit or implicit route to `Iterator`; (c) only `gen`; (d) something else, such as one word whose form is decided otherwise.

## Verdict

**(a): keep both words. They are one concept with two heads, and the docs and the pack must teach them that way.**

| Option | Ruling | Confidence it is the best fit |
| --- | --- | --- |
| **(a)** `gen` and `coro` | **Adopt (it is the plan of record).** One body, one `yield`, one rule family; the head word names the protocol the value speaks | **70%** |
| (c) only `gen`; `coro` after 0.3 or never | Runner-up. It is the only option that removes a concept (the `Coroutine` protocol). It gives up LEXICAL_HANDLERS' resuming tier | 16% |
| (b) only `coro` | Reject. It removes a word and no concept, and the common case pays for the rare one | 7% |
| (d) one word, the form decided by a parameter count or by the slot's type | Reject. It is (b) with the choice made implicit | 7% |

| Part | Confidence |
| --- | --- |
| A body that makes an `Iterator` keeps its own head word, whatever happens to `coro` (not (b), not (d)) | 90% |
| Yo should ship `coro` in 0.3 rather than later or never | 72% |
| No std bridge between the two in 0.3 | 80% |

**In one paragraph.** "A generator is a coroutine with `R = unit` and `Return = unit`" is true of the body and false of the value. The values differ in what happens after the end (`.None` every time against a trap), in where `try` sends a failure (an item against the result), in the consumer (`for` and every adapter against `resume` and a `match`), and in the async form (`gen` with `io : Io` is a `Stream`; no coroutine can be). `Iterator` exists whatever is decided, so removing `gen` removes no concept: a body that makes an iterator still needs a spelling, and the only choices are a second word (an adapter, which is `gen` with more letters and a done flag) or an implicit rule keyed on a parameter count. `gen` is that route made explicit and checked by the compiler. What `coro` adds is the one new concept, the `Coroutine` protocol, so the option that would reduce the concept count is (c), not (b). I keep `coro` because the body is already built for it, LEXICAL_HANDLERS rests on it, and protocol code is where Yo's verifier has most to say. That half of the verdict has no eval behind it yet, and "What would change my mind" says what to measure.

## Facts relied on

| # | Fact | Label |
| --- | --- | --- |
| F1 | G-1b's eval gate run: first-attempt pass, hand-written iterator 176 of 180 (97.8%), `gen` 179 of 180 (99.4%); both 180 of 180 within three rounds; mean lines 31.9 against 21.3 (0.67); E1 0 of 30 first attempts fail on G6. I recounted `tasks.tsv`: the same numbers | measured (the run is the lane's; the recount is mine) |
| F2 | In that run the `gen` arm reported one diagnostic in 180 task runs, E0623 (a deref). No E0941 (placement), E0942 (borrow across a `yield`) or E0943 (body form). The 31 `gen`-arm files hold 186 `gen(` expressions and 270 `yield(` calls, and every one steps an iterator by `.next()` somewhere (the `merge` task) | measured |
| F3 | The run compared `gen` with a hand-written iterator. It did not compare `gen` with `coro` plus an adapter, and no `coro` build exists | read |
| F4 | G-1b's M1 round 0 missed 24 gated cells for emitter reasons (external linkage, a move flag on every local, an `int32_t` state, `Box.new` sizing the frame as 1 byte). Repair round 1 is on the branch. None is a design reason | read: GENERATORS §9.6 on `v0287/g1b-bench`; the branch log |
| F5 | The shared body is real in G-1b: the checker's stack of suspendable bodies carries `(resume_type, yield_type, return_type)` and four independent facts (point kinds, value, wrapper, completion); `BodyCompletion` is `enum(FutureReady, IteratorNone)`. The `gen` surface itself is 1,237 lines in the evaluator and 553 in codegen and implements the G rules directly | read: `src/evaluator/async/await-analysis.yo:908`, `src/evaluator/shared/suspension-analysis-types.yo`, the branch diff |
| F6 | A blanket `Iterator` impl over `Coroutine(unit)(Yield := Y, Return := unit)` is unfused, takes `Iterator`'s one blanket slot, and forbids a concrete `Iterator` impl on any type it covers (E0612) | read: COROUTINES §4, probes `p03a`–`p03c`; TRAIT_COHERENCE rule 3 |
| F7 | An explicit adapter works on the v0.2.86 seed today: a struct of the coroutine and a `done` flag, with a generic (not blanket) `Iterator` impl. `for` runs over it, it is fused (`true false false`), and it is 16 bytes against the coroutine's 12 | measured: `v106-probes/a1_explicit_adapter.yo` |
| F8 | The adapter's run-time cost is small. A C model of one filtered sequence, instructions per item (callgrind), hand-written / `gen` step / coroutine step plus adapter: inlined 10 / 21 / 14 (gcc) and 14 / 18 / 18 (clang); with only `next` out of line 26 / 37 / 37 and 27 / 34 / 38; with both layers out of line 26 / 37 / 61 and 27 / 34 / 50. Frames 16 / 24 / 32 bytes. So speed is not the argument against (b): the costs are 8 bytes and 0 to 4 instructions when `resume` inlines | measured: `v106-probes/m1_adapter_model.c`, `m1.out` (a hand-written model, gcc 14.3, clang 21.1.7, `-O2`) |
| F9 | `std` has 72 `Iterator` impls and no hand-written resumable state machine; the census's zero is a lower bound | read: GENERATORS §8; COROUTINES §8, "C-0b as built" |
| F10 | The executable model accepts and rejects all 120 corpus rows, 56 of them `coro-` rows, and with C16 ablated each negative row reads a dangling reference | read: GENERATORS §9.5, VERDICTS-100 |
| F11 | LEXICAL_HANDLERS (adopted 2026-12-05) defines its resuming tier as "a `coro` body, the operation is `yield(request)`, the handler is the code that calls `resume`" (D7, M1). LH-4 depends on C-1 and C-3 | read |
| F12 | The async generator is `gen({ caps }(io : Io) => …)`, a `Stream`, first after v0.3.0. `io.await` in a `coro` body stays an error (C13) and async coroutines are not planned (COROUTINES Q7). `Stream.next` returns a future that borrows the generator and ends it when aborted (AG16) | read: ASYNC_GENERATORS §1–§2, VERDICTS-101 |
| F13 | With the pack loaded every model tier passes 95% or more of TD-1's items first time; without it 0%, 30% and 39%. Models write what the pack teaches | read: AGENT_ONLY_A1_RESULTS §3 |
| F14 | The pack is 24,562 bytes on the G-1b branch against a cap of 24,576. It does not teach `gen` yet (G-4) | measured (`wc -c`); the cap is read |
| F15 | "`gen` with a parameter" was rejected on 2026-11-29 because "the block's kind, trait and completion behaviour would change with a parameter count" | read: COROUTINES §11 |
| F16 | Rust has both surfaces: `gen` blocks (RFC 3513) build iterators, `Coroutine` is a separate trait, the bridge is the explicit `iter::from_coroutine`. Kotlin's `sequence { }` and C#'s iterators are one-way only. Python and JavaScript put both protocols on one object, with exceptions and dynamic typing carrying the end. Lua has only coroutines and `coroutine.wrap` | recalled; the Rust rows are also in VERDICTS-98's sources |
| F17 | C-1 is sized M on G-1's body; C-2, C-3 and C-4 are M each; the handshake is 10 lines as a `coro` against 41 by hand | read: COROUTINES §9–§10 (*Judgment* there, not measured) |
| F18 | Reworking G-1b for (b) would rename the builtin, replace the per-type `Iterator` impl by a `Coroutine` impl plus an adapter, bring the trait and the enum into the prelude now, re-freeze and re-run M2 with a new guide, and re-baseline M1 | estimated: one to two lane-weeks, so v0.2.87 and the freeze slip by at least one release |

## Why (a)

### What the head word decides

The body is one thing. G-1b already stores it as `(R, Y, T)` plus four facts that no path derives from each other (F5, ASYNC_GENERATORS K2). The head word fixes the facts that are not types:

| | `gen` | `gen` with `io : Io` (v0.3.1) | `coro` |
| --- | --- | --- | --- |
| Trait | `Iterator(Item := Y)` | `Stream(Item := Y)` | `Coroutine(R)(Yield := Y, Return := T)` |
| After the end | `.None` every time | `.None` every time | a trap |
| `try` on `.Err` | yields the `.Err`, then ends (G14) | the same | leaves through `Return` (C14) |
| Consumer | `for`, every adapter, `next` | the awaited loop, every `Stream` adapter | `resume` and a `match` |
| Values in | none | the `Io` of each `next` | one `R` per resume |

None of these rows follows from `R = unit` and `T = unit`. They are the protocol's, and a reader learns all of them from the first word of the expression. That is the sense in which Yo has one concept (a body that suspends at `yield`) and a head word that says which protocol its value speaks.

### The routes from a coroutine to an `Iterator`

| Route | Coherent? | Fused? | What is wrong with it |
| --- | --- | --- | --- |
| R1, a blanket impl | No (F6) | No | Settled in COROUTINES §4 |
| R2, the compiler writes an `Iterator` impl for each `coro` type whose `R` and `Return` are `unit` | Yes: it is one impl per anonymous type, as G-1b writes for `gen` | Yes, if the compiler writes it so | The trait set of a value depends on a parameter count and on whether the body ends in a value. One value then has two protocols that disagree after the end. `try` needs G14's rule keyed on inferred types. It is F15's rejected option under the other word |
| R3, an explicit std adapter | Yes (F7) | Yes, by a flag | Every generator is two words and carries the coroutine vocabulary. G14 is lost (`Return` is `unit`, so `try` is illegal in the body). `yields` contracts must pass through an adapter, which is outside the verifier's subset on day one, or the adapter becomes compiler-known: a keyword with extra spelling (VERDICTS-97 §1.1's argument). It cannot make a `Stream` (F12) |
| R4, `gen` | Yes | Yes, by the state switch | None found |

COROUTINES §4 argues only against R1. R2 is coherent, and the plan should say so and say why it is still rejected: it is implicit, not unsound. `gen` is R2 selected by a written word.

### What a model writing Yo gets wrong

| Option | Expected errors | Evidence |
| --- | --- | --- |
| (a) | On the `gen` side, none attributable to the form (F2). On the `coro` side, the consumer loop and the first-argument rotation. Across the two, a wrong head: `gen` with a parameter or a `return(v)`, `for` over a coroutine, `resume` on a generator. Each of those is a coded error whose help names the other word | `gen`: measured, F1 and F2. `coro` and the wrong-head rate: not measured |
| (b) | The common task (F9: 72 iterators, no machine) loads the rare concept. A forgotten adapter, `c.resume(())`, `Return := unit` in a signature, a body that ends in a value and silently stops being an iterator (R2), no `try` in a fallible sequence (R3). The word's prior is async (VERDICTS-98 §10) and it would sit on the hot path. More pack bytes for the simple case (F14) | Not measured. The best outcome is a tie with F1 |
| (c) | Push-style code is written as a phase enum, a struct and a `match` whose every arm sets the next phase: 4 times the lines for a handshake (F17). Models manage hand-written machines (arm H passed 97.8%), so the loss is lines and verifiability, not correctness | Indirect |
| (d) | The same text means two protocols by a parameter count or by the slot. No diagnostic can offer a unique repair, because both readings are legal programs | F15 |

F13 says the pack decides more than any prior does. So (b) is learnable, and so is (a). What separates them is what the taught text costs and how often each form is used: under (a) a generator needs three names (`gen`, `yield`, `Impl(Iterator(Item := T))`), under (b) it needs those and the coroutine's.

### Reader clarity

The reviewing reader has no session memory (AGENT_ONLY_POSITION §1). Under (a), `gen(` means "an iterator, consumed by `for`" and `coro(` means "driven by `resume`, values go in, a result comes out", with the function's result type saying the same thing a second time. Under (b) and (d) the reader works the protocol out from the parameter list, the body's tail and the wrapping call.

### Verification

- `gen`: `yields(g, v => P)` on the function, proved at each `yield`, assumed at each iteration (G15, G-3). G10 holds by construction.
- `coro`: `accepts`, `yields`, `completes` (CV-1, with C-3). `yields` is one word in both; the `gen` form is the one with no argument binder. A `coro` body is a sequential program, so an invariant across resumes is a loop invariant, where a hand-written machine proves it in every arm of its `match` (COROUTINES §6). This is the best argument for `coro` in a language whose claim is verified systems code.
- Under (b) with R3, a generator's contract and its fuse flag live in an adapter the verifier does not model.
- Under (c), lane E loses CV-1 from v0.2.89, where LEXICAL_HANDLERS §10 calls that lane "the constraint". This is (c)'s real gain.
- A risk under (a): D11a makes written specs mandatory in v0.3.1 (S6c). A function that returns a coroutine can only be specified with CV-1's forms, so CV-1 has to land with C-3 and audit #2215's items 6.2–6.4 have to close before it.

### Cost and schedule

| Option | G-1b in v0.2.87 | C-1 in v0.2.89 | The freeze |
| --- | --- | --- | --- |
| (a) | Unchanged | Unchanged | Unchanged |
| (b) | Reworked and re-gated (F18) | Pulled forward into the rework | Slips by at least one release (estimated) |
| (c) | Unchanged | Deleted, with C-2 to C-4, CV-1 and LH-4: about four M-sized PRs out of v0.2.89–90 (estimated from F17) | Safer by that much; LEXICAL_HANDLERS D7 and M1 need rewriting, and the 0.3 surface sentence loses `coro` |
| (d) | As (b) | As (b) | As (b) |

`coro` after G-1 costs one builtin name, a trait and an enum in the prelude, one soundness rule (C16, model-checked, F10), one more `BodyCompletion` variant, and the resume parameter in the step. That is the price of the second head, and it is small because the body was built once.

### What the docs and the pack teach

One concept, in one place. The maintainer's "two concepts" is partly an artefact of two plans, two rule tables and two PR series.

- **One user page.** G-4 writes `docs/en-US/GENERATORS.md` (and its zh-CN twin) so that C-4 adds a section to it. No separate coroutines page.
- **One pack entry**, sized for F14. A draft, 537 bytes (the pack has 14 free, so G-4 and C-4 trim elsewhere):

```text
## Suspendable bodies: gen, coro
`yield(v)` pauses the innermost `gen`/`coro` body; a closure or callee cannot yield for it.
- `gen({ caps }() => { … yield(v); … })` is an `Impl(Iterator(Item := T))`: `for`, adapters, `.next()`.
- `coro({ caps }(first : R) => { … x = yield(v); … result })` is an
  `Impl(Coroutine(R)(Yield := Y, Return := T))`: `match(c.resume(a), .Yielded(v) => …, .Complete(r) => …)`.
Values only out: `gen`. A value in at each step, or a final result: `coro`.
No borrow of a body local across a `yield`.
```

- **One rule of choice**, stated once: values only out is `gen`; a value in at each step or a final result is `coro`.
- **One way to write each construct** (AGENT_ONLY_POSITION DM-4): no std adapter from a coroutine to an iterator in 0.3 (COROUTINES Q12 said "when a use appears"). A zero-parameter `coro` with a `unit` result stays legal, because generic code over `Coroutine(R)` can be instantiated there.
- **One reference plan when both have landed**: GENERATORS and COROUTINES fold into one document with one rule table and a column of per-head differences. Not before; both are active plans.

## Text to paste

No ROADMAP row changes. No PR changes its release.

**GENERATORS.md §11, the rejected table, a new row:**

| Alternative | Reason |
| --- | --- |
| Only `coro`: a generator is a zero-parameter `coro` with a `unit` result, made an `Iterator` by a std adapter or by an impl the compiler writes for that shape (VERDICTS-106) | It removes a word and no concept: `Iterator` stays, so a body that makes one still needs a spelling. The adapter is that spelling with a done flag, without G14, and outside the verifier's subset; the compiler-written impl changes a value's traits with a parameter count. Neither can make a `Stream`. `gen` is the compiler-written impl selected by a written word |

**GENERATORS.md §10, "Documentation that changes at G-4", one sentence added:** "The page is written for both heads: C-4 adds its section to `GENERATORS.md` and no second page is created; the pack has one entry, 'Suspendable bodies', which G-4 writes with the `gen` line and C-4 completes."

**COROUTINES.md §4, after the three bullets on the blanket impl:**

> **Why two words for one body** (VERDICTS-106). The head word fixes what the body's types do not: the trait, what happens after the end, where `try` sends a failure, and the consumer. A per-type `Iterator` impl written by the compiler for every `coro` whose `R` and `Return` are `unit` would be coherent (it is what G-1b writes for `gen`), and it is rejected because it is implicit: the traits of a value would follow from a parameter count and from whether the body ends in a value, and one value would have two protocols that disagree after the end. `gen` is that impl selected by a written word.

**COROUTINES.md §11, the rejected surfaces table, two rows:**

| Alternative | Reason |
| --- | --- |
| Only `coro`, no `gen` | GENERATORS §11's row (VERDICTS-106) |
| One word, with the protocol chosen by the slot's type | The same text would be an `Iterator` at one slot and a `Coroutine` at another, and a binding with no slot would have no reading |

**COROUTINES.md §11, Q12, the position becomes:** "Not in 0.3 (VERDICTS-106): an iterator from a body is written `gen`. The eval's arm B carries an adapter in its head file. Written when a program needs to turn a coroutine it does not own into an iterator."

**COROUTINES.md §9, row 3, two arms added (recorded, not gates):**

> Two more arms run on the same C-1 build (VERDICTS-106). **B:** GENERATORS §9.3's six tasks written as `from_coroutine(coro(() => …))`, the adapter given in the head file, against arm K's recorded numbers. **X:** one file with three of the six iterator tasks and the three push tasks, one guide that is the planned pack entry; the measure is the wrong-head rate on first attempts (a `coro` where an iterator is asked, a `gen` with a parameter or a `return(v)`, `for` over a coroutine, `resume` on a generator), by tier.

**C-4's row (§10) gains:** "the docs are a section of `GENERATORS.md`; the pack entry is completed, not added."

**G-1b: nothing must change for this verdict.** One optional string, size S, to fold into any open round: the E0943 help at `src/evaluator/builtins/gen.yo:414` tells the author that a body taking a value "is a `coro` (plans/backlog/COROUTINES.md)" and names ASYNC_GENERATORS.md. In v0.2.87 and v0.2.88 `coro` is E0401, and `plans/` is not in a release bundle, so the help sends a model to a name that does not exist. Shorten it to the capture-list sentence; C-1 and AG-1 add their clauses when their words exist. No cli golden records the text today (measured: `git grep` on the branch).

**G-1b must not:** add a `Coroutine` impl to a `gen` value, add a parameter form, or reserve `coro`. C-1 owns all three.

## What would change my mind

| Toward | Evidence | Where it comes from |
| --- | --- | --- |
| (b) | Both of: arm X's wrong-head rate is 10% or more of first attempts on any tier and stays above 5% after one repair round of the pack text and the help lines; and arm B is within 2 points of arm K's first-attempt rate at no more than 1.10 of its lines | The two new arms, on the C-1 build. About USD 10–15 and a day of harness work (estimated from the M2 run's USD 9.68) |
| (c) | Any of: arm C's first-attempt pass is more than 5 points under arm S's after its repair rounds; the consumer-graded failures exceed 25% of first attempts and fewer than 80% of those pass after one round (E1's shape); C16 fails gate 1 and the owned-only form is all that is left; CV-1 cannot land by v0.2.90, which would leave a 0.3 surface that S6c cannot specify | COROUTINES §9 rows 1 and 3; lane E's schedule |
| (c), later | By v0.3.2, no `coro` in std or the example repositories outside docs and tests, and LH-4's corpus is its only user | The census, re-run |
| (d) | Nothing I can foresee. A parameter-count form now also collides with `gen`'s `io : Io` | — |
| Stronger (a) | Arm X under 3% wrong heads with the draft pack entry; arm C at or above arm S with 0.5 of the lines | The same runs |

The first half of the verdict (a generator keeps its own word) rests on design arguments and on F1–F2, and would survive every row above except the first. The second half (ship `coro` in 0.3) rests on *Judgment* and on a model that proves soundness, not usability. If lane time runs short before the freeze, `coro` is the piece to move, and moving it is cheap: it is additive and Yo has no users to break.

## Found while reading

`plans/ROADMAP.md` on `origin/develop` `30e942a90` carries a leftover diff3 conflict marker at line 28 (`||||||| parent of 1c485f9a8 …`) followed by a second, stale copy of the v0.2.87 row. `tree-hygiene` looks for `<<<<<<<` only, so it passed. Not edited here; it needs a one-line docs fix and the hygiene check should also match `|||||||`.

## Probes

`v106-probes/` (the coordinator's directory, not this repository):

| File | Shape | Result |
| --- | --- | --- |
| `a1_explicit_adapter.yo` | The `Coroutine` trait and state as plain Yo, a hand-written `Coroutine(unit)`, `FromCoroutine(C)` with a done flag and a generic `Iterator` impl, `for` over it, three `next` calls past the end | `yo 0.2.86`: checks, compiles at `--optimize 2`, prints `10`, `true false false`, `12 16` |
| `m1_adapter_model.c`, `run_m1.sh`, `m1.out` | One filtered sequence as a hand-written iterator, a `gen` step, and a coroutine step under an adapter; three inlining settings; gcc and clang at `-O2`; callgrind instruction counts at N and at 0 | F8's table |

## Maintainer summary

Keep both words. A generator's body is a coroutine's body with nothing coming in and nothing returned, and the compiler already builds it once. But the value a `gen` makes and the value a `coro` makes speak different protocols: an iterator ends quietly and works with `for` and every adapter, a coroutine takes a value at each step, returns a result, and must not be resumed after it. `Iterator` is in the language either way, so dropping `gen` would not remove a concept; every generator would be written as a coroutine plus a bridge, which is longer, loses `try` in the body, is harder to verify and cannot become an async generator. The measured evidence for `gen` is as good as it gets: 179 of 180 first attempts, two thirds of the lines, and no error caused by its form. If Yo wanted fewer concepts, the one to drop would be `coro`, not `gen`; I would keep it (72%), because the body is already built for it, lexical handlers depend on it, and it turns protocol state machines into straight-line code the verifier can read. That half has no eval yet, so I add two cheap eval arms to the coroutine build: one that measures whether models confuse the two words, and one that measures the coroutine-plus-bridge form directly. Nothing in G-1b needs to change, no roadmap row moves, and the docs and the pack should present one concept, "a body that suspends at `yield`", with one rule: values only out is `gen`; a value in at each step or a final result is `coro`.
