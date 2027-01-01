# `yo test --props`: contracts run on generated inputs

**Status: proposed 2027-01-01, for v0.3.1. Nothing is built.** The open choices are in §10.

It builds what is already decided: [`AGENT_ONLY_POSITION`](AGENT_ONLY_POSITION.md) RV-2 (the tape, the token, the regression
file, `no input` is a failure), [`BLOOD_ADOPTION_CANDIDATES`](BLOOD_ADOPTION_CANDIDATES.md) §5.3 (the words) and BL5 (a budget
is a count), [`VERDICTS-128`](../verdicts/VERDICTS-128-the-0-3-x-series.md) step 3, and [`PROOF_KERNEL`](PROOF_KERNEL.md)
§11.6, net N4. Evidence labels: **measured** (a prototype, 2027-01-01, a loaded Linux box), **read**, **estimated**.

## 1. What it is

`yo test --props math.yo` takes each function of the file that has a `requires` or an `ensures`, makes arguments from the
types of its parameters, and calls it. Each check in the program runs, as in every `yo test`. So nothing new decides what is
wrong: a run that ends in a failed check, a trap or a sanitizer's report has found a fault.

```text
math.yo
  ✓ clamp        sampled 1,000 inputs (729 of the small scope, all of it)
  ✓ flip         exhausted: all 2 inputs
  ✗ count        violated: ensures failed: r < xs.len() (at math.yo:12:58)
      count(&ArrayList(i32).new(), i32(0));
      replay: yo test --props math.yo --replay p1.count.0.0
      added to math.props.test.yo
  ✗ root         no input: 0 of 10,000 generated inputs met requires (x * x) == n
  - listen       not run: its parameter io is an Io

seed 0; 4 functions run, 1 not run; 2 passed, 2 failed
```

It proves nothing, and no output says so. Its two users are an author whose clause the prover cannot reach, and S6b, which looks
for a check that is called proved and fails.

## 2. Which functions are taken

The choice is read off the signature as it is parsed, and the types are judged when they are evaluated.

| The function | Taken? |
| --- | --- |
| Has a `requires` or an `ensures`, private or exported, at the top level or in an `impl` | yes. The calls are compiled into the function's own module, as the bodies of in-file tests are, so a private name is in scope |
| A `law` | yes: its `requires` choose the inputs, and each `ensures` is a check |
| `&T`, `&mut T` and `own` parameters | yes: a `T` is made in a local and lent. `old(...)` needs nothing, since the function's own check has it |
| Generic | at `i32` and at `String`, each when it meets the bounds (`Type.impls`). `String` owns a block, so a container that drops twice or leaks is seen. A `usize` binder is 3 |
| No contract | yes, for traps (§6) |
| A parameter is an `Io`, an `Allocator`, a raw pointer, a handle of a task or a thread, or a `Dyn` | no |
| A closure parameter | not in the first pieces. Later: a closure that answers from the tape |
| `comptime` parameters or result, `logic`, `lemma`, a test | no |
| A parameter whose type has no generator (§3) | no |
| **It can reach a C function outside a short list** | no (below) |

A function that is not taken is listed with its reason, and the summary counts it. A run that took no function fails (RV-6).

**Reaching C.** No `Io` in a signature does not mean no effect: an `unsafe(...)` body may call C. A function
`stop(pid : i32, requires(pid != i32(0)))` over `kill` would get -1, and that kills every process of the user. So this is a
condition of the first piece, not a refinement. After lowering, the compile walks YIR from each generated call: every function a
body calls *or names as a value* is reached, so a call through a function value or a `Dyn` is covered by what made the value. A
C symbol outside the list (memory, `mem*`, `str*`, `math.h`, `snprintf`, clocks, the writes behind `println`) makes the function
`not run: it can reach kill`. A body with no complete lowered form counts as reaching everything.

## 3. How a value is made

**The tape.** A run draws numbers, `t.pick(n)` gives one below `n`, and the tape records it. A value is a function of its tape, and
choice 0 is always the simplest. Past its end a replayed tape reads 0; a choice above its bound is cut to the bound.

