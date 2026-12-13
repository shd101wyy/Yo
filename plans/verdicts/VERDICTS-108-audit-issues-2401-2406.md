# VERDICTS-108 — the six audit issues #2401–#2406: record spread, tail `recur`, `caller_location()`, lending iterators, the std remainder, doc debt (Fable 5.2, 2026-12-11)

Status: adopted by the maintainer 2026-12-11. The plan and issue edits of §8 are applied in the PRs of lane `docs108` (the `issues/` docs, `plans/backlog/*`, `plans/reference/TYPE_REFLECTION.md`, `docs/*/FUNCTIONS.md`, `plans/ROADMAP.md`); the code work (§2.4, §4.4, §5.3, §6.4) is on the ROADMAP rows it names. The probes (`v108-probes/`) stay in the coordinator's directory, not in this repository; the reproducers §8 names are copied into `issues/repros/`. The text below is the consultation as delivered, except that two issue-doc paths are written as they stand in the tree (the `TYPE_REFLECTION` doc is already in `issues/fixed/`; the #2401 doc is filed by the lane that fixes it).

Question: an audit agent opened GitHub issues #2401–#2406 against `origin/develop` `30e942a9`. The maintainer asked for a decision on each, and specifically on #2401: "should we just remove the record spread, or implement it?"

