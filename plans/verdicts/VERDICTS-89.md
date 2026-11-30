# VERDICTS-89 — what a handler of a generic-resume `ctl` may do with its resume value (Fable 5.2, 2026-11-27)

Status: the verdict as delivered. Adoption is the coordinator's and the maintainer's.
Fact base: `issues/fixed/2026-11-25-a-generic-ctl-handler-cannot-resume-with-a-value-at-any-type.md` (on `wip/v0281-dupdrop-r7`), develop `bc706b0a3`, and 25 probes run with the installed v0.2.80 and its bundled std (`~/Workspace/Yo-wt/v0273/probe-ctl/`, table at the end). Nothing in the repo was edited or filed.

**Verdict: reject, but not as an ownership error, and not only the copy. A `ctl` whose resume type is its own type parameter does not resume. Option 2 is not needed, for `Copy` types or any other.**

- The issue is wider than filed. Resuming with a value through a generic-resume `ctl` has never worked at any type. At `i32` the handler's value is lost and the throw site reads 0 (probe p2: resume with 7 and with 9, both print 0). Tests 43–46 pass because they resume with `i32(0)`, which is the zero-initialized result, not because `i32` is scalar.
- The lane's option 1 as written ("the handler must move or `.clone()` explicitly") does not close the S1. The move form is accepted and loses the value (p24: 0 at `i32`; p5: invalid C at `String`). The `.clone()` form under a `where(ResumeType <: Clone)` bound is accepted and emits invalid C (p25).
- The rule the lane wants (no implicit copy of a value that needs drop) already holds wherever the resume type is known. With the resume type fixed when the record is built, `return(fallback.*)` is E0901 at `String` and at `Rc(i32)` today (p13), and the move and `.clone()` forms run ASan-clean (p11, p12). No new E0901 arm is needed.
- So the fault is the open type variable, not the copy. This completes the maintainer's 2026-10-01 verdict (`issues/fixed/may-a-plain-exception-handler-resume-the-throw-with-a-value.md`, option 1: such a handler "may only diverge"), whose implementation left two leniencies: a value "typed by that variable", and falling through with `()`.

Confidence: 90% on the rule and on rejecting option 2; 70% on a new code against reusing E0604/E0605; 65% on the `-> never` direction in §6.

## 1. The rule

**R1 (declaration).** In a `ctl(generic(R : Type), ...) -> ret` type, a type parameter may appear only as the whole result type: `ctl(generic(R : Type), params without R) -> R`. Any other position is an error at the declaration: a parameter (`v : R`, `v : &R`), a nested result (`-> Option(R)`), or a parameter with no result use (`ctl(generic(T : Type), item : T) -> unit`). Origin parameters (`generic(p : Origin)`) are not type parameters and are unaffected.

**R2 (handler).** A handler bound to such a `ctl` does not resume. Its body is checked against its result as a function body is, and no value has the type `R`, so:
- every `return(...)` in the body is an error, including `return(())`;
- every path must end in `unwind(value)` or in an expression of type `never` (`panic(msg)`, an infinite loop). Falling off the end is an error.

**R3 (the way to resume with a value).** The resume type is fixed when the handler record is built, as `ResumableException(T)` does:

```yo ignore
Recover :: (fn(comptime(E) : Type, comptime(R) : Type) -> comptime(Type))(
  struct(
    throw : (ctl(error : &E, fallback : R) -> R)
  )
);
es := Recover(i32, String)(throw : ((err, fallback) -> return(fallback)));
```

There the handler is checked at a concrete type, and the ordinary ownership rules apply with no special case: a by-value parameter is moved into `return(...)`; a `&R` parameter is resumed from with `.clone()` / `Rc.clone(...)`; `return(fallback.*)` is fine for a plain-data `R` and E0901 for one that needs drop. That is VERDICTS-70 rows 7–9 as they already stand.

Why R1 and not only R2: with a diverging handler, every non-result use of the type parameter still passes `yo check` and emits invalid C at a `String` argument (p14 `&R` parameter, p16 by-value parameter, p15 `-> Option(R)`). After R1 the only generic `ctl` left is the shape std uses, `Exception.throw : ctl(generic(ResumeType : Type), error : AnyError) -> ResumeType`, which reads "this operation does not return", Rust's `-> !`.

## 2. Why option 2 (specialize) loses

