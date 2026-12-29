# A local annotated `str` holds a borrow that no checker sees

**Severity:** S1

**Status:** fixed in v0.2.97.

A program without `unsafe` reads freed memory:

```yo
{ println } :: import("std/fmt");
{ String } :: import("std/string");
main :: (fn() -> unit)({
  mut(s) := String.from("a string that is long enough to live on the heap");
  (a : str) = s.as_str();
  drop(s);
  println(&a);
});
export(main);
```

`yo check` accepts it with v0.2.93 and with the compiler of develop 0392980a42, under both borrow checkers. Under the
address sanitizer the program ends with `heap-use-after-free`. The same holds for `a : str; a = s.as_str();` and for
`mut(a)`. With `(a : &str)` both checkers refuse the move of `s` (E0911).

## Root cause

A local of an unsized type is E0619 where the type is inferred (`initialization-assignment.yo`), and an annotated one was
never asked (`evaluate_binding`, `src/evaluator/exprs/binding.yo`). For `[i32]` the value is then refused as move-only
(E0901). A `&str` is taken at `str`, and the local held the reference under a type with no origin position, so neither
checker had anything to follow.

## Fix

`evaluate_binding` refuses a run-time variable whose type is unsized (a local, a `mut` one, a declaration without a
value, a module's variable), as `docs/en-US/DATA_TYPES.md` says of a local. The help names the repair: `a := …`, or
`(a : &str)`. The result of a closure type had the same gap, `Impl(Fn() -> str)`, and is E0619 too
(`evaluate_fn_trait_type`); a parameter, a function's result, a field and a payload were already. A test had such a local with a literal's slice in it (`tests/s2-triage.test.yo`), which was no error
of memory; it is `&str` now.

Tests: `tests/sized.test.yo`, "a local annotated with an unsized type is E0619";
`tests/origins/unsound/unsized-local-annotated-str.yo` and `unsized-local-declared-str.yo`.
