# What Yo could take from Dafny

> **Trued 2026-12-22 (with the 0.3.x plan, against `origin/develop` `3a4b8df9ab`):** Nothing here has landed. DA1 and DA7 were slotted for v0.2.89 and are not built. DA3 (trap-freedom in every mode) lost the modes; its question is open (`issues/questions/2026-10-14-overflow-trap-freedom-as-a-default-obligation.md`) and [`ROADMAP`](../ROADMAP.md) places it at K6. DA5 (one list of every assumption) is the assumptions manifest of v0.3.1. DA4's page has nothing to run until K6.

**Status: BACKLOG — research (2026-12-15); nothing adopted until the maintainer decides each item.** Written at
the maintainer's request of 2026-12-14: "i think Yo's formal verification design pretty much copied Dafny. Have we
already did audit on what we could adopt from Dafny?" The same request asked that the examples of the Dafny
online tutorial be written in Yo, and whether `==>`, `<==` and `<==>` should be added. The answer to the second
sentence is §1: no catalogue existed, and thirteen plans cite Dafny in passing, one of them for a default Dafny
does not have (§8). This document is the catalogue. §4 is the tutorial in Yo, its fifteen exercises included;
DA7 answers the operator question. Every "Yo today" claim was checked on `origin/develop` `8f192757d` with the
seed v0.2.88, whose `src/` and `std/` are the tree's (`git diff --stat c5550a37b..8f192757d -- src/ std/
build.yo` is empty), and Z3 5.1.0, by reading the cited file or by running a program through `yo verify`. Every
claim about Dafny cites its reference manual (development version, read 2026-12-14) or the tutorial (§10).
*Judgment* marks an assessment.

Companions, which this document builds on and does not repeat: [`FORMAL_VERIFICATION.md`](FORMAL_VERIFICATION.md)
(FV; D6, D7, D12), [`SPEC_AND_PROOF.md`](../reference/SPEC_AND_PROOF.md) (the mode split against Dafny's),
[`THEOREM_PROVING_NEXT.md`](../archive/THEOREM_PROVING_NEXT.md) (T1 to T4),
[`THEOREM_PROVING_DIRECTION.md`](../archive/THEOREM_PROVING_DIRECTION.md) (TPD; E2, E6, E7),
[`FSTAR_ADOPTION_CANDIDATES.md`](../archive/FSTAR_ADOPTION_CANDIDATES.md) (F7, F15),
[`AENEAS_VERUS_ADOPTION_CANDIDATES.md`](AENEAS_VERUS_ADOPTION_CANDIDATES.md) (AV1, AV8, AV11),
[`BEND_LAWS_AND_AGENT_LOOP_LESSONS.md`](../archive/BEND_LAWS_AND_AGENT_LOOP_LESSONS.md) (the definitional axiom),
[`SELF_VERIFICATION.md`](SELF_VERIFICATION.md), `docs/en-US/FORMAL_VERIFICATION.md` (the manual), and the format
precedents [`RUST_ADOPTION_CANDIDATES.md`](../archive/RUST_ADOPTION_CANDIDATES.md) and
[`ZIG_ADOPTION_CANDIDATES.md`](../archive/ZIG_ADOPTION_CANDIDATES.md).

## 0. The verdict in six sentences

1. **Yo's verifier is Dafny's design, and most of the tutorial reads in Yo almost unchanged.** A contract, an
   `assert`, a spec function, a loop `invariant`, `decreases`, a quantifier and a lemma are one construct in both.
   Of the 58 definitions that the sixteen ported programs report (§4.2), 35 are `ok`, 11 are `refuted` and 6 are
   `unproven`; 4 are outside the verifiable subset and 2 fail it. `ComputeFib`, `Find`, `FindMax` and the binary
   search prove with the annotations the tutorial gives; Exercises 8 and 9 need one bound more.
2. **The integer model is the largest difference to a reader.** Dafny's `int` has no upper bound; Yo's `i32` is
   32 bits (D6). Five places in the ports meet it: `Abs` at the minimum, Exercise 2, Exercise 6's `n + 2`, the
   binary search's `(low + high) / 2`, whose fix Dafny's manual gives for its own bounded types, and the `i + 2`
   that two Fibonacci invariants reach after a step (`fib(i + 1)` at the next `i`). Overflow is not an obligation, so `Abs` with no contract is `ok — no
   obligations` although it aborts at the minimum (DA3).
3. **Two verifier gaps hide a refutation: one behind a subset error, one behind a timeout.** A `while` whose body
   does not begin with `invariant(...)` is a subset error, where the tutorial's first `Find` simply has none (DA1).
   And a recursive `logic` function unfolds with no bound: `assert(fib(u32(0)) == u32(1))` spends the whole budget
   as `unproven` where one unfolding decides it, and Dafny's default fuel bounds the unfolding (§11.2.8; Dafny
   itself was not run). All six `unproven` definitions have a counter-example that the solver does not find in the
   budget. Five of them reach a recursive `logic` function (DA2); the sixth is the binary search's overflowing
   midpoint, whose counter-example appears once a `requires` narrows the length (§4.3 item 1).
4. **Of the 11 `refuted`, 7 are the tutorial's own lessons** (a false assertion, an invariant that is not
   maintained, a loop that makes no progress), 3 meet the integer model at the minimum or at the midpoint, and 1,
   Exercise 6, is both. Each counter-example names the values, as Dafny's does.
5. **Operators: add `<==>` (DA7); `<==` earns its place only with `calc` (T3).** `==>` exists and is legal only
   in specifications. `<==` and `<==>` do not exist. `(p) == (q)` on two `bool`s proves today, and
   `a ==> b ==> c` groups to the left in Yo and to the right in Dafny.
6. **One finding is filed, in two shapes, and four records are corrected.** An enum payload carries no sort in
   the verifier: as a `match` binder it is one bit wide, and a list behind an `Option` is an `Int`. Either way
   the function is a `solver-error` (S2, §4.4). FV's D12 credits Dafny with partial correctness by default; Dafny
   proves termination by default (§8).

## 1. What had been done before this audit

| Doc | What it says about Dafny | Gap |
| --- | --- | --- |
| FV | "Dafny-style" (:1); D6 keeps bitvectors; D12 took partial correctness as "Dafny's stance" until this PR corrected it (:393, :1980, :2136) | Dafny has no such default (§8) |
| [`SPEC_AND_PROOF.md`](../reference/SPEC_AND_PROOF.md) §2 | The modes against Dafny's `function`, `ghost function`, `lemma` and `method` (:87); a contracted executable function is not callable from a specification, "Dafny's rule for a `method`" (:238); `requires` on a spec function, Dafny's rule, tried and dropped (:260, :363) | The mode split, decided. Nothing on loops, integers or operators |
| [`THEOREM_PROVING_DIRECTION.md`](../archive/THEOREM_PROVING_DIRECTION.md) §3, §4 | Dafny 82.2% in Vericoding and 49.4% in AlgoVeri; E2 `assert_by` "following Dafny §8.17"; E6, lemmas "on the Dafny `Std/Arithmetic` layout"; T2-lite, auto-induction "as Dafny does by default" | The numbers and three items. The tool was not read |
| [`FSTAR_ADOPTION_CANDIDATES.md`](../archive/FSTAR_ADOPTION_CANDIDATES.md) F7, F10 | Fuel and `calc`, as F\* has them | F\*'s Dafny, one line each |
| [`BEND_LAWS_AND_AGENT_LOOP_LESSONS.md`](../archive/BEND_LAWS_AND_AGENT_LOOP_LESSONS.md) :209-221 | "Dafny's answer, adopted here": a spec function gets a symbol and a definitional axiom "with fuel 1" | The axiom landed; the bound did not (§4.3) |
| [`SELF_VERIFICATION.md`](SELF_VERIFICATION.md) :101-111 | Dafny's compiler as the precedent for "no SMT-contract language has verified its own compiler" | One backend is now in Dafny (§8) |
| `docs/en-US/FORMAL_VERIFICATION.md` | "in the Dafny/SPARK tradition"; "Dafny modular model" | The manual does not say where Yo differs |

So: no catalogue, no source read at a date, and no program of Dafny's run against Yo's verifier.

## 2. What Dafny is

| | Dafny | Yo today |
| --- | --- | --- |
| Shape | A verifier for a language of its own: a method becomes a Boogie procedure and Z3 discharges its obligations; latest release 4.11.0 (2025-08-25) | A pass of the compiler over the evaluated program (FV D4), with in-memory terms and SMT-LIB sent direct to Z3 (D5) |
| Integers | `int`, `nat` and `real` are unbounded. A bounded type is a `newtype` with a predicate, and "the newtype operations are defined only if the result satisfies the predicate Q" (§5.7) | Exact-width bitvectors (D6). Safe code traps on overflow; the trap is an obligation only under `--elision` |
| Heap | Classes, arrays, sequences, sets and maps. A function's `reads` is empty by default and so is a method's `modifies` (§7.1.5, §7.1.6) | No heap in the subset: an `ArrayList(T)`, an `Array(T, N)`, and `old` on the one `&mut` parameter |
| Termination | Proved by default for loops, methods and functions; `decreases` is inferred ("Dafny will make a guess"); `decreases *` opts out, "but not functions and not ghost methods, including lemmas" (§7.1.3) | Partial correctness by default (D12); `decreases(...)` opts in |
| Recursive functions | Unfolded under fuel: "The default fuel setting for recursive functions is 1,2"; `{:fuel X,low,high}` per scope (§11.2.8) | One symbol and one axiom, with no bound (DA2) |
| Quantifiers | Triggers are inferred by default (`/autoTriggers:1`, §13.9.7), with a warning on a matching loop (§12.8) | Every user quantifier goes to MBQI |
| Induction | Automatic: `-induction:4` by default, "apply induction as requested, and for all lemmas" (§13.9.7) | A `lemma` is written; auto-induction is T2-lite |
| Library | `Source/DafnyStandardLibraries/src/Std/Arithmetic/DivMod.dfy`: 121 lemma declarations, 60 ending in `Auto`; `Arithmetic/Mul.dfy`: 53 and 26; `Collections/Seq.dfy`: 50 | `std/spec/` holds no lemma (T1) |
| Trust | Boogie, the translation, Z3; `assume`, `{:axiom}`, `{:verify false}`, which `dafny audit` lists: "to ensure that all assumptions are intentional and acknowledged" (§13.6) | The encoder and Z3; `assumed()` is counted in the report (AV8) |
| Its own compiler | Written in C#, with one backend in Dafny: `Source/DafnyCore/Backends/Rust/Dafny-compiler-rust.dfy`, 189,672 bytes | Written in Yo ([`SELF_VERIFICATION.md`](SELF_VERIFICATION.md)) |

Two facts shape the verdicts.

**Dafny's integers are mathematics, and a machine integer is a type.** Every example in the tutorial is written
in `int`, and nothing overflows: "the Abs method we have already seen is defined for all integers, and so has no
preconditions". Where Dafny needs a bounded value it declares a `newtype`, and every operation on it is then a
proof obligation. Yo starts from the machine integer. The tutorial's overflow sites are what that costs a reader;
`REFUTED counter-example: x = #x80000000` is what it buys.

