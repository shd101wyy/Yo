# `yo fix --errors-as-values` throws through a handler literal instead of making it the `Err` arm

**Severity:** S3 — the migration tool writes code that works but is unreadable: a handler built only to be thrown through, at each converted call that was passed a handler literal.

- Filed: 2026-12-04 by lane v84-e4b (ERRORS_AS_VALUES E-4b), converting `src/manifest.yo`'s `read_file_sync` and its callers with the tool of E-2 plus E-4a's fixes.
- Status: fixed 2026-12-04 on `v0284/e4b-build`. E-4b's run wrote it at three call sites (`src/codegen/functions/generation.yo`, `tests/internal/chunk-assembly.test.yo`, `tests/internal/reserved-names.test.yo`), rewritten by hand to the fixed form.

## Reproducer

```yo
{ Exception } :: import("std/error");
{ println } :: import("std/fmt");
half :: (fn(x : i32, exn : Exception) -> i32)({
  if((x % i32(2)) != i32(0), {
    exn.throw(dyn(Box.new(`odd: ${x}`)));
  });
  (x / i32(2))
});
main :: (fn() -> unit)({
  println(half(i32(8), Exception(throw : (e -> panic(`unexpected: ${e.to_string()}`)))));
});
export(main);
```

`yo fix tmp/fixme.yo --errors-as-values` wrote the call as

```yo ignore
println(match(half(i32(8)), .Ok(v) => v, .Err(err) => Exception(throw : (e -> panic(`unexpected: ${e.to_string()}`))).throw(err)));
```

## Cause

`_ev_classify_handler` (`src/fix-errors-as-values.yo`) knows three handler
arguments: the definition's own handler (`try`), a catch handler bound in the
frame (its body becomes the `Err` arm), and anything else, which is thrown
through (`.Err(err) => <text>.throw(err)`). A handler literal written at the
call fell into the third case.

## Fix

A handler literal `Exception(throw : (p -> body))` whose body neither unwinds
nor returns (either would leave the frame that installed it, which the arm is
not) is classified as `Inline`, and the call becomes
`match(f(a), .Ok(v) => v, .Err(p) => body)`. A literal whose body unwinds or
returns is still thrown through. The `fix-errors-as-values` cli-case's
`main.yo` passes such a literal (`bounded(i32(9), Exception(throw : (e -> panic(...))))`),
and the rewritten tree checks.