| Type | Draw |
| --- | --- |
| integers | one choice `c`, read as 0, 1, -1, 2, -2, … So a smaller choice is a smaller value, and the last one is `MIN`. Random choices come from three sources: small, near a power of two or an end of the type, and uniform |
| `bool`, `rune`, floats | one choice; floats have 0, 1, -1, the infinities and NaN among the small ones |
| `[T; N]`, tuples | each element |
| `ArrayList(T)`, `&[T]`, `String`, `&str`, `HashMap`, `Deque`, … | a length, then the elements; text is drawn by rune, so it is valid UTF-8 |
| `Option`, `Result`, `Box`, `Rc` | a variant, then its payload |
| a struct with only public fields, an enum with only public payloads | each field, by reflection (`Type.build`, which the prototype ran). Anybody can build such a value, so every one of them is legitimate |
| **a type with a private field** | **only by a written impl.** Its module keeps an invariant that no clause states, and a value that breaks it would report a fault that no program can have |

The impl is of one trait, in a new module `std/testing/props`:

```yo ignore
Arbitrary :: trait(
  // Make a value from the tape.
  arbitrary : (fn(t : &mut Tape) -> Self),
  // Write the Yo expression that makes this value again.
  source : (fn(self : &Self, out : &mut String) -> unit)
);
```

There is no derive (REMOVE_MACROS D7), and a type with public fields needs no impl. Not planned now: finding constructors and drawing
sequences of `&mut self` calls. It is the best next step for containers, and the trait leaves room for it.

**Two phases.**

1. *The small scope*: every tape within a bound, counted up like an odometer. Level `k` has the integers up to `k` in size and lists up to
   length `k`. Levels 0 to 3 run in order while the next one fits in 1,000 inputs. A type with at most 256 values is always drawn whole.
2. *Random inputs*, 1,000 by default, growing in size. Each function has its own stream, from the seed and its name, so a new function
   changes no other one's inputs. The phase is left out when the first one was the whole type.

**Shrinking** edits the tape and never a value: drop a run of choices, set one to 0, halve it, lower it by one. Each edit is replayed, and kept
when the same check fails again. So no type has a shrinker, and the `requires` filters the edits too.

## 4. What one trial runs in

A failed check ends the process, and starting one under AddressSanitizer costs about 70 ms of CPU (**measured**), against 12 to 20 µs for
a trial of a list function at `-O0` (**measured**). So one process runs trials until one ends it, and the runner starts the next one
behind it.

- Before each step the child writes one line to a state file: the phase (`draw`, `requires`, `call`), the trial, the counts, the tape. When it dies the
  runner knows the input. There is no fork and no signal handler, so the same way works on Windows and under wasmtime.
- **Shrinking needs one process per success, not per try.** The child walks the list of edits of a given tape itself until one fails.
- A failing tape is first replayed alone. If it passes alone, earlier calls left something behind (a global): the function is
  `violated, after earlier inputs`, with the trial number, and is not shrunk.
- **`requires` is asked before the call, in the child**, or each rejected input would cost a process. The generated code repeats the clause, with the
  parameters bound to their names: `if(!__yo_clause_holds(P), reject)`. `__yo_clause_holds` is a new builtin form that only the generated code
  writes. It evaluates `P` as a clause is evaluated, and where `P` cannot run (`why_unrun`: a quantifier, a `logic` call) it makes the
  function `not run: requires … cannot run`. Step 2 of VERDICTS-128 (v0.3.2) makes those clauses run, and `--props` gets them with no change.
- An input whose `requires` traps is a rejected input, counted apart.

**The step budget** is a count of the branches the C code takes: `-fsanitize-coverage=trace-pc`, which clang and gcc have, calls one
function of ours on each. **Measured:** 30% more time at `-O0`, and the same count on every run. It needs no change in either backend. One trial has
2,000,000 steps, one function 200,000,000 (about 8 s at `-O0`, **estimated** from 38.8 million in 1.7 s).