**Dafny bounds what the solver does and says so with an attribute.** Fuel, triggers and the induction level are
three knobs set per scope. Yo has one knob, the rlimit, and a deterministic retry. That is the right default for
LLM authorship (FV D7), and it is why the two places with no bound end in a timeout instead of a verdict.

## 3. Where Yo and Dafny already agree

Listed so nobody proposes it again.

| Dafny | Yo today | Where |
| --- | --- | --- |
| Several `requires` or `ensures` clauses are their conjunction (§7.1.2) | One clause of each; the conjuncts are comma-separated | `b03` (`Abs_full`), `b08` |
| `assert P` is proved from what the path knows | `assert(P)`; a false one is `REFUTED` with values | `b02` |
| A `function` is transparent to its callers; a `method` is known by its contract | `logic(...)` is an axiom; an `fn` is used through `ensures` | `b04` |
| A loop invariant is proved on entry and preserved by the body | `loop-invariant-entry`, `loop-invariant-iterate` | `b06` |
| `decreases` is bounded below and strictly smaller each time round | `loop-variant-nonneg`, `loop-variant-decreases` | `b07` |
| A recursive function's `decreases n` is proved at each recursive call | `logic@…/decreases-step`, `decreases-step~2`: `n - 1 < n`, `n - 2 < n` | `b05`, `b10` |
| `requires` and `ensures` are "well-formed independent of the body" (§7.8): no out-of-bounds read, no division by zero | A read or a divisor in a clause owes `index-in-bounds` or `divisor-nonzero`. A quantified read is the exception (§4.3) | §4.3 |
| A lemma is a ghost method with `ensures`, proved by recursion on a measure | `lemma(...)` with `decreases(...)` | SPEC_AND_PROOF §4 |
| `-rlimit`: "a more deterministic approach than setting a time limit" (§13.9.9) | `:rlimit` per query and one 20× retry (D7) | FV D7 |
| An efficient body for a function: `function … by method` (§6.4.3) | Two definitions: a `logic` and an `fn` with `ensures(y == abs(x))` | `b04`, `b05` |

## 4. The tutorial, ported

### 4.1 The sixteen programs

Run on 2026-12-15 with the seed v0.2.88: `yo verify <file>` at the default budget, a private
`YO_VERIFY_CACHE_DIR`, Z3 5.1.0. Every program of the tutorial is ported, and its fifteen exercises. `int` is
`i32`, `nat` is `u32`, `array<int>` is `&ArrayList(i32)`, and "not found" is `xs.len()`: a Yo index is unsigned,
and a `-1` is not one. Each file starts with the pragma and the two imports of `b01`, and is formatted by
`yo fmt`. Files: `~/Workspace/Yo-wt/v0273/probe-dafny/doc-blocks/` (not in the repository).

| File | Ports | Outcome |
| --- | --- | --- |
| `b01-abs` | Methods; Pre- and Postconditions: `Abs`, `MultipleReturns` | 2 `ok`, 1 `refuted`, 1 outside the subset |
| `b02-assert` | Assertions: `Abs` with body `0`, two tests, several locals | 2 `ok`, 1 `refuted`, 1 outside the subset |
| `b02b-exercises` | Exercises 0 to 4: `Max`, a test of it, `Abs` for negatives, `y := x + 2`, `max` as a function | 6 `ok`, 1 `refuted` |
| `b03-impl` | An implication in a postcondition; the complete `Abs`; a caller | 3 `ok` |
| `b04-function` | Functions: `abs`, `m`, Exercise 5 | 2 `ok` |
| `b05-fib` | The recursive `fib`, a claim about it, `ComputeFib` before and after the `n == 0` case | 3 `ok`, 1 `unproven` |
| `b05b-fib-exercises` | Exercises 8 and 9, each with and without a bound on `n` | 3 `ok`, 2 `unproven` |
| `b06-loops` | Loop Invariants: the four invariants of `count_up` | 2 `ok`, 2 `refuted`, 1 subset error |
| `b06b-loops-exercises` | Exercises 6 and 7: `n + 2` in the invariant; the guard `i != n` | 1 `ok`, 1 `refuted` |
| `b07-termination` | Termination: `count_down`, `count_up_term`, and two loops with no proof of it | 3 `ok`, 1 `refuted` |
| `b07b-termination-exercise` | Exercise 10: the guard `i != n`, no invariant, a measure | 1 `refuted`, 1 outside the subset |
| `b08-search` | Arrays, Quantifiers, Predicates: `sorted`, `Find` in three steps, Exercise 11's `FindMax` | 3 `ok`, 1 subset error |
| `b08b-search-exercises` | Exercises 12 and 13: a stricter `sorted`; a list that may be absent | 1 `ok`, 1 outside the subset |
| `b09-bsearch` | Binary search: the tutorial's midpoint, it again where the sum can wrap, the safe midpoint | 1 `ok`, 1 `refuted`, 1 `unproven` |
| `b09b-bsearch-exercise` | Exercise 14: `low = mid` with and without a measure; `high = mid - 1` | 1 `ok`, 2 `refuted` |
| `b10-fuel` | The recursive `fib` and three claims about it | 2 `ok`, 2 `unproven` |

Each program below is followed by its report, with the `check:` lines, the two header lines and the run's
`harness OK` line removed. In a report line `fn@file:N`, `N + 1` is the line of the function's `fn`; the
`@line:col` after the slash of an obligation names its site.

### 4.2 The programs and their reports

#### Methods, contracts, assertions, Exercises 0 to 4 (`b01`, `b02`, `b02b`)

```yo
pragma(Pragma.Verify);
{ assert } :: import("std/assert");
{ ArrayList } :: import("std/collections/array-list");

// Dafny: method Abs(x: int) returns (y: int) { if x < 0 { return -x; } else { return x; } }
Abs :: (fn(x : i32) -> (y : i32))({
  if(x < 0, {
    return(-x);
  });
  return(x);
});

// Dafny: ... ensures 0 <= y   (the faithful port: no precondition)
Abs_nonneg :: (fn(x : i32, ensures(y >= i32(0))) -> (y : i32))({
  if(x < 0, {
    return(-x);
  });
  return(x);
});

// The range the bitvector model needs.
Abs_ranged :: (
  fn(x : i32, requires(x >= i32(-2147483647)), ensures(y >= i32(0))) -> (y : i32)
)({
  if(x < 0, {
    return(-x);
  });
  return(x);
});

// Dafny: method MultipleReturns(x: int, y: int) returns (more: int, less: int)
MultipleReturns :: (fn(x : i32, y : i32) -> (r : Tuple(i32, i32)))({
  (x + y, x - y)
});
```

```text
  ok       fn@b01-abs.yo:5 [verify] — no obligations
  refuted  fn@b01-abs.yo:13 [verify]
    fn@b01-abs.yo:13/ensures#0@16:5: REFUTED  counter-example: x = #x80000000
  ok       fn@b01-abs.yo:22 [verify] — 2 obligation(s) proved
  n/a      fn@b01-abs.yo:31 [verify] — no contracts; body outside the verifiable subset: call to an uncontracted, untyped callee
verify: 2 ok, 0 assumed, 1 outside-subset, 0 unproven, 0 infeasible, 0 contradictory, 1 refuted, 0 solver-error, 0 subset-error (1 of the ok vacuous; 1 of 4 functions covered; 0 trivial, 0 unprobed, 0 restated) — 4 queries, 0 cached (0%), 0 folded, 2 probe queries (0 cached), 162 ms
```

```yo
pragma(Pragma.Verify);
{ assert } :: import("std/assert");
{ ArrayList } :: import("std/collections/array-list");

// Dafny: Abs whose body is y := 0
Abs_zero :: (fn(x : i32, ensures(y >= i32(0))) -> (y : i32))(i32(0));

// Dafny: var v := Abs(3); assert 0 <= v;
Testing_abs_zero :: (fn() -> unit)({
  v := Abs_zero(i32(3));
  assert(v >= i32(0));
});

// Dafny: ... assert v == 3;   (refuted: the contract says less)
Testing_abs_zero_eq :: (fn() -> unit)({
  v := Abs_zero(i32(3));
  assert(v == i32(3));
});

// Dafny: var x, y, z: bool := 1, 2, true;
multi_local :: (fn() -> (r : i32))({
  (x, y, z) := (i32(1), i32(2), true);
  assert(z);
  x + y
});
```

```text
  ok       fn@b02-assert.yo:5 [verify] — 1 obligation(s) proved
  ok       fn@b02-assert.yo:8 [verify] — 1 obligation(s) proved
  refuted  fn@b02-assert.yo:14 [verify]
    fn@b02-assert.yo:14/assert: REFUTED  counter-example: __ret_0 = #x00000000
  n/a      fn@b02-assert.yo:20 [verify] — no contracts; body outside the verifiable subset: assignment to a non-name (field writes are outside the subset; index writes need a bound array)
verify: 2 ok, 0 assumed, 1 outside-subset, 0 unproven, 0 infeasible, 0 contradictory, 1 refuted, 0 solver-error, 0 subset-error (0 of the ok vacuous; 2 of 4 functions covered; 0 trivial, 0 unprobed, 0 restated) — 2 queries, 0 cached (0%), 1 folded, 1 probe queries (1 cached), 71 ms
```

```yo
pragma(Pragma.Verify);
{ assert } :: import("std/assert");
{ ArrayList } :: import("std/collections/array-list");

// Exercise 0: the maximum of two integers.
Max :: (
  fn(x : i32, y : i32, ensures(r >= x, r >= y, (r == x) || (r == y))) -> (r : i32)
)(if(x >= y, x, y));

// Exercise 1: a test of Max.
Testing_max :: (fn() -> unit)({
  m := Max(i32(3), i32(5));
  assert(m == i32(5));
});

// Exercise 2: Abs only for negative values, with one return statement.
// `x >= -2147483647` is the bitvector model's: `-x` overflows at the minimum.
Abs_neg :: (
  fn(x : i32, requires(x < i32(0), x >= i32(-2147483647)), ensures(y >= i32(0))) -> (y : i32)
)(-x);

// The faithful port, one precondition: proved, and it aborts at the minimum.
Abs_neg_faithful :: (fn(x : i32, requires(x < i32(0)), ensures(y >= i32(0))) -> (y : i32))(-x);

// Exercise 3: the body is `y := x + 2`, then `y := x + 1`: which precondition does each need?
Abs_plus_two :: (fn(x : i32, requires((x + i32(2)) >= i32(0)), ensures(y >= i32(0))) -> (y : i32))(x + i32(2));

Abs_plus_one :: (fn(x : i32, requires((x + i32(1)) >= i32(0)), ensures(y >= i32(0))) -> (y : i32))(x + i32(1));

// Exercise 4: `max` as a function, and a test of it.
max :: logic((fn(x : i32, y : i32) -> i32)(if(x >= y, x, y)));
Testing_max_fn :: (fn() -> unit)({
  assert(max(i32(3), i32(5)) == i32(5));
  assert(max(i32(5), i32(3)) == i32(5));
});
```