- **A handler is a runtime value, so there is nothing to specialize against.** It is one function pointer in a record field, passed down as evidence through frames that may be separately generic, picked at run time (`fn <: ctl`, a record chosen by a `cond`). A throw site does not know which handler it calls, and a handler literal does not know which throw sites reach it. The "generic closure path" works because an `Impl(Fn)` argument is statically dispatched; a `ctl` field is not. Rust has no `for<T> fn(T) -> T` pointer for the same reason.
- **What it would take is a new runtime mechanism:** either a witness per call (size, alignment, drop and clone glue, an out-pointer; p25 shows a `Clone` bound has no witness today), or a whole-program table of instantiations per handler per field. Both change the evidence-passing ABI the async state machines also use, in the release that is deleting dup glue.
- **It buys nothing the language lacks.** A `comptime` resume type gives resumption with a value at every type, checked at a concrete type, today (p11, p12). The 2026-10-01 verdict rejected the same trade ("a runtime type check and a box per resume to paper over a program that has no well-typed meaning").
- **Not for `Copy` types either.** One erased body serves every throw site, so "the type is `Copy`" is not a judgement the body can make, and the value does not arrive at `i32` anyway (p2, p24). Codegen says so itself: "a generic-ResumeType handler cannot resume with a value, so the zero-init IS the result" (`src/codegen/exprs/other-fn-call.yo`, `ctl_generic_ret`). R2 makes the checker agree with it.

## 3. The diagnostic

**One new code, the next free E06xx at merge** (E0625 is spoken for twice, by VERDICTS-84 and VERDICTS-88). Not E0901.

Why not E0901: ownership is not the fault (the `i32` case has no ownership question and loses its value); E0901's help names the move and `.clone()`, and both are accepted-and-broken here; and E0901 already fires where it is true (p13). Why not E0604/E0605: the existing check in `evaluate_anonymous_function_implementation` is uncoded and has its own text, an agent needs `yo explain` to show the two record shapes side by side, and R1 has no existing code at all. If the maintainer prefers no new code, R2 can carry E0604 and R1 stay uncoded; the rule does not change.

| Site | Message | Help |
| --- | --- | --- |
| R1, at the declaration | The type parameter `R` of this `ctl` type is used in `<where>`. A `ctl`'s type parameter may only be its whole result type (`ctl(generic(R : Type), ...) -> R`), which declares an operation that does not resume. | one handler function serves every throw site, so it cannot receive or build a value of a type the throw site picks. Fix the type when the record is built: `(fn(comptime(R) : Type) -> comptime(Type))(struct(op : (ctl(..., v : R) -> R)))`. |
| R2, at a `return(v)` or a value tail | This handler resumes the throw, but its resume type `R` is chosen by each throw site, so the operation does not resume. (the existing text, minus "with a value of type …" when `v` is `()` or typed by the variable) | end the handler with `unwind(value)`, or with `panic(msg)` when a throw is a bug. To resume with a value, fix the resume type when the handler is built (for `Exception`: install a `ResumableException(T)`). |
| R2, at a body that can reach its end | This handler can reach its end without unwinding, but `<op>` does not resume: its resume type `R` is chosen by each throw site. | the same line, plus: `assert(false, msg)` has type `unit`; write `panic(msg)` as the handler's value. |

- Registry entry and `yo explain` text in English and zh-CN, with the non-resuming record and the `comptime`-resume record as the two examples.
- **No `yo fix` repair.** A repair is attached only when exactly one edit fixes the diagnostic. Each site has two (unwind or panic; delete the parameter or fix the resume type), and the `assert(false, m);` to `panic(m)` rewrite needs an import edit as well. The sweep is a script in the PR.

## 4. Tests

In `tests/algebraic-effects.test.yo`:

- **Tests 43–46** ("resume / break / continue / early return after resume in while loop") keep what they test, the control flow after a struct-record resume, on `MyException(i32, i32)` with a `comptime` resume type. **Every resume value becomes nonzero** and the expected sums are recomputed, so a lost value fails the test. They pass today on a value the lowering never delivers.
- **Test 42** (unwind in a while loop) keeps its generic `ResumeType` and drops the `resume_value : &ResumeType` parameter.
- **New, compile-time (R1):** `comptime_expect_error` for a `&R` parameter, a by-value `R` parameter, `-> Option(R)`, and a parameter-only `generic(T)` with `-> unit`.
- **New, compile-time (R2):** `return(())`; the two existing cases (`return(i32(7))`, tail `i32(7)`) stay. With PR B: `err -> ()` (line 2294 flips), `err -> { println(...); }`, a `cond` with one unwinding arm and one `()` arm, `{ assert(false, "x"); }`; accepted: `err -> panic(msg)`, `{ log; panic(msg) }`, `unwind(v)`.
- **New, run-time under ASan, R3:** resume through a fixed-type record at `String` (by move), `Rc(i32)` (`Rc.clone`) and `i32` (`.*`), each asserting the value; `return(fallback.*)` at `String` and `Rc(i32)` is E0901. This pins rows 7–9 on handlers.
- **New, run-time:** a generic non-resuming throw in value position at `String`, `Rc(i32)` and `Box(i32)` throw sites with an unwinding handler (the zero-initialized temp is never read).

Gates for PR A beyond Tier 1: compiler-swap emit of `src/main.yo` byte-identical (no codegen change; the scan finds no handler in `src/` that resumes generically or falls through), `tests/async-await.test.yo` (7 generic `Raise` types), `tests/error.test.yo`, cli-diff. No G4: no ownership machinery changes.

## 5. Which PR carries it

**Its own PR, not a row of the dup/drop stack.** Rows 7–10 change the copy funnel; this changes a type-formation check and a handler-body check. It shares one file with r9 and r10, `src/evaluator/values/anonymous-function.yo`, in disjoint regions (the stack edits the imports and `_evaluate_capture_list`; the resume check is at `_collect_resume_args` and the `rv_generic` block), and none of the three test files.

- **PR A, v0.2.81, must ship: R1, R2's `return` half, the test rewrite, docs.** Branch off `wip/v0281-dupdrop-r9` as a sibling of r10 (the issue doc lives on that stack and moves to `issues/fixed/` here); after r9's squash, `rebase --onto origin/develop <r9 tip>`. It never waits on r10's G4. Owner: the v81-dupdrop lane, which is READY and handed back. Size: a check where a `ctl` type is formed, the existing `rv_generic` check widened (`_collect_resume_args` already gathers every `return`), 5 tests rewritten, 2 docs pages in both languages. Seed-safe: `std/` is untouched (`std/error.yo`'s `Exception` already satisfies R1).
  - Rewrite the issue doc before moving it: the title's "at a non-scalar `ResumeType`" and "pass only because their `ResumeType` is `i32`" are wrong (it is the resume value 0); add the by-value, `Clone`-bound, nested and parameter-only shapes as the same root.
  - It also empties census class (b) for handlers (CENSUS-70, tests 42–45): no copy of an open `ResumeType` is left for row 9's internal error or row 10 to meet.
- **PR B, v0.2.81, may slip to v0.2.82 without reopening the S1: R2's fall-through half and its sweep.** The scan (`probe-ctl/scan-nondiverging-handlers.py`, text-based) finds 922 handler literals under a `throw :` field; 88 end in `assert(false, msg);` (87 in `tests/internal`, 1 in `tests/`), 2 are `err -> ()` (`tests/algebraic-effects.test.yo:2294`, `tests/internal/verifier-law.test.yo:104`). The rewrite to `panic(msg)` is seed-compatible. `docs/*/ERROR_HANDLING.md` ("must `unwind`, diverge, or fall through with `()`") is corrected here. It is split out because 87 `tests/internal` sites cannot be test-run locally under the 8-file cap; `yo check` each touched file and let develop's battery be the full check.
  - It closes a second bug, to be filed (finding 1 below). That bug is an abort, not undefined behaviour, which is why a slip is tolerable.

## 6. Not in v0.2.81: the exact spelling is `-> never`

`ctl(generic(R : Type), ...) -> R` encodes "does not return" as a polymorphic result, and every special case in this area exists to manage that encoding (`ctl_generic_ret` and the `void*` signature in codegen; `ctl_force`, the inherited `forall_labels` and the `nrs_ret_bare` exclusion in the evaluator). The language already has the direct spelling, and the handler check falls out of the ordinary rules with existing codes: against `throw : (ctl(code : i32) -> never)`, `code -> ()` and `code -> { println(...); }` are E0604 and `code -> return(i32(7))` is E0605 (p18–p20).

