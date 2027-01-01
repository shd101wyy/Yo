# Yo's kernel on all of Lean's core and on Mathlib: a trial before step K3

**Status: MEASURED 2026-12-30 — a report, and nothing gates on it. Yo's kernel accepts all 223,497 declarations of Lean
4.38.0-rc1's core (`Init`, `Std` and `Lean`), and refuses none. On 2026-12-31 it accepted all of Mathlib (§5). Step K3 is in
[`PROOF_KERNEL.md`](PROOF_KERNEL.md) §5 and §10.**

**M** marks a figure measured for this document and *Estimate* one that is not. GB is 10⁹ bytes.

## 1. The answers

1. **Verdicts (M).** Every declaration of the three exports is accepted: 0 refused, 0 not judged. The exporter leaves out
   `unsafe` and `partial` declarations, and nothing is claimed of those (§2).
2. **Cost (M).** Against Lean's own kernel on the same files and the same machine: 1.24, 1.28 and 1.85 times the
   instructions, and 1.8 to 2.2 times the memory. The time grows with the size of the file. There is no
   declaration that takes more than 6.5 s. These are the figures before v0.2.98; §4 has the ones of v0.2.99.
3. **Mathlib (M).** Accepted: 820,384 constants, 0 refused, 0 not judged. With `yo kernel check` of v0.2.99's source it took 3.25 T instructions, 72 minutes of CPU and 5.5 GB on one
   core of the machine used here; the exporter needs 13.5 GB before that. The first run and the second stopped short, and each showed a
   fault of the kernel that nothing smaller had (§5).
4. **What must change first.** The export is read as a stream, and an axiom that is declared and never used stops being a refusal
   (§6). Everything after these two makes the check faster and is not needed to start.
5. **The prover's proofs (M).** The same cause as in Lean's core: building the terms that unfolding a `match` or a `casesOn`
   gives (§7).

## 2. What was checked

| Export | Size | Lines | Declarations | of them theorems | Accepted | Refused | Not judged |
| --- | --- | --- | --- | --- | --- | --- | --- |
| `Init` | 397 MB | 7,368,427 | 68,493 | 49,009 | 68,493 | 0 | 0 |
| `Std` | 656 MB | 11,750,536 | 114,949 | 80,954 | 114,949 | 0 | 0 |
| `Lean` | 951 MB | 16,520,162 | 223,497 | 97,326 | 223,497 | 0 | 0 |

A declaration is a record of the file; a block of mutual inductive types is one. The `Lean` export holds everything the
other two hold. By the first of the three exports a declaration is in:

| Group | Declarations | Theorems | Definitions | Opaque | Inductive blocks | CPU in the `Lean` run |
| --- | --- | --- | --- | --- | --- | --- |
| `Init` | 68,493 | 49,009 | 18,598 | 260 | 618 | 152 s |
| `Std` | 52,405 | 35,942 | 15,830 | 159 | 474 | 104 s |
| `Lean` | 102,599 | 12,375 | 84,884 | 3,022 | 2,318 | 216 s |

`Init` also has the four constants of the quotient and four axioms: `propext`, `Classical.choice`, `Quot.sound` and `sorryAx`.
There is no other axiom in any of the three.

- **The input.** Lean 4.38.0-rc1, the version that `scripts/lean-slice/toolchain.sh` pins; its archive has the pinned
  sha256. The exporter is that toolchain's own `leanexport` (3.2.0). The `Init` export and the export of
  `Init.Prelude` have the sha256 of the arena's tests `init` and `init-prelude`.
- **What the exporter leaves out.** Its default skips `unsafe` and `partial` declarations: 782 of the constants of `Init`,
  456 of `Std` and 3,576 of `Lean`.
- **Two programs, one answer.** `yo kernel check` accepts each file with exit code 0. The tool of §8, which goes on after an
  error and counts, finds 0 errors.
- **The tool does find errors.** In a copy of the first 700,000 lines of `Init`, three theorems were given another theorem's
  proof. Those three were refused, and the other 8,981 declarations were accepted.

An acceptance here says that this kernel and Lean's agree on valid input. It is no evidence that this kernel refuses
invalid input. The arena's suite and `scripts/kernel-mutants.py` test that.

## 3. Time and memory