```text
  ok       fn@b02b-exercises.yo:6 [verify] — 3 obligation(s) proved
  ok       fn@b02b-exercises.yo:10 [verify] — 1 obligation(s) proved
  ok       fn@b02b-exercises.yo:18 [verify] — 1 obligation(s) proved
  refuted  fn@b02b-exercises.yo:22 [verify]
    fn@b02b-exercises.yo:22/ensures#0: REFUTED  counter-example: x = #x80000000
  ok       fn@b02b-exercises.yo:25 [verify] — 1 obligation(s) proved
  ok       fn@b02b-exercises.yo:27 [verify] — 1 obligation(s) proved
  ok       fn@b02b-exercises.yo:31 [verify] — 2 obligation(s) proved
verify: 6 ok, 0 assumed, 0 outside-subset, 0 unproven, 0 infeasible, 0 contradictory, 1 refuted, 0 solver-error, 0 subset-error (0 of the ok vacuous; 6 of 7 functions covered; 0 trivial, 0 unprobed, 0 restated) — 8 queries, 0 cached (0%), 2 folded, 7 probe queries (1 cached), 425 ms
```

#### Implication in a postcondition (`b03`)

```yo
pragma(Pragma.Verify);
{ assert } :: import("std/assert");
{ ArrayList } :: import("std/collections/array-list");

// Dafny: ensures 0 <= x ==> y == x
Abs_impl :: (
  fn(x : i32, requires(x >= i32(-2147483647)), ensures(y >= i32(0), (x >= i32(0)) ==> (y == x))) -> (y : i32)
)({
  if(x < 0, {
    return(-x);
  });
  return(x);
});

// The complete annotation: three postconditions in one `ensures(...)`.
Abs_full :: (
  fn(
    x : i32,
    requires(x >= i32(-2147483647)),
    ensures(
      y >= i32(0),
      (x >= i32(0)) ==> (y == x),
      (x < i32(0)) ==> (y == (i32(0) - x))
    )
  ) -> (y : i32)
)({
  if(x < 0, {
    return(-x);
  });
  return(x);
});

// A caller learns v == 3 from the contract alone.
Testing_full :: (fn() -> unit)({
  v := Abs_full(i32(3));
  assert(v == i32(3));
});
```

```text
  ok       fn@b03-impl.yo:6 [verify] — 4 obligation(s) proved
  ok       fn@b03-impl.yo:24 [verify] — 6 obligation(s) proved
  ok       fn@b03-impl.yo:33 [verify] — 2 obligation(s) proved
verify: 3 ok, 0 assumed, 0 outside-subset, 0 unproven, 0 infeasible, 0 contradictory, 0 refuted, 0 solver-error, 0 subset-error (0 of the ok vacuous; 3 of 3 functions covered; 0 trivial, 0 unprobed, 0 restated) — 11 queries, 6 cached (54%), 1 folded, 5 probe queries (3 cached), 171 ms
```

#### Functions and Exercise 5 (`b04`)

```yo
pragma(Pragma.Verify);
{ assert } :: import("std/assert");
{ ArrayList } :: import("std/collections/array-list");

// Dafny: function abs(x: int): int { if x < 0 then -x else x }
abs :: logic((fn(x : i32) -> i32)(if(x < i32(0), i32(0) - x, x)));

// Dafny: method m() { assert abs(3) == 3; }
m :: (fn() -> unit)({
  assert(abs(i32(3)) == i32(3));
});

// Exercise 5: the method's postcondition names the spec function.
Abs_by_abs :: (fn(x : i32, requires(x >= i32(-2147483647)), ensures(y == abs(x))) -> (y : i32))(
  if(x < i32(0), i32(0) - x, x)
);
```

```text
  ok       fn@b04-function.yo:8 [verify] — 1 obligation(s) proved
  ok       fn@b04-function.yo:13 [verify] — 1 obligation(s) proved
verify: 2 ok, 0 assumed, 0 outside-subset, 0 unproven, 0 infeasible, 0 contradictory, 0 refuted, 0 solver-error, 0 subset-error (0 of the ok vacuous; 2 of 2 functions covered; 0 trivial, 0 unprobed, 0 restated) — 1 queries, 0 cached (0%), 1 folded, 1 probe queries (0 cached), 87 ms
```

#### `ComputeFib` and Exercises 8 and 9 (`b05`, `b05b`)

```yo
pragma(Pragma.Verify);
{ assert } :: import("std/assert");
{ ArrayList } :: import("std/collections/array-list");

// Dafny: function fib(n: nat): nat { if n == 0 then 0 else if n == 1 then 1 else fib(n-1) + fib(n-2) }
// Yo requires `decreases` on a recursive `logic` function.
fib :: logic(
  (fn(n : u32, decreases(n)) -> u32)(
    cond(
      (n == u32(0)) => u32(0),
      (n == u32(1)) => u32(1),
      true => (fib(n - u32(1)) + fib(n - u32(2)))
    )
  )
);

fib_test :: (fn() -> unit)({
  assert(fib(u32(6)) == u32(8));
});

// Dafny: ComputeFib before the n == 0 special case.  `a, b := b, a + b` is a
// parallel assignment in Dafny; Yo needs a temporary.
ComputeFib_entry :: (fn(n : u32, ensures(b == fib(n))) -> (b : u32))({
  mut(i) := u32(1);
  mut(a) := u32(0);
  mut(b) := u32(1);
  while(i < n, {
    invariant(i > u32(0), i <= n, a == fib(i - u32(1)), b == fib(i));
    mut(t) := b;
    b = (a + b);
    a = t;
    i = (i + u32(1));
  });
  b
});

// The completed ComputeFib.
ComputeFib :: (fn(n : u32, ensures(b == fib(n))) -> (b : u32))({
  if(n == u32(0), {
    return(u32(0));
  });
  mut(i) := u32(1);
  mut(a) := u32(0);
  mut(b) := u32(1);
  while(i < n, {
    invariant(i > u32(0), i <= n, a == fib(i - u32(1)), b == fib(i));
    mut(t) := b;
    b = (a + b);
    a = t;
    i = (i + u32(1));
  });
  b
});
```

```text
  ok       logic@b05-fib.yo:7 [verify] — 2 obligation(s) proved
  ok       fn@b05-fib.yo:16 [verify] — 1 obligation(s) proved
  unproven  fn@b05-fib.yo:22 [verify]
    fn@b05-fib.yo:22/loop-invariant-entry: UNPROVEN  unknown: rlimit exhausted (100000081 of 100000000)
  ok       fn@b05-fib.yo:37 [verify] — 4 obligation(s) proved
verify: 3 ok, 0 assumed, 0 outside-subset, 1 unproven, 0 infeasible, 0 contradictory, 0 refuted, 0 solver-error, 0 subset-error (0 of the ok vacuous; 3 of 4 functions covered; 0 trivial, 0 unprobed, 0 restated) — 10 queries, 0 cached (0%), 0 folded, 2 probe queries (1 cached), 45857 ms
```

```yo
pragma(Pragma.Verify);
{ assert } :: import("std/assert");
{ ArrayList } :: import("std/collections/array-list");

// Dafny: function fib(n: nat): nat { if n == 0 then 0 else if n == 1 then 1 else fib(n-1) + fib(n-2) }
fib :: logic(
  (fn(n : u32, decreases(n)) -> u32)(
    cond(
      (n == u32(0)) => u32(0),
      (n == u32(1)) => u32(1),
      true => (fib(n - u32(1)) + fib(n - u32(2)))
    )
  )
);

// Exercise 8: `c` is the Fibonacci number after `b`.  Dafny's `b, c := c, b + c` is a parallel
// assignment; Yo takes the sum first.  The invariant speaks of `fib(i + 1 + 1)`, whose index
// wraps at the top of u32: with no bound the iterate obligation is `unproven`.
ComputeFib_c :: (fn(n : u32, ensures(b == fib(n))) -> (b : u32))({
  if(n == u32(0), {
    return(u32(0));
  });
  mut(i) := u32(1);
  mut(b) := u32(1);
  mut(c) := u32(1);
  while(i < n, {
    invariant(i > u32(0), i <= n, b == fib(i), c == fib(i + u32(1)));
    mut(t) := (b + c);
    b = c;
    c = t;
    i = (i + u32(1));
  });
  b
});

// The same loop with the bound that keeps `i + 2` from wrapping.
ComputeFib_c_bound :: (
  fn(n : u32, requires(n < u32(4294967294)), ensures(b == fib(n))) -> (b : u32)
)({
  if(n == u32(0), {
    return(u32(0));
  });
  mut(i) := u32(1);
  mut(b) := u32(1);
  mut(c) := u32(1);
  while(i < n, {
    invariant(i > u32(0), i <= n, b == fib(i), c == fib(i + u32(1)));
    mut(t) := (b + c);
    b = c;
    c = t;
    i = (i + u32(1));
  });
  b
});

// Exercise 9: no `if`; i, a, b start at 0, 1, 0.  The invariant that fits: the pair's sum is the
// next Fibonacci number.  `fib(i + 1 + 1)` wraps as above.
ComputeFib_no_if_sum :: (fn(n : u32, ensures(b == fib(n))) -> (b : u32))({
  mut(i) := u32(0);
  mut(a) := u32(1);
  mut(b) := u32(0);
  while(i < n, {
    invariant(i <= n, b == fib(i), (a + b) == fib(i + u32(1)));
    mut(t) := b;
    b = (a + b);
    a = t;
    i = (i + u32(1));
  });
  b
});

// With the bound.
ComputeFib_no_if_sum_bound :: (
  fn(n : u32, requires(n < u32(4294967294)), ensures(b == fib(n))) -> (b : u32)
)({
  mut(i) := u32(0);
  mut(a) := u32(1);
  mut(b) := u32(0);
  while(i < n, {
    invariant(i <= n, b == fib(i), (a + b) == fib(i + u32(1)));
    mut(t) := b;
    b = (a + b);
    a = t;
    i = (i + u32(1));
  });
  b
});
```

