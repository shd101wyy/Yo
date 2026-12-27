# An impl on `Option(&T)` whose parameter is named `T` loses its bound in a `.Some(r)` arm

**Status: FIXED** — does not reproduce in the code of v0.2.95 (re-checked 2026-12-27); fixed in v0.2.94 or earlier. Test: `tests/s2-triage.test.yo`.

**Severity:** S2 — a valid generic impl is rejected (E0610 at definition); renaming the impl's parameter works around it.

Found 2026-12-07 while adding `Option(&A).cloned()` / `copied()` to the prelude (STD_RUST_ALIGNMENT P-1).
Seen on the v0.2.84 seed and on a develop binary (d52db8f1b).

## Reproducer

`issues/repros/2026-12-07-option-ref-impl-param-named-t.yo`:

```yo
{ String } :: import("std/string");
impl(
  generic(T : Type),
  where(T <: Clone),
  Option(&T),
  c2 : (fn(self : Self) -> Option(T))(match(self, .Some(r) => Option(T).Some(r.clone()), .None => Option(T).None))
);
main :: (fn() -> unit)({
  s := `x`;
  t := Option(&String).Some(&s).c2();
});
export(main);
```

```
error[E0610]: No method "clone" on T: the type has no field or method with that name.
Receiver slot types probed: &T, &&T, &mut &T, T, &mut T.
  --> issues/repros/2026-12-07-option-ref-impl-param-named-t.yo:6:79
```

The error fires at the definition-time trial; deleting the call in `main` changes nothing.

## What does and does not fail

| Variant | Result |
| --- | --- |
| the reproducer (`Option(&T)`, parameter `T`, `r.clone()`) | E0610 |
| the same impl with its parameter renamed `A` | checks, compiles, runs |
| parameter `T`, body `T.clone(r)` (a path call, no method lookup on `r`) | checks |
| the same impl on `Option(T)` with `self : &Self` (payload `r : &T`) | checks |
| a user enum `E :: (fn(comptime(T) : Type) …)(enum(Has(v : T), Nothing))`, `impl(generic(T), where(T <: Clone), E(&T), …)` | checks |
| a free function `fn(generic(T : Type), o : Option(&T), where(T <: Clone))` with the same `match` | checks |

## Root cause (not located)

The failing case is the one where the impl's parameter has the same name as `Option`'s own constructor parameter
(`Option :: (fn(comptime(T) : Type) -> …)` in the prelude) and the impl's head substitutes a reference type for it.
The `.Some(r)` binding's type is read from the variant's declared payload type `T` with `T := &T'`; the method
lookup on `r` then sees a `T` that is not the impl's bounded `T'`. The same name-capture class as
`issues/2026-11-09-a-callers-local-named-like-an-impls-origin-breaks-the-methods-result.md` (one name in two
scopes), here for a type parameter. The user-enum row passing suggests the capture is in a path the prelude's
`Option` takes and a user module's enum does not (the cached prelude env); not confirmed.

## Workaround in the tree

`std/prelude.yo`'s `Option(&A).cloned()` / `copied()` name their parameter `A` and cite this doc.

## Test

The fix adds the reproducer as a test row (an `impl(generic(T), …, Option(&T), …)` method calling `r.clone()` in a
`.Some(r)` arm) in `tests/option-result-combinators.test.yo`.
