# VERDICTS-121 — four questions: a panic ends the process in every thread, an enum has no private part, a compile-time `requires` is decided at the call, the C compiler checks a `c_include` declaration (design advisor Fable, 2026-12-17)

Status: **Adopted 2026-12-17 by the coordinator, under the maintainer's standing delegation to Fable.** The ruling text below is the advisor's, unchanged. Slots: Q1 v0.2.91 (landed with this record); Q2 v0.2.92; Q3 v0.2.92 (fallback v0.2.93); Q4 census in v0.2.92 and the rule on in v0.2.93. The registry rows are in `plans/DECISIONS.tsv`; rows 2 to 4 carry `none:` interim checks until their code lands, and the implementing PR swaps in the real check and lowers `plans/DECISIONS.none-baseline`.

The four questions are `issues/fixed/2026-12-17-does-a-panic-in-a-thread-end-the-process-or-propagate-at-the-join.md`, `issues/questions/2026-12-17-should-an-underscore-prefixed-enum-variant-be-private.md`, `issues/questions/2026-12-17-should-a-requires-over-compile-time-values-be-decided-at-the-call.md` and `issues/questions/2026-12-17-who-checks-a-c-include-declaration-against-the-c-header.md`.

Review of `v0291/studies` at `d108453bb`.

Tree read: `~/Workspace/Yo-wt/v91-studies`. Probes: `/tmp/fable-rule4/` with `coord-logs/v90/bin/yo-final`
(`yo 0.2.89`, the v0.2.90 candidate) and this tree's `std`; C shapes with gcc 14.3, clang 21.1.7 and `zig cc`.
Paths below are relative to the tree. DECISIONS rows are given with real tab characters between their six columns.

| # | Question | Ruling | Slot | Surface before the freeze |
| - | -------- | ------ | ---- | ------------------------- |
| 1 | panic in a thread | It ends the process, in every thread and task. P6's sentence is corrected | v0.2.91 | none added, none deleted |
| 2 | `_`-prefixed variant | No variant privacy. A `_` name inside an `enum(...)` is an error (E0409), not a lint | v0.2.92 (latest v0.2.94) | deletes a spelling |
| 3 | compile-time `requires` | Decided when the instance is made; `false` is E1109 at the call | v0.2.92 (fallback v0.2.93) | no spelling; refuses calls |
| 4 | `c_include` vs the header | The C compiler checks it, through a per-declaration checker; value-preserving conversions only; E0638 | v0.2.93 (census in v0.2.92) | no spelling; refuses declarations |

Three of the four differ from the recommendation on file: Q2 (an error, and it covers payload labels), Q3 and Q4 (the
slot: both refuse programs v0.3.0 would otherwise accept, so they land before the freeze, not in 0.3.x).

---

## 1. A panic in a thread

### Ruling

Option 1. **A panic ends the process, in every thread and every task.** Nothing runs after it: no `Drop`, no join. No
`join`, `scope` or handle returns a panic as a value, and std gets no API that turns one into a value (no
`catch_unwind`, no `Result`-returning `Thread.join`). Work that must survive a panic runs in a child process.
`Thread.join` stays `-> T`; P6's `Thread.scope` needs no panic rule. An aborted task (`JoinHandle.abort()`,
`FutureState.Aborted`) is a different event and stays a value at the join.

### Reasons

