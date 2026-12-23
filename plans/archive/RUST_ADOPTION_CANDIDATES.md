# What else to take from Rust: adoption candidates checked against the tree

> **Archived 2026-12-22 (backlog cleanup, checked against `origin/develop` `3a4b8df9ab`): closed as a study.** L1, L2, L6 and T1 landed; L5, S6 and T6 were rejected. The open candidates and remainders (L3, L4, L7, L8, L9, S1 to S5, T2 to T5) are carried in [`LANGUAGE_FEATURE_CANDIDATES`](../backlog/LANGUAGE_FEATURE_CANDIDATES.md) §9. Several "Yo today" statements here are no longer true (`Dispose`, `with_allocator`, `ToString`, "the collector is the Weak", `--deny` for verifier verdicts, proofs by Z3 at compile time); read them through [`OLD_NAMES`](../OLD_NAMES.md).

> **Trued 2026-11-07 (plans audit after VBD):** Status: BACKLOG research (2026-10-10), re-filtered 2026-11-07. Decisions 43 (origins), 48 (Weak) and 49 (`[T]`/`str`) overturned §0's and §5's rejections of origins, `Weak` and guard values. The macro removal moves L7 `matches` to a builtin and leaves `try` rejected. L1 is adopted (decision 49). Swept 2026-12-11 (VERDICTS-108 §7, GitHub #2406): a row that has landed is cut to one line naming where it landed (L1, L2, L6, T1), and a row that landed in part keeps only its remainder (L8, L9, S3 to S5, T3). L5 is rejected (VERDICTS-108 §2). The v0.2.90 std filler (2026-12-14) landed S1's `min_by`/`max_by`/`unzip` and S2's rows 2 to 4, and the v0.2.91 filler (2026-12-18) S2's row 5 (`BTreeSet`); their rows say where. Every other candidate is open.

**Status: BACKLOG — research, written 2026-10-10 at the maintainer's
request.** Nothing here is adopted; each candidate ends with a verdict and
a trigger, and the maintainer picks. Companion to
[`RUST_REFERENCE_PATTERNS.md`](RUST_REFERENCE_PATTERNS.md) (the borrow
shapes: what Rust stores in structures and what replaces it) and
[`LANGUAGE_FEATURE_CANDIDATES.md`](../backlog/LANGUAGE_FEATURE_CANDIDATES.md) (the
2026-10-08 parking lot, with the standing-rejections table that this
document extends in §5). Every "Yo today" claim below was checked by grep
on the 2026-10-10 tree (`std/prelude.yo`, `std/collections/*.yo`,
`src/lexer.yo`, `src/parser.yo`, `src/main.yo`, `src/lsp/`); a claim marked
*(verify)* was not run to ground and the adopting PR must. Two candidates
drafted as new turned out to exist once a program was compiled rather than
grepped (L2, L6); they stay in §2 as records so the next survey does not
redo them.

## 0. The filter

A candidate survives only if it passes all four:

1. **Not already rejected.** The standing rejections (§5 here,
   `LANGUAGE_FEATURE_CANDIDATES.md` §0, and VALUES_BY_DEFAULT decision 43's
   rejected list): named lifetimes, regions or origins, deref coercions,
   guard values for `RefCell`, `Cell`/`Cow`/`Weak`, operator precedence
   and overloading, `Pin`, order-free named arguments, literal inference
   through bindings, `yo run`, deprecation windows and editions (no
   backward compatibility, single user).
2. **Fits the model.** Mutable value semantics for owned values;
   references `&T`/`&mut T` as second-class types with lifetimes elided
   (decisions 42 and 43, `REFERENCES_AND_ORIGINS.md`); sharing spelled
   `Rc`/`Arc` and the dynamic check `RefCell(T)` (decision 41); `Fn`/
   `FnMut`/`FnOnce` (decision 37); comptime as the metaprogramming layer;
   everything lowers to portable C11.
3. **Pays for an LLM author.** Yo's users are mostly models; a feature
   earns its place by removing a class of mistakes or a class of
   boilerplate they produce, not by matching Rust's surface.
4. **Not already here.** §1 lists what Yo already has so nobody proposes
   it again.

## 1. Already taken (do not re-propose)

| Rust | Yo today | Where |
| --- | --- | --- |
| `Option`/`Result` combinators (`map`, `and_then`, `or_else`, `ok_or`, `unwrap_or*`, `map_err`, `expect`, `is_some_and`, `flatten`, `zip`, `take`, `replace`, `filter`, `inspect`, `ok`, `err`, `transpose`) | all present | `std/prelude.yo` |
| `From`/`Into`/`TryFrom`/`TryInto`, `FromStr` + `parse::<T>()` | `From`, `Into`, `TryFrom`, `TryInto`, `FromString` + `String.parse(T)` | `std/prelude.yo:10106`–`10164`, `std/string/string.yo:3338` |
| `checked_*`, `wrapping_*`, `saturating_*`, `overflowing_*`, `leading_zeros`, `count_ones`, `abs_diff`, `rem_euclid`, `pow`, `rotate_*`, `next_power_of_two` | present, generic over `Integer` | `std/prelude.yo` (`wrapping_*` are SAFE_MODE 3a's escape hatch) |
| `#[derive(...)]` | `derive(T, Clone \| Copy \| Debug \| Default \| Eq \| Error \| Hash \| Ord \| ToString)` | `plans/reference/DERIVE_TRAITS.md` |
| `Display` vs `Debug` | `ToString` vs `Debug` (D15) | `std/fmt/display.yo` |
| `Error::source()`, `Box<dyn Error>`, `Any` + `TypeId` downcast | `Error.source`, `AnyError`, `Dyn` + `TypeId` | `std/error.yo`, `plans/reference/ERROR_TRAIT_AND_TYPEID.md` |
| `Send`/`Sync`, `Drop` | `Send`/`Sync` (D10), `Dispose` | `plans/reference/PARALLELISM_RULES.md` |
| `Iterator` adapters | `map filter take skip enumerate zip rev take_while skip_while peekable fold any all position sum collect last nth count chain filter_map find inspect min max for_each` | `std/prelude.yo` (index-based after V2b, decision 39) |
| `format!` width/fill/align/precision | `std/fmt/format.yo`, "Rust's model" | `std/fmt/format.yo` |
| `Vec` API | `sort`/`sort_by`/`sort_unstable`, `binary_search`, `dedup`, `retain`, `drain`, `windows`, `chunks`, `extend`, `truncate`, `swap_remove`, `split_off`, `fill`, `resize`, `first`/`last`/`contains` | `std/collections/array_list.yo` |
| `HashMap::entry` | `entry` (`or_insert`, `or_insert_with`, `or_default`, `and_modify`), `retain`, `extend`, `keys`, `values` | `std/collections/hash_map.yo` (post-V2b shape: `issues/fixed/hashmap-entry-has-no-sound-post-v2b-shape.md`) |
| `Mutex`/`RwLock`/`Condvar`/`Barrier`/`Once`/`OnceLock`/atomics/channels/`thread_local!` | `std/sync/*` (`once.yo` has `Once` and `OnceCell`), `std/thread.yo`, `thread_local` | `std/sync/` |
| allocator-parameterized containers (`Vec<T, A>`) | explicit allocators, `with_allocator`, arenas, `new_in` | `plans/reference/EXPLICIT_ALLOCATORS.md` |
| associated types, trait coherence, default methods (`?=`), supertraits | all landed | `plans/reference/ASSOCIATED_TYPES.md`, `TRAIT_COHERENCE.md`, `std/error.yo:43` |
| `pub`/private members | the compiler-enforced `_` prefix | `plans/reference/MEMBER_VISIBILITY.md` |
| `cargo add/remove/update/install`, workspaces, lockfile, content-addressed store | `yo add/remove/update/install`, `[workspace] members` | `src/manifest.yo:177`, `plans/reference/DEPENDENCY_MANAGEMENT.md` |
| `rustc --explain`, `cargo fix`, `cargo fmt`, `cargo doc`, `cargo test` filters | `yo explain`, `yo fix`, `yo fmt`, `yo doc`, `yo test --test-name-pattern` | `src/main.yo` |
| rust-analyzer: completion, go-to-definition, hover, references, rename, symbols, folding, signature help, diagnostics | present | `src/lsp/` |
| `cargo miri` / sanitizers | `--sanitize address\|thread\|undefined\|leak` | `src/main.yo` |
| `#[must_use]` | planned as ATS A2 | `plans/archive/ATS_LESSONS_BEYOND_INDEXED_TYPES.md` §A2 |
| `?` | the `try(expr)` builtin over `Result` and `Option` (v0.2.83) | `BF_TRY` in `src/expr.yo`, `plans/reference/ERRORS_AS_VALUES.md` |
| `let … else` | not needed: `x := match(opt, .Some(v) => v, .None => return(…));` is the idiom; add it to the cheatsheet, not the language | — |

Two things Yo has that Rust does not, so the comparison is not one-way:
contracts discharged by Z3 at compile time, and comptime evaluation with
AST reflection in the language (Rust's `const fn` plus proc macros, in one
layer).

## 2. Language candidates

### L1. Second-class slice parameters — Rust's `&[T]` / `&str` in argument position

**Landed** (2026-11-06, `plans/reference/VALUES_AND_OWNERSHIP.md` decision 49): `[T]` and `str` are unsized and `&[T]`/`&str` are first-class, origin-carrying references; `ArrayList.as_slice` returns a `&[T]` (`std/collections/array-list.yo`). The design below, the "Yo today" (no view type) and the cost estimate are gone with it.

### L2. Digit separators

**Landed**: `n := 1_000;` compiles. It is not in `docs/en-US` or the pack; the user-docs row belongs to the v0.3.0 docs pass (VERDICTS-108 §7.4 PR 4).

### L3. Labeled `break`/`continue`, and `break` with a value

```rust
// Rust
let found = 'outer: loop { for x in row { if p(x) { break 'outer Some(x) } } break None };
```

**Yo today.** `while(cond, body)` and `break`/`continue`
(`src/expr.yo:326`, `BK_BREAK`); no label and no value *(verify: no label
handling in `src/parser.yo`)*; nested loops exit through a flag variable,
and a "found" value is a mutable local assigned before `break`. The emitted
C already labels every loop (`loop_<fn>_r<row>c<col>_n0:` after each
`while`), so codegen has the target.

**Why.** Flag variables are the error-prone shape (a model forgets to reset
or to test the flag); `break(value)` removes a mutable local and a
`match` on it.

**Cost.** Parser (a label form), evaluator (the loop's result type when
`break(v)` is used: `while` stops being `unit`), codegen (`goto` the
existing label), fmt. The spelling is the open question: Yo has no
`'label` syntax and no attributes. One candidate, all in existing syntax:
`outer :: while(cond, { … break(outer, v); … })` — a `::` binding of a
loop gives it a name (a binding is already what names things), and
`break(name, value)`/`continue(name)` target it; a bare `break(v)` targets
the innermost loop. **Verdict: adopt; spelling needs the maintainer's
call.**

### L4. `unreachable()`, `todo()`, `unimplemented()`

**Yo today.** `__yo_panic("…")` and `assert(false, "…")`; no named
helpers *(verify: none in `std/prelude.yo`)*.

**Why.** Each says something different to a reader and a tool:
`unreachable()` is a claim the verifier can be asked to **prove** (it is a
sited `assert(false)` obligation, exactly the `index-in-bounds` family of
SAFE_MODE 5b), `todo()` is the one a `yo check --deny todo` can refuse
before a release, `unimplemented()` is a documented contract hole. For a
model, the names carry intent the panic string does not.

**Cost.** Three prelude functions returning the bottom type *(verify: what
`__yo_panic` returns and whether a `Never` type exists; if not, they
return `unit` and the call sits in statement position)*, one verifier rule
for `unreachable` (prove the path infeasible, else runtime abort),
`--deny todo`. **Verdict: adopt now** for the three functions; the verifier
rule when SAFE_MODE 5b Phase 3 lands.

### L5. Functional record update — `S { x: 1, ..base }` — rejected

**Verdict: rejected**
([VERDICTS-108](../verdicts/VERDICTS-108-audit-issues-2401-2406.md) §2,
2026-12-11). A `...` in a record value or a constructor call is E0012.
Every case the update serves has a spelling: a constant default is a
field default (`(port : i32) ?= i32(8080)`), and changing some fields is
`mut(q) := base; q.x = …;`, which moves the whole value (decision 19),
works as a block in expression position, in a `-> comptime(T)` function
for a constant, and on a `Drop` type, which a spread could not take apart.
A spread would be a second spelling of that move-and-assign with a drop no
token names.

### L6. Total ordering for floats without a `PartialOrd` split

**Landed** (decided in `plans/archive/STD_API_AUDIT.md` D3.3): `impl(f64, Ord(f64)(…))` in `std/prelude.yo` keeps the operators IEEE and overrides `cmp` with a total order. Rust's `PartialEq`/`PartialOrd` split stays rejected (§5).

### L7. `matches(x, pattern)` as a prelude macro

**Yo today.** `match(x, p => true, _ => false)` by hand. Prelude macros
are free to call (`plans/archive/MACRO_POLICY.md`), and `if` is already
one.

**Verdict: adopt now;** a five-line prelude macro with a guard form
`matches(x, (p && (g)))`, and a fmt case. It removes the most common
three-line `match` a model writes.

### L8. Explicit enum discriminants and C-layout enums for FFI

**Landed in part.** Explicit discriminants work: `Green = 6` with the implicit increment after it (`tests/basic.test.yo`, "Discriminant values"). **Remains** *(verify)*: `docs/en-US/FFI.md` does not mention enums, and whether a payload-free `enum` is accepted by `extern` and passed to C as an `int` (with a `sizeof` golden) is not checked; the docs half is VERDICTS-108 §7.4 PR 4. Rust: `#[repr(C)] enum E { A = 1, B = 4 }`.

### L9. Associated comptime values in traits — Rust's associated `const`

**Landed in part.** A trait member of comptime type works, and a bare one is a legal array length (`T.BYTES`, `tests/array.test.yo`, `_Widthy`); a computed length (`T.BYTES * 2`) is rejected there. **Remains:** `docs/en-US/TRAITS.md` has no section on it (VERDICTS-108 §7.4 PR 4).

## 3. Standard library candidates

### S1. The missing iterator adapters

**Decided 2026-12-11 (VERDICTS-108, GitHub #2405); re-measured on develop `bf1505a0f`.**
The first batch landed: `flat_map`, `min_by_key`/`max_by_key`, `product`, `step_by`,
`partition`, `reduce` and `find_map` are in `std/prelude.yo`, and the second (`min_by`, `max_by`,
`unzip`) followed in v0.2.90. Still absent from it: `rposition`, `try_fold`, `fuse`, `map_while`,
`scan`, `cycle` and an iterator `dedup`. All are consuming or owned-source adapters, so decision 39 (index-based
read walks, no borrowing chains) does not block them.

A row earns a place by one of two tests: safe code cannot write it (an expressiveness gap),
or a model reaches for it and then rewrites it as a loop. Every row is additive, so none is
forced by the 0.3 freeze; anything not done by v0.2.90 lands after 0.3 without a design change.

| Row | Ruling | Release |
| --- | --- | --- |
| `min_by`, `max_by` | **Landed** in `std/prelude.yo` (`tests/iterator-combinators.test.yo`) | v0.2.90 |
| `unzip` | **Landed** in `std/prelude.yo` (`tests/iterator-combinators.test.yo`) | v0.2.90 |
| `try_fold` | **Not now.** There is no `Try` trait (`try(expr)` is a builtin over `Result` and `Option`), so it would be `Result`-only, and a `for` with `try` in the body is the one spelling of a fallible fold | on a `Try` design |
| `cycle`, `rposition` | On demand, after 0.3 | post-0.3 |
| iterator `dedup` | **Never.** Not in Rust's std (it is `itertools`); `collect` then `ArrayList.dedup` | never |
| `fuse` | **Never.** State the contract instead: after `next` returns `.None`, every later call returns `.None` (check std's adapters and `gen` satisfy it first) | never; a doc sentence on `Iterator.next` in v0.2.89 |
| `map_while`, `scan` | **Never** unless measured: `take_while` then `map`; a loop with a local | never |

### S2. Container API parity sweep

**Decided 2026-12-11 (VERDICTS-108, #2405); re-measured on develop `bf1505a0f`.** Two rows of
the 2026-10-10 list were wrong or have landed: `ArrayList.dedup` exists
(`std/collections/array-list.yo`), `HashMap.remove_entry` and `into_keys`/`into_values`
exist, `ArrayList(ArrayList(T)).concat` exists, and `iter().rev()` exists. `rotate_left`/`rotate_right`
exist only on integers. `BinaryHeap` is `PriorityQueue`; `VecDeque` is `Deque`. Absent:

| Order | Row | Ruling | Release |
| --- | --- | --- | --- |
| 1 | `[T].split_at_mut`, `[T].split_at` | **Landed in v0.2.89** (`std/prelude.yo`'s `[T]` impl; tests in `tests/sized.test.yo` and the cli-case `slice-split-at-mid-past-len-panics`). **Add first.** The only row with no safe spelling. It does not wait for P6 (scoped threads): it is useful alone (in-place algorithms), and P6's `scope-borrow-mut-disjoint` row then names a function that exists. Unblocked in v0.2.88 ([a slice reborrow inside a tuple literal emitting `&(*slice)`](../../issues/fixed/2026-12-11-a-slice-reborrow-inside-a-tuple-literal-emits-a-dereference-of-the-fat-pointer.md), fixed): a user-level `split_at_mut` over two raw halves passes the borrow check (both halves live together; a `push` on the owner while a half is live is E0911) and runs (`tests/unsized-places.test.yo`). Tests: both halves written, the owner frozen while a half lives, `mid > len` panics | v0.2.89 |
| 2 | `ArrayList.dedup_by_key`, `dedup_by` | **Landed** in `std/collections/array-list.yo` (`tests/collections/array-list.test.yo`) | v0.2.90 |
| 3 | `ArrayList.is_sorted`, `is_sorted_by`, `is_sorted_by_key` | **Landed** in `std/collections/array-list.yo` (`tests/collections/array-list.test.yo`) | v0.2.90 |
| 4 | `HashMap.drain` | **Landed** in `std/collections/hash-map.yo`, eager into an `ArrayList(Tuple(K, V))` as `ArrayList.drain` is (`tests/collections/hash-map.test.yo`) | v0.2.90 |
| 5 | `BTreeSet` | **Landed** in `std/collections/btree-set.yo`, a wrapper over `BTreeMap(T, unit)` with `HashSet`'s surface plus `first`/`last`, `pop_first`/`pop_last` and a borrowed `range` (`tests/collections/btree-set.test.yo`) | v0.2.91 |
| - | `ArrayList` `rotate_left`/`rotate_right` | On demand, after 0.3 | post-0.3 |
| - | `splice`, list-of-lists `join`, `ArrayList.repeat` | **Never** unless measured: `drain` and `extend`; `flatten`; `resize` | never |

The work is one PR per container (`array-list.yo`; `hash-map.yo` and its `.test.yo`), with the
doc comments as the documentation (`yo context` reads them). Rows 2 to 4 are filler, not
gates; the 0.3 freeze does not wait for them.

### S3. `LazyCell` / `LazyLock` and a non-atomic `OnceCell`

**Landed in part.** `Once` and the atomic `OnceLock(T)` are in `std/sync/once.yo` (the Rust name, not the old `OnceCell`), and `Cell(T)` is in `std/sync/cell.yo`. **Remains:** `LazyLock`, `LazyCell` and a single-thread `OnceCell` (`std/sync/once.yo`'s own note: "`LazyLock`'s counterpart is still missing"); under decision 41 the single-thread form is `RefCell(Option(T))` with a `get_or_init(f)` method. **Verdict: adopt**, small.

### S4. Result context chaining — `anyhow::Context`

**Landed in part.** `Context` (a message over an `AnyError` cause, with `Error.source`) and `root_cause` are in `std/error.yo`. **Remains:** the ergonomic `.context("reading config")` and `with_context` on `Result(T, E)` where `E <: Error` (no `context` member on `Result` in `std/prelude.yo`). **Verdict: adopt now;** two methods.

### S5. The bench harness, and `yo bench`

**Landed in part.** `std/testing/bench.yo` has the harness, `bench_auto` (calibrated iteration counts) and `black_box`. **Remains:** the subcommand. **Verdict: adopt as `yo bench`** — `bench("name", () => …)` declarations in `*.bench.yo` files (the `test(...)` shape), warm-up, median and median absolute deviation, `--json`, and a `--baseline <file>` diff with a tolerance. This is the `scripts/bench/lang-vs-c/` runner CODEGEN_PERFORMANCE CP0 asks for, in the toolchain instead of a script. Owned by CP0 once that campaign opens.

### S6. 128-bit integers

Rust has `i128`/`u128`; Yo has none (`grep -c i128 std/prelude.yo` = 0).
C has `__int128` on 64-bit GCC/clang targets but not on MSVC or wasm32,
and Yo's identity is portable C11 for every target. **Verdict: reject for
now;** `std/crypto` and `std/hash` use `u64` pairs with the
`overflowing_*` ops, which exist. Reopen if a measured workload needs it,
with a software fallback for the targets that lack it.

## 4. Toolchain candidates

### T1. Doc tests: compile **and run** the code blocks

**Landed**: `scripts/check-docs.py` runs every complete-program ` ```yo ` block (one with a `main`), compiles the rest, skips ` ```yo ignore `, and is a blocking gate in `.github/workflows/test.yml` (`plans/reference/AGENT_KNOWLEDGE_CONSOLIDATION.md` D4).

### T2. Warning levels — `--deny warnings` and a per-site allow

**Yo today.** `--deny` exists for the verifier's verdicts only
(`src/main.yo:1657`: `assumed,outside-subset,unproven`); the evaluator's
warnings (the collectively-covered match arm, the dead-arm warning) cannot
be promoted to errors in CI nor silenced at a site. Rust: `-D warnings`,
`#[allow(...)]`.

**Verdict: adopt `--deny warnings`** (one flag, so CI can refuse a warning
regression) and a per-expression `allow(code, expr)` prelude form for the
few deliberate cases; no lint-level machinery beyond that (single user, no
clippy). Small.

### T3. LSP: code actions, then inlay hints

**Landed in part.** Code actions are in (`codeActionProvider`, `src/lsp/server.yo`, carrying `yo fix`'s repairs). **Remains:** inlay hints for `:=` binding types (a human-facing feature; models read the hover). Protocol plumbing over existing data.

### T4. A fuzzing harness — `cargo fuzz`

**Yo today.** Sanitizers exist; no fuzz entry point. Because Yo emits C and
compiles with clang, libFuzzer is one flag away: `--sanitize fuzzer`
emitting `LLVMFuzzerTestOneInput` around a `fuzz("name", (data : ArrayList(u8)) => …)`
declaration. Safe mode's "no UB" claim and the parsers in std (`json`,
`toml`, `url`, `regex`, `http`) are exactly what fuzzing finds holes in.
**Verdict: adopt later,** after `yo bench` (same declaration machinery),
Linux and macOS clang only, with the corpus under `yo-out/`.

### T5. Panic backtraces — `RUST_BACKTRACE=1`

**Yo today.** A panic prints its message with file:row:col and aborts; no
stack. For an agent reading a failed test, the call chain is the
diagnosis. **Verdict: adopt:** `YO_BACKTRACE=1` prints a symbolized
backtrace on panic (`backtrace()` + `backtrace_symbols_fd` on glibc and
macOS, `CaptureStackBackTrace` on Windows, nothing on wasm), opt-in so the
abort path stays small. The `__yo_abort` runtime is the one place to
change.

### T6. Rejected toolchain items

- **`cargo semver-checks` / an API-diff gate.** `yo doc --format json`
  could feed one, but there is no backward-compatibility commitment to
  check against (single user). Reopen with a second user.
- **`[features]` in the manifest.** `-Dname=value` plus comptime `cond` is
  the same mechanism with no manifest grammar; a dependency's features would
  be the only reason, and dependencies are git paths today.
- **User-facing `inline`/`cold`/`noinline` attributes.** The codegen should
  mark panic paths cold itself (CODEGEN_PERFORMANCE CP3 territory); a
  user attribute is a knob a model will misuse.
- **`cargo expand`.** Macro definitions are gated behind
  `Pragma.AllowMacroDef`; `yo context` and `--emit-c` cover the inspection
  need.

## 5. Standing rejections this document adds

| Feature | Why not |
| --- | --- |
| variable shadowing (`let x = x.parse()`) | Yo's no-shadowing rule (`yo-syntax` cheatsheet, the `___` section) is what keeps a model's rebinding visible and the verifier's places unique; the Rust idiom becomes `x2 := x.parse()` |
| `PartialEq`/`PartialOrd` | already decided: `STD_API_AUDIT.md` D3.3, floats carry a total `cmp` with IEEE operators (L6) |
| `i128`/`u128` | S6: not portable C11 on every target |
| `Weak<T>` | the cycle collector is the `Weak` (RUST_REFERENCE_PATTERNS §4.1; an `Arc` graph needs `Acyclic`) |
| guard values (`MutexGuard`, `RefMut`, `Ref`) | decision 38 A and 41: closures and projections |
| `Cell<T>` | a `RefCell(T)` over a `Copy` payload |
| `Cow<'a, T>` | an explicit enum or ownership (catalog §4.4) |
| implicit `Deref` coercions | `s : &String` is the lent form of a `String`; a view is L1, explicit (decision 43) |
| editions, `#[deprecated]` | no backward compatibility, single user |
| `impl Iterator<Item = &T>` returns | decision 39 |
| functional record update (`S { x: 1, ..base }`) | L5: move the value and assign the fields that change; E0012 ([VERDICTS-108](../verdicts/VERDICTS-108-audit-issues-2401-2406.md) §2) |

## 6. Suggested order

| Candidate | Size | Depends on | Suggested slot |
| --- | --- | --- | --- |
| L4 `unreachable`/`todo`/`unimplemented`, L7 `matches`, S4 `context` | small each | nothing | the next quiet week; one PR each |
| S1 iterator adapters: `min_by`/`max_by`, `unzip` | landed in v0.2.90 (`std/prelude.yo`) | — | — |
| T2 `--deny warnings` + `allow` | small | nothing | now |
| T5 backtraces | small | runtime only | now |
| S3 `LazyLock`/`LazyCell`, single-thread `OnceCell` | small | nothing | any quiet week |
| S5 `yo bench` (the harness landed) | medium | CP0 opens | with CP0 |
| T3 inlay hints (code actions landed) | small | nothing | any quiet week |
| L3 labeled break | medium | V3b Generation B | after the flip |
| S2 container parity (`split_at_mut`/`split_at` landed in v0.2.89; `dedup_by*`, `is_sorted*`, `HashMap.drain` landed in v0.2.90; `BTreeSet` landed in v0.2.91) | small each | nothing | done, VERDICTS-108 |
| T4 fuzzing | medium | S5's declaration machinery | after S5 |
| L8, L9 remainders (docs; `extern` enums) | small | — | the v0.3.0 docs pass |

## Maintenance

A candidate that is adopted moves out of here into the plan that lands
it (or a short `plans/` doc of its own if it is large, L1 in particular),
with a dated line here saying where it went; a candidate the maintainer
rejects moves into §5 with the reason. Re-check the *(verify)* marks
against the tree before acting on any of them.