```text
  ok       logic@b05b-fib-exercises.yo:6 [verify] — 2 obligation(s) proved
  unproven  fn@b05b-fib-exercises.yo:18 [verify]
    fn@b05b-fib-exercises.yo:18/loop-invariant-iterate: UNPROVEN  unknown: rlimit exhausted (100000108 of 100000000)
  ok       fn@b05b-fib-exercises.yo:37 [verify] — 4 obligation(s) proved
  unproven  fn@b05b-fib-exercises.yo:57 [verify]
    fn@b05b-fib-exercises.yo:57/loop-invariant-iterate: UNPROVEN  unknown: rlimit exhausted (100000087 of 100000000)
  ok       fn@b05b-fib-exercises.yo:73 [verify] — 3 obligation(s) proved
verify: 3 ok, 0 assumed, 0 outside-subset, 2 unproven, 0 infeasible, 0 contradictory, 0 refuted, 0 solver-error, 0 subset-error (0 of the ok vacuous; 3 of 5 functions covered; 0 trivial, 0 unprobed, 0 restated) — 16 queries, 0 cached (0%), 0 folded, 4 probe queries (2 cached), 39152 ms
```

#### Loop invariants and Exercises 6 and 7 (`b06`, `b06b`)

```yo
pragma(Pragma.Verify);
{ assert } :: import("std/assert");
{ ArrayList } :: import("std/collections/array-list");

// Dafny: method m(n: nat) { var i := 0; while i < n { i := i + 1; } }   (the faithful port)
count_up_noinv :: (fn(n : i32, requires(n >= i32(0))) -> unit)({
  mut(i) := i32(0);
  while(i < n, {
    i = (i + i32(1));
  });
});

// Dafny: ... while i < n invariant 0 <= i { i := i + 1; }
count_up_inv :: (fn(n : i32, requires(n >= i32(0))) -> unit)({
  mut(i) := i32(0);
  while(i < n, {
    invariant(i >= i32(0));
    i = (i + i32(1));
  });
});

// Dafny: ... then `assert i == n;`   (fails: i could have run past n)
count_up_assert :: (fn(n : i32, requires(n >= i32(0))) -> unit)({
  mut(i) := i32(0);
  while(i < n, {
    invariant(i >= i32(0));
    i = (i + i32(1));
  });
  assert(i == n);
});

// Dafny: invariant 0 <= i < n   (not maintained)
count_up_strict :: (fn(n : i32, requires(n >= i32(0))) -> unit)({
  mut(i) := i32(0);
  while(i < n, {
    invariant(i >= i32(0), i < n);
    i = (i + i32(1));
  });
});

// Dafny: invariant 0 <= i <= n   (works, and `assert i == n` proves)
count_up_ok :: (fn(n : i32, requires(n >= i32(0))) -> unit)({
  mut(i) := i32(0);
  while(i < n, {
    invariant(i >= i32(0), i <= n);
    i = (i + i32(1));
  });
  assert(i == n);
});
```

```text
  subset   fn@b06-loops.yo:5 [verify] — cannot verify: while loop without a leading invariant(...)
           while(i < n, begin(i = (i + i32(1)), ()))
  ok       fn@b06-loops.yo:13 [verify] — 2 obligation(s) proved
  refuted  fn@b06-loops.yo:22 [verify]
    fn@b06-loops.yo:22/assert: REFUTED  counter-example: __yo_hv2_i = #x7fffffff, n = #x00000000
  refuted  fn@b06-loops.yo:32 [verify]
    fn@b06-loops.yo:32/loop-invariant-entry: REFUTED  counter-example: n = #x00000000
    fn@b06-loops.yo:32/loop-invariant-iterate: REFUTED  counter-example: __yo_hv1_i = #x1fffffff, n = #x20000000
  ok       fn@b06-loops.yo:41 [verify] — 3 obligation(s) proved
verify: 2 ok, 0 assumed, 0 outside-subset, 0 unproven, 0 infeasible, 0 contradictory, 2 refuted, 0 solver-error, 1 subset-error (0 of the ok vacuous; 2 of 5 functions covered; 0 trivial, 0 unprobed, 0 restated) — 8 queries, 1 cached (12%), 2 folded, 0 probe queries (0 cached), 108 ms
```

```yo
pragma(Pragma.Verify);
{ assert } :: import("std/assert");
{ ArrayList } :: import("std/collections/array-list");

// Exercise 6: invariant 0 <= i <= n + 2.  The loop verifies; the assertion does not.
count_up_ex6 :: (fn(n : i32, requires(n >= i32(0))) -> unit)({
  mut(i) := i32(0);
  while(i < n, {
    invariant(i >= i32(0), i <= (n + i32(2)));
    i = (i + i32(1));
  });
  assert(i == n);
});

// Exercise 7: guard i != n with the original invariant.  Both hold.
count_up_ex7 :: (fn(n : i32, requires(n >= i32(0))) -> unit)({
  mut(i) := i32(0);
  while(i != n, {
    invariant(i >= i32(0), i <= n);
    i = (i + i32(1));
  });
  assert(i == n);
});
```

```text
  refuted  fn@b06b-loops-exercises.yo:5 [verify]
    fn@b06b-loops-exercises.yo:5/loop-invariant-entry: REFUTED  counter-example: n = #x7ffffffe
    fn@b06b-loops-exercises.yo:5/assert: REFUTED  counter-example: __yo_hv2_i = #x10000000, n = #x0fffffff
  ok       fn@b06b-loops-exercises.yo:15 [verify] — 3 obligation(s) proved
verify: 1 ok, 0 assumed, 0 outside-subset, 0 unproven, 0 infeasible, 0 contradictory, 1 refuted, 0 solver-error, 0 subset-error (0 of the ok vacuous; 1 of 2 functions covered; 0 trivial, 0 unprobed, 0 restated) — 6 queries, 0 cached (0%), 0 folded, 0 probe queries (0 cached), 110 ms
```

#### Termination and Exercise 10 (`b07`, `b07b`)

```yo
pragma(Pragma.Verify);
{ assert } :: import("std/assert");
{ ArrayList } :: import("std/collections/array-list");

// Dafny: var i := 20; while 0 < i invariant 0 <= i decreases i { i := i - 1; }
count_down :: (fn() -> unit)({
  mut(i) := i32(20);
  while(i > i32(0), {
    invariant(i >= i32(0));
    decreases(i);
    i = (i - i32(1));
  });
});

// Dafny: var i, n := 0, 20; while i < n invariant 0 <= i <= n decreases n - i { i := i + 1; }
count_up_term :: (fn() -> unit)({
  mut(i) := i32(0);
  mut(n) := i32(20);
  while(i < n, {
    invariant(i >= i32(0), i <= n);
    decreases(n - i);
    i = (i + i32(1));
  });
});

// The same loop with no `decreases`: verified, and nothing is proved about termination.
count_up_noterm :: (fn() -> unit)({
  mut(i) := i32(0);
  mut(n) := i32(20);
  while(i < n, {
    invariant(i >= i32(0), i <= n);
    i = (i + i32(1));
  });
});

// The loop that makes no progress: the invariants hold, `decreases` does not.
no_progress :: (fn() -> unit)({
  mut(i) := i32(0);
  mut(n) := i32(20);
  while(i < n, {
    invariant(i >= i32(0), i <= n);
    decreases(n - i);
  });
});
```

```text
  ok       fn@b07-termination.yo:5 [verify] — 4 obligation(s) proved
  ok       fn@b07-termination.yo:15 [verify] — 4 obligation(s) proved
  ok       fn@b07-termination.yo:26 [verify] — 2 obligation(s) proved
  refuted  fn@b07-termination.yo:36 [verify]
    fn@b07-termination.yo:36/loop-variant-decreases: REFUTED (folded)
verify: 3 ok, 0 assumed, 0 outside-subset, 0 unproven, 0 infeasible, 0 contradictory, 1 refuted, 0 solver-error, 0 subset-error (0 of the ok vacuous; 3 of 4 functions covered; 0 trivial, 0 unprobed, 0 restated) — 7 queries, 1 cached (14%), 7 folded, 0 probe queries (0 cached), 141 ms
```

```yo
pragma(Pragma.Verify);
{ assert } :: import("std/assert");
{ ArrayList } :: import("std/collections/array-list");

// Exercise 10: guard i != n, no invariant, `decreases n - i` (the faithful port).
ex10_noinv :: (fn() -> unit)({
  mut(i) := i32(0);
  mut(n) := i32(20);
  while(i != n, {
    decreases(n - i);
    i = (i + i32(1));
  });
});

// Exercise 10 with the empty invariant spelled out: the measure is not bounded below.
ex10_empty :: (fn() -> unit)({
  mut(i) := i32(0);
  mut(n) := i32(20);
  while(i != n, {
    invariant(true);
    decreases(n - i);
    i = (i + i32(1));
  });
});
```

```text
  n/a      fn@b07b-termination-exercise.yo:5 [verify] — no contracts; body outside the verifiable subset: while loop without a leading invariant(...)
  refuted  fn@b07b-termination-exercise.yo:15 [verify]
    fn@b07b-termination-exercise.yo:15/loop-variant-nonneg: REFUTED  counter-example: __yo_hv1_i = #x80000000
    fn@b07b-termination-exercise.yo:15/loop-variant-decreases: REFUTED  counter-example: __yo_hv1_i = #x80000014
verify: 0 ok, 0 assumed, 1 outside-subset, 0 unproven, 0 infeasible, 0 contradictory, 1 refuted, 0 solver-error, 0 subset-error (0 of the ok vacuous; 0 of 2 functions covered; 0 trivial, 0 unprobed, 0 restated) — 2 queries, 0 cached (0%), 2 folded, 0 probe queries (0 cached), 59 ms
```

#### Search, Exercises 11 to 13 (`b08`, `b08b`)

