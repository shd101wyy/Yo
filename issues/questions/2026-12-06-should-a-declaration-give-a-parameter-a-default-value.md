# Should a declaration give a parameter a default value?

**Kind:** design question: an open decision, not a defect. Filed 2026-12-06 from
ALLOCATION_FREE_ASYNC AFA-6 (`plans/backlog/ALLOCATION_FREE_ASYNC.md` §5, the
AFA-6 row). For v0.2.85 the coordinator decided that `alloc` stays the lowered
builtin's named argument, documented as it is; whether the declaration may
spell it is the maintainer's decision.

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
  as `issues/2026-12-06-a-default-parameter-value-on-an-extern-declaration-is-accepted-and-has-no-effect.md`.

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
