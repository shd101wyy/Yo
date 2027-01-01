# `try` over an `Option(&T)` or a `Result(&T, E)` is E0926, naming an internal binding

**Severity:** S2 — a false rejection of a common form (`r := try(xs.get(i))`), and the message tells the reader to edit a name that is not in the program.

**Found:** 2026-12-22, by the origins audit (finding N1). Reproduces with the released v0.2.91.

**Fixed:** 2026-12-23, v0.2.93.

## Reproducer

```yo
{ String } :: import("std/string");
{ ArrayList } :: import("std/collections/array-list");
f :: (fn(xs : &ArrayList(String)) -> Option(usize))({
  r := try(xs.get(usize(1)));
  .Some(r.len())
});
```

```text
error[E0926]: `__yo_try_v_0` is a reference (`&String`): reading the value it refers to is spelled `__yo_try_v_0.*`
5 |   r := try(xs.get(usize(1)));
  |                          ^^^^^^^^^^^^
help: write `__yo_try_v_0.*` where the value is only read in place …
```

The same error came from a typed binding, a receiver (`try(xs.get(i)).len()`) and an argument, for `&T`, `&mut T` and `&str` payloads.

## Root cause

`try(e)` lowers to a `match` whose success arm is a bare name bound to the payload (`src/evaluator/builtins/try.yo`). A bare name of reference type where no reference is expected is a read of the referent, which E0926 refuses. The hand-written form passes because its slot, when it has one, expects a reference; the lowered arm was evaluated with no expected type and was not noted as a leaf that yields its name's own reference.

## Fix

When the scrutinee's payload is a reference, `evaluate_try_match` notes the arm's name as a chain leaf (the rule R-TAIL uses for a tail `match`) and evaluates the `match` at the payload's type. The `try` is then the payload itself: its borrow stays tracked through the binding, the receiver and the argument.

A name bound to it, `r := try(e)` or `(r : &T) = try(e)`, is a reference binding, as one over a `cond` of references is (`_bind_projection_result`). So `m := try(xs.get_mut(i)); m.push_str("!")` needs no `mut(m)`. Storing `r` in a returned value is E0912, as for every local that holds a reference (`issues/fixed/2026-12-23-a-local-reference-stored-in-a-returned-value-is-e0912.md`); `.Some(try(e))` passes.

## Tests

- `tests/try.test.yo`: "try on an Option or a Result of a reference is the reference", and the closure and `io.async` twin.
- `tests/origins/unsound/try-ref-*.yo`: a write to the source while the payload is live is refused in each position; `try-ref-pos.yo` is the accept control.