```yo
pragma(Pragma.Verify);
{ assert } :: import("std/assert");
{ ArrayList } :: import("std/collections/array-list");

// Dafny: predicate sorted(a: array<int>) reads a { forall j, k :: 0 <= j < k < a.Length ==> a[j] <= a[k] }
// Yo needs no `reads`, and one binder per `forall`.
sorted :: logic(
  (fn(xs : &ArrayList(i32)) -> bool)(
    forall(j : usize, forall(k : usize, ((j < k) && (k < xs.len())) ==> (xs(j) <= xs(k))))
  )
);

// The linear search as the tutorial writes it first: no loop invariant.
// "Not found" is the length, not -1: a Yo index is unsigned.
Find_noinv :: (
  fn(
    xs : &ArrayList(i32),
    key : i32,
    ensures(
      (r < xs.len()) ==> (xs(r) == key),
      (r == xs.len()) ==> forall(k : usize, (k < xs.len()) ==> (xs(k) != key))
    )
  ) -> (r : usize)
)({
  mut(index) := usize(0);
  while(index < xs.len(), {
    if(xs(index) == key, {
      return(index);
    });
    index = (index + usize(1));
  });
  xs.len()
});

// Dafny's next step: only `invariant forall k :: 0 <= k < index ==> a[k] != key`.
// Dafny rejects it; Yo proves it.
Find_inv_only :: (
  fn(
    xs : &ArrayList(i32),
    key : i32,
    ensures(
      (r < xs.len()) ==> (xs(r) == key),
      (r == xs.len()) ==> forall(k : usize, (k < xs.len()) ==> (xs(k) != key))
    )
  ) -> (r : usize)
)({
  mut(index) := usize(0);
  while(index < xs.len(), {
    invariant(forall(k : usize, (k < index) ==> (xs(k) != key)));
    if(xs(index) == key, {
      return(index);
    });
    index = (index + usize(1));
  });
  xs.len()
});

// Dafny: the complete method, with `invariant 0 <= index <= a.Length` added.
Find :: (
  fn(
    xs : &ArrayList(i32),
    key : i32,
    ensures(
      (r < xs.len()) ==> (xs(r) == key),
      (r == xs.len()) ==> forall(k : usize, (k < xs.len()) ==> (xs(k) != key))
    )
  ) -> (r : usize)
)({
  mut(index) := usize(0);
  while(index < xs.len(), {
    invariant(index <= xs.len(), forall(k : usize, (k < index) ==> (xs(k) != key)));
    if(xs(index) == key, {
      return(index);
    });
    index = (index + usize(1));
  });
  xs.len()
});

// Exercise 11: the index of a maximum element.
FindMax :: (
  fn(
    xs : &ArrayList(i32),
    requires(xs.len() > usize(0)),
    ensures(r < xs.len(), forall(k : usize, (k < xs.len()) ==> (xs(k) <= xs(r))))
  ) -> (r : usize)
)({
  mut(best) := usize(0);
  mut(j) := usize(1);
  while(j < xs.len(), {
    invariant(
      best < j,
      j <= xs.len(),
      forall(k : usize, (k < j) ==> (xs(k) <= xs(best)))
    );
    if(xs(j) > xs(best), {
      best = j;
    });
    j = (j + usize(1));
  });
  best
});
```

```text
  subset   fn@b08-search.yo:22 [verify] — cannot verify: while loop without a leading invariant(...)
           while(index < (xs.len)(), begin(cond((xs(index) == key) => begin(return(index), ()), true => ()), index = (index + usize(1)), ()))
  ok       fn@b08-search.yo:44 [verify] — 9 obligation(s) proved
  ok       fn@b08-search.yo:66 [verify] — 9 obligation(s) proved
  ok       fn@b08-search.yo:85 [verify] — 6 obligation(s) proved
verify: 3 ok, 0 assumed, 0 outside-subset, 0 unproven, 0 infeasible, 0 contradictory, 0 refuted, 0 solver-error, 1 subset-error (0 of the ok vacuous; 3 of 4 functions covered; 0 trivial, 0 unprobed, 0 restated) — 24 queries, 0 cached (0%), 0 folded, 8 probe queries (4 cached), 11854 ms
```

```yo
pragma(Pragma.Verify);
{ assert } :: import("std/assert");
{ ArrayList } :: import("std/collections/array-list");

sorted :: logic(
  (fn(xs : &ArrayList(i32)) -> bool)(
    forall(j : usize, forall(k : usize, ((j < k) && (k < xs.len())) ==> (xs(j) <= xs(k))))
  )
);

// Exercise 12: sorted, and every two elements distinct.
sorted_distinct :: logic(
  (fn(xs : &ArrayList(i32)) -> bool)(
    forall(j : usize, forall(k : usize, ((j < k) && (k < xs.len())) ==> (xs(j) < xs(k))))
  )
);

// The new predicate still implies the old one.
distinct_implies_sorted :: (fn(xs : &ArrayList(i32), requires(sorted_distinct(xs))) -> unit)({
  assert(sorted(xs));
});

// Exercise 13: the list may be absent.  Dafny's nullable array is `array?<int>`; Yo's is `Option`.
sorted_opt :: logic(
  (fn(o : Option(&ArrayList(i32))) -> bool)(match(o, .Some(xs) => sorted(xs), .None => false))
);

// An absent list is not sorted.
none_not_sorted :: (fn() -> unit)({
  assert(!sorted_opt(Option(&ArrayList(i32)).None));
});
```

```text
  ok       fn@b08b-search-exercises.yo:18 [verify] — 1 obligation(s) proved
  n/a      fn@b08b-search-exercises.yo:28 [verify] — no contracts; body outside the verifiable subset: non-atom enum variant in construction
verify: 1 ok, 0 assumed, 1 outside-subset, 0 unproven, 0 infeasible, 0 contradictory, 0 refuted, 0 solver-error, 0 subset-error (0 of the ok vacuous; 1 of 2 functions covered; 0 trivial, 0 unprobed, 0 restated) — 1 queries, 0 cached (0%), 0 folded, 0 probe queries (0 cached), 49 ms
```

#### Binary search and Exercise 14 (`b09`, `b09b`)

```yo
pragma(Pragma.Verify);
{ assert } :: import("std/assert");
{ ArrayList } :: import("std/collections/array-list");

// Dafny: predicate sorted(a: array<int>) reads a { forall j, k :: 0 <= j < k < a.Length ==> a[j] <= a[k] }
sorted :: logic(
  (fn(xs : &ArrayList(i32)) -> bool)(
    forall(j : usize, forall(k : usize, ((j < k) && (k < xs.len())) ==> (xs(j) <= xs(k))))
  )
);

// Dafny: method BinarySearch(a: array<int>, value: int) returns (index: int)
//   requires 0 <= a.Length && sorted(a)
//   ensures 0 <= index ==> index < a.Length && a[index] == value
//   ensures index < 0 ==> forall k :: 0 <= k < a.Length ==> a[k] != value
// The faithful loop, including the tutorial's `var mid := (low + high) / 2`.
// Without a bound on the length the sum wraps (see the table below).
BinarySearch_wrap :: (
  fn(
    xs : &ArrayList(i32),
    value : i32,
    requires(sorted(xs)),
    ensures(
      (r < xs.len()) ==> (xs(r) == value),
      (r == xs.len()) ==> forall(k : usize, (k < xs.len()) ==> (xs(k) != value))
    )
  ) -> (r : usize)
)({
  mut(low) := usize(0);
  mut(high) := xs.len();
  while(low < high, {
    invariant(
      low <= high,
      high <= xs.len(),
      forall(i : usize, ((i < xs.len()) && !((low <= i) && (i < high))) ==> (xs(i) != value))
    );
    mid := ((low + high) / usize(2));
    if(xs(mid) < value, {
      low = (mid + usize(1));
    }, {
      if(value < xs(mid), {
        high = mid;
      }, {
        return(mid);
      });
    });
  });
  xs.len()
});

// The same loop with the tutorial's midpoint, restricted to lengths where the sum can wrap.
BinarySearch_wrap_region :: (
  fn(
    xs : &ArrayList(i32),
    value : i32,
    requires(sorted(xs), xs.len() > usize(9223372036854775808)),
    ensures(
      (r < xs.len()) ==> (xs(r) == value),
      (r == xs.len()) ==> forall(k : usize, (k < xs.len()) ==> (xs(k) != value))
    )
  ) -> (r : usize)
)({
  mut(low) := usize(0);
  mut(high) := xs.len();
  while(low < high, {
    invariant(
      low <= high,
      high <= xs.len(),
      forall(i : usize, ((i < xs.len()) && !((low <= i) && (i < high))) ==> (xs(i) != value))
    );
    mid := ((low + high) / usize(2));
    if(xs(mid) < value, {
      low = (mid + usize(1));
    }, {
      if(value < xs(mid), {
        high = mid;
      }, {
        return(mid);
      });
    });
  });
  xs.len()
});

// The overflow-safe midpoint, with no bound: this is the port to keep.
BinarySearch :: (
  fn(
    xs : &ArrayList(i32),
    value : i32,
    requires(sorted(xs)),
    ensures(
      (r < xs.len()) ==> (xs(r) == value),
      (r == xs.len()) ==> forall(k : usize, (k < xs.len()) ==> (xs(k) != value))
    )
  ) -> (r : usize)
)({
  mut(low) := usize(0);
  mut(high) := xs.len();
  while(low < high, {
    invariant(
      low <= high,
      high <= xs.len(),
      forall(i : usize, ((i < xs.len()) && !((low <= i) && (i < high))) ==> (xs(i) != value))
    );
    mid := (low + ((high - low) / usize(2)));
    if(xs(mid) < value, {
      low = (mid + usize(1));
    }, {
      if(value < xs(mid), {
        high = mid;
      }, {
        return(mid);
      });
    });
  });
  xs.len()
});
```

```text
  unproven  fn@b09-bsearch.yo:26 [verify]
    fn@b09-bsearch.yo:26/loop-invariant-iterate: UNPROVEN  unknown: rlimit exhausted (100000216 of 100000000)
  refuted  fn@b09-bsearch.yo:60 [verify]
    fn@b09-bsearch.yo:60/loop-invariant-iterate: REFUTED  counter-example: __yo_hv1_high = #xb871140000000000, __yo_hv1_low = #x478eec0000000001, value = #x80000002, xs = (List_bv32_mk ((as const (Array (_ BitVec 64) (_ BitVec 32))) #x00000000) #xbc00000000000003)
  ok       fn@b09-bsearch.yo:94 [verify] — 11 obligation(s) proved
verify: 1 ok, 0 assumed, 0 outside-subset, 1 unproven, 0 infeasible, 0 contradictory, 1 refuted, 0 solver-error, 0 subset-error (0 of the ok vacuous; 1 of 3 functions covered; 0 trivial, 0 unprobed, 0 restated) — 30 queries, 4 cached (13%), 3 folded, 6 probe queries (2 cached), 99355 ms
```