`yo kernel check` and `leanchecker --from-export` (Lean's own kernel, with Lean's own reader), one run each on a machine that
other jobs shared. Both times include reading the file.

| Export | Kernel | Instructions | CPU | Peak memory |
| --- | --- | --- | --- | --- |
| `Init` | Yo | 320 G | 162 s | 0.85 GB |
| | Lean | 257 G | 124 s | 0.48 GB |
| | ratio | 1.24 | 1.31 | 1.76 |
| `Std` | Yo | 494 G | 282 s | 1.50 GB |
| | Lean | 387 G | 240 s | 0.76 GB |
| | ratio | 1.28 | 1.18 | 1.99 |
| `Lean` | Yo | 962 G | 486 s | 2.15 GB |
| | Lean | 521 G | 225 s | 1.00 GB |
| | ratio | 1.85 | 2.16 | 2.15 |

PROOF_KERNEL §7 names the point at which the kernel would be taken from an existing checker: more than four times the official
kernel's time and memory on Mathlib. On core it is about half of that at worst. The fastest checkers of the arena are far ahead of both: on its machine they check `init` with 4 G instructions, where
the official kernel takes 258 G.

**The curve.** Growing prefixes of the `Init` export (a prefix that ends after a declaration is an export too):

| Lines read | Declarations | Judging | Judgements | Terms built |
| --- | --- | --- | --- | --- |
| 1.0 M | 12,490 | 14.8 s | 10.0 M | 14.8 M |
| 2.0 M | 17,537 | 25.9 s | 15.5 M | 24.7 M |
| 3.0 M | 27,444 | 42.2 s | 25.2 M | 39.8 M |
| 4.0 M | 38,014 | 74.4 s | 41.6 M | 64.4 M |
| 5.0 M | 46,299 | 100.6 s | 56.4 M | 85.7 M |
| 6.0 M | 52,571 | 135.0 s | 74.9 M | 110.9 M |
| 7.37 M | 68,493 | 149.7 s | 81.5 M | 123.8 M |

It follows what the declarations need and has no upward bend: 1.84 µs for a judgement in `Init`, 2.15 in `Std`, 2.04 in `Lean`. The time is spread widely: in `Init` the slowest declaration takes 1.4 s, the
slowest 1% take 33% of the time, and the slowest 10% take 81%.

**What a larger table costs.** The same 8,984 declarations, after the terms of a larger export were read into the store (M,
median of three runs, in turn with the other rows):

| Terms in the store | Judging | |
| --- | --- | --- |
| 0.64 M (their own) | 10.8 s | |
| 6.96 M (`Init`) | 13.0 s | +21% |
| 15.0 M (`Lean`) | 14.0 s | +31% |

The work is the same; the added time is waiting for memory. That is 6 to 7% for each doubling, so *Estimate:* about 20% more
at Mathlib's 112 M terms than at `Lean`'s 15 M.

**Memory.** Without the text of the file, 65 to 80 bytes for each term of the file. What a declaration builds is dropped after it;
the most that one built is 4.3 million terms.

## 4. What dominates

