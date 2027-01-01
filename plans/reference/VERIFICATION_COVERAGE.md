# What Yo can prove, and what it cannot

**Status: kept current.** A PR that changes what the prover reaches edits its row here ([the rule](#keeping-this-page-true)).

**`yo check --report` proves what it can and says so; `yo compile` and `yo build` count it** (step KR,
[`PROOF_KERNEL`](../backlog/PROOF_KERNEL.md) §11; [the manual](../../docs/en-US/FORMAL_VERIFICATION.md#what-is-proved)). A
proved check still runs, like every other. The prover and its kernel are written in Yo and weaker than Z3, which Yo's own
CI runs over the same fixtures, so this page has a column for each. A clause that cannot run is counted
`unchecked`, and no build proves it. From step KE the builds remove a proved check when asked to. That is a
target, not a promise.

**90 rows: 42 can, 32 not yet, 16 cannot.** In a build today: 30 proved.

## What "proved" means

A proved clause holds **for every input, on every call that returns, as the clause is written**. A test tries some
inputs; a proof covers all of them.

The kernel checks each proof, so the search that finds a proof is not trusted. These are:

- **the obligation generator**, which turns the program and its clauses into the statement to prove. A mistake there
  proves the wrong thing. Of 35 false proofs on record, 19 came from the generator CI uses now
  ([`VERDICTS-136`](../verdicts/VERDICTS-136-prove-and-erase-in-stages.md)); the builds use a new one, over the compiler's IR;
- **the kernel**, which says yes or no to a proof;
- **the compiler that prints the C, the C compiler, and the machine**;
- **C functions, and a function marked `assumed()`.** What they state is believed;
- **code inside `unsafe(...)`, for memory safety.** A write to dead memory or outside the memory it was given, a value that is none of
  its type, a data race and a signal handler that writes what the interrupted code keeps make every statement about the program void. A proof does not trust it for which names are one place: a call
  is taken to write everything that was ever lent, unless each statement that it can reach is one of those known to write only what
  the arguments lend ([`PROOF_KERNEL`](../backlog/PROOF_KERNEL.md) §11.3, "Raw pointers").

"Proved" never means:

- **The contract is the right one.** A proof of a weak or wrong contract is still a proof.
- **The program ends.** A function that loops for ever satisfies every `ensures`. Only a proved `decreases` speaks
  of ending.
- **The program never stops early.** An overflow, a failed allocation and a `panic` end the process, and the proof
  is about calls that return. A check that is itself proved is the exception: it never fires. To have the place of a `panic`
  proved unreachable, write `assert(false, "…")` there (OPT-4).
- **What other threads do is covered.** A proof is about one call in one thread. It assumes nothing of a place that another
  thread may write, so it proves nothing about one either (THR-1, THR-2).
- **It is fast, small, or free of deadlocks.** No clause can say so.

And "not proved" does not mean wrong. If the clause can run, its check stays in the program and stops it when the
clause is false.

## The three answers

| Answer | Meaning |
| --- | --- |
| **can** | CI proves an example of it with Z3, in its full battery. A few rows are decided by the compiler itself, today, in every build |
| **not yet** | Nothing stands in the way in principle. The prover refuses it, or no test shows that it is proved |
| **cannot** | Impossible in principle, or excluded by a decision or by the design of the clauses. The note says which |

"Can" is about the kind of clause, not about every clause of that kind. A prover can fail on a true clause (`LIM-2`).

## How to read a row

**Today** is what `yo` does now: `runs` (the clause is a check in the program), `guard` (the compiler adds a check
with no clause written), `unchecked` (accepted and counted, and nothing checks it), `refused` (a compile error),
`decided` (settled at compile time), `no clause` (nothing you can write says it).

**In a build** is what `yo check --report` says today of a program with such a clause: `proved` (every check of the
function named), `runs` (one of its checks is not proved, and runs), `none` (no fixture shows it, or the clause has no check
that runs). CI compares it with the recorded report, `tests/spec/report-fixtures.golden`.

**In CI, by Z3** is what the older prover does, over the source and not the IR: `proved`, `refused` (it does not enter the function, whose
clauses are still checked at run time), `assumed` (believed), `not tested`, `none` (there is nothing to prove).

**Planned** is the step that should bring it to your build:

| Plan | What it is |
| --- | --- |
| `KR` | The report in the builds. It is there; a row with `runs` or `none` is what it does not reach yet: comparisons and linear arithmetic, constructors, calls through contracts, loops with an `invariant` |
| `K5` | The search passes after the first two: small helper functions, bit operations and products, quantified facts. They raise the count release by release |
| `K6` | Parity with Z3's record. Only then is a clause that cannot run proved or the build fails. Planned for v0.3.4 |
| `S7` | Proved by default, and the constructs it needs ([`PROVED_BY_DEFAULT`](../backlog/PROVED_BY_DEFAULT.md) PD1). After K6, planned for v0.3.8 |
| `L6` | Clauses about what a suspended body gives and is sent. The checks inside such a body are asked in the builds: over a wait it keeps what it knows of its own locals, and nothing of what others can reach |
| `PROVEN_CORE` | A separate plan. The step that would show this (P4) is outside 0.3.x ([`PROVEN_CORE`](../backlog/PROVEN_CORE.md)) |
| `no plan`, `never`, `done` | Nobody has planned it; the answer is `cannot`; the compiler does it today |

Paths are short: `valid/`, `negative/` and `invalid/` are under `tests/spec/fixtures/`, `cli/` is `tests/cli-cases/`,
`internal/` is `tests/internal/`. `file#name` is a function in a fixture or the start of a test's name. "Not tested"
means that no file in the tree shows it; [the last table](#not-tested) lists each one.

## Numbers

| Id | Answer | What | Example clause | Today | In a build | In CI, by Z3 | Planned | Note |
| --- | --- | --- | --- | --- | --- | --- | --- | --- |
| INT-1 | can | Comparisons of fixed-width integers | `ensures(r <= a), ensures(r <= b)` | runs: `cli/contracts-runtime-ensures` | proved: `prove-yir/straight.yo#larger` | proved: `tests/spec/verify-straight-line.test.yo#min_i32` | KR | |
| INT-2 | can | Sums and differences | `ensures(v.* == (old(v.*) + i32(1)))` | runs: `cli/contracts-runtime-old-ensures` | proved: `valid/inout-two-state.yo#inout_bump` | proved: `valid/inout-two-state.yo#inout_bump` | KR | |
| INT-3 | can | Products, quotients, remainders | `ensures(r == ((n * (n + i32(1))) / i32(2)))` | runs: `cli/compile-asserts-every-runnable-clause` | proved: `valid/early-return-ensures.yo#half_e` | proved: `valid/loop-invariant.yo#sum_to`, `valid/early-return-ensures.yo#half_e` | K5 | The first pass is linear: a product of two variables is beyond it |
| INT-4 | not yet | `+`, `-`, `*` and unary `-` never overflow | no clause needed | guard: `cli/int-add-overflow-panics`, `cli/int-neg-overflow-panics` | proved: `prove-yir/straight.yo#next`, `prove-yir/straight.yo#half_way` | not tested | KR | CI's prover computes past an overflow with the wrapped value, so a function it proves may still stop at one. That is sound for calls that return |
| INT-5 | not yet | Operations that wrap by name | `ensures(r == a.wrapping_add(u32(1)))` | runs: not tested | runs: `prove-yir/straight.yo#wraps` | not tested | KR | |
| INT-6 | can | Conversion to a wider integer | `ensures(r >= i64(0))` | runs: not tested | proved: `prove-yir/straight.yo#sign` | proved: `valid/yields-sum-below.yo#sum_below` | KR | Conversion to a narrower one drops the high bits and does not stop the program. State the range |
| INT-7 | not yet | `BigNat`, integers of any size | `ensures(r > a.*)` | runs: not tested | none | not tested | S7 | |
| DIV-1 | can | The divisor is not zero | `requires(y != i32(0))` | guard: `cli/int-div-by-zero-panics` | runs: `valid/obligation-sites.yo#safe_div` | proved: `valid/obligation-sites.yo#safe_div` | KR | In a build the check of the divisor is proved, and the one for `MIN / -1` (DIV-2) runs, because it can fail |
| DIV-2 | not yet | `MIN / -1` does not happen | no clause needed | guard: `cli/int-min-div-neg-one-panics` | none | not tested | KR | As INT-4 |
| BIT-1 | can | The value of a shift by a constant | `acc <= (i64(count) << i64(31))` | runs: not tested | runs: `valid/yields-sum-below.yo#sum_below` | proved: `valid/yields-sum-below.yo#sum_below` | K5 | |
| BIT-2 | not yet | A shift count is within the width | `requires(n < u32(32))` | guard: `cli/shift-oob-panics` | proved: `prove-yir/straight.yo#shifted` | not tested | KR | |
| BIT-3 | not yet | `&`, bitwise or, `^`, `~` | `ensures((r & u32(15)) == r)` | runs: not tested | none | not tested | K5 | |
| FLT-1 | not yet | A function that handles floats, in a clause about something else | `ensures(n >= i32(0))` | runs: not tested | none | not tested | S7 | A float would be a value nothing is known about |
| FLT-2 | cannot | A fact about a float's value: size, rounding, error | `ensures(r <= a)` | runs: `cli/a-generic-eq-at-nan-fires-its-ensures-at-run-time` | none | not tested | never | By decision: no float reasoning ([`FORMAL_VERIFICATION`](../backlog/FORMAL_VERIFICATION.md), Non-goals) |

## Indexes and strings

| Id | Answer | What | Example clause | Today | In a build | In CI, by Z3 | Planned | Note |
| --- | --- | --- | --- | --- | --- | --- | --- | --- |
| BND-1 | can | An index into an `Array(T, N)` is in bounds | `requires(i >= i32(2)), requires(i <= i32(9))` | guard: `cli/fixed-array-oob-panics` | proved: `valid/worked-example-array-index.yo#pick`, `prove-yir/straight.yo#stored` | proved: `valid/worked-example-array-index.yo#pick` | KR | |
| BND-2 | can | An index into an `ArrayList` is in bounds | `requires(i < xs.len())` | guard: `cli/std-containers-state-their-bound` | proved: `valid/dml-list-get.yo#get` | proved: `valid/dml-list-get.yo#get`, `valid/dml-list-get.yo#sum2` | KR | The bound is the `requires` of `index`, through the observer `has_index` (PROOF_KERNEL K-D14). `[T]`, `Deque`, `String` and `JsonValue` by position state theirs the same way; a map by key does not |
| BND-3 | can | A byte read of a string is in bounds | `requires(!s.is_empty())` | guard: `cli/std-containers-state-their-bound` | proved: `valid/verify-strings.yo#last_byte` | proved: `valid/verify-strings.yo#last_byte` | KR | As BND-2; `byte_at` states `requires(index < self.len())` |
| STR-1 | can | Length, equality and joining of strings | `ensures(r.len() == (usize(7) + name.len()))` | runs: `cli/a-requires-reports-its-message` | runs: `valid/verify-strings.yo#greeting`, `valid/verify-strings.yo#same_bytes` | proved: `valid/verify-strings.yo#greeting`, `valid/verify-strings.yo#same_bytes` | K5 | |
| STR-2 | not yet | Order (`<`), searching, `starts_with` | `ensures(r.starts_with("a"))` | runs: not tested | none | refused: `internal/verifier-list-len.test.yo#strings: an unchecked byte read` | S7 | |

## Values: `Option`, `Result`, `match`, structs

| Id | Answer | What | Example clause | Today | In a build | In CI, by Z3 | Planned | Note |
| --- | --- | --- | --- | --- | --- | --- | --- | --- |
| OPT-1 | can | Which variant comes back, and what it holds | `ensures(match(r, .Some(q) => (q > i32(0)), .None => true))` | runs: `cli/contracts-runtime-result-early-return` | proved: `valid/match-arm-path.yo#mk`, `valid/early-return-ensures.yo#half_e` | proved: `valid/match-arm-path.yo#mk`, `valid/early-return-ensures.yo#half_e` | KR | |
| OPT-2 | can | Every way out: `return`, `try`, the end of the body | `ensures(r <= i32(10))` | runs: `cli/contracts-runtime-try-early-return`, `cli/contracts-runtime-every-path-returns` | proved: `valid/try-ensures.yo#quarter`, `valid/early-return-ensures.yo#clamp_early` | proved: `valid/try-ensures.yo#quarter`, `valid/early-return-ensures.yo#clamp_early` | KR | |
| OPT-3 | can | What a `match` in the body gives, with guards | `ensures(r >= i32(0))` | runs: `cli/contracts-runtime-ensures` | proved: `valid/match-arm-path.yo#guarded` | proved: `valid/match-arm-path.yo#guarded`, `valid/match-enum.yo#toggle` | KR | |
| OPT-4 | can | An `assert` holds; an arm is never reached | `assert(false)` | runs: `cli/std-panics-report-the-callers-site` | proved: `valid/assert-false-infeasible-path.yo#f`, `valid/panic-paths.yo#k2` | proved: `valid/assert-false-infeasible-path.yo#f`, `valid/panic-paths.yo#k2` | KR | An `assert` is an ordinary call in the compiler's IR today, so a proved one is reported and could not be erased. It becomes a check in v0.3.1 |
| OPT-5 | not yet | `unwrap` is called only where a value is there | `requires(o.is_some())` | runs: `cli/std-panics-report-the-callers-site` | none | not tested | KR | |
| OPT-6 | not yet | A `match` that takes a struct or a tuple apart | `ensures(match(&p, P(x, y) => (x.* <= y.*)))` | runs: not tested | none | not tested | KR | |
| OPT-7 | not yet | A failure that `try` converts by a written `From` | `ensures(match(&r, .Err(.Net(_)) => (n == i32(13)), _ => true))` | runs: not tested | proved: `prove-yir/errors.yo#load`, `prove-yir/errors.yo#page`, `prove-yir/errors.yo#owned` | not tested | KR | The `From` is entered like any small function, so its body counts and not its name: a wrapper, or a `match` from variant to variant |
| SCT-1 | not yet | Reading a struct's field | `ensures(p.x == (old(p.x) + i32(1)))` | runs: not tested | proved: `prove-yir/straight.yo#set_a` | refused: `valid/uncontracted-outside-subset.yo#plain_read` | KR | The largest gap for ordinary code |
| SCT-2 | not yet | Building a struct or a tuple, writing a field | `ensures(r.x < r.y)` | runs: not tested | proved: `prove-yir/straight.yo#set_a` | not tested | KR | |
| SCT-3 | not yet | A fact that every value of a type keeps | write it in each function's `requires` and `ensures` | no clause | none | none | no plan | Deferred by decision D11 of `FORMAL_VERIFICATION` |

## Lists, maps, sets

| Id | Answer | What | Example clause | Today | In a build | In CI, by Z3 | Planned | Note |
| --- | --- | --- | --- | --- | --- | --- | --- | --- |
| COL-1 | can | An `ArrayList`'s length after `push`, `insert`, `remove`, `swap` | `ensures(xs.len() == (old(xs.len()) + usize(1)))` | runs: not tested | proved: `valid/dml-list-mutators.yo#ins` | proved: `valid/dml-list-mutators.yo#ins`, `valid/dml-list-mutators.yo#round_trip` | KR | Rests on the contracts of std's list, which are `assumed()` and run |
| COL-2 | can | Every element of a list | `ensures(seq_of(r) == seq_append(seq_of(a.*), seq_of(b.*)))` | unchecked: `cli/build-counts-unchecked-clauses-once` | none | proved: `valid/dml-append-seq.yo#append` | K6 | A clause with `forall` cannot run |
| COL-3 | can | Sorted, and the same elements as before | `forall(x : i64, ms_count(ms_of(s.*), x) == ms_count(ms_of(old(s.*)), x))` | unchecked: `cli/build-counts-unchecked-clauses-once` | none | proved: `valid/spec-insertion-sort.yo#insertion_sort`, `valid/dml-sorted-insert.yo#sorted_insert` | K6 | The loops need long invariants |
| COL-4 | not yet | Writing a list's element | `ensures(xs(usize(0)) == i32(7))` | runs: not tested | none | not tested | KR | |
| COL-5 | not yet | Maps, sets, queues | `ensures(m.contains_key(&k))` | runs: not tested | none | not tested | S7 | |
| COL-6 | can | Two list parameters are two lists | `requires(distinct(src.*, dst.*))` | unchecked: not tested | none | proved: `valid/list-distinct.yo#append_all` | K6 | |
| COL-7 | can | The specification collections `Seq`, `Set`, `Multiset` | `ensures(set_contains(set_add(set_single(x), y), x))` | unchecked: `tests/spec/contracts-phase0.test.yo#a quantified or logic requires and a ghost-collection ensures` | none | proved: `valid/spec-set.yo#set_has`, `valid/spec-seq.yo#seq_len_two`, `valid/spec-multiset.yo#ms_counts` | K6 | They exist in clauses only |

## Loops, recursion, ending

| Id | Answer | What | Example clause | Today | In a build | In CI, by Z3 | Planned | Note |
| --- | --- | --- | --- | --- | --- | --- | --- | --- |
| LOP-1 | can | What a `while` keeps true | `invariant(i <= n)` | runs: `cli/a-loop-invariant-is-checked-at-run-time` | proved: `valid/loop-continue-mid.yo#skip_then` | proved: `valid/loop-invariant.yo#sum_to`, `valid/loop-break.yo#break_sum`, `valid/loop-continue-mid.yo#skip_then` | KR | You write the invariant. It is checked on entry and after every turn. In a build it is proved when it is on entry and by every way back (`prove-yir/loops.yo#two_clauses`), and a check in the loop or after it may rest on it |
| LOP-2 | not yet | A function whose loop has no `invariant` | `ensures(r >= n)` | runs: `cli/contracts-runtime-ensures` | proved: `prove-yir/counters.yo#counted`, `prove-yir/turns.yo#other_lent` | refused: `internal/verifier-negative.test.yo#a decreases on a body with a while loop the walk cannot enter` | KR | What a turn leaves alone is known after the loop, field by field, and simple bounds of its counters are guessed and proved by induction (`i <= n`, `count <= i`). Anything else a loop keeps true has to be written as an `invariant` |
| LOP-3 | can | A `for` over a list | `invariant(out == produced(xs.*))` | unchecked: `cli/a-loop-invariant-is-checked-at-run-time` | none | proved: `valid/for-produced.yo#copy`, `valid/for-produced.yo#index_of` | K6 | |
| LOP-4 | not yet | A `for` over a range, `indices()`, `&mut xs`, a map, any other iterator | `invariant(acc >= x)` | runs: `cli/contracts-runtime-ensures` | proved: `valid/unwalked-callee-is-runtime-checked.yo#grow` | refused: `valid/unwalked-callee-is-runtime-checked.yo#grow` | KR | The builds' generator sees every `for` as a loop, and reads the bodies of its iterator |
| REC-1 | can | What a recursive function returns | `ensures(result >= i32(0))` | runs: `cli/contracts-runtime-ensures` | proved: `prove-yir/contracts.yo#down` | proved: `valid/recursion-decreases.yo#sum_down` | KR | In a build from the running `ensures` of the call itself, so not yet where the clause multiplies: `valid/recursion-decreases.yo#sum_down` runs |
| REC-2 | can | A recursion ends | `decreases(n)` | unchecked: not tested | none | proved: `valid/recursion-decreases.yo#sum_down`, `valid/mutual-recursion.yo#is_even`, `valid/decreases-lexicographic.yo#walk` | K6 | |
| REC-3 | can | A `while` ends | `decreases(n - i)` | unchecked: `cli/fix-loop-clauses-moves-clauses-into-the-head` | none | proved: `valid/loop-decreases.yo#count_down`, `valid/loop-decreases-unsigned.yo#count_up_usize` | K6 | |
| REC-4 | cannot | A function ends when nobody wrote `decreases` | none | no clause | none | none | never | By decision: a proof is about calls that return (decision D12 of `FORMAL_VERIFICATION`). In principle no tool can decide it for every program |

## Generics, functions, traits

| Id | Answer | What | Example clause | Today | In a build | In CI, by Z3 | Planned | Note |
| --- | --- | --- | --- | --- | --- | --- | --- | --- |
| GEN-1 | can | A call of a generic function, at the types of the call | `ensures((r == i32(1)) \|\| (r == i32(2)))` | runs: `cli/a-generic-eq-at-nan-fires-its-ensures-at-run-time` | proved: `valid/generic-callee.yo#caller` | proved: `valid/generic-callee.yo#caller` | KR | |
| GEN-2 | can | A generic body that uses what its bound promises | `where(C <: Clock), ensures(d >= i64(0))` | runs: `cli/contracts-runtime-inherited` | proved: `valid/generic-bound-member.yo#deadline` | proved: `valid/generic-bound-member.yo#deadline`, `valid/generic-body-abstract.yo#tenth` | KR | In the builds, once per set of types. Once for all types is S7 |
| GEN-3 | not yet | A generic body that compares two `T` | `ensures(r == a)` | runs: `cli/a-generic-eq-at-nan-fires-its-ensures-at-run-time` | proved: `valid/generic-callee.yo#pick` | refused: `valid/generic-eq-is-runtime-checked.yo#refl`, `valid/generic-callee.yo#pick` | KR | Per set of types. For all types `a == a` is false: `f64` has NaN |
| GEN-4 | can | A `requires` over compile-time values alone | `requires(N > usize(1))` | decided: `cli/check-a-requires-over-compile-time-values-is-decided-at-the-call` | none | none | done | A false one is a compile error at the call (E1109) |
| FUN-1 | cannot | A contract on a function type | `f : (fn(d : i32, requires(d > i32(0))) -> i32)` | refused: `cli/a-contract-on-a-function-type-is-e0947` | none | none | never | By decision: any function of that type could be passed. State it on the function, or `assert` at the call |
| FUN-2 | not yet | A function that calls a closure or a function value | `ensures(r > n)` | runs: not tested | runs: `valid/frame-boundary-closure-lent.yo#probe` | refused: `valid/frame-boundary-closure-lent.yo#probe` | KR | Nothing will be known of what the call returns |
| FUN-3 | not yet | A contract on a closure | `(x : i32, requires(x > i32(0))) => x` | refused: not tested | none | none | no plan | |
| FUN-4 | can | A clause that calls a small function with no contract | `ensures(r == sq(x))` | runs: not tested | runs: `valid/transparent-pure-fn.yo#square_small`, `valid/transparent-recursive.yo#six_is_even` | proved: `valid/transparent-pure-fn.yo#square_small`, `valid/transparent-recursive.yo#six_is_even` | K5 | |
| FUN-5 | not yet | A clause that calls a function with a contract | `ensures(is_prime(r))` | runs: `cli/a-result-is-checked-by-a-contracted-function` | runs: `valid/ensures-calls-contracted.yo#caller`, `valid/ensures-calls-contracted.yo#wrong` | refused: `valid/ensures-calls-contracted.yo#caller`, `valid/ensures-calls-contracted.yo#wrong` | K5 | The builds' generator will read a clause as the statements that run |
| TRT-1 | can | An implementation keeps its trait's contract | `ensures(result >= i32(0))` in the trait | runs: `cli/contracts-runtime-inherited` | none | proved: `valid/trait-inherit.yo#get` | KR | |
| TRT-2 | can | An implementation's own contract fits its trait's | `requires(i >= i32(-1))` where the trait has `i >= i32(0)` | unchecked: not tested | none | proved: `valid/trait-variance.yo#get_impl` | K6 | Not for a generic `impl` ([the issue](../../issues/2026-12-06-a-generic-impls-member-runs-no-variance-task.md)) |
| TRT-3 | can | A call through a bound or a `Dyn` | `ensures(d >= i64(0))` | runs: `cli/contracts-runtime-inherited` | proved: `valid/generic-bound-member.yo#deadline` | proved: `valid/generic-bound-member.yo#deadline_dyn`, `valid/generic-bound-member.yo#deadline` | KR | From the trait's contract alone |
| TRT-4 | can | The state behind a trait | `ensures(self.count() == (old(self.count()) + i64(1)))` | runs: `cli/observers-form-and-run-time` | proved: `valid/observer-concrete.yo#twice` | proved: `valid/observer-generic.yo#twice_dyn`, `valid/observer-concrete.yo#twice` | K5 | |

## Ownership and shared data

| Id | Answer | What | Example clause | Today | In a build | In CI, by Z3 | Planned | Note |
| --- | --- | --- | --- | --- | --- | --- | --- | --- |
| OWN-1 | can | No use after a move, no dangling or conflicting borrow, in safe code | no clause needed | decided: `tests/ref-borrow-invalidation.test.yo`, `tests/move-only.test.yo` | none | none | done | The borrow checker does this, not the prover. A hole in it is a bug (S1, `issues/`) |
| OWN-2 | can | What a call did to a `&mut` argument | `ensures(r == (n + i32(2)))` after two calls | runs: `cli/contracts-runtime-old-ensures` | proved: `valid/inout-call-old.yo#twice_bumped`, `prove-yir/contracts.yo#raised` | proved: `valid/inout-call-old.yo#twice_bumped` | KR | |
| OWN-3 | can | What a call left alone | no clause needed | no clause | proved: `valid/frame-owned-list-survives-a-call.yo#probe` | proved: `valid/frame-owned-list-survives-a-call.yo#probe`, `valid/frame-transitive.yo#probe_quiet` | KR | Holds for a value the call was not passed. Not for a shared cell: OWN-5. In a build, what is behind a reference is not known after a call that may write through a raw pointer, whatever the call was passed (`valid/frame-transitive.yo#probe_quiet`) |
| OWN-4 | not yet | A function that returns a reference | `ensures(r.* > i32(0))` | runs: `cli/contracts-runtime-reference-result` | proved: `prove-yir/returns.yo#first_of` | refused: `internal/verifier-negative.test.yo#a call whose result may keep a` | KR | CI: refused only where the result may keep a `&mut` parameter's borrow |
| OWN-5 | not yet | The value inside a `Box`, `Rc`, `Arc`, `Cell` or `RefCell` | `ensures(c.*.with(v => v.*) == i32(0))` | runs: not tested | runs: `valid/frame-boundary-cell-handle.yo#probe`, `valid/frame-boundary-cell-global.yo#probe` | refused: `valid/frame-boundary-cell-handle.yo#probe`, `valid/frame-boundary-cell-global.yo#probe` | S7 | A call that gets a handle by `&` can change the cell |

## Suspending code and threads

| Id | Answer | What | Example clause | Today | In a build | In CI, by Z3 | Planned | Note |
| --- | --- | --- | --- | --- | --- | --- | --- | --- |
| SUS-1 | can | Each item a generator yields | `ensures(yields(g, v => (v >= i32(0))))` | runs: `cli/contracts-runtime-yields-fails-at-an-item` | runs: `valid/yields-evens.yo#evens`, `valid/yields-next-arm.yo#first_even` | proved: `valid/yields-evens.yo#evens`, `valid/yields-next-arm.yo#first_even` | L6 | |
| SUS-2 | can | Each step of a coroutine | `accepts(c, a => ..), yields(c, (a, v) => ..), completes(c, (a, r) => ..)` | runs: `cli/contracts-runtime-coro-accepts-fails-at-a-resume`, `cli/contracts-runtime-coro-completes-fails-at-each-exit` | none | proved: `valid/coro-exchange.yo#exchange`, `valid/coro-mean.yo#running_mean` | L6 | |
| SUS-3 | not yet | How many items come | none | no clause | none | none | no plan | A step clause speaks of one step |
| ASY-1 | not yet | What an async function asks of its caller | `requires(n > i32(0))` | runs: not tested | none | not tested | L6 | |
| ASY-2 | not yet | What an awaited future gives | `ensures(io.await(r) > n)` | refused: not tested | none | none | no plan | Put the clause on an ordinary function that the async body calls |
| ASY-3 | not yet | The checks inside an async body | no clause needed | guard: not tested | proved: `prove-yir/waits.yo#own_values.async` | not tested | KR | What an `await` gives is any value, and so is a global, or a place whose address the body gave away, after it |
| THR-1 | not yet | A function's own clauses, when a thread runs it | `ensures(r > n)` | runs: not tested | none | not tested | KR | Nothing will be known of what `join` returns |
| THR-2 | not yet | Data that threads share | `ensures(m.with_lock(v => v.*) > i32(1))` | runs: not tested | runs: `prove-yir/shared.yo#locked_twice_wrong`, `prove-yir/shared.yo#read_twice_wrong` | not tested | no plan | Another thread may change it right after the check. There is no clause for what a lock guards |
| THR-3 | can | No data race in safe code | no clause needed | decided: `tests/send-sync.test.yo`, `cli/check-spawn-reaches-non-send-global-rejected` | none | none | done | By `Send` and `Sync`, not by the prover |
| THR-4 | cannot | No deadlock; a waiting task runs again; the order of tasks | none | no clause | none | none | never | By design: a clause speaks of one moment in one call. One case is caught at run time: a thread that locks its own mutex again |

## Outside the program

| Id | Answer | What | Example clause | Today | In a build | In CI, by Z3 | Planned | Note |
| --- | --- | --- | --- | --- | --- | --- | --- | --- |
| FFI-1 | cannot | A contract on a C function | `requires(x > i32(0))` on an `extern` | refused: `invalid/contract-on-c-include.yo` | none | none | never | In principle: there is no Yo body to prove. Write it on the Yo function around the call |
| FFI-2 | cannot | What a C function does | `ensures(r >= i32(0))` on the function around it | runs: not tested | runs: `prove-yir/shared.yo#from_c_wrong` | none | never | In principle, as FFI-1. The clause around it is checked at run time |
| FFI-3 | cannot | Code inside `unsafe(...)` | `requires(unsafe(p.*) > i32(0))` | runs: not tested | none | none | never | By decision D15 of `DEFAULT_ON_VERIFICATION`: such a function keeps its contract as run-time checks |
| FFI-4 | cannot | A function marked `assumed()` | `ensures(r >= i32(0)), assumed()` | runs: not tested | none | assumed: `valid/assumed-body.yo#assumed_double` | never | By request: the mark says "believe this". The builds' prover believes nothing: a clause that can run is a check of that function, and a caller uses it because the call has passed it; one that cannot run is no premise (`prove-yir/shared.yo#believed_wrong`) |
| IO-1 | not yet | A function that reads, writes or connects | `ensures(r.is_ok())` | runs: not tested | none | not tested | KR | Nothing will be known of what the call gives, so both `.Ok` and `.Err` must fit the clause |
| IO-2 | cannot | What a file, the network, the clock or a user gives | none | no clause | none | none | never | In principle: it is not in the program. Check the input, and state what the checked value satisfies |
| MEM-1 | cannot | An allocation succeeds | none | guard: `cli/global-allocator-tlsf-oom` | none | none | never | A failed one ends the process |
| MEM-2 | cannot | How much memory or stack is used; nothing leaks | none | no clause | none | none | never | By design: a clause reads values, and memory use is not one. Tests can catch a leak: `yo test --allocator debug` |
| TIM-1 | cannot | How long it takes | none | no clause | none | none | never | By design, as MEM-2. Use `yo bench` |
| SEC-1 | cannot | Secrets do not leak; the time does not depend on a secret | none | no clause | none | none | never | By decision (`FORMAL_VERIFICATION`, Non-goals) |
| CMP-1 | not yet | The printed C does what the Yo source says | none | no clause | none | none | PROVEN_CORE | From KR a proved check stays in every `yo test` build, so a wrong proof can be caught there |
| CMP-2 | cannot | The C compiler and the machine are right | none | no clause | none | none | never | Trusted. Not ours to prove |

## Contracts themselves

| Id | Answer | What | Example clause | Today | In a build | In CI, by Z3 | Planned | Note |
| --- | --- | --- | --- | --- | --- | --- | --- | --- |
| SPC-1 | can | A claim about code, stated outside it | `law(fn(x : i64, ensures(abs_value(x) >= i64(0))) -> unit)` | unchecked: `cli/check-counts-a-test-files-law-unchecked` | none | proved: `valid/law-abs-nonneg.yo#abs_doubles_nonneg` | K6 | |
| SPC-2 | can | A lemma by induction | `lemma(...)` with `decreases(n)` | unchecked: not tested | none | proved: `valid/lemma-member-frame.yo#member_frame`, `valid/lemma-member-frame-bounded.yo#member_frame` | K6 | You write the induction as a recursive call |
| SPC-3 | can | A refined parameter type | `denom : refine(i32, non_zero)` | unchecked: `cli/check-counts-each-call-and-refinement-unchecked` | none | proved: `valid/refine-nonzero.yo#caller_ok`, `valid/spec-alias-generic.yo#band_caller` | K6 | It never runs. Use `requires` where you need the check today |
| SPC-4 | can | A recursive `logic` function | `ensures(!r \|\| all_pos(n))` | unchecked: not tested | none | proved: `valid/dml-member.yo#contains`, `valid/ghost-fn-recursive.yo#check_all`, `valid/ghost-fn-recursive-bounded.yo#check_all` | K6 | It takes no `requires`, so an index in its body is proved to be in bounds only when the body guards it (`n > xs.len()`): `valid/ghost-fn-recursive-bounded.yo` does, `valid/ghost-fn-recursive.yo` does not |
| LIM-1 | cannot | The contract says what you meant | none | no clause | none | none | never | In principle: only a reader can tell. A contract that claims nothing is accepted in silence today ([the issue](../../issues/2026-12-22-a-contract-that-claims-nothing-is-accepted-in-silence.md)) |
| LIM-2 | cannot | A proof is found for every true clause | none | no clause | none | none | never | In principle. What is not proved stays a check |

## Not tested

Each status marked `not tested` above, and what was seen when it was tried by hand on 2026-12-24. **Today** was
tried with v0.2.93: the clause held for one input and stopped the program for another, unless the line says
otherwise. **CI** was tried with `yo verify` of v0.2.91, the last release that had the command, and the Z3 that CI
uses. A line leaves this table when a file in the tree shows it.

| Id | Column | Seen by hand |
| --- | --- | --- |
| INT-4 | CI | Asked for with `--elision`, `a + 1` under `a < 100` was proved not to overflow. No CI test asks |
| INT-5 | Today, CI | CI: refused, `wrapping_add` is a call it does not enter |
| INT-6 | Today | A narrowing `u8(300)` gave 44 and did not stop the program |
| INT-7 | Today, CI | Today: a false clause stopped the program. CI: not tried, v0.2.91 has no `BigNat` |
| DIV-2 | CI | Asked for with `--elision`, proved when the `requires` rules the case out |
| BIT-1 | Today | As expected |
| BIT-2 | CI | Proved with `n < 32`, refuted without it |
| BIT-3 | Today, CI | CI: `&`, bitwise or and `^` were each proved |
| FLT-1 | Today, CI | CI: refused, a float parameter is outside its subset |
| FLT-2 | CI | Refused, as FLT-1 |
| STR-2 | Today | `starts_with` and `<` as expected |
| OPT-5 | CI | Not settled: that release refused the program for another reason (E0611) |
| OPT-6 | Today, CI | CI: refused, a struct parameter is outside its subset |
| OPT-7 | Today, CI | Today (v0.2.96's code): a false clause stopped the program. CI: refused, the conversion is a call it does not enter |
| SCT-1 | Today | As expected, through `&mut P` with `old` |
| SCT-2 | Today, CI | CI: refused, both the literal and the field write |
| COL-1 | Today | A `push` under a clause that says the length stays stopped the program |
| COL-4 | Today, CI | Today: only a true clause was tried. CI: refused, an index write needs a fixed array |
| COL-5 | Today, CI | Today: `HashMap` and `BTreeMap`. CI: refused, a map parameter is outside its subset |
| COL-6 | Today | Counted at a call. Not counted when nothing calls the function ([the issue](../../issues/2026-12-24-a-requires-that-cannot-run-is-not-counted-when-nothing-calls-the-function.md)) |
| REC-2 | Today | Counted |
| FUN-2 | Today | As expected, with a closure |
| FUN-3 | Today | The error is `Expected a function type`, which does not name the clause |
| FUN-4 | Today | As expected |
| TRT-2 | Today | Counted, as `impl-variance` |
| OWN-5 | Today | As expected, with `Rc(RefCell(i32))` |
| ASY-1 | Today, CI | Today: stopped at the call. CI: refused |
| ASY-2 | Today | E0901: reading the result would move the future |
| ASY-3 | Today, CI | Today: a division by zero after an `await` stopped the program. CI: refused, as ASY-1 |
| THR-1 | Today, CI | CI: refused, `Thread.spawn` is a call it does not enter |
| THR-2 | Today, CI | Today: with one thread only. CI: refused, a `Mutex` parameter is outside its subset |
| FFI-2 | Today | As expected, around C's `abs` |
| FFI-3 | Today | A `requires` that reads through a raw pointer stopped the program |
| FFI-4 | Today | A false `ensures` stopped the program although the function is `assumed()` |
| IO-1 | Today, CI | Today: `r.is_ok()` on a missing file stopped the program. CI: refused, an `Io` parameter is outside its subset |
| SPC-2 | Today | Counted |
| SPC-4 | Today | Counted |

## Keeping this page true

**The rule** (`VERIFICATION_COVERAGE.row-per-reach` in [`DECISIONS.tsv`](../DECISIONS.tsv)): a PR that changes what
the prover reaches edits its row here. That is a new construct it proves, one it stops refusing, a clause that starts
or stops running, or a step that lands. A row says `proved` only with a fixture that CI proves.

`scripts/check-verification-coverage.py` checks it in CI's `tree-hygiene` job, in well under a second. Statuses come
from fixed sets, every named file and test exists, the counts and the table above match the rows, and each `proved`,
`refused` or `assumed` function has the outcome CI expects of it.

**Where the expected outcomes are.** A file in `tests/spec/fixtures/valid/` holds a line
`// expect-outcome: <row> <outcome>` for each function that is not proved; any other function there must be proved.
`tests/internal/verifier-fixtures.test.yo` holds Z3 to those lines, and `tests/spec/verify-fixtures-known.tsv` lists
the open misses. `tests/internal/verifier-std.test.yo` requires a proof of every function in
`tests/spec/verify-straight-line.test.yo`. The script reads the same lines and runs no prover, so a red `verify` job
means that this page may be wrong too.

**When the new prover replaces Z3.** Three things move, one at a time:

1. **KY**, the new obligation generator, is judged by Z3 on the same fixtures and the same `expect-outcome` lines.
   The column keeps its meaning. A fixture KY does not prove yet goes into KY's own list of misses, and the script
   must read that list too before the old generator is deleted.
2. **KS and K5**, the passes that search for proofs, are weaker than Z3 at first. The column "In a build" is what they
   reach. `scripts/report-fixtures.sh <yo> --record` writes the record it is checked against.
3. **K6**: Z3 leaves CI. The builds' column stays and Z3's goes.

Only the function `expected_outcome` in the script knows where the record is.

What a user needs of this page is in the manual, `docs/en-US/FORMAL_VERIFICATION.md` and its Chinese page.
