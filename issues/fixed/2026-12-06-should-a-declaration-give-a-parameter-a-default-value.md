# Should a declaration give a parameter a default value?

**Kind:** design question: an open decision, not a defect. Filed 2026-12-06 from
ALLOCATION_FREE_ASYNC AFA-6 (`plans/backlog/ALLOCATION_FREE_ASYNC.md` §5, the
AFA-6 row). For v0.2.85 the coordinator decided that `alloc` stays the lowered
builtin's named argument, documented as it is; whether the declaration may
spell it is the maintainer's decision.

**Status:** DECIDED by the maintainer 2026-12-07: option 2, with dates (see
`## Ruling`). RESOLVED 2026-12-10: every step landed (`## Resolution`). Q3
(label-only defaulted arguments) stays open:
`issues/questions/2026-12-07-should-an-argument-for-a-defaulted-parameter-be-passed-by-label-only.md`.

## The question

A parameter default, `(p : T) ?= v`, exists for a function defined in Yo
(`docs/en-US/FUNCTIONS.md`, "Default parameter values"). It is how placement is
spelled: `plans/reference/ALLOCATOR_PLACEMENT.md` rule 2 names "a defaulted
`(alloc : Option(Allocator)) ?= .None`" as the one spelling, on `rc`, `box`,
`arc`, `Rc.new` and the containers.

`io.spawn` and `__yo_box_future_new` place a task block too, and they take the
same argument by name:

```yo
one :: (fn(io : Io) -> Impl(Future(i32)))(io.async((io : Io) => i32(1)));
main :: (fn(io : Io) -> unit)({
  h := io.spawn(one(io), alloc : Option(Allocator).None);
  _ := h.await(io);
});
export(main);
```

The prelude declares them as `extern("Yo", …)` builtins, and their declarations
have no `alloc` parameter: `__yo_io_spawn : (fn(generic(T : Type, E : Type.Struct),
fut : Impl(Future(T, E)), e : E) -> JoinHandle(T))`. The compiler's lowering of
each builtin reads the named argument (the AFA-4c ruling, Q-A), so the call
above passes. A reader of the signature cannot see that the call takes it. These
two are the first creation sites whose placement argument cannot be spelled the
way rule 2 spells every other one.

`io.spawn_scoped` is not one of them: its child's task block is a field of the
calling frame (AFA-6), so there is nothing to place, and a call that passes
`alloc` is an error (E0603).

Should an `extern` declaration be able to give a parameter a default value, so
that the prelude declares `(alloc : Option(Allocator)) ?= .None` on them?

## What is true today (v0.2.84, probed 2026-12-06)

- **A function defined in Yo.** `(fn(name : String, (age : i32) ?= i32(18)) -> i32)`
  is accepted, and a call may leave `age` out. The default must be a compile-time
  known value: the compiler passes it at every call that omits it.
- **An `extern` declaration.** A default written there is accepted with no
  diagnostic, and it does nothing. The call that leaves the parameter out is
  `error[E0603]: Argument count mismatch: expected 2 arguments, got 1`:

  ```yo ignore
  pragma(Pragma.AllowUnsafe);
  { String } :: import("std/string");
  extern("C", ext_age : (fn(name : String, (age : i32) ?= i32(18)) -> i32));
  main :: (fn() -> unit)({
    _r := unsafe(ext_age(name : String.from("Alice")));
  });
  export(main);
  ```

  The defaults are recorded per `fn(...)` type expression and re-keyed under a
  function value's id when a Yo function value is made
  (`register_func_param_defaults`, `src/evaluator/types/function.yo`;
  `copy_func_param_defaults`, called from `src/evaluator/calls/function-type.yo`).
  The argument count check reads them by function value id (step 3 of
  `try_to_call_function_with_arguments`, `src/evaluator/calls/helper.yo`), and a
  callee with no function value (an `extern`, a builtin) has none. This is filed
  as `issues/fixed/2026-12-06-a-default-parameter-value-on-an-extern-declaration-is-accepted-and-has-no-effect.md`.

## Options

1. **No default on an `extern` declaration (as today).** `alloc` stays the
   builtin's named argument and the prelude's doc comment says so. Rule 2 keeps
   one exception in spelling, the two builtins. Cost: none. The reader of the
   signature relies on prose.
