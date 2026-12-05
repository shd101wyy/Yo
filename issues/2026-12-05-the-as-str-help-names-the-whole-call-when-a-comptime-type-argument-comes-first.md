# The `as_str()` help names the whole call when a comptime type argument comes first

**Severity:** S3 — the E0601 help at a `&String` argument tells the user to write `dec(i32, &(e)).as_str()`, a wrong edit; `yo fix` applies nothing (the span check rejects it), so no code is damaged.

## Reproducer

```yo
{ String } :: import("std/string");
dec :: (fn(comptime(T) : Type, s : &str) -> usize)(s.len());
main :: (fn() -> unit)({
  e := String.from("x");
  _n := dec(i32, &e);
});
export(main);
```

`yo check` (stage 1 of develop `d4141d336` plus STD_RUST_ALIGNMENT P-2's string branch):

```text
error[E0601]: Cannot unify incompatible types:
  --> tmp/rep1.yo:5:9
help: a `&String` is not a `&str`, and nothing converts a reference at a parameter: write `dec(i32, &(e)).as_str()` (`yo fix` applies this)
```

The location is the call (5:9), not the argument, and the suggested text wraps the call. Without the leading `comptime(T) : Type` parameter the same call reports at `&e` with the help `e.as_str()`, which `yo fix` applies. Found in `json.decode(_TPoint, &encoded)` (`std/encoding/json.yo`'s `decode(comptime(T) : Type, s : &str, …)`).

## Cause

`as_str_view_error` (`src/evaluator/calls/helper.yo`) takes the argument expression it is given and prints `ast_place_text` of it. On the path that evaluates a function with a comptime parameter, the expression that reaches it is the call, not the runtime argument (the comptime arguments are peeled before the runtime ones are matched, and the error is raised against the call's node). The repair span check (`_argument_source_span`) finds that the source does not spell `dec(i32, &(e))` and drops the edit, so only the help text is wrong.

## Fix direction

Pass the runtime argument's own node (after the comptime arguments are peeled) to `as_str_view_error`, so the location, the help and the repair name `&e`. Test: a `comptime_expect_error` or cli-case on the reproducer that pins the help `e.as_str()`; it fails today with the call text.
