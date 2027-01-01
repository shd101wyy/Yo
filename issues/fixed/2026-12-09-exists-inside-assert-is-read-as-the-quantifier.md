# `exists(...)` inside `assert(...)` is read as the verification quantifier

**Severity:** S2 — `assert(io.await(exists("a", io)), …)` in an entry file is rejected ("quantifier binder must be (name : Type)", or E0610 behind a `!`); binding the result first works

**Status:** fixed in v0.2.100

**Found:** 2026-12-09 by the VERDICTS-102 probes `x1`, `x2` (`ToPath`'s lane, STD_RUST_ALIGNMENT P-2). Reproduced on the v0.2.85 seed against develop's std at `2c1dc51ab`. Once `fs.exists` takes a literal (VERDICTS-102), the inline form is the line a model writes first.

## Repro

`issues/repros/2026-12-09-exists-inside-assert-is-read-as-the-quantifier.yo`:

```yo
{ assert } :: import("std/assert");
{ exists } :: import("std/fs/file");
main :: (fn(io : Io) -> unit)({
  ok := io.await(exists("/tmp", io));
  assert(ok, "bound first: compiles");
  assert(io.await(exists("/tmp", io)), "inline: the quantifier");
});
export(main);
```

```text
$ yo compile issues/repros/2026-12-09-exists-inside-assert-is-read-as-the-quantifier.yo -o x1
error: quantifier binder must be (name : Type)
  --> tmp/x1.yo:4:26
  |
4 |   assert(io.await(exists("/tmp", io)), "b");
  |                          ^^^^^^
```

With a `!` in front (`assert(!io.await(exists("/nonexistent", io)), "b")`):

```text
error[E0610]: No matching call found with arguments:
!((io.await)(exists("/nonexistent_v102", io)))
  --> tmp/x2.yo:4:10
```

Adding `pragma(Pragma.NoContracts);` to the file does not change either result.

## Analysis

Two dispatch decisions compose:

1. `_evaluate_assert_ghost_args` (`src/evaluator/exprs/dispatch.yo`) evaluates an `assert`'s arguments in
   `SpecContext.Spec` when `_is_verify_target` holds for the file. That test is path membership in
   `g_verify_target_paths`, and `check_single_file` / the compile driver (`src/main.yo`) register every entry
   file passed on the command line, whatever its pragma resolves to — hence `NoContracts` does not help.
2. `_evaluate_exists_or_call` then picks the quantifier for EVERY `exists(...)` reached in ghost context, by
   context alone, including one nested inside a runtime call (`io.await(...)`) whose argument is not a
   predicate. The quantifier then rejects `"/tmp"` as a binder.

A `test(...)` body run by `yo test` is not an entry file of that registration, which is why
`tests/internal/fetch.test.yo` (`assert(!io.await(exists(…), io)), …)`) passes. `yo check --test-bodies` of the
same line is E0610.

Seen again on 2027-01-01 with v0.2.98 and a compiler of the v0.2.99 batch. The order of modules or definitions has
no part in it. What decides is the name `exists` and the place in an `assert`: the same call is accepted in `if(!…)`,
in a template and in `b := !…`, and `assert(!io.await(ex2(…)), …)` is accepted with `ex2 :: exists;`.
`assert(… == false, …)` and `assert(true && !…, …)` are refused as the plain forms are.

**Workarounds** (both compiled and run): `found := io.await(exists(…, io));` and `assert(!found, …)`; or another name
for the import, `ex2 :: exists;`.

## Fix

`exists(...)` in a clause or an `assert` is the quantifier when its first argument is a binder `(name : Type)`, or
when the program binds no `exists` (the quantifier's error is the one to show then). Any other `exists(...)` is an
ordinary call (`_exists_is_quantifier`, `src/evaluator/exprs/dispatch.yo`). An argument with a label,
`exists(path : p, io)`, has the form of a binder, so the evaluator asks whether a type stands behind the `:`.

What decides whether a clause can run, and the verifier's reader, ask `is_call_of_own_exists`. An `ensures` is asked
about before it is evaluated; there a call of the program's own `exists` whose first argument has a label counts as the
quantifier, so that clause is counted `unchecked` and does not run.

The other names that a clause reads specially (`forall`, `old`, `law`, `yields`, `seq_*`, ...) are reserved: a program
that defines one is E0407.

An `assert` of a file that is named on the command line is still read as a specification (step 1 above).

## Regression test

`tests/cli-cases/exists-in-an-assert-is-the-programs-own`.