2. **Defaults on `extern` declarations only, builtin ones included.** The count
   check honors a default an `extern` declares, as it does for a function: a
   compile-time known value, passed at each call that omits it. The prelude then
   declares the defaulted `alloc` on `__yo_io_spawn` and `__yo_box_future_new`,
   and `io.spawn(f, e)` reads under rule 2 like `rc(v)`.
   Cost: the count check and the `extern` call lowering learn defaults for a
   callee with no function value; the prelude's declarations change one release
   after the compiler (a seed gate); `yo explain E0603`, the docs in both
   languages and tests. A C function's ABI does not change: it receives the
   value as an argument.
3. **Defaults everywhere.** One rule for every callable declaration. Functions
   already have defaults, so beyond option 2 this adds a default that is not a
   compile-time known value, or a convenience around `Option` (a `T` lifted to
   `Option(T)`), which the documentation today tells a reader to spell out.

## Recommendation

Option 1 for now, with the accepted no-op made an error (the filed S3); option 2
as the direction, in its own plan and release; not option 3.

- **A reader of a call site must be able to see what the call creates and where
  it lives.** `io.spawn(f, e)` creates a task block. With no `alloc :` written,
  rule 1 says it goes to the global allocator. That reading is the same under
  every option, because the call site is the same. A default is not what hides
  the allocation: rule 1 already answers the question a reader asks.
- **The declaration should not contradict the call.** Today `io.spawn(f, alloc : .Some(a))`
  compiles against a signature that has no such parameter. That is the gap, and
  prose in a doc comment is a weaker repair than the parameter itself. "Do
  things right" favors option 2: rule 2 would then hold at every creation site.
- **Explicit over implicit still holds under option 2.** The default is a
  constant the compiler passes where the argument is omitted. It runs no code
  and reads nothing from the caller, so a call site keeps its meaning when moved.
  Option 3 would relax exactly that: a default that calls a function, or lifts a
  value into `Option(T)`, is work a reader of the call cannot see.
- **Not in v0.2.85.** AFA-6's acceptance is cells and instructions, and both are
  met with the named argument. Option 2 is a language change with a seed gate;
  it should not ride an allocator lane.
- **Now.** A `?=` on an `extern` parameter should be a coded error, not
  silence. Under option 1 it promises what the call check ignores; under
  option 2 the error goes away with the feature.

## Ruling

Decided by the maintainer 2026-12-07, adopting a Fable ruling as recommended.
**Option 2: an `extern` declaration's `?=` is honored exactly as a function
definition's is**, for `extern("C", …)` and `extern("Yo", …)` alike. The
recommendation above is overruled on one point: no interim error for `?=` on an
`extern` in v0.2.85, because it would be deleted one release later (Q4).

- **AFA-6 closes in v0.2.85 as built.** `alloc` stays the builtins' named argument
  until the prelude can declare it. "The prelude's `spawn` takes `alloc`" leaves
  AFA-6 and becomes step D-2 below.
- **Nothing new in the language.** `(p : T) ?= v` already exists for definitions,
  with a compile-time-known value; `extern` stops being a place where the same text
  is silently ignored. No default that runs code, no lifting of `T` into
  `Option(T)` (not option 3).
- **Why.** The signature is what `yo doc`, LSP hover and the `yo context` index
  read, so a declared `alloc` is visible where prose is not; the hardcoded
  `"alloc"` label match and its side table (`_io_call_without_alloc`,
  `g_io_call_allocs`, `src/evaluator/calls/function.yo`) go;
  `plans/reference/ALLOCATOR_PLACEMENT.md` rule 2 then has no exception. A default
  adds no overload candidate, and the C ABI does not change: an omitted argument is
  emitted as an ordinary C argument, as for a definition today.

### Rules

1. `?=` on a parameter is legal in the signature of a function definition (today)
   and of an `extern` declaration (new), `"C"` and `"Yo"`.
2. The value rule is `docs/en-US/FUNCTIONS.md`'s: compile-time known (E1105
   otherwise), checked against the parameter's type at the declaration, names
   resolved in the declaring module.
3. An omitted argument is the call with the default written: the evaluator binds
   it, codegen emits it, and the verifier substitutes it into `requires` /
   `ensures` and into a spec-transparent body.
