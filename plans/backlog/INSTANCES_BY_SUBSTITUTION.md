# Instances by substitution

**Status: MEASURED, NOT ADOPTED (2026-12-30). `LOWERED_IR` L-D2 stays as it is: an instance is evaluated, not substituted.
The loan verdict on an open body cannot stand in for its instances' (§4.1), and its three causes come before anything
else here. The document is kept so that the measurement is not made again.**

Touches: LOWERED_IR.L-D2, EVALUATOR_PERFORMANCE.D3

**M** marks a number measured on 2026-12-30, **E** an estimate.

## 0. The question and the answer

Every instance of a generic function is a fresh copy of its body, evaluated again. `check ./src` makes 26,247 instances
of 501 bodies, an emission of `src/main.yo` 30,790 of 507 (**M**). None is made twice for the same arguments, so there
is no duplicate to save. Making them is 24.5% of the CPU time of the check and 23.9% of the emission's (**M**).

Can a body be evaluated once, and each instance be made from the lowered result? **For the shape of the bodies: yes.**
The evaluator already lowers most generic definitions with their type variables open, and drops the result. For 87% of
the instances' time, that open body is the instance's body, but for differences that the type arguments decide. What
stands against it is not the substitution. It is two things that only an instance does today: the errors of a generic
body come out there, and its borrows are judged there.

## 1. The measurement

Each instance that `check ./src` makes (tree `411600483a`), its lowered body against the lowered open body of its generic
definition, statement by statement, with types matched position by position. The open bodies are those of `check ./std`.
Shares are of the instances' own time.

| | 50 costliest bodies | all 501 bodies |
| --- | --- | --- |
| equal, the callees too | 29.6% (9,395) | 32.0% (14,071) |
| equal but for the named kinds below | 61.4% (7,669) | 55.4% (8,528) |
| other statements | 0.0% (3) | 0.7% (263) |
| no open body to compare with | 9.1% (1,486) | 11.9% (2,523) |

| Kind of difference | Share (they overlap) | From the type arguments alone? |
| --- | --- | --- |
| a layout constant is a number in the instance, and with it the arm of `size_of(T) == 0` is gone, or a temporary that only a non-constant needs | 29% | yes, by folding after the substitution |
| drop glue: a drop, a storage end or a drop's jump is there or not | 42%, most of it with the row above | yes: does the type need a drop |
| `copy` or `move` of a `T`, a part taken out of a `T` | 13% | yes: is the type `Copy` |
| which method a trait's call resolves to (`clone`, `next`, `hash`, `equivalent`) | 7% | yes: the impl search over the type arguments |
| how a closure argument is called: `Fn`, `FnMut` or `FnOnce`, or a function value | 5% | yes: the argument's type |

Between two *instances* of one body the difference is smaller still: 52% of the time equal, 45% equal but for these
kinds, and another control flow 0.3% (76 instances: a compile-time `cond` on the type, `==` on a primitive).

An instance has 24 statements and 10 locals on average and costs about 10 ms to evaluate (**M**). That is the size of
the gain: a copy with its types replaced is small beside it.

**No open body** (the 11.9%): the definitions of `src/` were not in the dump (3.2%); a `comptime(T)` parameter, or a fault
of the lowering that was not looked into (3.4%); a compile-time `size_of(T)` or length has no value (2.1%); the definition
keeps an error for the first call (1.5%); not lowered for a reason not looked into (1.3%); an operator or a member on a
`T` has no callee (0.3%).

**What this does not show.** The match of types is by position, so it proves that the form is shared, not that a
substitution finds each type. The classes were made by a script, and its rows were checked by reading samples. The binder
kinds were read off the source text: bodies with type binders alone have 99% of the time, `duck(T)` and compile-time
value binders together under 1%.

## 2. What would have to be true

1. **Every generic body evaluates once with its variables open, and is lowered.** In `std` 91% of the instances' time is
   there. 252 places of `std` keep an error of their definition for a call to settle; those that `check ./src` makes
   instances of have 3.5% of the time, `HashMap`'s lookup by an equivalent key alone half of it. (One can still have an
   open body, from an instance made at another function's type variable.)