- In the small scope a trial over the budget is a fault: `violated: no end within 2,000,000 steps`. Every value there is tiny.
- Among random inputs it is skipped and counted as `too long`, since a loop up to a random `n` is right and slow. After 16 of them the function's integers stay
  below 1,000. The outer limit in seconds stays `--timeout`, for a call that blocks.

## 5. How the program is made

`src/prop-harness.yo` beside `src/test-harness.yo`, by the same means: the compile of a batch gets the module's parsed program with functions added,
made of the file's own nodes, so a failed clause names its own line. The parts of `yo test --together` already put such functions into several
modules of one binary and keep each module single (no second copy of `String`), so `--props` always uses that form. For `count` above:

```yo ignore
__yo_prop_0 :: (fn(t : &mut __yo_props.Tape) -> unit)(
  if(__yo_props.drawable(ArrayList(i32)) && __yo_props.drawable(i32), {
    __yo_p0 := __yo_props.draw(ArrayList(i32), t);
    xs := &__yo_p0;
    v := __yo_props.draw(i32, t);
    if(t.accepts(__yo_clause_holds(v >= i32(0))), {
      _ := count(xs, v);
    });
  }, t.no_generator())
);
```

An `if` on a compile-time condition does not evaluate the other arm, so a type without a generator is a reason in the report and not a compile error
(the prototype ran this). A function whose generated code still does not compile must not take the others with it: the compile is
repeated without that function, which is then a **failure** named `not compiled`, because it is a fault of the tool.

The driver is `src/prop-runner.yo`; `src/cli.yo` gets the flags only.

## 6. The output

| Word | Means | Counts as |
| --- | --- | --- |
| `exhausted: all N inputs` | every value of the parameters' types was tried | pass |
| `sampled N inputs` | N accepted inputs ran and none failed; it says whether the small scope was finished | pass |
| `violated` | an input failed: the check, the smallest call, the token | fail |
| `no input` | none met `requires` | fail |
| `traps` | a function **with no contract** ended in a check, a bounds error or an overflow, with its input | reported, pass |
| `not run` | the reason | counted, pass |

- *`traps` does not fail the run.* `add(a, b)` traps at `MAX`, and so does most code. What it says is that a `requires` is missing. A sanitizer's
  report or a crash in such a function does fail: safe code must not do that, whatever its arguments.
- A function whose every `ensures` cannot run says so beside its count: `sampled 1,000 inputs; 1 of 1 ensures cannot run`.
- Exit code 0 or 1, as `yo test`. `--json` has one `prop` event per function, with the word, the counts, the source of the call and the token.

**The command line:** `yo test --props [path]`. The path is a file or a directory; every `.yo` file is read, test files too. `--seed <n>`, `--trials <n>`,
`--function <name>`, `--replay <token>`, `--no-save`, and the flags of `yo test` that still have a meaning (`--timeout`, `--json`, `--list`, `--bail`, `--cc`,
`--optimize`, `--prove-checks`). The ordinary tests do not run.

**The seed is 0 unless one is given.** So a commit has one verdict, as the prover's has (K-D11), and a gate cannot turn red by luck. New
inputs come from a job that passes its own number: CI's nightly does.

**The regression file** is `<file>.props.test.yo` beside the module, an ordinary test file, so plain `yo test` runs it from then on:

```yo ignore
// props: math.yo count p1.count.0.0
test("count: ensures failed: r < xs.len()", {
  _ := count(&ArrayList(i32).new(), i32(0));
});
```

`--props` first replays the tokens of the comment lines, so a failure that was found once is always tried. A token whose types have changed is reported as
`drifted` and not as passed. A function that is not exported cannot be called from another file: it has the comment line there, and its test is printed for
the author to put into the module. A failure is added once.

## 7. What it costs

The compile dominates. **Measured:** the prototype's program takes 1.7 s of C compiler, and about 20 s of evaluation here, nearly all of it std, with a std that is not
the compiler's stored one. The generated part was 0.6 s. Then 2,000 trials take 0.05 to 0.1 s of CPU for small arguments, and a failure
about 1 to 2 s of processes (10 to 30 of them, **estimated**). All files given to one command are one binary, so the evaluation is paid once. `std/testing/props` has its own
generator of 64 random bits (five lines), because `std/rand` pulls in processes, paths and async.

