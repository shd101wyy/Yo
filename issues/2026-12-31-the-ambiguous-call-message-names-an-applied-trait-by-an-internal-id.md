# The ambiguous-call message names an applied trait by an internal id

**Severity:** S3 — E0616 tells the reader to write `(comptime_int <: trait_std__prelude_r442c2_n0).+(3, ...)`: the name of the trait is a key of the compiler, so the repair cannot be written.

**Found**: 2026-12-31, running the examples of `docs/en-US/SYNTAX.md` (it had `3.(+)(4)`).

## Reproducer

```yo
main :: (fn() -> unit)({
  _ := 3.(+)(4);
});
export(main);
```

`yo check` (built from the tree of 2026-12-31):

```text
error[E0616]: The call to "+" is ambiguous: impl(comptime_int, trait_std__prelude_r442c2_n0) (+ : fn(lhs : Self)) and impl(comptime_int, trait_std__prelude_r433c2_n2) (+ : fn(lhs : i32)) and impl(comptime_int, trait_std__prelude_r442c2_n5) (+ : fn(lhs : i32)) all supply a "+" for comptime_int, and nothing says which one is meant.
Name the trait: (comptime_int <: trait_std__prelude_r442c2_n0).+(3, ...) or (comptime_int <: trait_std__prelude_r433c2_n2).+(3, ...) or (comptime_int <: trait_std__prelude_r442c2_n5).+(3, ...), or call it where a where(T <: Trait) bound selects one.
```

The three are `ComptimeAdd(comptime_int)`, `Add(i32)` and `ComptimeAdd(i32)`. That the call is refused is right.

## Root cause

`_ambiguous_method_message` (`src/evaluator/calls/function.yo`) takes each name from
`_trait_display_name`, which has no text for the result of a trait constructor (`Add(i32)`) and
gives back the id of the trait. The id also holds the row and column of a `std` source line, so
the message changes when that file does.

## Fix

Not written. Print the applied trait as the source writes it, `Add(i32)`, and the repair as
`(comptime_int <: Add(i32)).+(…)`.
