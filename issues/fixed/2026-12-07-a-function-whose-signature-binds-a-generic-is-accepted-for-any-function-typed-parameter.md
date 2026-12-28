# A function whose signature binds a generic is accepted for any function-typed parameter

**Severity:** S1 — a call passes a function to a parameter of an unrelated function type (other
parameter count, other parameter types, other result type) and `yo check` and `yo compile` accept it;
the program then calls the function through the wrong C signature: safe code read and wrote through a
pointer that nothing set (the re-check below). Present in the v0.2.84 seed.

**Status:** fixed in v0.2.96. `function_value_slot_mismatch` asks for a variable to SOLVE
(`has_free_type_variable`, `src/types/utils.yo`), and the `T` that a function type inside a parameter binds
is none, so such a function is compared whole. Where a side does have an open variable, the parameter count
and every position closed on both sides are compared (`_signature_fills`). Three neighbours of the hole went
with it: a closure value of an `Impl(Fn(...))` type passed to a `fn(...)` parameter (invalid C before), a
function with an `Impl(...)` parameter used as a value (an undeclared C name, or E1301; it is now refused as
any other generic function), and the opposite mistake, a right function refused with E0613 at a generic
callee because the struct in its signature binds a `T` too. Tests: `tests/type-soundness.test.yo`,
"soundness: a function whose parameter holds a generic function is compared whole" and the two after it.

Filed 2026-12-07 by lane v85-e4d-final (ERRORS_AS_VALUES E-4d). Six `tests/internal` files installed a
stub of the handler form (`fn(expr, env, ctx, exn : Exception) -> AstExpr`) through
`set_evaluate_expression_raw_fn`, whose parameter E-4d made `fn(expr, env, ctx) -> Result(AstExpr,
AnyError)`. They compiled, and `binding.test.yo` and `initialization-assignment.test.yo` failed three
tests each with an AddressSanitizer stack-buffer-overflow; the stubs are converted in the same PR.

## Reproducer (`issues/repros/2026-12-07-a-function-whose-signature-binds-a-generic-is-accepted-for-any-function-typed-parameter.yo`)

ERRORS_AS_VALUES E-5 deleted `Exception` (2026-12-08), so the reproducer now uses the row of the table
below that needs no handler: a parameter of a struct whose field is a generic function. Re-checked
with the E-5b stage 1: `yo check` rc 0, and the program prints nothing, rc 0.

```yo
{ println } :: import("std/fmt");

Gen :: struct(f : (fn(generic(T : Type), x : T) -> T));
Callback :: (fn(x : i32) -> Result(i32, i32));
(mut(g_cb) : Option(Callback)) = Option(Callback).None;
set_cb :: (fn(f : Callback) -> unit)({
  g_cb = Option(Callback).Some(f);
});
wrong :: (fn(x : i32, y : i32, g : Gen) -> i32)(x);

main :: (fn() -> unit)({
  set_cb(wrong);
  match(g_cb, .Some(f) => match(f(i32(7)), .Ok(v) => println(&v), .Err(e) => println(&e)), .None => ());
});
export(main);
```

The table and the text below were measured with the original reproducer, whose `wrong` took
`exn : Exception` (a struct whose `throw` field bound `generic(ResumeType)`).

`yo check <file>`: rc 0 (seed v0.2.84 and the E-4d stage 1). `yo compile` + run: prints nothing, rc 0.
Without the `exn : Exception` parameter the call is rejected:

```text
error[E0601]: Incompatible types:
- Expected: fn(x : i32) -> Result(i32, i32)
- Given   : fn(x : i32, y : i32) -> i32
```

The binding form `(cb : Callback) = wrong;` is rejected with the `Exception` parameter too.

| Variant of `wrong` | `yo check` |
| --- | --- |
| `fn(x : i32, y : i32, exn : Exception) -> i32` | accepted |
| `fn(x : i32, y : i32) -> i32` | rejected (E0601) |
| `fn(x : i32, exn : Exception) -> Result(i32, i32)` | accepted |
| `fn(exn : Exception) -> i32` (same count as `Callback`, wrong types) | accepted |
| the `Exception` parameter first | accepted |
| a parameter of `struct(f : (fn(generic(T : Type), x : T) -> T))` (no `ctl`) | accepted |
| a parameter of `struct(f : (ctl(x : i32) -> unit))` (`ctl`, no generic) | rejected |
| a parameter of `ResumableException(i32)` | rejected |

## Root cause

`function_value_slot_mismatch` (`src/evaluator/trait-checking.yo`) compares a function value's whole
signature with a concrete `fn(...)` slot only when the given type is not generic:

```yo ignore
if(is_function_type(expected) && (get_all_some_types(expected).len() == usize(0)) && (get_all_some_types(given).len() == usize(0))
&& !are_types_compatible(given, expected), {
  return(Option(String).Some(String.from("")));
});
```

`get_all_some_types` (`src/types/utils.yo`, through `_collect_some_types_into`) also collects type
variables BOUND inside the type: its `.Struct` arm walks every field and its `.Func` arm walks
`forall_types`. `Exception` is `struct(throw : (ctl(generic(ResumeType : Type), error : AnyError) ->
ResumeType))`, so a concrete `fn(x : i32, y : i32, exn : Exception) -> i32` counts as generic and the
comparison is skipped. The per-parameter loop above it runs only when the parameter counts agree and
compares modes, not types. A call of a non-generic function value goes through the inline call arm in
`src/evaluator/calls/function.yo`, whose only check of an argument's type is
`check_argument_for_parameter` (`src/evaluator/calls/helper.yo`), which reaches this clause; it never
reaches `check_if_function_parameter_matches_argument`'s `are_types_compatible` (no
`YO_DEBUG_PARAMCHECK=1` line for the call).

## Fix direction

The gate should ask whether the given type has FREE type variables: a walk that skips the variables a
nested `Func` binds in its own `forall_types`. `are_types_compatible` already rejects the pair (the
binding form). The regression test is the reproducer as a `comptime_expect_error` case in `tests/`.

## Re-check, 2026-12-27

Still real in the code of v0.2.95, and it is a memory-safety defect: safe code reads and writes through
a pointer that nothing set. Here `wrong` is called with one of its three arguments, saves the old value of
`s.*` (a read) and writes 1234 there; AddressSanitizer reports a SEGV. By `issues/README.md` that is S1.

```yo
{ println } :: import("std/fmt");
{ String } :: import("std/string");
Gen :: struct(f : (fn(generic(T : Type), x : T) -> T));
Callback :: (fn(x : i32) -> i32);
call :: (fn(f : Callback) -> i32)(f(i32(7)));
wrong :: (fn(x : i32, s : &mut i32, g : Gen) -> i32)({
  s.* = i32(1234);
  x
});
main :: (fn() -> unit)({
  println(call(wrong));
});
export(main);
```
