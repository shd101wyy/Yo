# The mutation summary still treats `quote` and `as` as builtin heads

**Severity:** S3 — a user function named `quote` is summarized as pure structure, and `as` stays reserved (E0407)
for a cast builtin that no longer exists

## Symptom

`quote` has been an ordinary unbound name since REMOVE_MACROS RM-3, but the per-callee mutation summary
(`src/evaluator/effects/mutation-summary.yo`) still lists it among the builtin heads it walks as pure structure
(`_ms_head_is_safe_recurse`, `_msp_statement_head`). A user function named `quote` is therefore not followed
into: a caller's summary skips the callee's own writes, and the borrow rules that read the summary see a
different answer than for the same function under any other name. Reproducer (`tmp/fixme.yo`):

```yo
{ ArrayList } :: import("std/collections/array-list");
P :: struct(s : ArrayList(i32));
quote :: (fn(xs : &mut ArrayList(i32)) -> unit)(xs.push(i32(1)));
wrapper :: (fn(xs : &mut ArrayList(i32)) -> unit)(quote(xs));
main :: (fn() -> unit)({
  mut(ps) := ArrayList(P).new();
  ps.push(P(s : ArrayList(i32).new()));
  for(&ps, p => {
    wrapper(&mut p.s);
  });
});
export(main);
```

`yo check tmp/fixme.yo` (v0.2.89):

```text
error[E0908]: Cannot pass `p.s` to the `&mut` parameter `xs`, which the callee writes: `p` is a `&` borrow, which is read-only.
```

Rename `quote` to `quotx` and the same program reports the `for`-binding rule instead:

```text
error[E0908]: Cannot pass `p.s` as the `&mut` parameter `xs`: `p` is a `match` or `for` binding, which borrows its value, and holds data (ArrayList(i32)) that its owner still holds. …
```

`as` is in the same lists (`_ms_head_is_safe_recurse`, `_msp_pass_through_head`), and because of that it is also
in `builtin_call_head_names` (`src/expr.yo`), so binding it is E0407 with a message that is not true:

```text
error[E0407]: "as" names a builtin: a call `as(...)` reaches the builtin before any binding, so this binding could never be what it calls.
```

No builtin evaluates `as(...)`: the call is `E0401: Variable "as" not found`. The cast's evaluator,
`src/evaluator/builtins/as.yo`, was imported by nothing.

## Root cause

Leftovers of two removed features: the `as(value, T)` cast (its evaluator file survived, unimported) and the
quote layer (RM-3). The head lists were not swept with them, and the E0407 reservation of `as`
(`issues/fixed/builtin-name-shadows-user-definition.md`) existed only to keep a binding of `as` away from the
summary's pure-structure arm.

## Fix

Drop `"quote"` and `"as"` from the three mutation-summary head lists, drop `"as"` from
`builtin_call_head_names` and from the reserved list `tests/internal/reserved-names.test.yo` mirrors, and delete
`src/evaluator/builtins/as.yo`. `as` is now an ordinary name (RESERVED_BUILTIN_NAMES.binders reserves only names
the compiler resolves first; nothing resolves `as`).

## Test

`tests/reserved-builtin-names.test.yo`: "a function named quote or as is an ordinary function" — `as` binds and is
called, and the reproducer above reports the `for`-binding E0908 for a callee named `quote`.

`tests/basic.test.yo`'s "every plain-named builtin is reserved for bindings" still expected `as := 8` to be E0407;
the v0.2.91 integration chain's language suite failed that batch to compile (`error: "names a builtin"` at the
expectation) once `as` was unreserved. The line is gone and the comment above it says why.