Share of the samples, by the part of `src/kernel/` that ran (`perf record`, on the first 700,000 lines of `Init` and on
1,391 of the prover's own proofs):

| Part | `Init`, instructions | `Init`, time | Proofs, instructions | Proofs, time |
| --- | --- | --- | --- | --- |
| The hash-consed store: finding or adding a term | 28% | 53% | 35% | 55% |
| Memo tables | 16% | 11% | 22% | 15% |
| Substitution | 12% | 7% | 19% | 8% |
| Lists and allocation | 16% | 11% | 12% | 10% |
| The judgements themselves (`check.yo`) | 9% | 9% | 8% | 8% |
| Reading the file | 14% | 5% | 2% | 1% |
| Universe levels | 1% | 1% | 0% | 1% |
| Big naturals | 0% | 0% | 0% | 0% |

- **Memory latency is the largest cost.** The store takes about half of the time and a third of the instructions. The single step that waits
  most is the load of a bucket's head: 23% of the time in `Init`, 30% in the proofs.
- **Substitution makes the terms.** In the proofs, 119 million of the 153 million lookups come with a visit of
  `_inst`. A walk visits 10 nodes on average, and 7.5 in `Init`.
- **The memo of a substitution hardly ever hits:** 2% of its lookups in the proofs and 4% in `Init`.
- **The contracts cost 22%.** `src/kernel/` has 395 `requires` and `ensures` clauses that run on every call.
- **String literals.** Checking that a literal has its bytes cost 120 judgements and 0.25 ms for each byte. That was about 5% of the
  judging of `Init`, 6% of `Std` and a third of `Lean`, which has 646 KB of them, most of it documentation. Since v0.2.99 the bytes are
  looked at only when a proof asks for them ([the issue](../../issues/fixed/2026-12-30-a-string-literal-costs-the-kernel-120-judgements-for-each-byte.md)): `Lean`
  went from 402 G to 287 G instructions, `Std` from 221 G to 209 G and `Init` from 136 G to 130 G.

## 5. Mathlib

**Yo's kernel accepts all of Mathlib (M, 2026-12-31, and again on 2027-01-01).** `yo kernel check` ended with exit code 0 both times.
Nothing was refused, left unjudged or assumed.

| | |
| --- | --- |
| Source | Mathlib at `59eeb892afd065d2c2235b764388c2ea2f47e00b`, Lean 4.38.0-rc1, exported by Lean's own `leanexport` 3.2.0 |
| The export | 118,667,316 lines, 6,744,548,877 bytes, sha256 `69b9d2463f562f5aef126a74b64629fe55922370edccbbf00540c9c25a46c290`: the arena's `mathlib`, byte for byte |
| Checked | 573,487 theorems, 235,623 definitions, 3,695 opaque constants, 7,575 inductive types, 4 quotient constants, the same in both runs |
| Axioms used | `propext`, `Quot.sound`, `Classical.choice`. `sorryAx` is stated and used by nothing |

| | 2026-12-31 | 2027-01-01 |
| --- | --- | --- |
| The program | the kernel alone | **the whole compiler**, `yo`, built from the source of `c2b9e2d3b7` (v0.2.99) |
| The kernel's cost | 3,735 G instructions, 4,672 s of CPU on one core, 5.5 GB | 3,249 G instructions, 4,309 s of CPU on one core, 5.5 GB |
| The exporter's memory | 13.6 GB; both together 18.7 GB | 13.5 GB, before the kernel started |
| On the clock | 2 h 22 min, both at the same time | 32 min for the export to a file, then 1 h 42 min for the kernel |

Other jobs shared the machine in both runs. Between the two, `src/kernel` lost some unused imports and two methods that nothing called, and nothing else. So
the 13% fewer instructions come from the compiler that built it or from std. Which of the two was not measured.

The arena gives 7,245 G instructions for Lean's own kernel on this file. That is its published figure, on its machine, and was not measured here.

**What it says, and what not.**

- Every declaration in the file has the type it claims, by this kernel's rules, over those three axioms. Two runs say so, both on one machine. The binary
  that the release publishes is another build of the same source, and it was not run.
- That the file is what Mathlib's source says rests on Lean's exporter, which skips `unsafe` and `partial` declarations.
- It is no evidence that the kernel refuses what is wrong. The arena's suite, the altered exports and the planted mistakes test that, and they ran
  on the same rules (#3104): 455 of 455 exports of the arena, and 2,725 altered ones with none wrong.
- The kernel is that of v0.2.99. The kernel of v0.2.98 stops at the first declaration below.

**What it took.** A run ends at the first declaration that the kernel cannot judge. `trial --go-on` names it, assumes it and goes on.

| Run | Result | Cause |
| --- | --- | --- |
| 1 | stopped after 31% of the file | A proof by `rfl` over a text of 2.66 million characters. The kernel looked at each character to give the literal a type (§4) |
| 2, with `--go-on` | 6 not judged, 0 refused | The way straight to a branch of a `match` (§6), as first written. A comparison took it through every definition that ends in a `match`, and evaluated `Nat.all` over 55,296 numbers where the two sides were the same after one unfolding. Now it takes it through abbreviations only, which is what Lean makes of a `match` |
| 3 | accepted | |

Both had passed Lean's core, std's proofs and the arena. So a larger corpus finds limits that a smaller one does not have. Neither could have let
a wrong proof in: both ended in "not judged".

**The estimate before the run** was 5.3 T instructions, between 3.9 T and 9.3 T, for the kernel of 2026-12-29. That kernel did not run on Mathlib, so the run does not
say how good the estimate was. The memory was expected at 7.0 to 9.0 GB without the text, which is no longer held, and is 5.5 GB: 48 bytes for each of the 113 M terms, where
65 to 80 were expected.

**For the nightly job:** exporter and kernel together do not fit a runner of 16 GB. The export goes to the disk first, as in the second run, or the runner is larger. The kernel alone fits; 13.5 GB for
the exporter leave little room there.

## 6. What has to change, in order

Needed before the nightly job can pass:

| | Change | Gain |
| --- | --- | --- |
| 1 | Read the export as a stream ([issue](../../issues/fixed/2026-12-30-yo-kernel-check-holds-the-whole-export-in-memory.md)) | *Estimate:* 6.7 GB less memory. **Done in v0.2.98** (M): `Lean` 2.15 GB → 1.21 GB, `Init` 0.83 GB → 0.43 GB, and 4 to 5% fewer instructions |
| 2 | `--axioms` accepts an axiom that is declared and used by nothing ([issue](../../issues/fixed/2026-12-30-an-axiom-list-refuses-every-export-of-lean-core-over-an-axiom-that-nothing-uses.md)) | the verdict: `Init` declares `sorryAx`, so §10's command refused every export of core. **Done in v0.2.98** |

After that, by gain. Each measured row is an experiment on a copy of the kernel, with every declaration still
accepted. Rows 4 and 5 are in the tree since v0.2.98, after the arena's suite, the mutants and the three exports. The other rows
were not run on the suite, so whether each still refuses what it must is not tested.

| | Change | Instructions, `Init` prefix | Instructions, proofs |
| --- | --- | --- | --- |
| 3 | No contract clause at run time: what erasing proved checks (KE) can reach at most | −22.5% | −22.7% |
| 4 | A substitution uses its memo only after 64 visits (about ten lines). **Done in v0.2.98** | −9.8% | −15.2% |
| 5 | Whether a recursor's argument is a proof is asked once for each recursor and levels, not at each step. **Done in v0.2.98** | −1.0% | −5.4% |
| 6 | The terms of the running declaration in a small table of their own | +2.2% | +4.1% |
| | Rows 3 to 6 together | −29.8% | −36.8% |

**Also done in v0.2.98:** what the kernel knows of the terms is kept from one declaration to the next, and from one proof of the
prover to the next. A binder's variable has the same name when its binder is met again, an application is checked along its whole
list of arguments, and a value against its stated type under the binders that the two share. The tables are emptied when
1,048,576 terms were built. What is known may only save work: only empty tables give a refusal. The prover takes a "yes" of full
ones only while all of the work since they were empty is at most half of each limit, so a report does not depend on the order of the
proofs. The check of a file empties them at places that the file fixes.

**In v0.2.99:** a `casesOn` or a `match` goes straight to the branch that is taken. The same delta, beta and iota steps are
made, but an argument is instantiated only where it is needed, so the motive and the other branches never are. `Checker.both` takes both
ways and compares the results (`trial --both`): 9.4 million comparisons over the prover's proofs and 0.5 million over a prefix of `Init`,
and none differs. This mode nests deeper: 43 of the 1,824 theorems reach the limit on depth in it, and none without it. In a comparison only
abbreviations are passed over on the way (§5, run 2).

The whole of `Init` with rows 3 to 6 together: 311 G instructions become 215 G (−30.8%), and all 68,493 declarations are
accepted. Row 6 is in the list for the time, which the instructions do not show. It took 6 to 7% less time with
the larger stores of §3, but as much with the small one, and that is within the noise. What it is needed for is threads.

Not measured:

- **Substitution that waits.** `casesOn` and a `match` got all their branches substituted, and one is used (since v0.2.99 only
  that one is). A machine with environments would do so for every term. Its ceiling is the store, the memo tables and the substitution
  together: 57% of the instructions in `Init` and 77% in the proofs. This is the large one, and a redesign of `whnf_core`: §10.
- **Threads.** Declarations can be judged in any order once the file is read, and reading is 8 to 11% of the time. Dealt out in turn to
  four workers, the shares differ by 10% at most (M, from the time of each declaration). *Estimate:* a third of the wall time on
  four cores. Row 6 is its first half. Four processes instead of threads would need four times the memory.

## 7. The prover's own proofs

Yo's kernel judged all 2,153 of the theorems that `yo check ./std --report --proofs-to` wrote, over std's slice of Lean core. All are accepted. A proof took
25,500 judgements and 79 ms on average. In an earlier, quieter run the first 1,356 took 39 ms each, and the slice itself 0.07 s. The slowest
proof took 1.4 million judgements: 3 s in one run, 8 s in the other.
The profile is the one of `Init`, a little further in the same direction (§4). 4.9 million definitions were unfolded in 1,391 proofs:

- 62% are of `Yo.Lia`, the checker in `scripts/lean-slice/Yo/Lia.lean`, and 16% are Lean's arithmetic on `Int`;
- 73% are, by another cut, the `casesOn`, `match_N`, `brecOn` and `_f` helpers that Lean compiles a `match` or a recursion to.

So the cause is the same, and rows 3 to 6 of §6 help the prover more than they help core: −36.8% of the instructions against −29.8%.
What helps the prover alone is a checker in `Lia.lean` that takes fewer steps: `Lin.ins`, `Lin.addc` and `Lin.addmul`, which insert
into a sorted list, are the most unfolded of its functions.

## 8. How to repeat it

```sh
. scripts/lean-slice/toolchain.sh        # with $here and $work set: the pinned toolchain on PATH
export LEAN_PATH=$(lean --print-libdir)
leanexport Init > Init.ndjson            # also: Std, Lean
yo kernel check Init.ndjson
leanchecker --from-export Init.ndjson    # Lean's own kernel
# A line for each declaration, and no stop at an error:
yo compile scripts/kernel-trial/trial.yo --std-path ./std --optimize 2 --cc clang -o trial
./trial Init.ndjson > init.tsv
./trial Init.ndjson --lines 700000       # a prefix
# Mathlib, with its compiled files and those of its packages in LEAN_PATH. Both at once take 19 GB, nothing is written to the disk:
leanexport Mathlib | yo kernel check - --axioms propext,Quot.sound,Classical.choice
# One after the other: 13.5 GB, then 5.5 GB, and 6.7 GB of disk:
leanexport Mathlib > mathlib.ndjson && sha256sum mathlib.ndjson
yo kernel check - --axioms propext,Quot.sound,Classical.choice < mathlib.ndjson
leanexport Mathlib | ./trial --go-on     # names every declaration that fails; never an acceptance
# The prover's proofs over the slice:
yo check ./std --std-path ./std --report --proofs-to std.ndjson
{ cat std/spec/lean-slice.ndjson; printf -- '-\n'; cat std.ndjson; } > proofs.ndjson
./trial proofs.ndjson > proofs.tsv
```

## 9. What was not run

- CSLib or any other export but the three and Mathlib's.
- Anything on a GitHub runner. Its speed is assumed.
- `unsafe` and `partial` declarations.
- Mathlib with the binary that a release publishes, or on another machine.
- A second run of the times of §3. The machine was busy: read a difference of 15% in CPU time as noise. The
  instructions repeat to within 0.1%.

## 10. How the fastest checkers do it, and what Yo's kernel can take

A design note of 2026-12-30. No code is adopted by it. The numbers of other checkers are the arena's (its results of
2026-12-29 at revision `e103a07f`). Their sources and notes were read at the revisions that the arena pins. None was run here.

| Checker | Language, lines without comments | Threads | `init` | `mathlib` | Memory, `mathlib` | How |
| --- | --- | --- | --- | --- | --- | --- |
| lojok | Mojo, 25,000 | 8 | 4.0 G | 64 G | 7.3 GB | values |
| lean-meat, bee-lean | Rust, 44,000 | 1 | 4.2 G, 4.5 G | 67 G, 74 G | 14.5, 11.7 GB | nodes of the file with environments |
| Doppio | x86-64 assembly with a proof in Lean | 1 | 4.6 G | 99 G | 11.4 GB | not read |
| Diesis | C#, 131,000 | 8 | 5.8 G | 83 G | 9.6 GB | values |
| Lean.jl | Julia, 10,000 | 1 | 10.5 G | 179 G | 13.4 GB | values |
| corn | C, 4,200 | 8 | 22 G | 291 G | 0.7 GB | substitution |
| Pestka | Aver, 34,000 | 8 | 75 G | 1,635 G | 3.9 GB | substitution |
| Lean's kernel | C++ | 1 | 258 G | 7,245 G | 6.2 GB | substitution |
| Yo's kernel (this machine; develop, and v0.2.99) | Yo, 6,700 and 7,300 | 1 | 320 G, 130 G | –, 3,735 G | –, 5.5 GB | substitution |

"Values" is normalization by evaluation: a term is evaluated in an environment, a function is kept as its body with that
environment, and nothing is substituted into a body until something looks at it.

### Is the work the same?

**Yes, every declaration is judged.** None of the checkers in the table accepts a bad file of the arena (Doppio, corn and
Pestka decline some). What they skip is work whose answer they already have:

- **Threads are not the reason.** The arena counts the instructions of all threads. lean-meat, bee-lean, Doppio and Lean.jl
  use one.
- **What is found outlives the declaration.** lojok, Lean.jl, corn and Pestka keep it over many declarations, and empty the
  tables when they are full. Lean's kernel, and ours, start each declaration with empty ones.
- **A variable has the same name when its binder is met again** (corn, Pestka), so what was found under it holds again. Lean
  and we make a new one each time.
- **One entry per term** holds its type, its normal forms and more (corn). We look in ten hash tables.
- **What cannot matter is not computed:** the branches of a `match` that are not taken, an argument that the body never reads,
  the comparison of two proofs of one proposition.
- **The first ones go further.** bee-lean compiles a comparison of two types to a small program and runs it again, does not
  check a term again that is an earlier one up to its variables, and has 5,900 lines of assembly. lojok gives a definition
  that is unfolded often a compiled rule. Both read lines with vector instructions, and their builds are trained on a profile.

lojok's record shows what each step is worth. Its first engine is Lean's algorithm in Mojo: 158 G on `init`. The engine on
values took 21.8 G on 2026-11-28, and a month of tuning brought it to 4.0 G. **corn** shows that the first factor of ten does
not need values: it substitutes terms in a hash-consed store, as our kernel does, in 4,200 lines of C.

### Tried here

On copies of the kernel, on top of rows 4 and 5 of §6. All declarations are still accepted; the arena's suite was not run.
"Judging" is without reading the file. The patch is about 200 lines with its switches, and is not in the tree.

| | Change | `Init` prefix, judging | Proofs, judging |
| --- | --- | --- | --- |
| | Rows 4 and 5 | 17.5 G | 112.7 G |
| 7 | What is known is kept across declarations until the store has grown by a number of terms (1 M; 6 M for the proofs), and a binder's variable is named by its type and by how many variables of that type are open | 9.3 G (−47%) | 71.8 G (−36%) |
| 8 | An application is checked along its whole list of arguments, and a value against its stated type under the binders that the two share | 8.7 G (−50%) | 71.7 G (−36%) |
| 3 | And no contract clause at run time | 6.5 G (−63%) | 54.4 G (−52%) |

Naming the variables without keeping the tables gains 2% on `Init` and nothing on the proofs. Keeping the tables without the
names gains 40% on `Init`.

Over the whole of `Init`, with the reading: 277 G instructions and 164 s of CPU with rows 4 and 5, **150 G and 71 s** with
rows 7 and 8 on top, 119 G without the contracts. All 68,493 declarations are accepted. Over all 2,153 proofs: 194 G and 95 s
become **124 G and 75 s**. One run each on a busy machine. Lean's own kernel takes 257 G on `Init` (§3).

### What to take, in order

1. **Rows 7 and 8**, by *estimate* 250 lines in `check.yo`, `store.yo` and `driver.yo`. No new rule and no new kind of term.
   The terms of the file go to a part of the store of their own (row 6 of §6, 2 to 4% more instructions). In the tree they lie
   among the terms that a check builds, so keeping those would keep them for good; the experiment read the whole file first.
   What makes a wrong answer possible is a table that answers for another question, so these are the conditions, each with a
   test that fails without it:
   - two variables that are open at the same time are never the same one;
   - an entry that says "checked" is kept under the declaration's universe parameters when the term has any;
   - the tables are emptied when the environment does more than grow: around an inductive block or a quotient, when an
     operation on naturals is granted, and when the store is released;
   - `MAX_STEPS` counts the same with full tables and with empty ones, or the tables are emptied at fixed places. The prover
     reports the steps of a proof and limits them, and a report must not depend on the order of the proofs.
2. **Read a line by its shape** and fall back to the JSON reader for any other. A line costs us 7,200 instructions and lojok
   about 400. *Estimate:* 200 lines, and 40 G less on `Init`. It is nothing for the prover (2%).
3. **`casesOn` and `match` go straight to their branch.** See below.
4. **corn's layout:** an application is a head and a list of arguments, what is known of a term is in the term's own entry,
   and a type is found under a binder without substituting the variable into the body. This is a new `store.yo`, `subst.yo`
   and most of `check.yo`: 2,700 lines that become, by *estimate*, 3,000. It replaces code and adds little, so the trusted
   base stays about as large.

**Not to take.** A second engine on values beside the first: it may only accept, so it is trusted for every "yes", and it adds
2,200 lines (as in Lean.jl) to 8,800 (as in lojok). Compiled rules: AITP's first version of them accepted a false statement,
by its own notes. Assembly, vector instructions and tables in 146 GB of reserved addresses. Equalities that are chained (corn
does): the answer then depends on the order of the questions.

### Substitution that waits, in `whnf_core`

Two ways, and they differ much in risk.

- **Straight to the branch.** 73% of the definitions that the proofs unfold are the helpers of a `match` or a recursion (§7).
  When such a helper's body is a recursor applied to the helper's own parameters, the argument is evaluated first, and only
  the branch of its constructor is instantiated. It is the same delta, iota and beta steps with the unused results left out.
  *Estimate:* 100 to 150 lines. Pestka measured a third fewer instructions on the arena's `perf/` tests and a quarter on
  `reachability`, both heavy on evaluation like our proofs, and 5% for `casesOn` alone. *Estimate:* 20 to 30% of the proofs'
  judging and 5 to 10% of `Init`'s. The risk is small: a debug mode can take both ways and compare the ids of the results
  after normalizing.
- **A term that waits,** a node "this term with these arguments for its variables". It is a new kind of term, and every walk
  must know it: lifting, abstracting, levels, inference, conversion, the writer. *Estimate:* 300 to 450 lines, and a gain of
  30 to 50% of what is left (the ceiling is in §6). The risk is high. Equal terms no longer have one id, and an environment
  that is off by one accepts a wrong proof. lojok's authors planted 28 mistakes in such code: seven accepted a wrong proof, or
  could have, and **passed every test file there was**. So the arena's suite is not enough of a gate for it.

The first way now. The second only if corn's layout is not built, since that gives most of the same.

### What to expect

Instructions with the contracts running; without them (step KE) take about 21% off. M is measured, E an *estimate*. Each row
has the rows above it in it.

| | `Init` | The prover's 2,153 proofs | Mathlib |
| --- | --- | --- | --- |
| develop today | 311 G (M) | 244 G (E) | 5.2 T (E) |
| Rows 4 and 5 | 277 G (M) | 194 G (M) | 4.6 T (E) |
| Rows 7 and 8 | 150 G (M) | 124 G (M) | 2.5 T (E) |
| Lines by their shape | 110 G (E) | 122 G (E) | 1.8 T (E) |
| Straight to the branch | 100 to 105 G (E) | 90 to 105 G (E) | 1.7 T (E) |
| corn's layout | 45 to 70 G (E) | 45 to 70 G (E) | 0.7 to 1.2 T (E) |

Mathlib is `Init` times 16.6, the median of §5; the range there is 12 to 28. The memory for it does not change much: its terms
are most of it. corn's 22 G is the measure for the last row, with a factor of 2 to 3 for bounds checks, contracts and what we
would do less well. The proofs do not gain from the reader. What is left in them after this is the number of steps that
`Lia.lean` asks for.

**The gate for any of it**, besides the arena's suite and the mutants: a mode that computes each answer of a table again
without the table and stops at a difference, run over `Init` and the proofs, and mistakes planted on purpose in each condition
above, each found by a test. lojok and bee-lean have both, and each found mistakes that way which a test suite had passed.