Fact base: `origin/develop` `bf1505a0f`; seed `yo` 0.2.86; probes ran on the stage-1 binary of `~/Workspace/Yo-wt/v87-e6c2` (tip `93f05bf02`; `git diff 93f05bf02 origin/develop -- src std` is empty, so its compiler and std are develop's) with `--std-path` set to that tree's `std`. Probe files are in `~/Workspace/Yo-wt/v0273/fable/v108-probes/`. Every fact is labelled **measured** (a probe or a grep ran), **read** (a file on `origin/develop`), **estimated**, or **from memory**.

## 1. Rulings

| Issue | Ruling | Confidence | Release | Size |
| --- | --- | --- | --- | --- |
| #2401 record spread | **Remove it.** A spread in a record value or a constructor call is a coded error, E0012, whose text gives the replacement: move the value, assign the fields that change. The silent acceptance is an S2 bug, fixed in the same PR | 85% | v0.2.88 | S |
| #2402 tail `recur` → jump | **Not as proposed, and not in 0.3.** A jump chosen by position is implicit. Reopen after 0.3 only if the SICP port is taken up, and then as a form that is an error where it cannot jump. One doc sentence is corrected now | 75% | post-0.3 (docs fix v0.2.88) | S now, M later |
| #2403 `source_location()` / `caller_location()` | **Accept, two builtins** (J3's split). `caller_location()` is legal only as the `?=` default of a `SourceLocation` parameter. The compiler half in v0.2.88, std's adoption in v0.2.89, which closes the panic-site S3 before the freeze | 80% design, 65% schedule | v0.2.88 + v0.2.89 | M |
| #2404 lending iterators | **The E0901 is a bug, S3.** File it. Its fix merges alone only if the E0911 negative test passes with it; otherwise it is P7's first step. **P7 is post-0.3.** A second P7 prerequisite is recorded (§5) | 80% | issue doc now; P7 post-0.3 | S doc, L for P7 |
| #2405 std remainder | **`split_at_mut` first** (the only row safe code cannot write), then five convenience rows; `BTreeSet` after; eight rows never or on demand. `split_at_mut` needs a codegen bug fixed first (new, S2) | 75% | v0.2.89 – v0.2.90, additive after | S per row, M for `BTreeSet` |
| #2406 doc debt | **Accept as one mechanical docs lane**, with four scope rules (§7). Two real design questions are inside it: Z1 (`defer`/`errdefer`) and Z2 (error return traces) are "adopt with `try`", `try` landed in v0.2.83, and neither is scheduled | 85% | v0.2.88 – v0.2.89, docs-only | M |

## 2. #2401 — the record spread

### 2.1 Facts

| # | Fact | Label |
| --- | --- | --- |
| A1 | `.{ y : i32(9), ...base }` and `P(y : i32(9), ...base)` are E0008 (paren-less call) at `base` | measured (`spread1.yo`, `spread2.yo`) |
| A2 | `q := .{ ... };` passes `yo check` with only an unused-variable warning. The record has one field named `...` | measured (`spread3.yo`, `spread10.yo`) |
| A3 | `.{ ...(base), y : i32(9) }` passes `yo check` and builds a record with the fields `__field_…_n0` and `y`; `base` is not consumed. `yo compile` of a file holding A2 and A3 then fails with E1301 (internal compiler error, untranspiled expression) | measured (`spread4.yo`, `spread10.yo`) |
| A4 | `P(...(base))` is E0601 "Expected i32, Given unit"; `P(y : i32(9), ...(base))` is the uncoded "Type member "y" is already implemented."; `(q : P) = .{ ... }` is the uncoded "Failed to find "..." in the type." | measured (`spread5.yo`, `spread7.yo`, `spread8.yo`) |
| A5 | `x := ...;` and `z := ...(i32(3));` are both `unit`, silently | measured (`dots1.yo`, `dots2.yo`) |
| A6 | The retired TypeScript compiler had a JS-style spread arm in `anonymous-struct.ts` and it is commented out: "NOTE: I disabled it for now. Because it's hard to handle linear value in anonymous struct." The self-hosted compiler never had one. The grammar line is a fossil; `BRACE_BLOCKS.md` and VERDICTS-47 copied "spelled exactly as today" without a probe | read (`src-attic-final:src/evaluator/values/anonymous-struct.ts:74`) |
| A7 | Struct field defaults exist and work: `Cfg :: struct((port : i32) ?= i32(8080), …)`, then `Cfg(name : …)` and `(d : Cfg) = .{ name : … }` fill the rest. A default must be compile-time known (E1105). std's build artifacts use this ("like Zig's options pattern", `docs/en-US/BUILD_SYSTEM.md:104`) | measured (`fdef1.yo`), read |
| A8 | `mut(e) := d; e.port = i32(7);` works: the whole value moves, one field is overwritten and its old value dropped at the assignment | measured (`fdef2.yo`) |
| A9 | The same update in expression position is a block: `take({ mut(c) := base; c.port = i32(40); c })` | measured (`upd1.yo`, prints 42) |
| A10 | The same update of a compile-time constant is a `-> comptime(Cfg)` function with a `::` local | measured (`upd3.yo`) |
| A11 | A type that implements `Drop` cannot be destructured by value (E0901: "moving its fields out would skip its destructor"), so a spread could not take one as its base. Move-and-assign works on it | measured (`upd4.yo`, `upd5.yo`) |
| A12 | Rebuilding with one field from the base, `Cfg(port : 9, name : base.name)`, is E0901 with the text "Move the whole value instead" | measured (`upd2.yo`) |
| A13 | In-tree demand: 766 `f : base.f` lines in `src/`, 57 in `std/`. The largest runs (`copy_eval_context`, 34 fields; `register_static_library` and its two siblings, 21 fields each; `build-runner.yo:702`, 17) copy from a `&` borrow with a per-field `.clone()`. A spread cannot take a borrowed base either; with `Clone` they are `mut(a) := artifact.clone(); a.kind = K;` | measured (grep), read |
| A14 | The only live value-side uses of `...(x)` in `std/`, `src/` and `tests/` are `export(...(m))` barrels | measured (grep) |

### 2.2 Options

| Rank | Option | For | Against | Confidence it is right |
| --- | --- | --- | --- | --- |
| 1 | **Remove; E0012 names the replacement** | Every case a spread serves has a form today (A7–A10), and that form also covers `Drop` types (A11). One way to write an update (DM-4). The repair is one step from the diagnostic. S | A model coming from Rust or JS writes a spread first and pays one check round | 85% |
| 2 | Implement Rust's form, same nominal type only, `P(x : 1, ...(base))` last position | An expression with no `mut`. L5's stated motive | See 2.3: eight sub-decisions, each a failure mode. A second way to write A8. M to L. The TS implementation was abandoned on exactly the move semantics (A6) | 12% |
| 3 | Implement JS's form too, `.{ ...(base), z : 3 }` widening an anonymous record | Familiar | Order-dependent override, type-level row extension, no in-tree use | 3% |

### 2.3 Why not implement

L5's case is "configs and builders with `S.default()`" and "the one place the no-partial-move rule hurts". Both are already answered. A config's constant defaults are field defaults (A7); a non-constant default is `Default` and an assignment. The partial-move rule is answered by moving the whole value (A8), which the compiler's own error already says (A12).

What a spread would add is one thing: the update as an expression with no `mut` binding. Against that, it needs all of these decided and tested:

1. Spelling. `...base` is a paren-less operator call (E0008); the rule-conforming spelling is `...(base)`, which no model guesses.
2. Position. JS puts it first and later fields win; Rust puts it last.
3. A hidden drop. `base` is consumed whole (decision 19), so the fields the literal overrides are dropped at the spread, with no token naming them. In A8 the drop is at a visible assignment.
4. Private fields. The binder `{ ... }` is already rejected on a type with a private field (`DATA_TYPES.md:492`); the value spread needs the same rule, which is the Rust trap that breaks `..Default::default()` outside the defining module.
5. `Drop` types are excluded (A11), so the idiom fails on a subset of types and the user must learn which.
6. Precedence of a field default against the base.
7. Enum variant constructors, comptime structs, a `&` base.
8. `yo fmt`, the LSP, the verifier's encoding, both doc languages, the pack.

Explicit over implicit decides it: A8 states the move, the overwrite and the drop as three visible things.

### 2.4 Decision and work list

**E0012 "record spread".** A `...` in a record value or in a call's argument list is an error. Message: "Yo has no record spread. Move the value and assign the fields that change: `mut(q) := base; q.x = …;`". `yo explain E0012` shows the four forms:

```yo
P :: struct(x : i32, y : i32);
bump :: (fn(base : P) -> P)({
  mut(q) := base;
  q.x = i32(1);
  q
});
```

and in its prose: keep the original with `base.clone()`; in an argument, the block of A9; for a constant, A10; for defaults, a field default `(port : i32) ?= i32(8080)` or `Default`.

Observable behaviour after the fix:

| Input | Today | After |
| --- | --- | --- |
| `.{ ... }` | accepted, field named `...` | E0012 |
| `.{ ...(base), x : 1 }` | accepted, synthetic field; ICE at compile | E0012 |
| `.{ x : 1, ...base }` | E0008 | E0012 |
| `P(...)`, `P(...(base))`, `P(x : 1, ...(base))` | E0601 / uncoded | E0012 |
| `P(x : 1, ...base)` | E0008 | E0012 when the callee is a type; E0008 otherwise is acceptable |
| `{ ... } := c`, `{ ... } :: import("m")`, `export(...(m))`, the `{ ... }` placeholder block | accepted | unchanged |

Work list (one PR, v0.2.88):

- `src/diagnostics.yo` (`E_RECORD_SPREAD :: "E0012"`), `src/diagnostics-registry.yo` (en and zh-CN summary and explain text).
- `src/parser.yo`: `is_valid_struct_field_arg` is shared by the record value and the binder. In the `.{` path (`dot_before.is_some()`, near line 1521) a field that is the `...` atom or a `...(e)` call is E0012; a `...` followed by a paren-less operand inside `.{` is E0012 before E0008 fires.
- `src/evaluator/calls/type.yo` (struct and variant construction): an argument that is the `...` atom or a `...(e)` call is E0012, ahead of the "already implemented" and E0601 paths. `src/evaluator/values/anonymous-struct.yo`: the same guard, so no path builds a field from a `...`.
- A5 is a wider hole (`...` and `...(e)` are `unit` anywhere). In this PR: find the arm that gives them a value and restrict it to the `{ ... }` placeholder block; grep `docs/` first for runnable blocks that use `x := ...;`. If any exist, leave A5 for its own issue doc and say so under Deferred.
- Tests: `tests/brace-record-dot.test.yo` (evaluator-level cases through `comptime_expect_error`), one `tests/cli-cases/` case for the parse-level rows, one case in `tests/internal/parser.test.yo`.
- Docs: `docs/en-US/GRAMMAR.md:232-234` and `docs/zh-CN/GRAMMAR.md:219-220` (drop `'...' Expression` from `Field` and the prose); `docs/en-US/DATA_TYPES.md` and zh-CN gain a short "Changing some fields" paragraph with A8 (no narration of a removed form); `pack/context.md` one line for A8 beside the record example; `.github/instructions/yo-syntax.instructions.md:13` drops `.{ ...base, x : 1 }` and gains the E0012 line; `plans/reference/BRACE_BLOCKS.md:16` drops the form (a reference doc must be true). VERDICTS-47 is a record and stays.
- `plans/backlog/RUST_ADOPTION_CANDIDATES.md` L5: verdict "rejected, VERDICTS-108", and a row in its §5 standing rejections. `AGENTS.md` translation table: `.{ ...base, x : 1 }` in records → never implemented; `mut(q) := base; q.x = 1;` (E0012).
- ROADMAP: no line (a bug fix).

**Issue doc** (a bug): `2026-12-11-a-spread-in-a-record-value-is-accepted-and-builds-a-field-named-by-it.md` (in `issues/`, filed by the lane that fixes it), **Severity: S2** — `yo check` accepts `.{ ... }` and `.{ ...(base), x : 1 }` and builds a record with a field the program did not write; `yo compile` then fails with an internal error (A2, A3). Repro: `v108-probes/spread10.yo`. It moves to `issues/fixed/` in the fixing PR.

### 2.5 What would change my mind

- The evals corpus (AGENT_ONLY_POSITION A2, v0.3.1–v0.3.2) showing that after E0012 a model fails to reach A8 in one repair round in more than about 10% of config-update tasks.
- A site where A8–A10 cannot be written. None was found in `src/`, `std/` or the probes.

## 3. #2402 — a tail `recur` as a jump

### 3.1 Facts

| # | Fact | Label |
| --- | --- | --- |
| B1 | A drop-free tail `recur` to 60,000,000 at `--optimize 2` returns the right answer under gcc 14.3 and clang 21.1: the C compiler already makes the sibling call a jump. The same by name (`count_up(…)`) and inside an anonymous `fn` too | measured (`tail1.yo`, `tail2.yo`, `tail3.yo`, `tail5.yo`) |
| B2 | At `--optimize 0` the same programs exit 139 (stack exhaustion) | measured |
| B3 | With a `String` local and a moved `String` parameter in scope, the tail `recur` exits 139 at `--optimize 2` under both compilers: the drop runs after the call, so it is not a tail call in C | measured (`tail4.yo`) |
| B4 | The issue's "aborts with rc=138 at both -O0 and -O2" is `SICP_IN_YO.md` §5's number, not re-run by the audit. It is not reproduced for the drop-free shape on this box (B1). 138 is SIGBUS on macOS | measured, read |
| B5 | `recur` is not a loop marker today: `src/` has 825 `recur(` uses, most of them tree walks inside methods (`build-runner.yo:948`, `state-machine.yo:178`), in non-tail position | measured (grep), read |
| B6 | `KOTLIN_ADOPTION_CANDIDATES.md:592` already rules the shape if this reopens: "with Rust's explicit `become` as the model" | read |
| B7 | `docs/en-US/FUNCTIONS.md` says "`recur` is an ordinary call: no tail-call optimization is applied", which B1 shows is not what a user observes at `-O2` | read, measured |

### 3.2 Options

| Rank | Option | Confidence |
| --- | --- | --- |
| 1 | **Decline for 0.3; correct the doc sentence; reopen with the SICP port, as an explicit form** | 75% |
| 2 | Accept as proposed: a `recur` in tail position is a jump | 20% |
| 3 | General tail calls | under 5% |

### 3.3 Reasons

- The proposal makes one spelling mean two things by position. Whether a given `recur` is a jump would depend on its position and on whether a drop is pending (B3), and neither is visible at the call. A user who writes a tail loop gets a jump in tests and a crash in production when someone adds a `String` local. A guarantee needs an error where it cannot be kept, and an error needs a form that asks for the guarantee. That is `become` (B6), a new construct.
- With a drop pending there are two choices and both are bad: fall back silently to a call, or drop before the jump, which changes the observable drop order against an ordinary call.
- A loop already has one spelling, `while` and `for`. A tail-recursive loop is a second one (DM-4). There is no in-tree demand (B5), and the report is a synthetic measurement from a book-port plan that itself "does not propose landing it for the book alone".
- It is additive. A call that becomes a jump changes no accepted program's meaning, so nothing here has to be settled before the v0.2.90 freeze, and v0.2.88–v0.2.90 are full.

### 3.4 Work list

- v0.2.88, docs only: `docs/en-US/FUNCTIONS.md` "recur" and zh-CN. Replace the sentence with what is true: Yo guarantees no tail-call elimination for `recur` or any call; a loop that must run in constant stack is written `while`.
- `plans/backlog/SICP_IN_YO.md` §5 and `KOTLIN_ADOPTION_CANDIDATES.md` `tailrec` row: add B1–B3 (the measurement, corrected) and this ruling. If it reopens: an explicit form, an error in non-tail position and where a drop is pending, `io.async` lambdas excluded in the first cut.
- No `issues/` doc (not a bug; `-O0` stack exhaustion is a documented pitfall). No ROADMAP line.

### 3.5 What would change my mind

A program in `src/`, `std/` or an example repo that overflows on a tail self-call at `--optimize 2`, or the maintainer adopting the SICP port as a goal.

## 4. #2403 — `source_location()` and `caller_location()`

### 4.1 Facts

| # | Fact | Label |
| --- | --- | --- |
| C1 | `generate_panic` bakes the `__yo_panic` call's own token into the message (`src/codegen/exprs/panic.yo`, `ploc` and `rloc`). std's `panic` calls `__yo_panic` from one line, so every `panic` and `assert` names `std/assert.yo` | read |
| C2 | The S3 is open: `issues/fixed/2026-10-24-a-std-panic-reports-the-assert-site-not-the-callers.md`. Its "Fix direction" still says a default of `source_location()` "folded at the call site", which J3 corrected | read |
| C3 | A `?=` default is recorded once at the definition and must be compile-time known (E1105), so `?= source_location()` would be the helper's own line for every caller | read (`FUNCTIONS.md:155-158`, J3) |
| C4 | The design is already written: Z4 (shape), C6 (owner), J3 (the split, "legal only as a `?=` default … filled at each direct call"), K4 (the `assert` sketch). C6 was placed in v0.2.86 (`POST_VBD_PLAN.md:274`), did not ship, and is on no ROADMAP row | read |
| C5 | std calls `__yo_panic` directly at about 140 sites (32 in `array-list.yo`, 25 in `prelude.yo`), each naming its own std line | measured (grep) |
| C6 | A use of a new builtin in std fails the whole module under the seed, so std adopts one release after the compiler (AGENTS.md, "A new build builtin") | read |
| C7 | The panic text's path is the token's `module_path`: as typed for the entry file, `file:///abs/…` for a demand-loaded one | read (AGENTS.md pitfalls; the S3's quoted output) |

### 4.2 Options

| Rank | Option | Confidence |
| --- | --- | --- |
| 1 | **Two builtins**: `source_location()` is the site where it is written; `caller_location()` is legal only as the whole `?=` default of a `SourceLocation` parameter and is filled at each direct call that omits the argument | 80% |
| 2 | One builtin with a positional exception ("in a default it means the call site") | 10% |
| 3 | An implicit marker on the function (Rust's `#[track_caller]`) | 5% |
| 4 | Make `panic` and `assert` compiler builtins that bake the caller's token | 5% |

Option 2 gives one spelling two meanings and puts an exception in the default rule. Option 3 hides an argument. Option 4 fixes two functions and nothing a user writes. Option 1 is explicit at the one place a reader looks, the signature, and a wrapper forwards its own `loc` by passing it.

### 4.3 Decisions

1. `SourceLocation :: struct(file : &(str, static), line : u32, column : u32)` in the prelude, with `Copy`, `Clone`, `Eq`, `Debug`, and a `Display` that prints `file:line:column`. **No `function` field in the first cut** (70%): no consumer prints it, and its value in a closure or a specialization is its own question. It arrives with the first consumer that needs it (J1's call chain).
2. `caller_location()` anywhere but a `?=` default of a `SourceLocation` parameter is a coded error. It is a runtime parameter passed by value, never `comptime`, so a generic helper is not specialized per call site.
3. A call through a function value, an `Fn` slot or a `Dyn` passes `loc` explicitly: a function type carries no defaults. An operator trait's method (`Index`) cannot take the parameter, so an out-of-bounds subscript keeps naming a std line. That limit is accepted; the general answer is a call chain (J1, T5), not this.
4. `file` is one canonical spelling, the path relative to the package root (`std/…` for std; as typed for a manifest-less entry file), and the baked site of a direct `__yo_panic` uses the same helper (60%). Absolute paths make goldens and output machine-dependent (C7).
5. `__yo_panic(msg, loc)` is the two-argument form that prints `loc` and bakes nothing.

### 4.4 Work list

**Generation A, compiler, v0.2.88 (M):**

- `src/expr.yo` (`BF_SOURCE_LOCATION`, `BF_CALLER_LOCATION`), the evaluator builtin for `source_location()`, the default-recording path in `src/evaluator/types/function.yo` (a marker default, not an E1105 value), the fill at the three parameter-binding sites AGENTS.md lists, `src/codegen/exprs/panic.yo` (the two-argument form, the path helper), `std/prelude.yo` (`SourceLocation`: a plain struct needs no newer seed), the new E-code in the registry (en, zh-CN).
- Tests: `tests/comptime.test.yo` (file, line, column at a known site); a new `tests/caller-location.test.yo` (a helper reports its caller; a wrapper forwards; a generic helper; the misuse error; a call through an `Fn` slot needs the argument). The verdict authorizes that file.
- Docs: `docs/en-US/FUNCTIONS.md` default-parameter section and zh-CN; `pack/context.md`; `yo explain`.

**Generation B, std, v0.2.89 (S to M), after `SEED_VERSION` carries v0.2.88:**

- `std/assert.yo`: `panic`, `assert`, `assert_eq`, `assert_ne`, `assert_approx` take `(loc : SourceLocation) ?= caller_location()` and forward it. `Option` and `Result` `unwrap`/`expect` and their `_err` forms in the prelude the same way. `std/testing` and `std/log` if they print a site.
- The cli-case the S3 doc specifies (golden `(at <repro>:5:3)`) and the forwarding case; `scripts/cli-diff-test.sh` goldens re-read, since every panic text changes.
- The S3 doc moves to `issues/fixed/`. `src/codegen/c/allocator-debug.yo:38`'s note and ZIG_STYLE_ALLOCATORS A2 keep the allocation-site column as their own item, now unblocked.

**Plans and roadmap:** amend C6 in `COMPTIME_METAPROGRAMMING_AUDIT.md` (adopt J3, decisions 1–5, the two generations); fix the S3 doc's "Fix direction" paragraph now; ROADMAP v0.2.88 row gains "C6 Generation A (`source_location()`, `caller_location()`, `SourceLocation`)", v0.2.89 row "C6 Generation B (std's `panic`/`assert`/`unwrap` report the caller; closes the panic-site S3)". K4's `caller_source(p)` is a separate decision and is not adopted here.

No new `issues/` doc: the bug half already has one.

### 4.5 Why before the freeze

`panic` and `assert` are part of the 0.3 std surface and `std/assert.yo` calls them "stable in shape". A defaulted parameter is a signature change, so it belongs before v0.2.90. If v0.2.88 has no room, Generation A slips to v0.2.89 and Generation B lands in v0.2.90 or v0.3.1; the design does not change.

### 4.6 What would change my mind

A measured cost: if the by-value argument grows the stage-2 binary or `yo test ./tests` wall time by more than about 2%, pass `&(SourceLocation, static)` to a promoted constant instead (Rust's choice).

## 5. #2404 — lending iterators (P7)

### 5.1 Facts

| # | Fact | Label |
| --- | --- | --- |
| D1 | Declaring a trait member of kind `fn(Origin) -> Type` and supplying it in an `impl` both check clean | measured (`lend1.yo`) |
| D2 | Applying it, `Self.Item(p)` in the trait's own signature or `L.Item(p)` in a generic function's, is E0901, and the help says "give the type `derive(Origin, Copy, Clone)`" | measured (`lend2.yo`, `lend3.yo`) |
| D3 | A plain comptime function over `Origin` applied in a signature (`RefOf(p)`) checks clean, and a trait member of kind `fn(Type) -> Type` applied as `Self.Of(A)` checks clean. The gap is only an `Origin` argument to a trait-member projection: that path runs the move check on `p` as if it were a runtime value | measured (`lend4.yo`, `lend5.yo`) |
| D4 | The associated-type registry "is keyed by (type id, label) with no trait discrimination and takes the FIRST match" (`std/prelude.yo`, the `DoubleEndedIterator` and `FromIterator` comments; `FromIterator` names its member `Elem` to avoid the clash). P7's blanket impl gives every iterator both `Iterator.Item : Type` and `LendingIterator.Item : fn(Origin) -> Type` on one type id | read |
| D5 | P7 is "conditional (VERDICTS-58 decision 11)", post-VBD, on no ROADMAP row; no page under `docs/` promises origin-kinded trait members | read |

### 5.2 Decisions

- **It is a bug: S3.** A declaration is accepted and its only use is rejected with advice that cannot be followed (D2). It is not S2, because no shipped document says the form is supported (D5).
- **The fix may merge alone only with the negative.** Accepting `Self.Item(p)` is the step where a lending `next` first type-checks, and the property that makes it sound is P7's `lending-trait-two-items` row (two items of one `next` held at once is E0911). If that test passes with the D3 fix, the fix is an S filler for v0.2.89. If it does not, the fix is P7 Generation A's first commit and waits. A positive-only merge is how a soundness hole would ship.
- **P7 is post-0.3**, after async generators (v0.3.1–v0.3.2), with P6. It is additive: `Iterator` does not change, and `chunks`/`windows` returning views instead of copies is a change the project can make at any time (no external users).
- **A second prerequisite the issue missed (D4):** the blanket impl collides on the label `Item` under the first-match registry. P7 must either discriminate the registry by trait or name the member differently (`Lend`). Record it in P7's prerequisites column.

### 5.3 Work list

- Issue doc: `issues/2026-12-11-an-origin-argument-to-a-trait-member-type-constructor-is-move-checked-as-a-value.md`, **Severity: S3**, repro `v108-probes/lend2.yo` copied to `issues/repros/`, the verbatim E0901, the root cause as D3 narrows it (the projection-application argument check does not treat an `Origin` as the compile-time kind value it is, where the direct-call path does).
- `plans/backlog/BORROW_CHECKER_COMPLETENESS.md` P7: prerequisites gain "step 0: the issue above" and "the associated-type registry's first-match keying (D4)"; the two plan sentences the issue quotes (`REFERENCES_AND_ORIGINS.md:1145`, `RUST_REFERENCE_PATTERNS.md:599`) gain "for an inherent `next`".
- ROADMAP: lane A's "then scoped threads and lending iterators" becomes explicit: "after 0.3".
- When fixed: a positive test (the trait of D2 checks, an impl over `&mut [T]` windows runs) and the E0911 negative, in `tests/`.

### 5.4 What would change my mind

A std API in the 0.3 surface that cannot be made right later without the lending trait. None was found: every candidate (`chunks`, `windows`) can change after 0.3.

## 6. #2405 — the std iterator and container remainder

### 6.1 Facts

| # | Fact | Label |
| --- | --- | --- |
| E1 | Absent from `std/prelude.yo`: `unzip`, `rposition`, `try_fold`, `fuse`, `map_while`, `min_by`, `max_by`, `scan`, `cycle`, an iterator `dedup` | measured (grep) |
| E2 | The issue is wrong on two rows: `ArrayList.dedup` exists (`array-list.yo:1336`), and `HashMap.remove_entry` exists (`hash-map.yo:749`). `rotate_left`/`rotate_right` exist only on integers | measured (grep) |
| E3 | Absent: `dedup_by_key`, `dedup_by`, `splice`, `is_sorted`, `ArrayList` `rotate_*`, `HashMap.drain`, `split_at`, `split_at_mut`, `BTreeSet` | measured (grep, `ls std/collections`) |
| E4 | `[T]` has `len`, `is_empty`, `contains` and little else; `&mut [T]` exists and `ArrayList` lends one through `DerefMut` | read (`prelude.yo:7796`, `array-list.yo:1036`) |
| E5 | A user-level `split_at_mut(xs : &mut [T], mid) -> Tuple(&mut [T], &mut [T])` passes the borrow check today: both halves are live together, and a `push` on the owner while a half is live is E0911 | measured (`split1.yo`, `split2.yo`, `split3.yo`) |
| E6 | **New bug.** The same function fails in the C compiler: the tuple literal `(&mut a.*, &mut b.*)` over two raw slices emits `&((*__yo_v_a))` on a `__yo_slice_t` ("indirection requires pointer operand"). A tuple with one such element reproduces it. Binding the reborrows to locals first is E0912, so there is no workaround | measured (`split3.yo`, `tupref.yo`, `split4.yo`) |
| E7 | There is no `Try` trait; `try(expr)` is a builtin over `Result` and `Option`. A `for` body is not a closure, so `try` inside it leaves the enclosing function | read |
| E8 | Rust's `Iterator` has no `dedup`; that is `itertools` | from memory |
| E9 | The `Iterator` trait's doc says `next` returns "`None` when exhausted" and does not say what a later call returns | read (`prelude.yo:11153`) |

### 6.2 The criterion

A row earns a place by one of two tests: safe code cannot write it (an expressiveness gap), or a model reaches for it and then rewrites it as a loop. Every row is additive, so none is forced by the freeze; the order below is by value, and anything not done by v0.2.90 lands after 0.3 without a design change.

### 6.3 Rulings per row

| Order | Row | Ruling | Release |
| --- | --- | --- | --- |
| 1 | `[T].split_at_mut`, `[T].split_at` | **Add first.** The only row with no safe spelling. It does not wait for P6: it is useful alone (in-place algorithms), and P6's `scope-borrow-mut-disjoint` row then names a function that exists. Blocked by E6 | v0.2.89 |
| 2 | `min_by`, `max_by` | Add: they complete `min`/`max`/`*_by_key` | v0.2.89 – v0.2.90 |
| 3 | `unzip` | Add: pairs with `zip` | same |
| 4 | `ArrayList.dedup_by_key`, `dedup_by` | Add beside the existing `dedup` | same |
| 5 | `ArrayList.is_sorted`, `is_sorted_by` | Add: also a readable `requires`/`ensures` predicate | same |
| 6 | `HashMap.drain` | Add: parity with `ArrayList.drain` | same |
| 7 | `BTreeSet` | Add, as `HashSet` is to `HashMap`: a wrapper over `BTreeMap(K, unit)`. Deterministic order is what a compiler-like program wants. A new file `std/collections/btree-set.yo` plus its test and the `index.yo` export; this verdict authorizes it | v0.2.90 or v0.3.1 |
| — | `try_fold` | **Not now.** Without a `Try` abstraction it is `Result`-only (E7), and `for` with `try` in the body is the one spelling of a fallible fold | on a `Try` design |
| — | `cycle`, `rposition`, `ArrayList` `rotate_left`/`rotate_right` | On demand, after 0.3 | post-0.3 |
| — | iterator `dedup` | **Never.** Not in Rust's std (E8); `collect` then `ArrayList.dedup` | never |
| — | `fuse` | **Never.** State the contract instead: after `next` returns `.None`, every later call returns `.None` (70%; check std's adapters and `gen` satisfy it) | never; doc sentence v0.2.89 |
| — | `map_while`, `scan` | **Never** unless measured: `take_while` then `map`; a loop with a local | never |
| — | `splice`, list-of-lists `join`, `ArrayList.repeat` | **Never** unless measured: `drain` and `extend`; `flatten`; `resize` | never |

### 6.4 Work list

- **New issue doc (bug, E6):** `issues/fixed/2026-12-11-a-slice-reborrow-inside-a-tuple-literal-emits-a-dereference-of-the-fat-pointer.md`, **Severity: S2** — a program `yo check` accepts fails in the C compiler, with no workaround (E0912). Repro `v108-probes/tupref.yo`. Fix in `src/codegen/` (the tuple-element path does not collapse `&x.*` of an unsized place as the tail-expression path does, compare `ArrayList`'s `deref_mut`), with a test in `tests/`. v0.2.88 or v0.2.89; row 1 waits for it.
- Row 1: `std/prelude.yo`, the `[T]` impl; tests for both halves written, the owner frozen while a half lives (E0911), `mid > len` panics.
- Rows 2–3: `std/prelude.yo`, one PR; tests beside the existing adapter tests.
- Rows 4–6: one PR per container (`array-list.yo`, `hash-map.yo` and its `.test.yo`).
- Docs: doc comments (the `yo context` index reads them); no manual page lists adapters today, so none is added.
- `plans/backlog/RUST_ADOPTION_CANDIDATES.md` S1 and S2: replace the stale "measured absent" lists with §6.3's table. No ROADMAP line per row; one phrase in the v0.2.89 row for `split_at_mut`.

Not an `issues/` doc itself: #2405 is a plan item.

### 6.5 What would change my mind

For `try_fold` and the "never" rows: the evals corpus showing a model writes the adapter and fails the repair. For row 1's release: E6's fix proving larger than S.

## 7. #2406 — the doc debt sweep

### 7.1 Facts

| # | Fact | Label |
| --- | --- | --- |
| F1 | `plans/reference/TYPE_REFLECTION.md` says "Status — Complete ✅", declares `Module(` at line 74 and lists it delivered at line 323; the prelude's `TypeInfo` has no `Module` variant | measured (grep, the enum's variant list) |
| F2 | The `--strict` counts hold (24, 7, 5, 5, 2). `--strict` and `--deny` still exist on develop (`src/main.yo:2524`, `:2532`); D13 deletes them in v0.2.88 | measured, read |
| F3 | Digit separators and associated comptime values have no hit in `docs/en-US` or the pack; `docs/en-US/DESIGN.md` does not exist; `comptime_for` is in neither `src/` nor `std/` | measured (grep) |
| F4 | Z1 (`defer`, `errdefer`) and Z2 (error return traces) carry the verdict "adopt … with `try`". `try` landed in v0.2.83. Neither appears in ROADMAP, POST_VBD_PLAN or ERRORS_AS_VALUES | read, measured (grep) |
| F5 | AGENTS.md: `plans/`, `issues/` and `code-reviews/` "are records and are not rewritten. Translate old names as you read"; `plans/README.md`: `reference/` is "shipped, still true, authoritative", `backlog/` is "written but not started" | read |

The issue's remaining rows were not re-verified one by one; it says itself that they are leads.

### 7.2 Ruling: accept, with four scope rules

1. **A false statement in `plans/reference/`, `docs/`, the pack or `.github/instructions/` is fixed now.** These are read as ground truth. `TYPE_REFLECTION.md` (F1) is the case; the spread lines go with #2401.
2. **In a candidate doc, a row that has landed is deleted or reduced to one line naming where it landed.** The docs' own maintenance sections say a landed candidate moves out. No prose is rewritten around it.
3. **A stale name or path is not swept.** F5's rule covers it. Add rows to the AGENTS.md table instead: `yo verify --strict` / `--deny` → the strict pragma (in the PR that lands D13, not before, F2); `TypeInfo.Module` → `TypeInfo.Struct`; `Dispose`, `_ScopeGuard` → `Drop`; `View(T, p)` → `&[T]`; `docs/en-US/DESIGN.md` → the manual page that now holds each section.
4. **A row whose verdict rests on a premise that is now false is not edited to a new verdict by the sweep.** It is marked "premise stale, re-decide" and listed. An acceptance criterion is the exception and is restated, because it binds: LP3's "`--strict` fails on `owed`" becomes the strict pragma's wording when D13 lands.

### 7.3 What in it is a design question

- **Z1 and Z2 (F4).** Two "adopt" verdicts whose trigger fired with nothing scheduled, and Z1's argument cites machinery that does not exist. Each gets an `issues/questions/` doc with a `## Recommendation`. My lean, to be confirmed there: both after 0.3; Z2 builds on #2403's `SourceLocation` (a trace is a list of them) and is the more valuable of the two under errors as values.
- **J6** is not one: a module is a namespace struct and reflects as `TypeInfo.Struct`, so the row is restated on that and on C8's `comptime_for`.
- **K4**'s peg to C6 is settled by §4.
- **`RUST_REFERENCE_PATTERNS.md`**: its graduation trigger fired. Archive it with a banner if `docs/en-US/OWNERSHIP_AND_BORROWING.md` "Coming from Rust" covers its table; the lane checks that and says which rows, if any, moved.
- **The proposed ratchet (a re-verify date per `(verify)` marker) is declined.** A date is one more thing that goes stale. The existing rules suffice: the adopting PR runs a `(verify)` to ground, and the landing PR deletes the row ("update what it made stale").

### 7.4 Work list

- PR 1 (docs-only, v0.2.88): `plans/reference/TYPE_REFLECTION.md` made true (no `Module`; modules reflect as `Struct`), with an **issue doc**: `issues/fixed/2026-12-11-the-type-reflection-reference-lists-a-module-variant-that-does-not-exist.md`, **Severity: S3**, moved to `fixed/` in the same PR.
- PR 2 (docs-only): the candidate docs by rule 2 and rule 4 (`RUST_ADOPTION_CANDIDATES`, `ZIG_`, `GOOSE_`, `KOTLIN_`, `JAI_`), each lead confirmed before its edit; the AGENTS.md table rows of rule 3 except `--strict`.
- PR 3 (with D13 in v0.2.88): the `--strict` table row and LP3's criterion.
- PR 4 (user docs, by the v0.3.0 docs pass, en-US and zh-CN and the pack): digit separators; enum discriminants and their C representation; associated comptime values in `TRAITS.md`.
- Two `issues/questions/` docs for Z1 and Z2.
- ROADMAP: no line; the v0.3.0 row's "docs pass" already carries PR 4.

### 7.5 What would change my mind

A second sweep finding the same docs stale again within two releases would justify a mechanical check after all.

## 8. Which issues become what

| Issue | `issues/` doc | Plan item |
| --- | --- | --- |
| #2401 | yes, S2 (silent acceptance; the doc lines are fixed in the same PR) | L5 rejected |
| #2402 | no | SICP_IN_YO §5 and the Kotlin `tailrec` row updated |
| #2403 | no new one; the open S3 is amended and closes in v0.2.89 | C6 amended; ROADMAP v0.2.88 and v0.2.89 |
| #2404 | yes, S3 | P7 prerequisites; ROADMAP "after 0.3" |
| #2405 | yes for the new codegen bug (E6), S2 | S1 and S2 rewritten as §6.3 |
| #2406 | yes for `TYPE_REFLECTION.md`, S3; two `issues/questions/` docs (Z1, Z2) | the sweep PRs |

## 9. Comment texts

**#2401**

> Decision (VERDICTS-108): remove, do not implement. The spread was never live: the TypeScript compiler's arm was commented out ("hard to handle linear value") and the self-hosted compiler never had one. Every case it serves has a spelling today, measured on develop: constant defaults are struct field defaults (`(port : i32) ?= i32(8080)`); "change one field" is `mut(q) := base; q.x = …;`, which moves the whole value (decision 19), works in expression position as a block, at compile time in a `-> comptime(T)` function, and on `Drop` types, where a spread could not. A spread would be a second spelling of that with a hidden drop and eight open sub-rules. v0.2.88: a `...` in a record value or a constructor call becomes E0012 with that repair in its text; GRAMMAR (en, zh-CN), BRACE_BLOCKS, the syntax instructions and L5 are corrected. The silent acceptance (`.{ ... }` and `.{ ...(base), x : 1 }` pass `yo check`, then `yo compile` hits an internal error) is filed as an S2 in `issues/`.

**#2402**

> Decision (VERDICTS-108): not as proposed, and not in 0.3. Re-measured on develop: a drop-free tail `recur` to 60,000,000 already runs in constant stack at `--optimize 2` under gcc 14 and clang 21; it overflows at `--optimize 0`, and at `-O2` only when a drop is pending after the call. Making tail position silently a jump would give one spelling two behaviours, and with a pending drop it must either fall back silently or reorder the drop. A guarantee needs a form that is an error where it cannot hold (the Kotlin row already says "Rust's explicit `become` as the model"). Additive, so nothing to settle before the freeze; reopen with the SICP port. Now: FUNCTIONS.md's sentence is corrected (no guarantee; a constant-stack loop is `while`), and the measurement is corrected in SICP_IN_YO and the Kotlin row.

**#2403**

> Decision (VERDICTS-108): accept, two builtins (J3's split). `source_location()` is the site where it is written. `caller_location()` is legal only as the `?=` default of a `SourceLocation` parameter and is filled at each direct call; a wrapper forwards its own `loc`, and a call through a function value passes it explicitly. `SourceLocation` is `(file, line, column)`, `Copy`, passed by value at run time. Generation A (the builtins, the struct, a two-argument `__yo_panic`) in v0.2.88; Generation B (std's `panic`, `assert` family and `unwrap`/`expect` take `loc`) in v0.2.89 once the seed carries the builtin, which closes the open panic-site S3 before the freeze. Operator-trait panics (`Index`) keep their std line; that waits for a call chain. C6 and the ROADMAP rows are updated.

**#2404**

> Decision (VERDICTS-108): the E0901 is a bug, filed in `issues/` as S3. Narrowed on develop: a plain comptime function over `Origin` applies fine, and `Self.Of(A)` over a `Type` applies fine; only an `Origin` argument to a trait-member projection is move-checked as a runtime value. The fix may merge alone only if P7's negative (`lending-trait-two-items`, E0911) passes with it; otherwise it is P7's first commit. P7 itself is after 0.3, with scoped threads. One more prerequisite is recorded: the associated-type registry is keyed by (type, label) first-match, so the blanket impl's `Item` would collide with `Iterator.Item`.

**#2405**

> Decision (VERDICTS-108): `[T].split_at_mut` and `split_at` first (v0.2.89), since it is the only row safe code cannot write; it passes the borrow check as a user function today but hits a codegen bug (a slice reborrow inside a tuple literal emits `&(*slice)`), now filed as S2 and fixed first. Then `min_by`/`max_by`, `unzip`, `dedup_by_key`/`dedup_by`, `is_sorted`/`is_sorted_by`, `HashMap.drain` as filler through v0.2.90, and `BTreeSet` in v0.2.90 or v0.3.1. Not now: `try_fold` (no `Try` trait; `for` with `try` is the spelling). On demand after 0.3: `cycle`, `rposition`, list `rotate_*`. Never: iterator `dedup` (itertools, not Rust's std), `fuse` (the trait states "`None` forever" instead), `map_while`, `scan`, `splice`, list-of-lists `join`, `repeat`. Two corrections to the list: `ArrayList.dedup` and `HashMap.remove_entry` already exist.

**#2406**

> Decision (VERDICTS-108): accepted as a docs-only lane with four rules. (1) A false statement in `plans/reference/`, `docs/`, the pack or the instructions is fixed now: `TYPE_REFLECTION.md`'s `Module` variant gets an S3 issue doc and a fix. (2) In a candidate doc a landed row is deleted or cut to one line. (3) Stale names and paths are not swept; they become rows of the AGENTS.md translation table (`--strict`/`--deny` in the PR that lands D13). (4) A row whose premise is now false is marked "re-decide", not given a new verdict by the sweep. The re-verify-date ratchet is declined. Two real design questions surfaced and go to `issues/questions/`: Z1 (`defer`/`errdefer`) and Z2 (error return traces) are both "adopt with `try`", `try` landed in v0.2.83, and neither is scheduled.

## 10. Not verified

- The issue #2406 rows other than F1–F4.
- That the D3 fix alone makes the E0911 negative pass (§5.2 gates on it).
- That every std iterator and `gen` already returns `.None` forever after the first `.None` (§6.3, `fuse`).
- The cost of the by-value `SourceLocation` argument (§4.6).
- Whether any runnable block under `docs/` relies on a bare `...` evaluating to `unit` (§2.4, A5).
- That the stage-1 binary was rebuilt after the worktree's last commit (its `src/` and `std/` match develop; the binary is dated 2026-12-10 22:45).
