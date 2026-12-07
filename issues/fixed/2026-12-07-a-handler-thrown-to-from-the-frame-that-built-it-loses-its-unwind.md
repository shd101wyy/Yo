# A handler thrown to from the frame that built it loses its unwind

**Severity:** S1 — a valid program's function answers a zero value instead of its handler's `unwind` value and the unwind stays in flight, where it ends the first outer installation point or aborts the program (`unhandled effect unwind escaped to top level`, rc 134).

Filed 2026-12-07 by the v0.2.85 coordinator, on round A's battery: E-4c-2's conversion rewrote the load path's rejections as values, and `mm_load_file` handed a callee's `.Err` to its own local handler from its own frame. `yo check` on a file whose `main` returns a value and on an unboxed await cycle aborted instead of reporting, and `yo fix` aborted on its E0936 repair (three cli-cases). Present in every published compiler; reproduced with the v0.2.84 seed. Fixed in the same PR.

## Symptom

```text
unhandled effect unwind escaped to top level
```

on stderr, an empty stdout and rc 134.

## Reproducer

```yo
{ println } :: import("std/fmt");

Exn :: struct(throw : (ctl(err : i32) -> i32));

// The installer calls its own handler from its own frame.
run :: (fn() -> i32)({
  local_exn := Exn(throw : (err -> unwind((err + i32(1)))));
  local_exn.throw(i32(5))
});

main :: (fn() -> unit)({
  println(run().to_string());
});

export(main);
```

`yo compile main.yo && ./main` (v0.2.84) prints the symptom; `docs/en-US/ALGEBRAIC_EFFECTS.md` promises `6` ("`unwind(value)` discards the continuation, returns from the enclosing function with `value`").

The same handler thrown to from a deeper frame works: with `_deep :: (fn(exn : Exn) -> i32)({ exn.throw(i32(5)) })` and `_deep(local_exn)` as `run`'s tail the program prints `6`. Only the installer's own call is affected, and only through a record's member: `(raise : Raise) = (msg -> unwind(...)); raise(msg)` (the direct atom callee) was already covered by `tests/algebraic-effects.test.yo` ("Test fn unwind called directly without intermediate using function").

## Root cause

An unwind is a flag (`__yo_effect_escaped`) with a thread-local value. After a call that may unwind, codegen emits a check: at the *installation point* the unwound value is extracted and returned; at any other site the function returns a zero value with the flag left set. `_call_is_handler_installation` (`src/codegen/exprs/other-fn-call.yo`) finds the installation point by the name of the handler's binding — a frame of the enclosing function's own body — and it got that name only when the callee was an atom. `local_exn.throw(x)` is a member call (the infix `.` of `local_exn` and `throw`), so the name was `None`, the site was classed as a pass-through, and the installer returned `(i32){0}`:

```c
int32_t result = ((int32_t (*)(int32_t))__yo_v_local_exn.__yo_v_throw)(5);
if (__yo_effect_escaped) {
  return (int32_t){0};
}
```

## Fix

`_handler_root_name` names the binding for the installation rule: the callee's when the callee is an atom, the receiver's when it is a member call on an atom. The plain-call path reads it where it used to read the atom's text alone.

In a `yo test` batch the defect hides: a test body's own post-call check returns early on the in-flight flag, so a test whose body calls such a function reports a pass without running its asserts (the suite's abort-this-test idiom). The regression test is therefore a cli-case that builds and runs a program.

The compiler's own six own-frame throws answer by value instead (`mm_load_file`, `_read_update_cache`, `_spawn_update_refresh`, `_link_kind`, `_fr_lex`): stage 1 is built by the seed, whose codegen has the defect, and the load path's two took `check` and `yo fix` down. Three older ones stay in `src/evaluator/calls/helper.yo` (`spec_trap`): from this fix on they return `.Some(err)` to their caller, as written.

## Verification

The cli-case `tests/cli-cases/a-handler-thrown-to-from-its-own-frame-unwinds` builds a program with the two shapes (the installer's tail; a `match` arm, where `yo fix --errors-as-values` writes the call) and keeps `result: .*`: before the fix rc 134 and no kept line, after it `result: 6 42` and rc 0. `tests/cli-cases/check-main-must-return-unit`, `check-an-unboxed-await-cycle-is-rejected` and `fix-boxes-a-recursive-await` pass again on the round-A union.