2. **The open body says "move, unless `T` is `Copy`" and "drop, if `T` needs it".** The evaluator schedules drops per
   instance today. An open body has to hold each drop that some instance needs, and an instance leaves out the ones it
   does not. The same step folds the layout constants and cuts the arms they decide, or the C changes.
3. **A call names its generic function and its type arguments, not the instance**, and a trait's method on a `T` stays a
   call through the bound until it is substituted. `FnRef` in `src/yir/body.yo` already
   holds the definition, both signatures, the type arguments and the trait. The instance is asked for when the call is
   substituted, which is the work list codegen has now.
4. **What is not covered is evaluated as today.** A compile-time `cond` on a type, `duck(T)` and a compile-time value
   binder keep the evaluation per instance. That is decided per generic body, by a rule that can be read off its
   definition, and not by trying. A body that is neither is an internal error, not a silent fallback.
5. **`LOWERED_IR` L-D2 changes.** It says that YIR is never instantiated by substitution, *because* a compile-time `cond`
   and an unrolled loop give two instances different statements. The measurement puts that reason at 0.3% of the time
   between two instances.

## 3. Errors that show only at an instance

The rule stays D3's: `check` and `compile` report the same, and an evaluation is skipped only when no diagnostic can
come from it. Today an instance is the first place where these appear.

| Error | Without an evaluation per instance |
| --- | --- |
| A bound that the arguments do not meet | at the call already |
| A `requires` over compile-time values (E1109), a `comptime_assert` on `T` | the clause and the assert are evaluated with the arguments, not the body |
| A type error the definition's own evaluation could not settle and kept | must move to the definition (point 1 of §2), or the body stays evaluated per instance |
| Borrow errors (E09xx) of a generic body | must move to the definition (§4). Today a generic function nobody calls is not judged: a write to a list under a live borrow passes `check` there, and is E0911 once the function is called or is not generic (**M**). The same gap in `std` is [an open question](../../issues/questions/2026-11-17-uninstantiated-std-generic-bodies-escape-every-std-gate.md) |
| The limit on nested instances | kept: the work list counts the depth. `check` has to walk the calls for it |
| Anything in a `duck(T)` body, a literal's range at a binder's value | evaluated as today |

A program that compiles today can fail then: a generic body that is wrong for some `T` its bounds allow, and is never
called with one. That is the contract model's intent, but it is a breaking change and needs its own count over `std` and
the example programs first.

## 4. The loan judgement and the summaries

- **Loans.** The pass judges each instance and skips open bodies. It would judge the open body once. A position of a
  type variable then stands for whatever references `T` holds. The lowering already gives an open body such positions
  (`'T.0`, with what is known of it). §4.1 is the first count of the verdicts. The open verdict must be at least as
  strict as each instance's. The proof by experiment: run both over the corpus, and every instance that is rejected while
  its open body is accepted is a bug of the open verdict (an S1 if it shipped).
- **What a caller reads of a callee's body.** Three facts are kept per function (`summarize_function_bodies`):
  the hidden type of an `Impl(...)` result, the mask of parameters the body may write, and whether it reaches a global
  that is not `Sync`. The first is a type and is substituted. The mask can depend on which method a trait call reaches,
  and the third on that and on the drops of `T`. So the open body gives a fact *or* a list of calls through a bound to
  resolve, and the instance's fact is the join over that list.
- **A closure literal in a generic body** has a capture record per instance. Its fields are substituted, and its name is
  made from the instance's id as now, or the C changes.

### 4.1 The verdict on the open body against those on its instances

Measured 2026-12-30 on tree `2beaca03e6` (**M**): the pass judged each open body that is lowered, its literals first, and
printed the verdict beside that of each instance. Nothing was enforced. Bodies are counted by their place in the source; a
body of `std` is counted in each of the three runs that load it.