```yo
pragma(Pragma.Verify);
{ assert } :: import("std/assert");
{ ArrayList } :: import("std/collections/array-list");

sorted :: logic(
  (fn(xs : &ArrayList(i32)) -> bool)(
    forall(j : usize, forall(k : usize, ((j < k) && (k < xs.len())) ==> (xs(j) <= xs(k))))
  )
);

// Exercise 14, first half: `low = mid` instead of `mid + 1`.  The invariants hold and the range
// can stop shrinking.  Yo proves the loop: termination is not asked for (D12); Dafny reports it.
BinarySearch_low_mid :: (
  fn(
    xs : &ArrayList(i32),
    value : i32,
    requires(sorted(xs)),
    ensures(
      (r < xs.len()) ==> (xs(r) == value),
      (r == xs.len()) ==> forall(k : usize, (k < xs.len()) ==> (xs(k) != value))
    )
  ) -> (r : usize)
)({
  mut(low) := usize(0);
  mut(high) := xs.len();
  while(low < high, {
    invariant(
      low <= high,
      high <= xs.len(),
      forall(i : usize, ((i < xs.len()) && !((low <= i) && (i < high))) ==> (xs(i) != value))
    );
    mid := (low + ((high - low) / usize(2)));
    if(xs(mid) < value, {
      low = mid;
    }, {
      if(value < xs(mid), {
        high = mid;
      }, {
        return(mid);
      });
    });
  });
  xs.len()
});

// The same loop under a measure: the obligation Dafny's termination check reports.
BinarySearch_low_mid_term :: (
  fn(
    xs : &ArrayList(i32),
    value : i32,
    requires(sorted(xs)),
    ensures(
      (r < xs.len()) ==> (xs(r) == value),
      (r == xs.len()) ==> forall(k : usize, (k < xs.len()) ==> (xs(k) != value))
    )
  ) -> (r : usize)
)({
  mut(low) := usize(0);
  mut(high) := xs.len();
  while(low < high, {
    invariant(
      low <= high,
      high <= xs.len(),
      forall(i : usize, ((i < xs.len()) && !((low <= i) && (i < high))) ==> (xs(i) != value))
    );
    decreases(high - low);
    mid := (low + ((high - low) / usize(2)));
    if(xs(mid) < value, {
      low = mid;
    }, {
      if(value < xs(mid), {
        high = mid;
      }, {
        return(mid);
      });
    });
  });
  xs.len()
});

// Exercise 14, second half: `high = mid - 1` instead of `mid`.  The range can invert.
BinarySearch_high_dec :: (
  fn(
    xs : &ArrayList(i32),
    value : i32,
    requires(sorted(xs)),
    ensures(
      (r < xs.len()) ==> (xs(r) == value),
      (r == xs.len()) ==> forall(k : usize, (k < xs.len()) ==> (xs(k) != value))
    )
  ) -> (r : usize)
)({
  mut(low) := usize(0);
  mut(high) := xs.len();
  while(low < high, {
    invariant(
      low <= high,
      high <= xs.len(),
      forall(i : usize, ((i < xs.len()) && !((low <= i) && (i < high))) ==> (xs(i) != value))
    );
    mid := (low + ((high - low) / usize(2)));
    if(xs(mid) < value, {
      high = (mid - usize(1));
    }, {
      if(value < xs(mid), {
        high = mid;
      }, {
        return(mid);
      });
    });
  });
  xs.len()
});
```

```text
  ok       fn@b09b-bsearch-exercise.yo:21 [verify] — 11 obligation(s) proved
  refuted  fn@b09b-bsearch-exercise.yo:55 [verify]
    fn@b09b-bsearch-exercise.yo:55/loop-variant-decreases: REFUTED  counter-example: __yo_hv1_high = #x0000000000000002, __yo_hv1_low = #x0000000000000001, value = #x10000189, xs = (let ((a!1 (store (store (store ((as const (Array (_ BitVec 64) (_ BitVec 32))) #x10000189) #x0000000000000000 #x8008030d) #x0000000000000001 #x0000018c) #x0000000000000002 #x00020389))) (List_bv32_mk a!1 #x0000000000000003))
  refuted  fn@b09b-bsearch-exercise.yo:90 [verify]
    fn@b09b-bsearch-exercise.yo:90/loop-invariant-iterate: REFUTED  counter-example: __yo_hv1_high = #x0000000000000001, value = #x111814a4, xs = (List_bv32_mk (store ((as const (Array (_ BitVec 64) (_ BitVec 32))) #x10000000) #x0000000000000000 #x09088951) #x8000000000000000)
verify: 1 ok, 0 assumed, 0 outside-subset, 0 unproven, 0 infeasible, 0 contradictory, 2 refuted, 0 solver-error, 0 subset-error (0 of the ok vacuous; 1 of 3 functions covered; 0 trivial, 0 unprobed, 0 restated) — 32 queries, 11 cached (34%), 3 folded, 6 probe queries (4 cached), 14777 ms
```

#### Three claims about a recursive function (`b10`)

```yo
pragma(Pragma.Verify);
{ assert } :: import("std/assert");
{ ArrayList } :: import("std/collections/array-list");

// A recursive `logic` function: one uninterpreted function, one definitional axiom.
fib :: logic(
  (fn(n : u32, decreases(n)) -> u32)(
    cond(
      (n == u32(0)) => u32(0),
      (n == u32(1)) => u32(1),
      true => (fib(n - u32(1)) + fib(n - u32(2)))
    )
  )
);

// True: six levels of unfolding, and no annotation.
true_6 :: (fn() -> unit)({
  assert(fib(u32(6)) == u32(8));
});

// False: the solver never reaches a model.
false_6 :: (fn() -> unit)({
  assert(fib(u32(6)) == u32(7));
});

// False at the base case, and still never refuted.
false_0 :: (fn() -> unit)({
  assert(fib(u32(0)) == u32(1));
});
```

```text
  ok       logic@b10-fuel.yo:6 [verify] — 2 obligation(s) proved
  ok       fn@b10-fuel.yo:16 [verify] — 1 obligation(s) proved
  unproven  fn@b10-fuel.yo:21 [verify]
    fn@b10-fuel.yo:21/assert: UNPROVEN  unknown: rlimit exhausted (100000043 of 100000000)
  unproven  fn@b10-fuel.yo:26 [verify]
    fn@b10-fuel.yo:26/assert: UNPROVEN  unknown: rlimit exhausted (100000043 of 100000000)
verify: 2 ok, 0 assumed, 0 outside-subset, 2 unproven, 0 infeasible, 0 contradictory, 0 refuted, 0 solver-error, 0 subset-error (0 of the ok vacuous; 2 of 4 functions covered; 0 trivial, 0 unprobed, 0 restated) — 5 queries, 3 cached (60%), 0 folded, 0 probe queries (0 cached), 54586 ms
```

### 4.3 What differed, and why

1. **Overflow (D6).** The tutorial's `Abs` is "defined for all integers". `Abs_nonneg` is `refuted` at
   `x = #x80000000` and proves with `requires(x >= i32(-2147483647))` (`Abs_ranged`). Exercise 2's faithful port
   keeps the tutorial's one precondition and is `refuted` at the minimum as well: `-x` wraps back to it, which
   breaks `ensures(y >= 0)`. `Abs_neg` adds the bound and proves. Exercise 6's `n + 2` is `refuted` on entry at
   `n = #x7ffffffe`. The binary search's `mid := (low + high) / 2` is `unproven` with no bound on the length and
   `refuted` once a `requires` lets the sum wrap. And Exercises 8 and 9 name `fib(i + 1 + 1)` in an invariant: at
   `i = 4294967294` that index wraps to 0, the recurrence does not hold there, and the iterate obligation is
   `unproven`; with `requires(n < u32(4294967294))` the two prove in 105 ms together. Dafny's manual meets the
   midpoint in its own bounded types: with `lo` and `hi` of an `int32` `newtype`, "`var mid := (lo + hi) / 2;` …
   is erroneous, since the result of the addition may fail to satisfy the predicate", and it "can be rewritten as
   `var mid := lo + (hi - lo) / 2;`" (§5.7). The port keeps that midpoint.
2. **A loop with no invariant is a subset error.** The tutorial's first `Find` has none, and Dafny "gives us a
   verification error on one of the postconditions". Yo refuses the function: "cannot verify: while loop without a
   leading invariant(...)" (`_while_term`, `src/verifier/vc.yo:4388-4397`), and attempts none of its obligations.
   The same meets `count_up_noinv` and Exercise 10's faithful port. With `invariant(true)` spelled out, Exercise
   10 is `refuted` on `loop-variant-nonneg` and `loop-variant-decreases`, which is the answer to "What
   happened?": without `i <= n` the measure is not bounded below. DA1.
3. **A recursive `logic` function unfolds with no bound.** Dafny unfolds under fuel. Yo emits one `declare-fun`
   and one axiom whose right-hand side contains the function itself (`vc.yo:7234-7470`); E-matching instantiates
   it at every new application. Every true claim in the ports settles: `fib(u32(6)) == u32(8)` is `ok`. No false
   one is refuted: `fib(u32(6)) == u32(7)` and, at the base case, `fib(u32(0)) == u32(1)` are each `unproven`
   with "rlimit exhausted (100000043 of 100000000)", about 27 s, where the goal is
   `(= (fib (_ bv0 32)) (_ bv1 32))` and one unfolding refutes it. `ComputeFib_entry`'s invariant is false at
   entry for `n = 0`; the tutorial reports it at once, and the obligation is `unproven` after the budget.
   Exercises 8 and 9 without their bound are the same from the other side: the iterate obligation has a model,
   `i = 4294967294` and `n = 4294967295`, and the solver does not find it. Without `decreases`, a recursive
   `logic` function that reaches itself is outside the subset: "recursive logic function inlining (a logic
   function without decreases must not reach itself)" (`vc.yo:7472`). DA2.
4. **No tuples, no destructuring, no constructed enum.** `MultipleReturns` is `n/a`: "no contracts; body outside
   the verifiable subset: call to an uncontracted, untyped callee", so the tutorial's `ensures` on `more` and
   `less` was not reached. The tutorial's `var x, y, z := 1, 2, true` becomes `(x, y, z) := …`, which is
   "assignment to a non-name". Exercise 13's absent list is `Option(&ArrayList(i32)).None`, and constructing it
   in a verified body is "non-atom enum variant in construction". AV1 for the first two; the third is the
   subset's rule for a construction.
5. **A chained comparison is not Yo.** `ensures(r.1 < x < r.0)` is `E0610: No matching call found for operator
   "<" with receiver type "bool"`. The conjuncts are written out.
6. **`-1` is not an index.** "Not found" is `xs.len()`, and the postcondition's `index < 0` becomes `r ==
   xs.len()`. `Option(usize)` is the other spelling, and it is where the finding of §4.4 was met.
7. **A read under a quantifier carries no bounds obligation.** The manual says so (`docs/en-US/FORMAL_VERIFICATION.md`
   :1235-1236) and the code gives the reason (`vc.yo:5782-5785`: "the spec's own guards carry them"). So the
   tutorial's intermediate `Find`, whose invariant quantifies over `k < index` with no bound on `index`, proves in
   Yo; Dafny rejects it, because `a[k]` there "is out of range for the array access within the invariant". An
   unquantified read in a clause owes `index-in-bounds`, and a quantified divisor owes `divisor-nonzero` under its
   guard. The probes are below the list: 1 to 4 are each `refuted`; 5 is `ok`; 6 is `refuted` with
   `k = #x00000000, x = #x00000000`; 7 is `ok`.
8. **Termination is not asked.** `count_up_noterm` is `ok` with 2 obligations where Dafny infers `n - i` and
   proves it. Exercise 14's first half, `low = mid`, is a loop whose range can stop shrinking: it proves, and
   fails once `decreases(high - low)` is written. D12 keeps this, on Yo's own ground (§8).

The well-formedness probes of item 7, formatted by `yo fmt`:

