# VERDICTS-103 — FX1 (`derive(E, From(A, B))`) against the closed derive list (Fable 5.2, 2026-12-09)

Status: decided. Adopted by the coordinator on 2026-12-09: B as ruled (no `From` derive; FX1 is the written one-statement `impl` and a complete E0935 line, FX1-a in v0.2.87; FX1-b landed in v0.2.89 in two halves — the blanket `AnyError` impl (beside the six per-enum ones, which the fixed compiler does not report as overlapping) with E0935's `AnyError` repair naming the `Error` + `Clone` bounds instead of a boxing line, plus the witness-member fix it needs; the six per-enum impls were deleted in v0.2.90, on the v0.2.89 seed that carries the witness-member fix). The plan edits of §7 are applied in `plans/backlog/EFFECT_TS_ADOPTION_CANDIDATES.md` and `plans/ROADMAP.md`; §3 item 3 is `issues/questions/2026-12-09-should-std-type-the-http-and-tls-errors.md`. The text below is the consultation as delivered. It re-decides the *form* of FX1 (`plans/backlog/EFFECT_TS_ADOPTION_CANDIDATES.md` §3, §7 Q1), which the maintainer adopted on 2026-12-09. FX1's goal stands. Nothing in `REMOVE_MACROS` or VERDICTS-99 changes.

Question: FX1 was prototyped as a std `derive_rule`. RM-3 deletes `derive_rule` in v0.2.87 and D7 closes the builtin list at seven traits. Does `From` become an eighth builtin (A), does FX1 become the written impl plus a better E0935 (B), does it wait for shape forms (C), or something else (D)?

Fact base: `origin/develop` `13eb199ee` (seed v0.2.85). Probes ran on a develop-built binary (the `v87-fx` worktree's, at that commit with a docs-only diff) with the tree's `std`; sources in `~/Workspace/Yo-wt/v0273/fable/v103-probes/`. Labels: **measured** (run or counted today), **read**, **estimated**.

## 1. Ruling

**B, sharpened. No `From` derive. FX1 ships in v0.2.87 as the written impl, taught in one place and printed whole by E0935.**

| # | Part | Ruling | Confidence |
| --- | --- | --- | --- |
| 1 | `From` as an eighth builtin derive (A) | **No.** It fails the test that put the seven on the list (§2), and it would save about four lines in std (§3) | 80% |
| 2 | A in v0.2.87 specifically | **No**, even if part 1 is overruled. RM-3 rewrites `builtins/derive.yo` in that release and the release already carries ten items. The earliest sound slot is v0.2.88 (Generation A), with std using it from v0.2.89 | 90% |
| 3 | Shape forms (C) | **Cannot express it.** A form is the body of a written impl; it declares nothing. One impl per listed type is a declaration per type (§4) | 90% |
| 4 | The written form FX1 teaches | One `impl` statement that lists every conversion. It compiles and runs today (`q2`). No new surface | 85% |
| 5 | E0935 | When the destination enum has exactly one variant whose payload is one field of the operand's error type, the help prints the complete impl line. This is the whole compiler change | 85% |
| 6 | `yo fix` writes the impl (D) | **Not now.** M-4 stands ("no `yo fix --write-impl`"). Unlike `--generic-bounds`, the fix is not forced: the other repair is `map_err` at the call, and the impl belongs in the enum's module, which may be another file or package | 70% |
| 7 | FX1 Q1's second half, the blanket `AnyError` impl after the matcher fix | **Stands, one release later than Q1 said** (std in v0.2.89: it needs a seed with the fix, §5). It is where std's hand-written conversions actually go away: six of the eight (§3) | 80% |

**The decisive reason.** VERDICTS-99 kept `derive` because a derived impl "states that no body exists: no per-field decision a writer can get wrong and a reader must check", and it unscheduled RF-2 as "the piece that is paid for convenience alone". A written `From` impl for a wrapper variant is one line whose only decision, which variant, is checked by the type of the payload (`q5`: E0601) and re-checked when the variant changes (`q7`: E0603). A missing one is E0935 at the `try`. Nothing about it is silent. So `derive(E, From(A, B))` is paid for convenience alone, and the measured convenience is small.

**This reverses my own FX1 recommendation of 2026-12-03, and says why.** FX1 was costed as "S, std, 60 lines, no compiler change". That price existed only while `derive_rule` did. After RM-3 the same feature is a compiler generator, a derive-only argument form, an eighth entry on a list closed three days ago, and a seed split. FX1's own text named what would decide it: "a count on the merged E-3". The count is in §3 and it does not support the derive.

## 2. VERDICTS-99's reasons, applied

A trait is on the list when all three hold (read from VERDICTS-99 §1, §4.1, §4.2, §4.4):

| Test | The seven | `Error(arms)` (left the list) | JSON (left the list) | `From(A, B)` |
| --- | --- | --- | --- | --- |
| (i) The body is fixed by the type's shape; nothing is written at the site | Yes | No: the arms are the body | Yes | Half: the body is fixed once the sources are listed; the list is written at the site |
| (ii) The written impl is in the silent class, or cannot be written at all (`Copy`) | Yes for `Eq`, `Hash`, `Ord`, `Debug`; `Copy` cannot be written; `Clone` and `Default` ride with them | No: caught (E0607, E0626) | `ToJson` silent, `FromJson` caught | **No: caught** (`q5`, `q7`, E0935) |
| (iii) A language-level trait with use at scale | Yes (1,631 uses) | 29 uses | 6 uses; a data format | A prelude trait; **1** derivable site in std today |

- **Inside or outside the reasons for dropping `Error` and JSON?** Outside the reason for `Error` in one respect (no format strings, no implicit binders) and inside it in the one that decided: "the written form is … in the caught class". Outside the reason for JSON (it is not a library's trait).
- **Inside or outside the reason for keeping the seven?** Outside. That reason is test (ii), and `From` fails it.
- **`From(A, B)` is a derive-only spelling.** `From` takes one argument, so `From(ParseError, NetError)` is not a trait application; `derive` would have to read it before evaluating it. That is the kind of special form D11 was, and D11 is void. (If part 1 is overruled, the spelling should be `derive(E, From(A), From(B))`: each argument a real trait, as `Eq(P)` is. Confidence 65%.)
- **D7 does allow additions** ("a compiler change with a plan"), so A is not forbidden. It is refused on merit. The three tests above are the admission rule I recommend for the next request.

**The verifier is neutral.** The generated body and the written body are the same constructor call. `yo verify` on the written form lists the same four functions it would list for a derived one, and `run` is `outside-subset` for an unrelated reason (a `&str` parameter) (`q2`, measured; no Z3 on this box, so no obligation was discharged). A derived `From` has no law a written one lacks.

**What models write.** A model trained on Rust writes `impl From<X> for Y` by reflex; Rust's std has no `From` derive for enums, and the ecosystem's form is an attribute on the variant, which Yo has no syntax for (*from memory*). No model will guess `derive(E, From(A, B))` unless the pack teaches it, while E0935 already names the repair at the failing `try`. The loop "the compiler reports, the model fixes" works here today and costs one line per source. Making E0935 print that line whole (part 5) improves the loop more than a derive does, because it reaches code that never read the pack.

## 3. Measured need

| What | Count | Label |
| --- | --- | --- |
| std signatures returning `Result(_, AnyError)` | **27**, in 5 files: `http/client.yo` 12, `http/server.yo` 6, `crypto/tls.yo` 5, `fs/file.yo` 2, `http/wire.yo` 2 (FX1 predicted 44 from the E-3 branch) | measured (`census.py`) |
| Of those, the body `try`s **two or more typed enums** | **2**: `_connect` (`http/client.yo:614`) and `TlsStream.connect` (`crypto/tls.yo:258`), both `NetError` and `IoError` | read; three of the four sites confirmed by deleting one `impl(AnyError, From(X))` and reading E0935 |
| The body crosses a second enum by boxing its own error by hand (`dyn(Box.new(HttpError.…))`) | 4 more: `_prepare`, `_fetch_once`, `_fetch_follow`, `_fetch_deadline` | read |
| Only one typed enum reaches the body (3 of them also pass an `AnyError` on) | 13. Ten of these need no `From` at all to be typed (`IoError` or `UrlError` throughout) | read |
| Pass an `AnyError` on, or only build one | 8 | read |
| Hand-written error-to-error `From` impls in std | **8**: six `impl(AnyError, From(X)(from : (e -> dyn(Box.new(e)))))` (`UrlError`, `EncodingError`, `JsonError`, `CryptoError`, `IoError`, `NetError`), one three-arm `AnyError` from `_TlsIoError`, one wrapper (`_TlsIoError` from `IoError`, `crypto/tls.yo:209`) | measured |
| Of the 8, what FX1's rule could derive | **1** | measured |
| Variants in std whose one field is an error type (FX1's required shape) | 1, private (`_TlsIoError.Socket`). Public: 0. std's error enums carry `String` messages (`HttpError.ConnectionFailed(msg)`, `TlsError.Io(detail)`) | measured (`errenums.py`) |
| `src/` | 920 `Result(_, AnyError)` signatures, no typed error enum, and E-3's rule is "`src/` takes `AnyError`". Never a consumer | measured; read |
| Elsewhere | `tests/try.test.yo:67` (one wrapper), `ERROR_HANDLING.md` (one wrapper, one boxing, per language); `yo explain E0935`'s own example is not a wrapper (`_e -> ConfigError.BadNumber`) | measured |

What the numbers say:

1. **`From` lines are not what sent std to `AnyError`.** std wrote six one-line `From` impls into `AnyError` by hand. A typed wrapper costs the same line. What `AnyError` saved was declaring the composite enum, its `Display` match (a written impl after RM-3) and the public API decision. A derive removes none of those.
2. **If the whole HTTP and TLS stack were typed tomorrow**, it needs two composite enums and about six wrapper lines (TLS over `NetError` and `IoError`; the client over `UrlError`, `NetError`, `IoError`, `TlsError`). `TimeoutError` to `HttpError.Timeout` is not a wrapper and stays written. The derive would turn six lines into two. That is std's whole benefit (estimated).
3. **Half of the 27 are `AnyError` with one enum underneath.** Typing them is an E-3 follow-up that needs no conversion. That follow-up, and item 2, are a std API question for the P-2 lane, not part of FX1; I recommend filing it in `issues/questions/` so the count in §6 has a date.

## 4. The options

| | A. Eighth builtin | **B. Written impl, E0935 prints it** | C. Shape forms | D. `yo fix` writes it |
| --- | --- | --- | --- | --- |
| Compiler | About +150 to +200 in `builtins/derive.yo`: a generator that emits N impls from one argument, the argument form, four diagnostics (no variant holds S, two do, a multi-field variant, a generic enum) (estimated) | About +40 in `builtins/try.yo` (estimated) | Not expressible: forms "cannot … generate declarations" (`EXTENSIBLE_DERIVE` §3). A form for the body would be longer than `.Parse(e)` | A fix that inserts a top-level impl into the enum's module |
| Seed | Generation A, then std one release later | None: std does not change | n/a | None |
| Plans touched | D7, D8, §3.3 and the status line of `REMOVE_MACROS`; `EXTENSIBLE_DERIVE` item 5; ROADMAP; `DERIVE_TRAITS` both languages | FX1's section and one ROADMAP line | n/a | M-4 reversed |
| Per composite enum | 1 line | 1 statement, N short clauses | n/a | as B, typed by the tool |
| Can be wrong silently | No | No (`q5`, `q7`) | n/a | The choice "absorb" over "map at the call" is made by a tool |

The written form, measured (`q2`: checks, compiles, prints `error: net: network down` and `error: parse: empty input`; `yo fmt` keeps it on one line):

```yo ignore
AppError :: enum(Parse(e : ParseError), Net(e : NetError), Timeout);
impl(AppError, From(ParseError)(from : (e -> .Parse(e))), From(NetError)(from : (e -> .Net(e))));
```

It answers Q1's reason for a list ("the list is where a reader looks"): the statement is the list. A variant constructor is not a function value (`q3`: E0602, "member `from` has type Type"), so `from : AppError.Parse` is not available; I do not recommend adding it for this.

## 5. Scope and stage plan

**FX1-a, v0.2.87, one PR on the `v0287/fx1-fx6` lane, size S, no seed gate, no Generation split.** It touches neither `builtins/derive.yo` nor std, so it does not meet RM-3, GCM-3, E-6c-2, G-1, AFA-8 or C0.

1. `src/evaluator/builtins/try.yo`, `_require_from`: when `dst` is an enum and exactly one variant has a one-field payload of type `src`, the message carries the full line, `impl(AppError, From(ParseError)(from : (e -> .Parse(e))));`. With no such variant it keeps today's skeleton and adds "or give `AppError` a variant that holds a `ParseError`". With two, today's text. For an `AnyError` destination it prints the boxing line (until FX1-b).
2. `src/diagnostics-registry.yo`: `yo explain E0935` in both languages leads with the wrapper enum and the one-statement impl; the non-wrapper example stays second.
3. `docs/en-US/ERROR_HANDLING.md` and `docs/zh-CN/ERROR_HANDLING.md`: a section "One error enum over several": the wrapper variants, the one-statement impl, a `match` that handles one member and passes the rest on, and the flattening line of FX1 §1.1, `try(try(io.await(timeout(f, d, io))))`. Examples use written `Display` impls, so they are valid before and after RM-3.
4. `pack/context.md`: one line with the statement above.
5. Tests: `tests/try.test.yo` gains a two-source enum written as one `impl`; the E0935 cli-case golden is re-recorded after reading its diff; `scripts/check-embedded-yo.sh`.
6. The open S2 the lane filed (`issues/fixed/2026-12-09-an-enum-with-two-from-impls-rejects-e-from-as-an-unknown-variant.md`) is fixed in this lane, as its own PR: the docs now teach exactly the shape that trips it (`AppError.from(e)` on a two-`From` enum).
7. Plan edits (§7).

Tier 1 for FX1-a: `yo build --std-path ./std`, both checks, `tests/try.test.yo`, the internal tests that name `_require_from` or E0935, `scripts/cli-diff-test.sh`, fmt, `scripts/check-issue-refs.sh`.

**FX1-b, after the matcher fix that lands beside G-2 in v0.2.88 (Q1's second half, with its seed made explicit).** The blanket `impl(generic(E : Type), where(E <: (Error, Clone)), AnyError, From(E)(…))` in `std/error.yo`; the six per-enum `AnyError` impls and E0935's boxing line are deleted. It depends on `issues/fixed/2026-12-01-a-generic-impl-never-matches-when-the-receiver-does-not-bind-a-trait-argument.md`. **It has a seed gate that Q1 did not state:** stage 1 is the seed compiling the tree's std, and a seed without the matcher fix accepts the blanket impl but `try` does not find it (FX1's `p6b`), so std cannot drop the per-enum impls until `SEED_VERSION` carries the fix. The fix is Generation A in v0.2.88; FX1-b's std edit is v0.2.89. Adding the blanket impl one release early beside the six is possible only if the fixed compiler does not report the pair as overlapping impls (*verify* in the PR; if it does, both halves go in v0.2.89).

**Not in the lane:** any `derive` entry; a `yo fix`; `from : AppError.Parse`; typing the HTTP and TLS stack (filed as a question, §3 item 3).

**RM-3 owes this nothing new.** Its coded "write the `impl`" error for a trait outside the list already covers `derive(E, From(…))`, which today is the uncoded "trait 'From' does not have a derive rule" (`q4`).

## 6. What would change this ruling

Toward A (a builtin, spelled `derive(E, From(A), From(B))`, Generation A in the release it lands, never in v0.2.87):

- **A count.** Thirty or more wrapper-shaped `From` impls across std and the example repositories, or ten enums with three or more wrapper sources each. Today: 1 in std, 1 in tests, 1 in the docs.
- **An authorship eval.** On a task where one function crosses two typed enums, models given the pack of FX1-a fall to `AnyError` or to `map_err` chains at least 15 points more often than with a derive available. One row in an eval that already runs (LH-E's harness); no new harness.
- **A silent class.** A written `From` line that type-checks and picks a variant a derive would have refused or chosen differently. None exists today: the only ambiguous case is two variants holding the same type, and FX1's rule rejects that too.

Toward D (`yo fix`): the eval above shows models repair E0935 wrongly or slowly even with the line printed. Then the fix applies exactly the printed line, only in the unique-variant case and only when the enum is in the file being fixed.

Toward C: nothing. If RF-2 is ever reopened for another trait, `From` still does not fit it (RF-2 derives one impl of one trait from a type's fields).

## 7. Plan edits (FX1-a's PR)

| Document | Edit |
| --- | --- |
| `EFFECT_TS_ADOPTION_CANDIDATES.md` status line | "FX1 adopted 2026-12-09; its form re-decided by VERDICTS-103: the written one-statement `impl` and a complete E0935 line, no `derive`" (replacing "held … awaits a coordinator ruling") |
| §0 table, row FX1 | Title "An error enum over several: one `impl` lists the conversions, and E0935 prints the line"; size "S, diagnostics and docs"; release v0.2.87 |
| §3 FX1 | "Proposed" becomes the written form of §4 here; the `__derive_from` probe `p5` is kept as the record of the superseded form; "Where it lands" and "Cost" per §5; the measured counts of §3 replace the branch counts |
| §1.1 | "FX1 writes the impls" becomes "FX1 teaches the one statement that holds them" |
| §7 Q1 | Answered: "the sources are listed, in a written `impl`; no derive (VERDICTS-103). The blanket `AnyError` impl stands, in v0.2.89" |
| `ROADMAP.md`, v0.2.87 row | "FX1 (E0935 prints the conversion; the docs teach one error enum over several; no derive)" replacing "held for its form"; v0.2.89 row gains "FX1-b (the blanket `AnyError` impl, on the seed that carries the matcher fix)" |
| `REMOVE_MACROS.md`, `EXTENSIBLE_DERIVE.md` | No edit. Optional, one sentence under D7: the three admission tests of §2 here |

## 8. Probe log

Binary: the `v87-fx` worktree's develop build, copied to `v103-probes/yo-dev` (`yo 0.2.85`, tree `13eb199ee`); `--std-path` the tree's std exported from `origin/develop`.

| Probe | Question | Result |
| --- | --- | --- |
| `q1` | Two written `From` impls on `AppError`, FX1's example with written `Display` impls | Checks, compiles, prints `error: net: network down`, `error: parse: empty input` |
| `q2` | The same as one statement, `impl(AppError, From(ParseError)(…), From(NetError)(…))` | The same output; `yo fmt` leaves it on one line |
| `q3` | `from : AppError.Parse` (a variant constructor as the member) | E0602: member "from" has type Type |
| `q4` | `derive(AppError, From(ParseError, NetError))` on develop | Uncoded: "trait 'From' does not have a derive rule. Use derive_rule() to register one." |
| `q5` | A written impl that names the wrong variant (`From(ParseError)` building `.Net(e)`) | E0601 at the argument: expected `NetError`, given `ParseError` |
| `q6` | No impl | E0935 at the first `try`, with the skeleton `impl(AppError, From(ParseError)(from : (e -> …)))` |
| `q7` | `q2` after `Parse` gains a second field | E0603 at the written `.Parse(e)`: Missing field "at" |
| `q2` under `yo verify --format json` | What the verifier sees | 4 functions (the `From` bodies are not listed): 1 `ok`, 3 `outside-subset`; no Z3 on this box |
| `census.py` | `Result(…, AnyError)` in std, multi-line aware, comments stripped | 27 in 5 files |
| `errenums.py` | Error types in std and variants whose one field is an error type | 21 error types besides `Context`; 1 such variant (`_TlsIoError.Socket`) |
| std with all seven `impl(AnyError, From(X))` deleted, `yo check` | Which `try` sites convert a typed error into `AnyError` | One E0935 per module (the check stops at a module's first error): `fs/file.yo` `IoError`, `http/server.yo` `IoError`, `crypto/tls.yo` `NetError`. 189 of 197 files pass; the 8 that fail are those three, `http/client.yo` and four that import them. So no std body outside the HTTP, TLS and `fs/file` modules converts a typed error into `AnyError`, and `JsonError`, `EncodingError` and `CryptoError` are converted nowhere in std |
| std with only `From(IoError)` deleted; with only `From(NetError)` deleted and the TLS site patched | Do the two `connect` bodies try both enums? | `crypto/tls.yo:270` `IoError` after `:262` `NetError`, one body; `http/client.yo:624` `NetError` (its `:632` `TcpStream.connect` is `IoError` by signature, read) |

Not measured: the per-function classes of §3 beyond those sites (read from the 27 bodies); the builtin's size under A (estimated from the seven generators, about 150 lines each with the shared walker); the eval of §6.
