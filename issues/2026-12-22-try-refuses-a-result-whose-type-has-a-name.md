# `try` refuses a `Result` whose type was given a name (`R :: Result(T, E)`)

**Severity:** S3 — a valid program is refused with a message that names no way out; writing `Result(T, E)` in the callee's signature works.

- Filed 2026-12-22 by lane `v92-ensures-drop`, from a probe. Status: open.
- v0.2.85 and the tree (ceb5e0feef) both refuse it.

## Reproducer

`issues/repros/2026-12-22-try-refuses-a-result-whose-type-has-a-name.yo`:

```yo
RR :: Result(u32, u32);
h :: (fn(b : bool) -> RR)(if(b, .Ok(u32(1)), .Err(u32(2))));
g :: (fn(b : bool) -> Result(u32, u32))({
  n := try(h(b));
  .Ok(n)
});
```

```text
error[E0934]: `try(...)` takes a `Result(T, E)` or an `Option(T)`, and this operand is a `RR`.
```

`h(b)` as the body of `g` is accepted: the two types are one type.

## Root cause

`src/evaluator/builtins/try.yo`, `_shape_of`. It recognizes the prelude's `Result` and `Option` by the rendered type:
`type_to_string(&r)` must start with `Result(` or `Option(`. A `::` name given to the instantiation is what renders, so
the text is `RR`.

## Fix shape

Ask which generic type the enum is an instantiation of, not how it renders. `match` and the `.Ok(…)` inference accept
the named type today, so the information is there.