```yo
// 1. A read in `ensures` that the body never justifies: out of range for a short list.
ens_oob :: (fn(xs : &ArrayList(i32), ensures(xs(usize(1000000)) == xs(usize(1000000)))) -> unit)(());

// 2. A divisor in `ensures` that may be zero.
ens_div :: (fn(x : i32, ensures((i32(10) / x) == (i32(10) / x))) -> unit)(());

// 3. The same read in the body: an index-in-bounds obligation.
body_oob :: (fn(xs : &ArrayList(i32)) -> unit)({
  assert(xs(usize(1000000)) == xs(usize(1000000)));
});

// 4. The same divisor in the body.
body_div :: (fn(x : i32) -> i32)(i32(10) / x);
```

```yo
// 5. The same read under a `forall` in `ensures`: over every index there is.
ens_quant :: (
  fn(xs : &ArrayList(i32), ensures(forall(k : usize, xs(k) == xs(k)))) -> unit
)(());

// 6. The same divisor under a `forall` in `ensures`.
ens_quant_div :: (
  fn(x : i32, ensures(forall(k : i32, (i32(10) / (x + k)) == (i32(10) / (x + k))))) -> unit
)(());
```

```yo
// 7. A quantified divisor, guarded: Dafny accepts this (the implication is short-circuiting).
guarded_div :: (
  fn(ensures(forall(k : i32, (k > i32(0)) ==> ((i32(10) / k) == (i32(10) / k))))) -> unit
)(());
```

### 4.4 The finding

An enum payload carries no sort in the verifier. The first shape: `at_payload` reads `xs(i)` where `i` is the
payload of `.Some(i)`, under `requires(match(o, .Some(i) => (i < xs.len()), .None => true))`. The function is a
`solver-error`: "Sorts (_ BitVec 64) and (_ BitVec 1) are incompatible", or a 127-bit index. `_term_width`
(`vc.yo:8712`) answers 1 for every accessor but the list and string `len`, so `_idx64` zero-extends the payload
by 63 bits and the divisor check builds a one-bit zero. The same binder only compared proves. The second shape:
a `logic` function whose parameter is `Option(&ArrayList(i32))`, as Exercise 13's `sorted_opt` is. Every caller
is a `solver-error`: "unknown constant List_bv32_mk_len (Int)", because `_note_enum_datatype` (`vc.yo:2605`)
declares a payload whose type has no sort as `Int` (`vc.yo:2684`). Filed as
[`issues/fixed/2026-12-15-an-enum-payload-carries-no-sort-in-the-verifier-a-binder-is-one-bit-wide-and-a-list-behind-an-option-is-an-int.md`](../../issues/fixed/2026-12-15-an-enum-payload-carries-no-sort-in-the-verifier-a-binder-is-one-bit-wide-and-a-list-behind-an-option-is-an-int.md)
(S2), with both reproducers and the emitted script; fixed in v0.2.91 (a payload's sort rides its projection).

## 5. Candidates

| Id | Candidate | Source | Verdict | Size | Touches | Earliest |
| --- | --- | --- | --- | --- | --- | --- |
| DA1 | A `while` with no `invariant(...)` is verified as `invariant(true)` | Tutorial (`Find` with no invariant) | **Adopt** | S | `_while_term`; FV's subset table; the manual's loop section | v0.2.89 |
| DA2 | A recursive `logic` function unfolds a bounded number of times | `{:fuel X,low,high}` (§11.2.8) | **Adopt** | M | FSTAR F7; T1; T4; BEND :209-221 | after T4a |
| DA3 | Trap-freedom is an obligation in every verify mode | `newtype` (§5.7) | **Adopt** (the standing recommendation) | M with the sweep | `issues/questions/2026-10-14-overflow-trap-freedom-as-a-default-obligation.md`; FV D6, D8; CP2f | after the fixture and std sweep |
| DA4 | A getting-started page in the manual, from the ports | The tutorial | **Adopt** | M, docs | `docs/en-US/`, `docs/zh-CN/`; `tests/spec/fixtures/` | after DA1 and DA2 |
| DA5 | One list of every assumption in a tree | `dafny audit` | **Adapt** (it is AV8) | S | AV8; FSTAR F4; LP3 | with AV8 |
| DA6 | Several binders in one `forall` | Tutorial (`sorted`) | **Adapt** | XS | T4; the builtin-form parser | with T4 |
| DA7 | `<==>`; `<==` only with `calc` | §5.2.1.3 | **Adopt** `<==>`; **Later** `<==` | S | `src/lexer.yo`; `src/token.yo`; `src/expr.yo`; OPERATOR_SET_AND_PRECEDENCE; T3 | v0.2.89 |

Each section: the tool's fact, Yo today, the proposal, what a model has to write, the verdict and what would
decide it. Sketches of syntax that does not exist are fenced `yo ignore`.

### DA1 A `while` with no `invariant(...)` is verified as `invariant(true)`

**Dafny.** A loop with no invariant is checked as it stands. The tutorial's first `Find` has none, and Dafny
"gives us a verification error on one of the postconditions" instead of refusing the method. The reader is
taught what the loop forgets.

**Yo today.** `_while_term` (`src/verifier/vc.yo:4388-4397`) fails the whole function when `_loop_annotations`
is `.None`: "cannot verify: while loop without a leading invariant(...)". `count_up_noinv`, `Find_noinv` and
Exercise 10's faithful port are `subset` errors or `n/a`, so the code before the loop is not checked either.

**Proposal.** A missing `invariant` is `invariant(true)`. The loop is walked as today, with an empty invariant,
and the facts after it are the guard's negation alone. A postcondition that needs more is `refuted` or `unproven`
at its own obligation.

**What a model writes:** nothing new. A model that forgets the invariant gets a counter-example at the
obligation that needed it, instead of a subset error that names the loop.

**Cost and risk.** S: one branch. The risk is an `ok` that proves less than a reader assumes, the code before and
after the loop only; the obligation count in the report already says how much was asked. A second risk is the
other direction: a contract-less function with such a loop is `outside-subset` today, which passes outside a
strict-pragma module (inside one it already fails, D13). Walked with `invariant(true)`, an index read or a
divisor in its loop owes `index-in-bounds` or `divisor-nonzero` with no fact about the loop's variables, and can
become `unproven` or `refuted`: the AoRTE value D8 is for, and a new failure in a `yo verify` that passes today.

**Verdict: adopt, S. Confidence 90%.** What would decide it: a run of `tests/spec/fixtures` before the change,
to list the fixtures that expect today's message (at least `tests/spec/fixtures/negative/subset-while.yo`,
whose `sum_to` exists to pin it), and a `yo verify` of `std/` and `tests/spec` before and after, to count the
contract-less loops that change outcome.
Affects: FV's subset table; the manual's loop section, both languages.

### DA2 A recursive `logic` function unfolds a bounded number of times

**Dafny.** Fuel is "how many times the verifier is permitted to unfold its definition"; "The default fuel
setting for recursive functions is 1,2"; it is raised per scope with `{:fuel functionName,lowFuel,highFuel}`, and
"If highFuel is omitted, it defaults to lowFuel + 1" (§11.2.8).

**Yo today.** §4.3 item 3: one axiom, no bound, and five definitions in the ports with a counter-example the
solver does not find in the whole budget. BEND :209-221 planned "fuel 1" and the bound was not built. FSTAR F7
proposed the fuel-indexed encoding and put it "on measurement".

**Proposal.** FSTAR F7(iii), with Dafny's numbers: the function takes a fuel argument, the axiom at `n + 1`
unfolds to the body at `n`, and the default is 1,2. A closed false claim is then refuted by a bounded search.
F7(i) comes first and is cheaper: a closed application is folded through the evaluator before encoding, so
`fib(u32(6))` is a constant and every claim of the tutorial's shape is decided without the solver.

**What a model writes:** nothing by default. Whether to expose `--fuel` follows T4's measurements; Dafny's and
F\*'s authors tune it, and FV D7's rule is one knob.

**Cost and risk.** M, in the encoding of a `logic` function. The gate is a run of `tests/spec` before and after:
every proof that today relies on a deep unfolding keeps its verdict. The risk is the other failure, a proof that
needed three unfoldings and becomes `unproven` until its lemma is written; that is Dafny's normal experience and
what T1 is for.

**Verdict: adopt, M; (i) first, then (iii). Confidence 80%.**
Affects: FSTAR F7; T1; T4; BEND :209-221.

### DA3 Trap-freedom is an obligation in every verify mode

**Dafny.** An `int` never overflows. A bounded type is a `newtype`, and "the newtype operations are defined only
if the result satisfies the predicate Q" (§5.7): each one is an obligation.

**Yo today.** D6's bitvectors wrap in the model where safe code aborts. The obligations `no-overflow`,
`div-no-overflow` and `neg-no-overflow` exist and are asked only under `--elision`
([`issues/questions/2026-10-14-overflow-trap-freedom-as-a-default-obligation.md`](../../issues/questions/2026-10-14-overflow-trap-freedom-as-a-default-obligation.md)).
In the ports `Abs` with no contract is `ok — no obligations` and aborts at the minimum. And a contract is read
with the wrap: `Abs_neg_faithful` is `refuted` at the minimum because the wrapped value breaks its `ensures`,
where Dafny proves the same function.

**Proposal.** The question's recommendation 1, unchanged: make the three obligations the default, after the
fixture and std sweep. Dafny's practice is the evidence that question waited for; the ports are its cost.

**Verdict: adopt (it is the standing recommendation). M, with the sweep.**
Affects: that question; FV D6, D8; DEFAULT_ON_VERIFICATION D6; CP2f.

### DA4 A getting-started page in the manual, from the ports

**Dafny.** Its tutorial takes a reader from a first method to binary search, one verified program at a time.

**Yo today.** `docs/en-US/FORMAL_VERIFICATION.md` is a reference: modes, outcomes, the subset, troubleshooting.
Its worked examples are single functions; no page takes a reader through a program.

**Proposal.** One page per language, `VERIFICATION_TUTORIAL.md`, in the tutorial's order, with the sixteen
programs, their reports and each place Yo differs (§4.3). The programs become fixtures so the page cannot go
stale silently: those that prove under `tests/spec/fixtures/valid/`, those that must be refuted under
`tests/spec/fixtures/negative/`, and the six that time out (§9, question 3) nowhere until DA2.

**What a model writes:** nothing. It reads it: `yo context` and the skills ship the manual.

**Verdict: adopt, docs, en and zh. M.** After DA1 and DA2, so that the page need not teach two gaps as facts of
the language.

### DA5 One list of every assumption in a tree

**Dafny.** `dafny audit` lists every `assume`, `{:axiom}` and `{:verify false}`. "The key purpose of the audit
command is to ensure that all assumptions are intentional and acknowledged. To improve assurance, however, try
to provide a proof." (§13.6).

**Yo today.** `assumed()` is counted in the report and denied under the strict pragma (D13). AV8 plans the
proof-only change and its report; LP3 plans `owed()`. No command prints the assumptions of a tree in one place.

**Proposal.** Fold into AV8: its report gains one section that lists the assumptions by file and line, each
`assumed()` site and each `law`. No new command.

**Verdict: adapt (it is AV8). S.**
Affects: AV8; FSTAR F4; LP3.