- The runtime already does it, for threads and for tasks. Probe `q1a.yo` (the question's program): `boom in a spawned
  thread (at q1a.yo:7:5)`, rc 134, the line after `t.join()` never prints. Probe `q1b.yo` (a panic inside an
  `io.spawn`ed task, then `h.await()`): `boom in a spawned task`, rc 134. `panic` is a message plus `__yo_abort()`
  (`src/codegen/exprs/panic.yo:41`, `:56`; `_Noreturn`, `src/codegen/c/collection.yo:192`).
- The manual says it (`docs/en-US/ERROR_HANDLING.md:273-274`: "A panic is not an exit to a caller: it ends the
  process"), and E-5 rests on it: a function leaves only through its own `return`, so `ensures` covers every value a
  caller receives (`ERRORS_AS_VALUES.ensures-every-return`, `.no-handlers`). A panic received at a join is a second
  kind of exit from the child's frame.
- P6's sentence (`plans/backlog/BORROW_CHECKER_COMPLETENESS.md:138`, copied from `plans/verdicts/VERDICTS-31.md:125`)
  is Rust's rule, and Rust's rule needs unwinding. `unwind` was deleted in v0.2.86. Without it a "propagated" panic
  means killing one thread: its locks stay held, its `Drop`s never run, and what it half-wrote behind an
  `Arc(Mutex(T))` is read by the survivors. That is Austral's reason, unchanged
  (`plans/backlog/AUSTRAL_ADOPTION_CANDIDATES.md:255`).
- std is already built on option 1. `std/sync` has no poisoning and says why: "in Yo a panic ends the process, so
  there is no poisoned state" (`std/sync/once.yo:86-88`, also `:32-33`), and "(a panic ends the process), so no
  thread sees data a failed `body` left" (`std/sync/mutex.yo:26`). Option 2 would reopen both.
- The "(it unwound)" arms are dead: `std/thread.yo:166-172` (`Thread.join`) and `:480-486`
  (`_take_blocking_result`). A body that panics never reaches `__yo_thread_join`'s return.
- Process isolation is what the toolchain itself uses: `yo test` forks a worker per file (`src/cli.yo:7071`, `:7870`)
  and "each test runs in its own process" (`docs/en-US/MEMORY_SAFETY.md:348`).
- Three designs wait on it: H5 "sound only while a panic ends the process"
  (`plans/backlog/HYLO_ADOPTION_CANDIDATES.md:83`, `:284`), N3 (needs no panic clause), AU22
  (`AUSTRAL_ADOPTION_CANDIDATES.md:646`).
- Option 3 (a flag per spawn) is two rules for one event; every checker and verifier rule would read the flag.

Note for the H5 lane: the panic clause is discharged, but one non-`return` end of a frame is left, and it is not a
panic. An aborted task's frame is dropped at its suspension point, and a generator or coroutine frame can be dropped
between steps. H5 must require the emptied place to be full again at every `io.await` and `yield`.

### DECISIONS.tsv row

```text
ERRORS_AS_VALUES.panic-ends-the-process	decided	errors,panic,threads,async	A panic ends the process, in every thread and every task: nothing runs after it (no `Drop`, no join), no `join`, scope or handle returns it as a value, and std has no API that turns one into a value; work that must survive a panic runs in a child process	plans/backlog/ERRORS_AS_VALUES.md §1 (Divergence)	tests/cli-cases/a-panic-in-a-spawned-thread-ends-the-process
```

The cli-case lands in the same PR (it passes today): `cmd` = `build run`, the fixture is the question's program,
`opts` keeps only `boom in a spawned thread|main continued`, so the golden shows the panic line and no second line.
Model: `tests/cli-cases/thread-join-twice-panics` (its `expected_rc` is `build run`'s, not 134, so Windows agrees).

### Doc and plan edits

- `plans/backlog/BORROW_CHECKER_COMPLETENESS.md:138` (P6): "Panics in a scoped thread propagate at the join (Rust's
  rule)." becomes "A panic in a scoped thread ends the process, as in any thread
  (`ERRORS_AS_VALUES.panic-ends-the-process`); `scope` has no panic rule." `VERDICTS-31.md` is a record: unchanged.
- `plans/backlog/ERRORS_AS_VALUES.md:139`: "**Divergence:** `panic` and `never`, unchanged." gains "A panic ends the
  process in every thread and task; no join observes one."
- `docs/en-US/ERROR_HANDLING.md:273` and `docs/zh-CN`: after "it ends the process" add "in whichever thread or task it
  happens. `Thread.join` and a `JoinHandle` never return a panic; a program that must outlive a failing piece of work
  runs it in a child process (`std/process`)."
- `docs/en-US/PARALLELISM.md` (the `Thread` API section, line 62 area) and `THREAD_SAFETY.md`, both languages: one
  sentence, "A panic in the thread's body ends the process; `join` returns only what a body returned."
- `AGENTS.md:117` ("One kind of exit"): append "A panic ends the process in every thread and task; no join returns
  one." `pack/context.md:368` (`assert`/`panic` are for bugs): add "and a panic ends the whole process."
- `std/thread.yo:166-172`: the comment and message stop describing unwinding. The arm stays (`try_recv` has an `.Err`):
  comment "The body returned, so its value is in the channel: a body that panics ends the process before `join`
  returns. A miss is a runtime bug."; message `"Thread.join: internal error: the thread finished without its value"`.
  The same for `:486` (`spawn_blocking: internal error: …`).
- Stale in the same vocabulary, fix in the same PR: `std/async/index.yo:288`, `:311`, `:397` say an operand was
  aborted because "an effect handler unwound it". Handlers are deleted; the cause left is an explicit `abort()`.
- `HYLO_ADOPTION_CANDIDATES.md:83`, `:284` (Q2) and `AUSTRAL_ADOPTION_CANDIDATES.md:255`, `:646` (Q1): mark answered,
  naming the row. The question doc moves to `issues/fixed/` with `**Status:** DECIDED 2026-12-17`.

### Slot and surface

v0.2.91, one small PR (docs, two std messages, one cli-case, the row). Adds no surface and deletes none.

---

## 2. `_`-prefixed enum variants

### Ruling

No variant privacy, in 0.3 or planned. But not a lint: **an enum has no private part, so a name that starts with `_`
inside an `enum(...)` is an error at the declaration (E0409)**. That covers a variant name and a variant's payload
label. Positional labels (`_0`, `_1`, …) and the compiler's `___` names are excepted, as they are for structs. The
help line teaches the idiom: an opaque enum is a `newtype` with a `_` field over an unexported enum.

### Reasons

- The hole is wider than the question says. Probe `q2/` (`lib/level.yo`: `Level :: enum(_Low, High, Mid(_secret :
  i32, shown : i32))` with a `_rank` method; `app/a.yo` in another directory): `Level._Low` builds and matches,
  `Level.Mid(_secret : i32(4), shown : i32(5))` builds, `.Mid(_secret : s, shown : _)` binds `s`, and the program
  prints 4. `l._rank()` from `app/b.yo` is E0405. So on one enum a `_` method is private and a `_` variant and a `_`
  payload label are public.
- The decided rule names two member kinds only: "A struct field or impl method" (`plans/reference/MEMBER_VISIBILITY.md:8`;
  `plans/DECISIONS.tsv:54`; `docs/en-US/DATA_TYPES.md:521-535`; `pack/context.md:529`). A reader generalizes it to
  the third.
- A warning does not stop the mistake: "warnings never change the exit code" (`docs/en-US/ERROR_DIAGNOSTICS.md:250`),
  and the author here is a model whose loop reads the exit code. What ships is a public API the author believes is
  closed. The tree's habit for a spelling that promises what it does not do is an error with a taught fix (E0009,
  E0012).
- It costs no sweep. Census of `src`, `std`, `tests`: 562 `enum(...)` definitions (69, 78, 415), 0 variant names and
  0 payload labels that start with `_`.
- It keeps the choice open across the freeze. If 0.3 accepts a public `_Low`, giving `_` a meaning for variants later
  breaks 0.3 programs. If 0.3 refuses it, privacy later only accepts more.
- Why not privacy now (option 2): a variant another module cannot name makes its `match` need a wildcard, which is
  Rust's `#[non_exhaustive]`, a separate feature inside usefulness checking
  (`plans/reference/MATCH_PATTERN_MATCHING.md`); `derive`, `Type.variant_index` and reflection would each need a rule.
  The idiom already exists and is checked: probe `q2/lib/opq.yo`, `Repr :: enum(Low, High); Level :: newtype(_v :
  Repr);` exporting only `Level`, with `is_low` written `match(&self._v, …)`: the app runs, and `l._v` from another
  directory is E0405. (A by-value `match(self._v, …)` there is E0901; the docs example must use the borrow.)

### DECISIONS.tsv row

```text
MEMBER_VISIBILITY.enum-has-no-private-part	decided	visibility,privacy,enums	An enum has no private part: a variant name or a variant payload label that starts with `_` is E0409 at the declaration (positional `_0`, `_1`, … labels and the compiler's `___` names excepted); an opaque enum is a `newtype` with a `_` field over an unexported enum	plans/reference/MEMBER_VISIBILITY.md (Enums)	E0409, tests/cli-cases/check-an-underscore-name-in-an-enum-is-e0409
```

E0409 is the next free code of the name family (`src/diagnostics.yo:198-216` holds E0401 to E0408); if another lane
takes it first, the PR takes the next free one and the row names that. The row lands with the code. If it is recorded
earlier in a docs PR, its check is `none: E0409 and its cli-case land in v0.2.92` and the none-baseline rises by one
until then.

### Doc and plan edits

- `plans/reference/MEMBER_VISIBILITY.md`: a short "Enums" paragraph after the Rule bullet (the rule, the two
  exceptions, the idiom, the census).
- `docs/en-US/DATA_TYPES.md` (the rules list at `:529-535`) and `docs/zh-CN`: a bullet, "An enum has no private part.
  A variant or a payload label named `_x` is E0409; to hide an enum's cases, export a `newtype` over it", with the
  `Repr`/`Level` example above. `docs/en-US/PATTERN_MATCHING.md` needs nothing.
- `pack/context.md:529`: "A field or method named `_x` is private to its module and its same-directory siblings
  (E0405); an enum has no private part, so a `_x` variant or payload label is E0409 (an opaque enum is
  `newtype(_v : Repr)` over an unexported `Repr`)."
- `yo explain E0409` (both languages) and `src/diagnostics-registry.yo`. Tests: the cli-case, and two cases in
  `tests/member-visibility.test.yo`'s family for the excepted positional labels.
- `plans/backlog/ROC_ADOPTION_CANDIDATES.md:218` (RO28) and `:561` (F4): "the sentence and the lint" becomes "decided:
  an error (E0409), payload labels included". The question doc moves to `issues/fixed/`.

### Slot and surface

v0.2.92 (size S: one check where an enum is minted). It must be in by v0.2.94: it refuses a spelling, which is free
before the freeze and a break after it. Deletes surface; adds none.

---

## 3. A `requires` over compile-time values

### Ruling

Option 2, stated by what the clause names and not by what kind of function carries it. **A `requires` clause that
names no run-time value is decided when its instance is made, before the body is evaluated.** For that instance the
clause is a `comptime_assert`.

- `false` is an error (E1109) at the call that fixes the compile-time arguments, at every such call and not only the
  first to make the instance. The report quotes the clause and the values ("`N > usize(1)` is false with N = 1"),
  points at the clause, and carries the instantiation notes.
- `true` leaves no run-time check in the instance.
- A clause that names a run-time parameter is unchanged: an entry check, and an obligation under `yo verify`. A
  literal passed to a run-time parameter (`half(i32(-4))`) stays the verifier's.
- "Compile-time value" means a `generic` binder (a value or a type, so `size_of(T) <= usize(4)` counts), a `comptime`
  parameter, and a `::` constant.
- No symbolic reasoning at the definition. A generic caller with its own clause is not asked to entail the callee's;
  each instance is judged. MJ19 stays rejected: `where` takes bounds, `requires` takes value conditions.

### Reasons

- One clause has three behaviours today (all probed, `/tmp/fable-rule4/q3/`):
  - `c2c.yo` (a `generic` value): `check` rc 0; the binary ends `requires failed: N > usize(1)`, rc 134.
  - `c2f.yo` (a type parameter, `requires(size_of(T) <= usize(4))` called at `i64`): `check` rc 0; rc 134 at run time.
  - `c2d.yo` (a `comptime` parameter, run-time result): E1102 from the body's shift; the clause is never mentioned.
  - `c2e.yo` (a `comptime` result): `error: requires failed: n >= i32(0)`, with no code and no call site.
  The last shows the mechanism exists: the splice already picks a compile-time assert for a comptime function
  (`src/evaluator/builtins/contracts.yo:5412`, `:5426-5431`, `_build_assert_call(…, is_comptime_fn)`). The stage is
  chosen by the function's kind; it should be chosen by the clause's names.
- The compiler already holds the answer and emits it as dead code. The C of `c2c`'s instance is
  `tmp = false; if (tmp) {} else { fprintf(…"requires failed: N > usize(1)"…); __yo_abort(); }`; the satisfied
  instance (`c2g.yo`, N = 2) carries the same branch with `tmp = true`.
- It never refuses a call that a compile-time guard protects, because a guarded instance is never made. Probes: a
  failing call in a `cond` arm whose condition is compile-time false (`d1`, `d2`), on the right of `&&` (`d3`), and
  after an early `return` under a compile-time condition (`d4`, `d7`) all pass `check`, and `d2`/`d7` run with 0
  `requires failed` strings in their C.
- It does refuse a call that only a run-time condition guards, even if that condition is never true. That is what
  `comptime_assert` does today (`d6`: the error with "in `pick` with N = 1, instantiated here"), and it is the adopted
  line: "Checks that depend on a compile-time value (an array length, a literal's range, `comptime_assert`) stay at the
  instantiation" (`plans/backlog/GENERIC_CONTRACT_MODEL.md:13-14`). The fix is to guard on the compile-time name.
- It is the compile-time half of `DEPENDENT_TYPES_POSITION.no-runtime-dependent-types` (`plans/DECISIONS.tsv:31`):
  compile-time facts go to CTFE, run-time facts to the verifier. It also removes obligations from D17's population
  (a call-site `requires` nothing can run) instead of adding to it.
- Dropping the entry check for a decided clause is safe: every caller of an instance went through the evaluator, and
  an instance of a generic or `comptime` function is not an exported symbol. `FORMAL_VERIFICATION.md:855-859` keeps
  the entry check for callers the verifier never sees; a decided clause has none.
- The slot is not the study's. `MOJO_ADOPTION_CANDIDATES.md:522-524` allows "before the freeze or in 0.3.1" because
  it "changes no spelling". It still refuses programs 0.3.0 would accept (the run-time-guarded call above runs
  without trapping today), so it is a pre-freeze change.

### DECISIONS.tsv row

```text
MOJO_ADOPTION_CANDIDATES.MJ20	decided	contracts,comptime,generics,verification	A `requires` clause that names no run-time value is decided when its instance is made, before the body is evaluated: `false` is E1109 at each call that fixes the compile-time arguments, quoting the clause and their values, and `true` leaves no run-time check; a clause that names a run-time value stays an entry check and a verifier obligation	plans/backlog/MOJO_ADOPTION_CANDIDATES.md §5.4	E1109, tests/cli-cases/check-a-requires-over-compile-time-values-is-decided-at-the-call
```

E1109 is the next free code of the compile-time family (`src/diagnostics.yo:657-682` holds E1101 to E1108). The
failed-`comptime_assert` issue (`issues/2026-12-17-a-failed-comptime-assert-in-a-comptime-function-names-no-call-site.md`)
wants its own code: it takes the one after. Interim check if recorded early: `none: E1109 and its cli-case land in
v0.2.92` (baseline +1).

### Doc and plan edits

- One PR with the Roc F1 fix, sharing the call-site note: the note for a comptime-function call (F1) and the note
  here are the same channel (`notes` in the JSON render).
- cli-case fixtures: `c2c`, `c2d` (the report is the clause, not E1102), `c2e` (now coded, with the call site),
  `c2f`, a satisfied call (`c2g`, and its C has no `requires failed`), and the guarded pair `d2`/`d7` (accepted).
- First step of the PR: a census of `check ./std`, `check ./src`, the language suite and `tests/cli-cases` for
  instances the rule refuses. Expect cli-cases that trap on purpose (`tests/cli-cases/contracts-runtime-requires`);
  a case whose clause is compile-time moves to the new golden.
- `docs/en-US/FORMAL_VERIFICATION.md:855` and `docs/zh-CN`: after "Every mode asserts each `requires` at entry" add
  "A clause that names only compile-time values has no run-time value to check: it is decided when the call is
  compiled (E1109)". `docs/en-US/FUNCTIONS.md` (contracts on a generic function) and `CTFE.md`: the rule in two
  sentences with `second`. `pack/context.md`: one line. `yo explain E1109`, both languages.
- `plans/backlog/MOJO_ADOPTION_CANDIDATES.md`: MJ20's row (`:240`), §5.4 and §7 item 1 (`:522`) take the slot and the
  row id; F4 (`:549`) points at it. `plans/ROADMAP.md`: the v0.2.92 row gains the item. The question doc moves to
  `issues/fixed/`.

### Slot and surface

v0.2.92; it may slip to v0.2.93. It adds no spelling and deletes none, and it refuses calls that cannot succeed, so
it belongs before the freeze. The freeze does not move for it: if it misses v0.2.94 it ships in 0.3.x as a warning
with the same text, and becomes the error in v0.4.0.

---

## 4. Who checks a `c_include` declaration

### Ruling

Option 2, with the criterion fixed and the mechanism changed from the study's sketch. **The C compiler checks every
used `c_include` declaration against its header, through a checker that codegen emits once per declaration under the
Yo declaration's line.**

- **Criterion: the value is kept.** The arity matches (the fixed parameters of a variadic). Every implicit conversion
  between a declared type and the header's type must be value-preserving in the direction the value moves: arguments
  into C, results and globals out, fields of an adopted struct both ways. Pointer types must be compatible; pointee
  qualifiers are ignored (`*char` for `const char *` passes).
- **Not exact type identity.** C's own identities move with the platform: `int64_t` is `long` on Linux and
  `long long` on macOS. So `i64` for a C `int` result passes (widening), `-> f64` for a C `int` passes, and `-> unit`
  for a C result passes (nothing is converted). `f64` for `abs`'s `int` parameter, `i32` for a `size_t` result, and
  `usize` for an `ssize_t` result fail.
- **Three kinds of declaration**: functions, globals and constants, and the fields of an adopted struct
  (`Name : Type` over a Yo `struct`). Opaque types and `c_type` spellings have nothing to check.
- **A failure is E0638 at the Yo declaration**, with the C compiler's sentence as the note. The driver maps the
  checker's diagnostic; no line of generated C is shown. Always on, no flag.
- **Used declarations only**, and only where the C compiler runs: `compile`, `build`, `test`. `yo check` cannot see
  it, as with E0905. `extern("c", …)` has no header; its declaration stays its author's, and the manual says so.

The checker shape, probed on gcc 14, clang 21 and `zig cc`, at `-O0` and under the release flags
(`-O2 -Wno-everything`, `src/cli.yo:6056-6061`):

```c
#pragma GCC diagnostic push
#pragma GCC diagnostic error "-Wconversion"
#pragma GCC diagnostic error "-Wsign-conversion"
#pragma GCC diagnostic error "-Wfloat-conversion"
#pragma GCC diagnostic error "-Wincompatible-pointer-types"
#if defined(__clang__)
#pragma GCC diagnostic ignored "-Wincompatible-pointer-types-discards-qualifiers"
#else
#pragma GCC diagnostic ignored "-Wdiscarded-qualifiers"
#endif
#line 3 "m3.yo"
static inline void __yo_ffi_chk_abs(double a0) { double r = abs(a0); (void)r; }
#pragma GCC diagnostic pop
```

A never-called `static inline` function whose parameters and result binding have the Yo-declared types. A global is
`T r = NAME;`. A field is `T r = p->f; p->f = a;`. A `unit` or `never` result binds nothing. The `#line` is emitted
whether or not `--line-directives` is on.

### Reasons

- The hazard is silent in a release build. Probe `q4/m3.yo` (the question's `abs : (fn(x : f64) -> f64)`, plus a
  call with a non-literal): prints `2` and `7` for -2.5 and -7.75. At `-O0` clang prints `-Wabsolute-value`, which is
  specific to `abs`; with `--optimize 2` the compile prints **0 warnings**, because release builds pass
  `-Wno-everything` (`src/cli.yo:6056`). A user's own `int f(int)` declared over `f64` gets no warning at any level.
- The same hole exists for adopted structs, which the question does not list. Probe `q4/st.yo`: the header has
  `struct IPoint { int x; int y; }`, the Yo mirror `IPoint :: struct(x : f64, y : f64)`. `IPoint(x : f64(1.75), y :
  f64(2.5))` compiles with 0 warnings at `--optimize 2`, `ipoint_sum` returns 3, and `p.x` reads back 1. The header's
  layout wins (`tests/c-include-struct-by-value.test.yo:3-7`) and C converts at each field store.
- The manual promises the check for pointers only (`docs/en-US/FFI.md:115-118`), by the one flag both flag sets keep,
  `-Werror=incompatible-pointer-types` (`src/cli.yo:6057`, `:6073`).
- Per declaration, not per call (the study's "for the call statement only"): the report lands on the line that is
  wrong, once, and Yo's own checker already holds every call to the declaration's arity and types.
- One mechanism covers arity, parameters and results. Probe `q4/c/chk.c`, 12 cases × 3 compilers, each error located
  at the `#line` (`m3.yo:3:65: error: … 'double' to 'int'`): rejected are `abs` over `double`, `strlen` with two
  parameters, a `size_t` result into `int32_t`, an `ssize_t` result into `size_t`, `int32_t *` for `const char *`,
  `EOF` into `uint8_t`, `int64_t` into an `int` parameter; accepted are the correct `abs` and `strlen`, and an
  `int` result into `int64_t` and into `double`. The same holds under `-O2 -Wno-everything`. `chk2.c`: clang folds
  the qualifier warning into `-Wincompatible-pointer-types` and refuses `char *r = gai_strerror(e)`, hence the
  `ignored` lines. `chk3.c` is the shape above, on the three compilers under both flag sets: the `const char *`
  result passes, a field declared `double` over `int x` fails at `st.yo:3`, the matching field passes, and a field
  the header lacks fails ("no member named").
- The study's `__typeof__` assertion is exact, so it would refuse `*char` for `const char *` and `i64` for `long` on
  macOS, and it needs exceptions in `std/libc`. The conversion check asks the question the user has: is the value I
  pass the value C receives.
- The mapping exists: with `--line-directives` the driver already re-renders a C error at a Yo position (probe
  `m3b.yo`: `error: too many arguments to function call … --> m3b.yo:5:68`; `plans/reference/LINE_DIRECTIVES.md:3-5`,
  off by default). `--cc` admits only `cc|gcc|clang|zig|emcc`, all of which take `#pragma GCC diagnostic`.
- If the checker cannot compile, neither can a use: it is the call a use site emits. So there is no opt-out to design.
- Not option 1: FFI stays `unsafe`, but `unsafe` is about memory, and this is a wrong number from a line an agent
  writes from memory. Not a C parser in the compiler: the C compiler is already in the pipeline with the header open.

### DECISIONS.tsv row

```text
MOJO_ADOPTION_CANDIDATES.MJ42	decided	ffi,c-include,codegen,unsafe	The C compiler checks every used `c_include` function, global and adopted struct field against its header, through a checker codegen emits under the Yo declaration's line: the arity matches and every implicit conversion between a declared type and the header's keeps the value (arguments into C, results and globals out, fields both ways; pointee qualifiers ignored); a failure is E0638 at the declaration; an `extern` has no header and stays its author's	plans/backlog/MOJO_ADOPTION_CANDIDATES.md §5.5	E0638, tests/cli-cases/compile-a-c-include-declaration-that-disagrees-with-its-header-is-e0638
```

E0638 is the next free code of the type family (E0637 is the last). Interim check if recorded early: `none: E0638
and its cli-case land in v0.2.93` (baseline +1).

### Doc and plan edits

- File the defect now that the rule exists: `issues/<filing date>-a-c-include-declaration-with-a-wrong-arithmetic-type-compiles-and-returns-a-wrong-value.md`,
  **Severity:** S2, reproducers `m3` (function) and `st` (adopted struct field, new). The question doc moves to
  `issues/fixed/` as decided.
- Order of work. v0.2.92: the checker behind the census. Run it over std's 27 `c_include` blocks (26 in `std/libc`:
  454 functions and 436 globals, constants and types), the 17 blocks in `src/` and the example repos, on Linux (glibc and musl), and dispatch
  `native.yml` on the branch for macOS, Windows and arm64 (PRs do not run it); wasm through `emcc`. Fix each flagged
  std declaration. `std/libc` is "unstable — a raw C binding" (`std/libc/stdlib.yo:5`), so its signatures may change.
  v0.2.93: the checker on, E0638, the driver mapping, the docs. Functions and globals first, adopted fields in the
  same release.
- Back to me only if the census shows a class the criterion gets wrong (a correct declaration it refuses on some
  platform), not for a count of true positives.
- `docs/en-US/FFI.md` and `docs/zh-CN`: a section "The header checks the declaration" (the criterion, the three
  kinds, what passes, `extern` is unchecked, `yo check` does not run it); the paragraph at `:113-118` points to it.
  `pack/context.md` (the FFI lines): one sentence. `yo explain E0638`, both languages.
  `.github/instructions/c-codegen.instructions.md`: the checker and its `#line`.
- cli-case fixtures: `m3`, `m3b` (arity, reported at the declaration), a narrowed result, a wrong global, `st`, and
  the accepted set (`const` pointee, widening result).
- `plans/backlog/MOJO_ADOPTION_CANDIDATES.md`: MJ42's row (`:287`), §5.5 and §7 item 2 (`:525`) take the criterion,
  the checker shape and the slot; F7 points at the row. `plans/ROADMAP.md`: the v0.2.92 and v0.2.93 rows. UA-B
  rewrites the FFI docs in v0.2.93 too, so the two PRs agree on `FFI.md` once.

### Slot and surface

Census in v0.2.92, the rule on in v0.2.93. It adds no spelling and deletes none; it refuses declarations that change
a value. Unlike Q3 it is a defect fix (a silent wrong value), so if the cross-platform census is not closed by the
v0.2.94 cut it still lands as an error in 0.3.x.

---

## Recording

- One docs PR may record all four now: `plans/verdicts/VERDICTS-121-four-questions.md` (this text; take the next free
  number), row 1 with its cli-case, rows 2 to 4 with the `none:` interim checks (none-baseline 33 → 36), the four
  question docs moved to `issues/fixed/`, the ROADMAP rows for v0.2.92 and v0.2.93. Each implementing PR then swaps
  its row's check for the real one and lowers the baseline.
- New findings from the probes, each covered by a ruling above and needing no separate question: a variant payload
  label named `_x` is public (Q2); a compile-time `requires` failure in a comptime function has no code and no call
  site (Q3); a release build prints no warning at all for a wrong `c_include` arithmetic type, and an adopted
  struct's field types are unchecked (Q4); `std/async/index.yo` still explains aborts by effect handlers (Q1).