4. A default belongs to the declared name, not to the `fn` type: a call through a
   function value, a field or a function-typed parameter passes every argument
   (today's behavior).
5. A parameter `?=` that no call can honor is a coded error at the `?=`: in the
   `fn` type of a parameter or a struct field, on a parameter of a trait method
   requirement, and in a variadic signature. All three are silently accepted today
   (`issues/fixed/2026-12-07-a-parameter-default-no-call-can-use-is-accepted-and-ignored.md`).
   The trait member default (`(m : (fn(…) -> T)) ?= body`) is not touched.
6. The builtins keep their own checks: the AFA-4c ruling's D1 fires on a written
   `alloc` only; `io.spawn_scoped` declares no `alloc`, so passing one stays E0603.

### Steps

| Step | Release | Content |
| --- | --- | --- |
| **D-0** | v0.2.86, first | The verifier binds a call's arguments as the call does: `issues/fixed/2026-12-07-a-requires-naming-a-defaulted-or-labelled-parameter-is-a-false-e0601-under-verify.md` (S2) and `issues/fixed/2026-12-07-a-call-that-omits-a-default-of-an-uncontracted-callee-is-outside-subset.md` (S3), each reproducer a test in `tests/spec/` |
| **D-1** | v0.2.86 (Generation A), after D-0 | Rules 1–6 in the compiler; the `io.spawn` and `__yo_box_future_new` lowerings read `alloc` from the bound arguments when the declaration has it and keep the label match otherwise; rule 5's error coded, in the registry in both languages and in `yo explain`; `yo explain E0603` corrected; `docs/*/FUNCTIONS.md` and `pack/context.md`. Closes `issues/fixed/2026-12-06-a-default-parameter-value-on-an-extern-declaration-is-accepted-and-has-no-effect.md` |
| **D-2** | v0.2.87 (Generation B, once `SEED_VERSION` is v0.2.86) | The prelude declares `(alloc : Option(Allocator)) ?= .None` on `__yo_io_spawn` and `__yo_box_future_new`; the label match and its side table are deleted; ALLOCATOR_PLACEMENT rule 2 and ALLOCATION_FREE_ASYNC §2 lose their "the declaration does not list it" sentences; this doc moves out of `questions/`. AFA-6's numbers must not move |

### The maintainer's answers

- **Q1. `extern("C")` too, or only `extern("Yo")`?** Both: one rule, no file gate.
- **Q2. A parameter default on a trait method requirement: an error, or honored?**
  An error now (rule 5); reopen when a trait needs one.
- **Q3. Should an argument for a defaulted parameter be label-only, language-wide?**
  Not decided here: its own question,
  `issues/questions/2026-12-07-should-an-argument-for-a-defaulted-parameter-be-passed-by-label-only.md`.
- **Q4. An interim coded error for `?=` on an `extern` in v0.2.85?** No; add one
  only if D-1 slips past v0.2.86.
- **Q5. Does D-0 gate D-1?** Yes: rule 3 is what makes a default safe to read past.

## Resolution

Every step landed: D-0 and D-1 in v0.2.86 (#2361, #2362), D-2 in v0.2.87 (`v0287/d2`).

- `std/prelude.yo` declares `(alloc : Option(Allocator)) ?= .None` on `__yo_io_spawn` and
  `__yo_box_future_new`, so `io.spawn` and `BoxFuture.new` show `alloc` in their signatures and
  ALLOCATOR_PLACEMENT rule 2 has no exception.
- The label match (`_io_call_without_alloc`) and its side table (`g_io_call_allocs`,
  `note_io_call_alloc`, `io_call_alloc_arg`) are deleted. The call binds `alloc` as any defaulted
  parameter; a written `alloc` is still checked against a future that is already a block (the AFA-4c
  ruling's D1, E0937), and codegen reads the bound argument (`_io_call_bound_alloc`).
- `io.spawn(f, alloc : a)` keeps working without the bundle: the receiver is inserted as the bundle
  when the second argument is labelled for a later parameter. `io.spawn_scoped` declares no `alloc`,
  so passing one is still E0603 (rule 6).
- A mistyped `alloc` now fails as any argument does (a type mismatch naming `Option(Allocator)`).
- Found on the way and fixed with it: an omitted default argument was not flowable, so storing a
  spawned handle (`hs.push(io.spawn(f))`) was a false use-after-free error
  (`issues/fixed/2026-12-10-an-omitted-default-argument-is-not-flowable-so-a-spawned-handle-cannot-be-stored.md`).
- AFA-6's numbers are unchanged: the `YO_ASYNC_STATS` goldens in `tests/cli-cases` pass as recorded.
