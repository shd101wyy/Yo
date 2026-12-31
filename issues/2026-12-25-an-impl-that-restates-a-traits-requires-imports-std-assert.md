# An `impl` member that restates its trait's `requires` makes its module import `std/assert`

**Severity:** S3 — inside std only: a module that `std/assert` imports cannot restate a trait's clause, so `String`'s byte index reports the trait's text and not its own.

With the clause restated in `std/string/string.yo`

```yo ignore
impl(
  String,
  Index(usize)(
    Output : u8,
    has_index : (fn(self : &Self, idx : &usize) -> bool)(idx.* < self._bytes.len()),
    index : (
      fn(self : &Self, idx : usize, requires(self.has_index(&idx), "String: byte index out of bounds")) -> &Self.Output
    )(…)
  )
);
```

`yo check ./std` of v0.2.93 fails:

```
error[E0403]: No member "String" in the module. …
     --> std/fmt/display.yo:57:1
note: while importing this module
     --> std/assert.yo:34:23
note: while importing this module
     --> std/string/string.yo:2814:5
2814 |     index : (
```

and every file after it reports E0616 for `is_prefix_of`, because `string.yo` is then evaluated twice.

## Root cause

An impl member that states a clause of its own owes the variance check: its `requires` must follow from the trait's. The
fixture of that check (`src/evaluator/builtins/contracts.yo`, "`assert` for the synthetic body") evaluates
`import("std/assert").assert` to give its synthesized body a bare `assert`. `std/assert` imports `std/fmt/display`,
which imports `std/string`, which is being evaluated. The run-time guard of a clause had the same import until it was
rewritten to `__yo_panic` (`_build_assert_call`). A generic `impl` (`ArrayList(T)`, `[T]`) does not reach the
fixture, so those restate the clause without an error.

## Fix direction

The fixture's body takes the guard shape `_build_staged_assert_call` builds, or a builtin the walk knows, so that it
imports nothing. Then, once the seed carries the fix, `String`'s impl restates the clause with
"String: byte index out of bounds".