| Open body | Its instances | `./std` | `./src` | 1,956 programs of `tests/origins/unsound` |
| --- | --- | ---: | ---: | ---: |
| accepted | all accepted | 220 | 348 | 518 |
| accepted | none judged | 607 | 370 | 629 |
| **accepted** | **one refused** | 0 | 0 | **14** |
| refused | the same refusal | 0 | 0 | 13 |
| refused | all accepted | 1 | 4 | 1 |
| refused | none judged | 26 | 18 | 29 |
| no verdict: not lowered, refused by the validator, or its shape has no facts | all accepted | 35 | 60 | 116 |
| no verdict | one refused | 0 | 0 | 4 |
| no verdict | none judged | 289 | 210 | 276 |
| differs between two evaluations of one body | any | 3 | 0 | 3 |

By time, 84% of the instances of `./src` are of a body whose open verdict is ACCEPT, and no instance of `./src` or
`./std` is refused. **But of the 31 generic bodies in the unsound programs that an instance refuses, the open verdict
refuses 13.** So it cannot stand in for the instances' as it is. The 14 that it accepts have three causes:

| Cause | Programs | What is missing |
| --- | ---: | --- |
| a `static` origin, or any origin, that a bound names (`where(S <: Give(&(str, static)))`) is not kept by the impl that meets it | 10 | a check of the impl against the bound at the call, which only the instance's body makes today |
| a `T` that is moved while it is borrowed | 3 | the open body has a copy where an instance that owns has a move, and no drop at the scope's end (point 2 of §2) |
| the drop of a future that a bound's member returns | 1 | what the hidden type reads when it is dropped |

The open verdict also refuses 27 bodies in `std` and one more in `src/`, all of them sound
([issue](../../issues/2026-12-30-the-loan-pass-refuses-sound-generic-bodies-whose-type-variables-are-open.md)). Nine call `v.hash(hasher)` with
`v : T` and `hasher : &mut H`: the pass takes it that `T`'s references may be stored in `H`. Nine are an `io.async` block
that borrows a parameter and is the `Impl(Future(…))` a member returns. The rest are closures that capture a callable by
`&mut` and items of an inner iterator.

"None judged" is no instance, or one that holds no loan: the pass skips those.

## 5. What it would give

| | Now (step 14, **M**) | Part that makes instances | After (**E**) |
| --- | --- | --- | --- |
| `check ./src` | 1,718 G | about 510 G | 1,230 to 1,320 G |
| emission of `src/main.yo` | 2,169 G | about 580 G | 1,650 to 1,750 G |

The middle column applies shares of CPU time to instruction counts, so it is an estimate too. For `check` nothing is
substituted at all: a call is typed from the signature, and a twentieth to a fifth of the cost is taken to stay for the
errors and facts of §3 and §4. For the emission the cost that stays is taken as that of lowering a body today, a seventh
of making the instance.

`check` can have its half first: it substitutes no body, and it does not wait for the tree emitter. The emission's half
needs every reader of an instance's evaluated tree to read YIR instead.

## 6. Order, if it is taken up

1. **The loan verdict on the open bodies, reported and not enforced.** Done, §4.1. Next to it: close its three causes, and
   count again.
2. **`check` stops evaluating the instances that a generic definition's own evaluation asks for** with a `T` still open:
   1,466 of them in `check ./src`, 6% of the instances' time. Their errors are dropped or kept today, not reported, and
   the generic function they are made of has its own evaluation. **Tried for v0.2.98 and dropped** (branch
   `v0298/open-instances`): `check ./src` −0.5%, `check ./std` −7.5%, a program of one line −5.6%, the emission −0.6%. The
   verdicts on the 1,995 programs of `tests/origins/unsound` stayed, and the C of `src/main.yo` was the same but for names.
   But `tests/async/channel.test.yo` and `tests/async/join-handle.test.yo` did not compile any more: the C held a closure
   made at the open `T` (over `_ChannelState(T)`) whose types are declared nowhere. So the evaluation of a callee's body
   at an open type does more than find errors: it keeps such a closure out of the C. Whoever takes it up again starts there.
3. **`check` stops evaluating instances** of the bodies whose open body is complete and whose two verdicts agree.
4. **Compare.** A debug mode substitutes into the open body and compares the result with the evaluated instance, over
   `./src`, `./std` and the example programs.
5. **The emission makes them by substitution**, after the tree emitter is deleted.

Steps 1 and 4 change no output and can be stopped at no loss.