## 8. What it reaches today

**Measured** by a census of signatures (`requires` or `ensures`, no test files):

| | contracted | piece 1 | and piece 2 | then |
| --- | --- | --- | --- | --- |
| `tests/spec/fixtures/valid` | 165 | 93 | about 152 | generics 8, lemmas 5 |
| `std` | 98 | 13 | about 95, where the type has a generator | raw pointers 2, `Allocator` 1 |
| `src` | 4,400 | 308 | depends on impls for the compiler's own types | `Io` 48 |

59 of std's 98 take a `Self`, and most of those types have private fields, so piece 2 writes the impls of std's own containers and numbers.

## 9. The pieces

| Piece | Content | Done when |
| --- | --- | --- |
| **PT-1** | One file; functions at the top level with a contract; integers, `bool`, arrays and lists of them, by value, `&` and `&mut`; both phases, shrinking, the step budget, the walk for C, the words, the printed test, the regression file | the planted faults below are found, each with its exact smallest input; no `violated` on the valid fixtures it takes |
| **PT-2** | Methods, laws, `String`, `&str`, slices, `Option`, `Result`, tuples, `Box`, structs and enums by reflection; impls for std's containers and `BigNat` | as above, over its larger share |
| **PT-3** | Generic functions at `i32` and `String`; functions with no contract, for traps; leaks, with the input that leaks | |
| **PT-4** | Several files in one binary, std's own modules, `--prove-checks` (net N4), the nightly job with a new seed | the numbers below are published, and S6b's gate can be run: `yo test --props --prove-checks` over std, the fixtures and the examples |
| later | Closures; sequences of `&mut self` calls; the branches no input reached (the same hook gives them), for `yo test --strength` | |

**How it is tested.**

1. *Golden cases* (`tests/cli-cases/props-*`): one file with a planted fault of each kind (an `ensures` off by one, a `requires` of a callee broken, an
   overflow at `MAX`, an index one past the end of a list of three, a loop that never ends on 2, a fault only at `MIN`), and the exact
   output. The seed is 0, so the output is the same everywhere. Beside them: `no input`, each reason of `not run`, `kill`, and a right function of each kind.
2. *False alarms*: over `tests/spec/fixtures/valid` and std nothing may be `violated`. One that is, is a bug of the function, its contract or the tool.
3. *The number of [`SERIES_0_3`](SERIES_0_3.md) §3* (`scripts/props-planted.py`): three seeded wrong bodies for each contracted function of the valid fixtures and of
   `std/collections` (a comparison swapped, a constant off by one, a result replaced by a default or an argument). At least 80% are found within 10
   CPU-seconds per function. The list of those not found is kept, with why: a mutant that equals the original is not a miss.
4. *std/testing/props* has its own tests: the smallest tape is the simplest value, `source` read back gives the value, a replay gives the same value.

## 10. Choices to confirm

| # | Question | Recommendation |
| --- | --- | --- |
| PT-D1 | Is the seed fixed or new on each run? | Fixed (0), printed; the nightly passes its own. A new one each run finds more over time and makes a gate flaky |
| PT-D2 | Does a trap of a function with no contract fail the run? | No, except for a memory error. Otherwise the first run over any program is red everywhere, and nobody turns the tool on |
| PT-D3 | How are types with private fields made? | Only by a written `Arbitrary` impl. Constructors and call sequences later |
| PT-D4 | Is the walk for C in the first piece, and does it fail closed? | Yes to both |
| PT-D5 | Where do failures go? | `<file>.props.test.yo`, written by default; `--no-save` for CI |
| PT-D6 | A function whose `requires` cannot run | Not run, with the reason, until clauses run in test builds (v0.3.2). Running it would report inputs that the contract excludes |
| PT-D7 | The step budget | The C compiler's `trace-pc` hook and no counter in the two backends. Its count depends on the C compiler and its level, so a budget is far above what small inputs need |