### DA6 Several binders in one `forall`

**Dafny.** The tutorial's predicate is `forall j, k :: 0 <= j < k < a.Length ==> a[j] <= a[k]`.

**Yo today.** One binder per `forall`: two give "quantifier binder must be (name : Type)", so `sorted` nests
two. Both binary searches prove that way (11 obligations each).

**Proposal.** Accept `forall(j : usize, k : usize, body)`. The term is one quantifier with two bound variables.

**What a model writes:** the tutorial's line, almost unchanged.

**Verdict: adapt, XS. Confidence 70%.** What would decide it: whether the trigger of a nested pair (`xs(k)`
inside `xs(j)`) ever changes a verdict against the trigger of a flat one. That is T4's first measurement.
Affects: T4.

### DA7 `<==>`; `<==` only with `calc`

**Dafny.** `<==>` has precedence 1 and `==>` and `<==` have 2; "Implication is right associative", reverse
implication "is exactly the same as A ==> B, but gives the ability to write the operands in the opposite order"
(§5.2.1.3). The tutorial uses `==>` throughout and neither of the other two.

**Yo today.** `==>` is the one three-char operator (`src/lexer.yo:44`) and a ghost-only builtin (`BF_IMPLIES`,
`src/expr.yo:269`). In runtime code it is "ghost-only builtin (legal only inside contract clauses, ghost(...)
bindings, and 'logic' and 'lemma' bodies — it has no runtime semantics)" (`src/evaluator/builtins/contracts.yo:1436`).
`<==` and `<==>` are not tokens: each fails with `E0008: whitespace before '(' is not allowed in function calls`.
On two `bool`s `==` proves: `ensures((x > i32(0)) == (x >= i32(1)))` is `ok`. And a chain groups to the left:
`ensures(a ==> b ==> c)` under `requires(a ==> (b ==> c))` is `refuted` with `a = false, b = false, c = false`,
which is `(a ==> b) ==> c`; Dafny reads the same line as `a ==> (b ==> c)` and proves it.

**Proposal.** Add `<==>` as a ghost-only builtin beside `==>`: the same positions, the same diagnostic, a new
lexer class for a four-char operator, and `<==>` in the reserved operator names (`src/token.yo:131`). A chain of
it groups to the left as every chain does, and it is associative, so the grouping does not matter. Leave `<==`
out: a step "backwards" is what `calc` is for, and without T3 it has one use, `q <== p` for `p ==> q`.

```yo ignore
even_pair :: (fn(a : i32, b : i32, ensures((((a % i32(2)) == i32(0)) <==> ((b % i32(2)) == i32(0))))) -> unit)(());
```

**What a model writes:** `(p <==> q)` where it writes `(p) == (q)` today, and the equivalence of two clauses in a
lemma's `ensures`.

**Verdict: adopt `<==>`, S. `<==` later, with T3.** Affects: FV §6;
[`OPERATOR_SET_AND_PRECEDENCE.md`](../reference/OPERATOR_SET_AND_PRECEDENCE.md) (a new token, no precedence);
`.github/instructions/yo-syntax.instructions.md`; the manual, both languages; a row in `plans/DECISIONS.tsv`.

## 6. Rejected, with the reason

| Item | Source | Why |
| --- | --- | --- |
| Triggers, `{:trigger}`, `/autoTriggers` | §12.8, §13.9.7 | Yo's user quantifiers go to MBQI and every tutorial program that proves needs none. A trigger vocabulary is the surface models fail at (AV9) |
| `reads`, `modifies`, dynamic frames, `old` of any expression | §7.1.5, §7.1.6 | No heap in the subset. AV1 to AV6 decide what a struct is; a `&ArrayList` is a value and a `&mut` parameter is two |
| `{:induction}`, `-induction` | §13.9.7 | T2-lite scopes auto-induction to lemmas. Induction over quantifiers waits for T4 |
| `calc` as more than T3 | §8.23 | T3, after E1 and E7. This audit adds one fact: "If that operator is omitted, it defaults to equality" |
| `assert … by { }`, `forall … ensures { }` as more than E2 and E7 | §8.17, §8.21 | Both are planned. Dafny's reason for the `by` block is its own: its statements "do not clutter or confuse the solver in performing subsequent proofs of assertions later in the program" |
| `assume`, `{:axiom}` | §8.18 | FSTAR F15 decides. `assumed()` exists and is counted |
| `decreases *` | §7.1.3 | Every loop opts in already (D12); a per-loop opt-out has nothing to opt out of |
| Termination by default | §7.1.3 | D12 declined it, and the decision stands on its own ground (§8). *Judgment:* a `decreases` on every loop is one more thing a model writes wrong, and DEFAULT_ON_VERIFICATION's sweep is the measure |
| `--isolate-assertions`, `{:vcs_max_splits}` | §13.9 | Yo is per obligation already |
| `--extract-counterexample` | §13.7.1.4 | Opt-in, and "should be inspected manually and treated as a hint". Yo's report prints a model with every refutation |
| `--verification-coverage-report` | §13.7.5 | A highlighted page of "which parts of the program were used". Yo's `covered`, `vacuous` and `trivial` counts are the same information as a number |
| `newtype` | §5.7 | A refinement type is `refine(T, p)`, checked at every call. The rule that an operation is defined only in range is DA3's obligation |
| Chained comparisons, several `ensures` clauses, `returns (more, less)`, the parallel assignment `a, b := b, a + b` | Tutorial | Syntax, not the verifier: E0610 for a chain, one clause by the syntax rules, AV1 for tuples, a temporary for the swap |
| `function … by method` | §6.4.3 | The spec/proof split is the same thing with two definitions (SPEC_AND_PROOF §4) |
| Its C# and Boogie pipeline | — | FV D4 and D5: a separate pass, in-memory terms, SMT-LIB direct to Z3 |

## 7. Order

DA1 is the first step: S, and it changes what a reader of the tutorial meets first. DA7's `<==>` goes with it,
S. DA2 waits for T4a's instantiation counts if they arrive first, and takes (i) before (iii). DA6 rides with
T4. DA3 waits on its sweep. DA4 follows DA1 and DA2, and takes the fixtures with it. DA5 rides with AV8.

## 8. Corrections to the record

Made in this PR, each dated where it stands.

1. **FV D12 is not Dafny's default** (`FORMAL_VERIFICATION.md` :392-397, :1980, :2136). The plan said a function
   without `decreases` gets "partial correctness only (Dafny's default)" and called D12 "Dafny's stance". Dafny
   proves termination by default for loops, methods and functions and infers the measure ("Dafny will make a
   guess"); the opt-out is `decreases *`, "but not functions and not ghost methods, including lemmas" (§7.1.3).
   D12 stands; its reason is Yo's own.
2. **The "fuel 1" bound was not built** (`BEND_LAWS_AND_AGENT_LOOP_LESSONS.md` :209-221). The symbol and the
   definitional axiom landed. The axiom's body carries the symbol itself and nothing limits the instantiations
   (§4.3 item 3). DA2.
3. **One Dafny backend is written in Dafny** (`SELF_VERIFICATION.md` :101-111). The paragraph says the
   Dafny→Dafny backend is "the one Dafny-written compiler component". At tree `2914c3b221a0` (2026-12-14) the
   Rust backend is written in Dafny (`Source/DafnyCore/Backends/Rust/*.dfy`), chiefly `Dafny-compiler-rust.dfy`,
   189,672 bytes and 4,551 lines, with `Dafny-compiler-rust-proofs.dfy` beside it: "These modules do not contain
   any compiled code because they only proves properties about DCOMP". The claim the paragraph calibrates stands:
   those proofs are lemmas about the backend's identifier escaping (that it is invertible), and the resolver, the
   Boogie translation and Z3 are not verified.
4. **FSTAR F7's measurement** ([`FSTAR_ADOPTION_CANDIDATES.md`](../archive/FSTAR_ADOPTION_CANDIDATES.md) F7). "(iii) on
   measurement" now has one: §4.3 item 3.

## 9. Open questions, with recommendations

1. **Which release takes DA1, DA2 and DA7?** *Recommendation:* DA1 and DA7 in v0.2.89, two small changes that
   the tutorial page needs; DA2 after T4a, because the fuel bound and the trigger report read the same counts.
2. **Should a read under a quantifier owe its bounds?** Today no (§4.3 item 7), and a quantified divisor does.
   *Recommendation:* keep the rule. Under a guard the obligation is a quantified goal, `sorted`'s would be
   `j < k && k < xs.len() ==> j < xs.len()` for all `j`, `k`, and the model's `select` is total, so nothing
   unsound is assumed. Record the reason next to the divisor's, so the asymmetry reads as a choice.
3. **The six programs that time out.** `ComputeFib_entry`, the unbounded binary search, the two false claims of
   `b10` and the two unbounded Fibonacci exercises should not become fixtures before DA2: a fixture that spends
   100 s to say `unproven` is a cost with no verdict. *Recommendation:* fixtures for the rest now; these after
   DA2, five of them as `refuted` and the binary search as it is.
4. **Partial correctness, once more.** Dafny proves termination of every loop in the tutorial, by inference or
   by a `decreases`, and tells the reader why ("a stronger correctness guarantee"). *Recommendation:* keep D12. DEFAULT_ON_VERIFICATION is the
   place to measure what a mandatory `decreases` costs the std sweep, and that measurement has not been made.

## 10. Sources

- Dafny reference manual, development version, `https://dafny.org/latest/dafny-ref/`, read 2026-12-14. Section
  numbers are the manual's: §5.2.1.3 (implication), §5.7 (newtypes), §6.4.3 (function-by-method), §7.1.2 to
  §7.1.6 (clauses and `decreases`), §7.8 (well-formedness), §8.17, §8.18, §8.21, §8.23, §11.2.8 (fuel), §12.8
  (quantifier instantiation), §13.6 (`dafny audit`), §13.7.1.4, §13.7.5, §13.9.7, §13.9.9.
- Dafny online tutorial, `https://dafny.org/latest/OnlineTutorial/guide`, read 2026-12-14: its programs and
  Exercises 0 to 14.
- `dafny-lang/dafny`, tree `2914c3b221a04a9612f759564639074e6c74250a`, read 2026-12-14: `Source/DafnyCore/Backends/`,
  `Source/DafnyStandardLibraries/src/Std/Arithmetic/` and `…/Collections/`. Releases: 4.11.0 (2025-08-25).
- Yo: `origin/develop` `8f192757d`, seed v0.2.88, Z3 5.1.0. The probes are outside the repository, in
  `~/Workspace/Yo-wt/v0273/probe-dafny/`: `doc-blocks/` (the sixteen programs and their reports), `wf/`
  (§4.3 item 7), `ops/` (DA7), `issue-repro/` (§4.4), `tools/z3-save.sh` (a `--solver-path` wrapper that
  keeps the SMT-LIB).