It is not usable today: findings 2 and 3 below. Once they are fixed, R1 makes the migration exact, since every surviving generic `ctl` is `ctl(generic(R : Type), ps) -> R` and rewrites to `ctl(ps) -> never` in one edit (a real `yo fix` repair, with `generic` on a `ctl` becoming E0009). Recommendation: file it under `issues/questions/` with this recommendation, fix findings 2 and 3 in v0.2.82, flip std one seed later. It is not needed to close the S1, and I have not costed the unreachable-code consequences at statement-position throw sites.

## Findings to file (seen in passing; I filed nothing)

1. **A generic-resume handler that falls through aborts the process with no message (S2).** `Exn(throw : (err -> { println(`swallowed`); }))`, then `exn.throw(i32(1));` in statement position: prints `swallowed`, exits 134, prints nothing else (p6; also p3, p4, and p10 for a `cond` with one unwinding arm). The emitted handler ends `__yo_abort();  // unreachable: every path through the tail diverges` ahead of the `return (void*){0};  // implicit unit resume` line (`src/codegen/functions/generation.yo`: the trap from `issues/fixed/2026-10-18-a-match-in-statement-position-falls-off-the-end-of-a-non-void-function.md` precedes `_emit_erm_unit_resume_tail`). The docs and test line 2294 call the fall-through legal. Before that trap the resume delivered a zeroed `ResumeType`, a null `Rc` or `Box` in safe code, so restoring it is not the fix. PR B closes it.
2. **A `ctl(...) -> never` call in statement position emits invalid C (S2):** `void _eu_N = (((void (*)(int32_t))exn.throw)(c));`, "variable has incomplete type 'void'" (p22). `yo check` passes.
3. **A call through a function value typed `-> never` does not coerce to the expected type (S3):** E0601 "Cannot unify incompatible types: never and String" for a `ctl` field (p17, p21) and for a `fn(code : i32) -> never` parameter (p23), where the direct call of a named `-> never` function is accepted.
4. `return(())` in a generic-resume handler emits `return;` in a `void*` function, which clang rejects (p7). PR A's R2 closes it.

## Probes

`~/Workspace/Yo-wt/v0273/probe-ctl/`, v0.2.80, `--optimize 2 --sanitize address --allocator system`. Binaries and C were deleted after the runs.

| Probe | Shape | Result |
| --- | --- | --- |
| p1 | the issue's reproducer, `Rc(i32)` | check OK; ASan SEGV at 0x8 |
| p2 | same at `i32`, resume with 7 (`&r`) and with 9 | check OK; prints 0 and 0 |
| p24 | by-value `fallback : ResumeType`, `return(fallback)`, `i32(7)` | check OK; prints 0 |
| p5 | by-value, at `String` | check OK; invalid C at the throw site |
| p25 | `where(ResumeType <: Clone)`, `return(fallback.clone())`, `String` | check OK; invalid C |
| p14 | `hint : &R` parameter, handler unwinds, `String` | check OK; invalid C |
| p15 | `-> Option(R)`, handler `return(.None)` | check OK; invalid C |
| p16 | `ctl(generic(T : Type), item : T) -> unit` | check OK; invalid C |
| p7 | `return(())` in a generic-resume handler | check OK; invalid C |
| p3, p4, p6 | handler falls through (`()`, a `println`), `Rc` / `Box` / unit throw sites | check OK; exit 134, no message |
| p10 | handler `cond(c => unwind(v), true => ())` | check OK; 42 on the unwinding path, exit 134 on the other |
| p9 | the same partial fall-through in a named `fn -> i32` | E0604 |
| p8 | `{ panic("no"); }` as a `fn -> i32` body | E0604 (a `;`-terminated block is `unit`) |
| p11 | `comptime` resume type, by-value, `return(fallback)`: `String`, `Rc(i32)`, `i32` | ASan-clean; values arrive |
| p12 | `comptime` resume type, `&R`, `.clone()` / `Rc.clone` / `.*` at `i32` | ASan-clean; values arrive |
| p13 | `comptime` resume type, `return(fallback.*)` at `String`, at `Rc(i32)` | E0901 each (the file now holds the `Rc` case; the `String` line was removed to see the second error) |
| p18, p19, p20 | handlers against `ctl(code : i32) -> never`: `()`, a `println` block, `return(i32(7))` | E0604, E0604, E0605 |
| p22 | `-> never` `ctl` call in statement position | check OK; invalid C |
| p17, p21, p23 | `-> never` call through a field or a parameter where a value is expected | E0601 |
